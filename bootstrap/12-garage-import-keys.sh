#!/bin/bash
# 06-5 R7: 새 Garage에 버킷·쿼터를 만들고, 클러스터 Secret에 든 기존 키를 그대로 가져와 권한을 준다 (docs/04 §7, docs/06-5 §3-1).
# 관리자 맥에서 실행. 07-garage-init.sh(layout) 다음.
#   bash bootstrap/12-garage-import-keys.sh --server https://<훈련 VM Tailscale IP>:6443 [--kubeconfig <파일>] <svc>...   예: jblog sample
#   기본 --kubeconfig ~/.kube/u-server-drill.yaml. 대상 확인은 11과 같음(주소 = --server, 운영 주소 아님, 노드 1개·u-server·오늘 생성)
# 키 값은 변수·파이프로만(명령 인자·화면에 내지 않음). `garage key info`는 비밀 키를 출력하므로 결과를 화면에 내지 않는다.
# 키 이름: <svc>-media-rw(RW) · <svc>-media-ro(R) · backup-ro(모든 버킷 R). 이미 있으면 같은 ID·같은 비밀이면 건너뜀, 아니면 중단.
# 권한 부여는 더하기만 한다: 최종 확인에서 남는 권한이 있으면 실패로 알리고 정리 명령을 안내한다.
# 주의: Garage는 한 번 지운 키 ID를 다시 가져오지 못한다(KeyAlreadyExists). 훈련 키는 지우지 않는다.
set +x
set -euo pipefail
umask 077
KC="$HOME/.kube/u-server-drill.yaml"; WANT_SRV=""
INFRA=$(cd "$(dirname "$0")/.." && pwd)
PROD_KC="$HOME/.kube/u-server.yaml"
QUOTA=5GiB
die() { echo "오류: $*" >&2; exit 1; }
SVCS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --kubeconfig) KC=${2:?파일}; shift ;;
    --server) WANT_SRV=${2:?URL}; shift ;;
    -*) die "옵션: $1" ;;
    *) [[ "$1" =~ ^[a-z][a-z0-9-]{1,20}$ ]] || die "서비스 이름 형식: $1"; SVCS+=("$1") ;;
  esac; shift
done
[ ${#SVCS[@]} -ge 1 ] || die "사용: $0 --server https://<훈련 VM IP>:6443 [--kubeconfig <파일>] <svc>..."
[[ "$WANT_SRV" =~ ^https://[0-9A-Za-z.:-]+$ ]] || die "--server https://<훈련 VM Tailscale IP>:6443 필수"

# ---------- 대상 확인 ----------
[ -f "$KC" ] || die "kubeconfig 없음: $KC"
real() { python3 -I -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$1"; }
for bad in "$HOME/.kube/config" "$PROD_KC"; do [ "$(real "$KC")" != "$(real "$bad")" ] || die "운영·에이전트 kubeconfig는 쓰지 않음"; done
K=(kubectl --kubeconfig "$KC")
srv=$("${K[@]}" config view --minify -o jsonpath='{.clusters[0].cluster.server}')
[ "$srv" = "$WANT_SRV" ] || die "kubeconfig 주소($srv) ≠ --server($WANT_SRV)"
host_of() { printf '%s' "$1" | sed -E 's#^https://##; s#:[0-9]+$##'; }
prod_ip=$(sed -nE 's/^ *- *([0-9.]+) .*Tailscale IP.*/\1/p' "$INFRA/bootstrap/k3s-config.yaml" | head -1)
[ -n "$prod_ip" ] || die "운영 Tailscale IP를 k3s-config.yaml에서 찾지 못함"
[ "$(host_of "$srv")" != "$prod_ip" ] || die "대상이 운영 주소"
if [ -f "$PROD_KC" ]; then
  [ "$(host_of "$srv")" != "$(host_of "$(kubectl --kubeconfig "$PROD_KC" config view --minify -o jsonpath='{.clusters[0].cluster.server}')")" ] || die "대상 주소가 운영 kubeconfig와 같음"
fi
[ "$("${K[@]}" auth can-i '*' '*' 2>/dev/null)" = yes ] || die "관리자 kubeconfig가 아니거나 접속 실패"
[ "$("${K[@]}" get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')" = 1 ] || die "노드가 1개가 아님"
[ "$("${K[@]}" get nodes -o jsonpath='{.items[0].metadata.name}')" = u-server ] || die "노드 이름이 u-server가 아님"
created=$("${K[@]}" get nodes -o jsonpath='{.items[0].metadata.creationTimestamp}')
today_ok=$(python3 -I -c 'import sys,datetime as d; k=d.timezone(d.timedelta(hours=9)); t=d.datetime.strptime(sys.argv[1],"%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=d.timezone.utc); n=d.datetime.now(d.timezone.utc); print("yes" if t<=n and t.astimezone(k).date()==n.astimezone(k).date() else "no")' "$created")
[ "$today_ok" = yes ] || die "노드 생성 시각($created)이 오늘(KST)이 아님 — 훈련 당일 새 클러스터가 아님"
echo "대상: $srv (노드 u-server, 생성 $created)"

g() { "${K[@]}" -n storage exec -i garage-0 -- /garage -c /etc/garage/garage.toml "$@" 2>/dev/null; }
g status >/dev/null || die "Garage 접속 실패"
g layout show | grep -q 'dc1' || die "Garage layout 없음 (07-garage-init.sh 먼저)"
sv() {  # ns secret key → 값 (변수로만)
  local v; v=$("${K[@]}" -n "$1" get secret "$2" -o jsonpath="{.data.$3}" 2>/dev/null) || die "$1/$2 읽기 실패"
  [ -n "$v" ] || die "$1/$2에 $3 없음"
  printf '%s' "$v" | base64 -d
}
KI=""   # 마지막 key info 출력(비밀 키 포함 가능 → 변수에만, 출력 금지)
key_info() {  # 이름 → 0: 있음(KI 채움) / 1: 없음(NoSuchAccessKey만) / 그 외는 중단
  local rc=0
  KI=$("${K[@]}" -n storage exec -i garage-0 -- /garage -c /etc/garage/garage.toml key info --show-secret "$1" 2>&1) || rc=$?
  if [ $rc = 0 ] && printf '%s\n' "$KI" | grep -qE '^Key ID:[[:space:]]+GK[0-9a-f]+'; then return 0; fi
  if [ $rc != 0 ] && printf '%s\n' "$KI" | grep -qE 'NoSuchAccessKey \(404\)'; then KI=""; return 1; fi
  KI=""; die "$1: key info 결과가 예상과 다름(rc=$rc, 접속·권한·형식 확인)"
}
ki_field() { printf '%s\n' "$KI" | sed -nE "s/^$1:[[:space:]]+([0-9A-Za-z]+).*/\\1/p" | head -1; }
import_key() {  # 이름 ns secret idKey secretKey
  local name=$1 id sec cur
  id=$(sv "$2" "$3" "$4"); sec=$(sv "$2" "$3" "$5")
  [[ "$id" =~ ^GK[0-9a-f]{24}$ ]] || die "$name: 키 ID 형식 오류"
  [[ "$sec" =~ ^[0-9a-f]{64}$ ]] || die "$name: 비밀 키 형식 오류"
  if key_info "$name"; then
    [ "$(ki_field 'Key ID')" = "$id" ] || die "$name: 이미 다른 ID의 키가 있음"
    [ "$(ki_field 'Secret key')" = "$sec" ] || die "$name: 같은 ID지만 비밀 키가 다름 (Garage는 지운 키 ID를 다시 가져올 수 없음 → 새 VM이면 Garage 데이터를 비우고 07부터 다시)"
    KI=""; echo "  $name: 이미 있음(같은 ID·비밀) → 건너뜀"; unset sec; return 0
  fi
  ID="$id" SEC="$sec" NAME="$name" python3 -I -c 'import json,os; print(json.dumps({"accessKeyId":os.environ["ID"],"secretAccessKey":os.environ["SEC"],"name":os.environ["NAME"]}))' \
    | g json-api ImportKey - >/dev/null || die "$name: 가져오기 실패 (예전에 지운 같은 ID면 Garage가 거부함 → 새 VM이면 Garage 데이터를 비우고 07부터 다시)"
  key_info "$name" || die "$name: 가져온 뒤 키가 없음"
  [ "$(ki_field 'Key ID')" = "$id" ] && [ "$(ki_field 'Secret key')" = "$sec" ] || die "$name: 가져온 뒤 ID·비밀 확인 실패"
  KI=""; unset sec
  echo "  $name: 가져옴"
}

echo "== 버킷·쿼터"
for s in "${SVCS[@]}"; do
  b="$s-media"
  g bucket info "$b" >/dev/null || g bucket create "$b" >/dev/null || die "$b 생성 실패"
  g bucket set-quotas "$b" --max-size "$QUOTA" >/dev/null || die "$b 쿼터 실패"
  echo "  $b (쿼터 $QUOTA)"
done

echo "== 키 가져오기"
for s in "${SVCS[@]}"; do
  import_key "$s-media-rw" "svc-$s" "$s-s3" S3_RW_ACCESS_KEY_ID S3_RW_SECRET_ACCESS_KEY
  import_key "$s-media-ro" "svc-$s" "$s-s3" S3_RO_ACCESS_KEY_ID S3_RO_SECRET_ACCESS_KEY
done
import_key backup-ro backup backup-secrets GARAGE_BACKUP_KEY_ID GARAGE_BACKUP_SECRET

echo "== 권한"
for s in "${SVCS[@]}"; do
  b="$s-media"
  g bucket allow --read --write "$b" --key "$s-media-rw" >/dev/null || die "$b rw 권한 실패"
  g bucket allow --read "$b" --key "$s-media-ro" >/dev/null || die "$b ro 권한 실패"
  g bucket allow --read "$b" --key backup-ro >/dev/null || die "$b backup-ro 권한 실패"
done

echo "== 확인 (키 ID 가림)"
fail=0
for s in "${SVCS[@]}"; do
  b="$s-media"
  t=$(g bucket info "$b" | awk '/KEYS FOR THIS BUCKET/{f=1;next} f && $2 ~ /^GK/ {print $1, $3}' | LC_ALL=C sort)
  want=$(printf '%s\n' "R $s-media-ro" "R backup-ro" "RW $s-media-rw" | LC_ALL=C sort)
  q=$(g bucket info "$b" | sed -nE 's/^ *maximum size:.*\((.*)\).*/\1/p')
  printf '  %s: %s | 쿼터 %s\n' "$b" "$(printf '%s' "$t" | tr '\n' ',' )" "$q"
  [ "$t" = "$want" ] || { echo "    ✗ 권한 표 불일치 (기대: $(printf '%s' "$want" | tr '\n' ','))"; fail=1; }
  [ "$q" = "5.0 GiB" ] || { echo "    ✗ 쿼터 불일치"; fail=1; }
done
nk=$(g key list | grep -cE '^GK' || true)
echo "  키 개수: $nk (기대 $(( ${#SVCS[@]} * 2 + 1 )))"
[ "$nk" = "$(( ${#SVCS[@]} * 2 + 1 ))" ] || fail=1
[ $fail = 0 ] || die "확인 실패 — 남는 권한은 'garage bucket deny --read --write <버킷> --key <키>', 남는 키는 지우지 말고 원인 확인(지운 ID는 다시 못 가져옴)"
echo "통과"
