#!/bin/bash
# 06-5 R5: Google Drive 키트 → 새(훈련) 클러스터. 관리자 맥에서 사용자가 실행 (docs/06-5 §3-1).
#   bash bootstrap/11-restore-kit-to-cluster.sh <내려받은 dmg> --server https://<훈련 VM Tailscale IP>:6443 [--kubeconfig <파일>] [--host <ssh 별칭>] [--hc-only]
#   기본: --kubeconfig ~/.kube/u-server-drill.yaml, --host u-server-drill. --server는 필수(R2-4에서 확인한 훈련 VM 주소)
#   --hc-only: 키는 이미 복원됨(지문 일치 확인) → healthchecks만 다시 전달
# ① 대상 확인: kubeconfig 주소 = --server, 운영 주소(k3s-config.yaml tls-san·운영 kubeconfig)가 아님, 관리자 권한,
#    노드 1개·u-server·오늘(KST) 생성, ssh 호스트 machine-id = 노드, 키·컨트롤러 없음
# ② 이미지 읽기 전용 attach(종이 비밀번호) → 키트 키 형식·지문(= infra-apps 공개 인증서)·healthchecks 형식을 **먼저** 확인 → 키 apply(stdin)
# ③ healthchecks URL을 정규화해 서버 ~/.hc.env (600, stdin) ④ detach
# 출력은 이름·개수·인증서 지문·권한만. 이미지 비밀번호는 hdiutil이 직접 묻는다. Claude는 키트 내용을 읽지 않는다.
set +x
set -euo pipefail
umask 077
INFRA=$(cd "$(dirname "$0")/.." && pwd)
KIT_LIB=1 . "$INFRA/bootstrap/10-recovery-kit.sh"   # attach·lock·cleanup(trap)·ID_RE·MNT_BASE 재사용
MODE=restore

KC="$HOME/.kube/u-server-drill.yaml"; HOST=u-server-drill; SRC=""; WANT_SRV=""; HC_ONLY=0
PROD_KC="$HOME/.kube/u-server.yaml"
CERT="$INFRA/../infra-apps/sealed-secrets-cert.pem"
[ "${KIT_SELFTEST:-}" = 1 ] && CERT=${KIT_TEST_CERT:-$CERT}   # 시험 전용(10의 selftest 경로 검사를 통과한 경우만)
while [ $# -gt 0 ]; do
  case "$1" in
    --kubeconfig) KC=${2:?파일}; shift ;;
    --host) HOST=${2:?별칭}; shift ;;
    --server) WANT_SRV=${2:?URL}; shift ;;
    --hc-only) HC_ONLY=1 ;;
    -*) fail "옵션: $1" ;;
    *) SRC=$1 ;;
  esac; shift
done
[ -n "$SRC" ] && [ -f "$SRC" ] || fail "사용: $0 <내려받은 dmg> --server https://<훈련 VM IP>:6443 [--kubeconfig <파일>] [--host <ssh 별칭>] [--hc-only]"
[[ "$WANT_SRV" =~ ^https://[0-9A-Za-z.:-]+$ ]] || fail "--server https://<훈련 VM Tailscale IP>:6443 필수"
SRC=$(cd "$(dirname "$SRC")" && pwd)/$(basename "$SRC")
[[ "$HOST" =~ ^[A-Za-z0-9._-]+$ ]] || fail "호스트 별칭 형식"
for c in kubectl yq openssl python3 ssh; do command -v $c >/dev/null || fail "$c 없음"; done
[ -f "$CERT" ] || fail "공개 인증서 없음: $CERT"

# ---------- ① 대상 확인 ----------
[ -f "$KC" ] || fail "kubeconfig 없음: $KC"
real() { python3 -I -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$1"; }
for bad in "$HOME/.kube/config" "$PROD_KC"; do
  [ "$(real "$KC")" != "$(real "$bad")" ] || fail "운영·에이전트 kubeconfig는 쓰지 않음: $bad"
done
K=(kubectl --kubeconfig "$KC")
srv=$("${K[@]}" config view --minify -o jsonpath='{.clusters[0].cluster.server}')
[ "$srv" = "$WANT_SRV" ] || fail "kubeconfig 주소($srv) ≠ --server($WANT_SRV)"
host_of() { printf '%s' "$1" | sed -E 's#^https://##; s#:[0-9]+$##'; }
prod_ip=$(sed -nE 's/^ *- *([0-9.]+) .*Tailscale IP.*/\1/p' "$INFRA/bootstrap/k3s-config.yaml" | head -1)
[ -n "$prod_ip" ] || fail "운영 Tailscale IP를 k3s-config.yaml에서 찾지 못함"
[ "$(host_of "$srv")" != "$prod_ip" ] || fail "대상이 운영 주소($prod_ip)"
if [ -f "$PROD_KC" ]; then
  [ "$(host_of "$srv")" != "$(host_of "$(kubectl --kubeconfig "$PROD_KC" config view --minify -o jsonpath='{.clusters[0].cluster.server}')")" ] || fail "대상 주소가 운영 kubeconfig와 같음"
fi
[ "$("${K[@]}" auth can-i '*' '*' 2>/dev/null)" = yes ] || fail "관리자 kubeconfig가 아니거나 접속 실패"
[ "$("${K[@]}" get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')" = 1 ] || fail "노드가 1개가 아님"
node=$("${K[@]}" get nodes -o jsonpath='{.items[0].metadata.name}')
[ "$node" = u-server ] || fail "노드 이름이 u-server가 아님($node)"
created=$("${K[@]}" get nodes -o jsonpath='{.items[0].metadata.creationTimestamp}')
# 생성 시각: 미래가 아니고, 한국 시간으로 오늘 만든 노드만 (훈련 당일 새 클러스터)
today_ok=$(python3 -I -c 'import sys,datetime as d; k=d.timezone(d.timedelta(hours=9)); t=d.datetime.strptime(sys.argv[1],"%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=d.timezone.utc); n=d.datetime.now(d.timezone.utc); print("yes" if t<=n and t.astimezone(k).date()==n.astimezone(k).date() else "no")' "$created")
[ "$today_ok" = yes ] || fail "노드 생성 시각($created)이 오늘(KST)이 아님 — 훈련 당일 새 클러스터가 아님"
mid=$("${K[@]}" get nodes -o jsonpath='{.items[0].status.nodeInfo.machineID}')
rmid=$(ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" 'cat /etc/machine-id' 2>/dev/null) || fail "ssh $HOST 실패"
[ -n "$mid" ] && [ "$mid" = "$rmid" ] || fail "ssh 호스트($HOST)가 이 클러스터의 노드가 아님(machine-id 불일치)"
n=$("${K[@]}" -n kube-system get secret -l sealedsecrets.bitnami.com/sealed-secrets-key --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ $HC_ONLY = 0 ]; then
  [ "$n" = 0 ] || fail "이미 Sealed Secrets 키가 ${n}개 있음 (이전 실행에서 키는 들어갔다면 --hc-only, 아니면 확인 후 직접 정리)"
  "${K[@]}" get deploy -A -o name 2>/dev/null | grep -q sealed-secrets && fail "sealed-secrets 컨트롤러가 이미 있음 (키를 먼저 넣어야 새 키를 만들지 않음, R5는 R6 전)"
else
  [ "$n" -ge 1 ] || fail "--hc-only인데 클러스터에 키가 없음"
fi
say "대상: $srv (노드 $node, 생성 $created, ssh $HOST = 같은 노드)"

# ---------- ② 키트 열기·키 복원 ----------
lock
RUN_ID="$(date +%Y%m%d-%H%M%S)-$$"
attach "$SRC" readonly
root="$MP/u-server-kit"
[ -f "$root/LATEST" ] || fail "LATEST 없음"
latest=$(head -1 "$root/LATEST"); [[ "$latest" =~ $ID_RE ]] || fail "LATEST 형식 오류"
kit="$root/$latest"; [ -d "$kit" ] || fail "LATEST 폴더 없음"
key="$kit/infra-secrets/sealed-secrets-key.yaml"; hc="$kit/infra-secrets/healthchecks.env"
[ -f "$key" ] || fail "키트에 sealed-secrets-key.yaml 없음"
[ -f "$hc" ] || fail "키트에 healthchecks.env 없음"
say "키트: $latest"
# List·단일 문서 모두: Secret 항목만 꺼내 형식 확인 (이름·형식만 출력)
# 괄호 필수: yq에서 ','는 '|'보다 약하게 묶임 (괄호가 없으면 List 항목 전체가 출력됨 — 합성 시험에서 발견)
items='((select(.kind == "List") | .items[]), select(.kind == "Secret"))'
name_ok() { [ -z "$1" ] || ! printf '%s\n' "$1" | grep -qvE '^[a-z0-9][a-z0-9.-]{0,252}$'; }   # 이름 형태가 아니면 출력하지 않음
names=$(yq -N "$items | .metadata.name" "$key" 2>/dev/null) || fail "키 파일 형식 오류"
name_ok "$names" || fail "키 파일 형식 오류(이름 형식 아님, 내용은 출력하지 않음)"
cnt=$(printf '%s\n' "$names" | grep -c . || true)
[ "$cnt" -ge 1 ] || fail "키 파일에 Secret 없음"
bad=$(yq -N "$items | select(.metadata.namespace != \"kube-system\" or .type != \"kubernetes.io/tls\" or .metadata.labels[\"sealedsecrets.bitnami.com/sealed-secrets-key\"] == null) | .metadata.name" "$key" 2>/dev/null) || fail "키 파일 형식 오류"
name_ok "$bad" || fail "키 형식 불일치(내용은 출력하지 않음)"
[ -z "$bad" ] || fail "키 형식 불일치(namespace kube-system·type tls·키 라벨): $bad"
say "키 Secret ${cnt}개: $(printf '%s ' $names)"
fp_want=$(openssl x509 -noout -fingerprint -sha256 -in "$CERT" | cut -d= -f2)
fp_of_b64() { while read -r c; do printf '%s' "$c" | base64 -d 2>/dev/null | openssl x509 -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2; done; }
yq -N "$items | .data[\"tls.crt\"]" "$key" 2>/dev/null | fp_of_b64 | grep -qxF "$fp_want" || fail "키트 키 중 공개 인증서(infra-apps)와 지문이 같은 것이 없음 (apply 안 함)"
say "키트 키 지문 = 공개 인증서 $fp_want"
# 각 Secret의 개인키가 자기 인증서와 짝인지 (공개키 비교, 개인키는 파이프로만 — 값 출력 없음)
pair_ok() {  # $1: 키 파일 또는 '-cluster'
  local i a b n
  if [ "$1" = -cluster ]; then n=$("${K[@]}" -n kube-system get secret -l sealedsecrets.bitnami.com/sealed-secrets-key --no-headers | wc -l | tr -d ' ')
  else n=$cnt; fi
  for ((i=0; i<n; i++)); do
    if [ "$1" = -cluster ]; then
      a=$("${K[@]}" -n kube-system get secret -l sealedsecrets.bitnami.com/sealed-secrets-key -o jsonpath="{.items[$i].data.tls\.crt}" | base64 -d 2>/dev/null | openssl x509 -noout -pubkey 2>/dev/null)
      b=$("${K[@]}" -n kube-system get secret -l sealedsecrets.bitnami.com/sealed-secrets-key -o jsonpath="{.items[$i].data.tls\.key}" | base64 -d 2>/dev/null | openssl pkey -pubout 2>/dev/null)
    else
      a=$(yq -N "[$items] | .[$i] | .data[\"tls.crt\"]" "$1" 2>/dev/null | base64 -d 2>/dev/null | openssl x509 -noout -pubkey 2>/dev/null)
      b=$(yq -N "[$items] | .[$i] | .data[\"tls.key\"]" "$1" 2>/dev/null | base64 -d 2>/dev/null | openssl pkey -pubout 2>/dev/null)
    fi
    [ -n "$a" ] && [ "$a" = "$b" ] || return 1
  done
}
pair_ok "$key" || fail "키트 키 중 개인키가 인증서와 짝이 아니거나 읽을 수 없는 것이 있음 (apply 안 함)"
say "키트 개인키 ${cnt}개 모두 인증서와 짝"
# healthchecks: 정확히 1줄 HC_PING_URL=https://<호스트>/<경로>, 셸 구문 없음 → 값만 꺼내 정규화 (root가 source하는 파일, 08-disk-check.sh)
[ "$(grep -c '' "$hc")" = 1 ] || fail "healthchecks.env는 정확히 1줄이어야 함 (apply 안 함)"
grep -qxE 'HC_PING_URL=https://[A-Za-z0-9.-]+(/[A-Za-z0-9_-]+)+' "$hc" || fail "healthchecks.env 형식 오류 (apply 안 함)"
if [ $HC_ONLY = 1 ]; then
  "${K[@]}" -n kube-system get secret -l sealedsecrets.bitnami.com/sealed-secrets-key -o jsonpath='{range .items[*]}{.data.tls\.crt}{"\n"}{end}' \
    | fp_of_b64 | grep -qxF "$fp_want" || fail "클러스터 키 지문 불일치"
  pair_ok -cluster || fail "클러스터 키의 개인키·인증서 짝 불일치"
  say "--hc-only: 클러스터 키 지문·짝 일치, 키 apply 건너뜀"
else
yq "[$items] | .[] | del(.metadata.uid, .metadata.resourceVersion, .metadata.creationTimestamp, .metadata.managedFields, .metadata.selfLink, .metadata.ownerReferences, .metadata.annotations[\"kubectl.kubernetes.io/last-applied-configuration\"]) | split_doc" "$key" \
  | "${K[@]}" apply -f - >/dev/null 2>&1 || fail "키 apply 실패(오류 내용은 키가 섞일 수 있어 출력하지 않음)"
got=$("${K[@]}" -n kube-system get secret -l sealedsecrets.bitnami.com/sealed-secrets-key --no-headers | wc -l | tr -d ' ')
[ "$got" = "$cnt" ] || fail "클러스터 키 ${got}개 ≠ 키트 ${cnt}개"
"${K[@]}" -n kube-system get secret -l sealedsecrets.bitnami.com/sealed-secrets-key -o jsonpath='{range .items[*]}{.data.tls\.crt}{"\n"}{end}' \
  | fp_of_b64 | grep -qxF "$fp_want" || fail "클러스터 키 지문 불일치"
pair_ok -cluster || fail "클러스터 키의 개인키·인증서 짝 불일치"
say "키 복원: ${got}개, 클러스터 키 지문·개인키 짝 일치"
fi

# ---------- ③ healthchecks ----------
r=$(sed -nE 's#^HC_PING_URL=(https://[A-Za-z0-9.-]+(/[A-Za-z0-9_-]+)+)$#HC_PING_URL=\1#p' "$hc" \
  | ssh -o BatchMode=yes "$HOST" 'umask 077; cat > ~/.hc.env && chmod 600 ~/.hc.env && stat -c "%a %U" ~/.hc.env && grep -c "^HC_PING_URL=" ~/.hc.env') \
  || fail "서버로 전달 실패 (키는 이미 들어감 → 다시: --hc-only)"
[ "$(printf '%s' "$r" | tr '\n' ' ')" = "600 jason 1" ] || fail "서버 ~/.hc.env 확인 실패 (키는 이미 들어감 → 다시: --hc-only)"
say "healthchecks: $HOST:~/.hc.env (600 jason) → 다음: sudo bash ~/bootstrap/01b-host-extra.sh --healthchecks"
RC=0
