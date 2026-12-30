#!/bin/bash
# 서비스 온보딩 비밀값 준비 (docs/06-2 §3 S2, docs/01 §9-4, docs/04 §3-3). 관리자 맥에서 실행.
# 값은 화면·명령 인자·로그에 내지 않는다. 원본은 ~/.infra-secrets/<파일>.env(600), git에는 봉인한 암호문만.
#
#   admin <svc> [--no-read] [--no-s3]
#                                DB 비밀번호 4개 생성 + Garage 버킷(5GiB)·키 2개 생성 → ~/.infra-secrets/<svc>.env
#                                → tenants/<svc>/sealed-db.yaml, sealed-s3.yaml 작성
#                                --no-read: 조회 계정 없음(차트 db.readRole: false) → READ_PASSWORD를 만들지 않음 (3개)
#                                --no-s3: 파일 저장소 없음 → Garage 버킷·키와 sealed-s3.yaml을 만들지 않음 (docs/06-8)
#   app-random <svc> KEY...      ~/.infra-secrets/<svc>-app.env에 무작위 값(hex 64자) 추가 (이미 있는 키는 중단)
#   app-random43 <svc> KEY...    같은 파일에 "키43" 추가: 32바이트 base64url, 패딩 없음(43자). 파일 안 다른 값과 같으면 다시 생성
#   app-clip <svc> KEY           클립보드 값을 같은 파일에 추가하고 클립보드를 비움 (값: 공백·따옴표 없음)
#   seal <envfile> <svc> <secret-name> KEY...
#                                envfile의 KEY들을 strict 봉인 → "KEY: 암호문" 줄을 표준출력 (암호문은 공개 가능)
#   check <svc> <파일>...        원본 값(<svc>.env, <svc>-app.env)이 주어진 파일에 평문으로 있는지 "있음/없음"만 출력
set -euo pipefail
umask 077
SECRETS=~/.infra-secrets
INFRA=$(cd "$(dirname "$0")/.." && pwd)
CERT="$INFRA/../infra-apps/sealed-secrets-cert.pem"
K=(kubectl --kubeconfig ~/.kube/u-server.yaml)
garage() { "${K[@]}" -n storage exec garage-0 -- /garage -c /etc/garage/garage.toml "$@" 2>/dev/null; }
die() { echo "오류: $*" >&2; exit 1; }
svc_ok() { [[ "$1" =~ ^[a-z][a-z0-9-]{1,20}$ ]] || die "서비스 이름 형식: $1"; }
key_ok() { [[ "$1" =~ ^[A-Z][A-Z0-9_]*$ ]] || die "키 이름 형식: $1"; }
has_key() { [ -f "$1" ] && grep -q "^$2=" "$1"; }
get_val() {  # 파일 키 → 값 (정확히 1개, 공백·따옴표 없음)
  local n; n=$(grep -c "^$2=" "$1" || true)
  [ "$n" = 1 ] || die "$2가 $(basename "$1")에 ${n}개"
  local v; v=$(grep "^$2=" "$1" | cut -d= -f2-)
  [[ -n "$v" && "$v" != *[\"\'[:space:]]* ]] || die "$2 값이 비었거나 공백·따옴표 포함"
  printf '%s' "$v"
}
# 생성·봉인은 결과를 변수에 받아 형식까지 확인한다 (echo "$(실패하는 명령)"은 set -e로 멈추지 않음)
rand() {  # 바이트 수 → hex
  local v; v=$(openssl rand -hex "$1") || die "무작위 값 생성 실패"
  [[ "$v" =~ ^[0-9a-f]+$ && ${#v} = $(( $1 * 2 )) ]] || die "무작위 값 형식 오류"
  printf '%s' "$v"
}
rand43() { openssl rand 32 | base64 | tr '+/' '-_' | tr -d '=\n'; }
rand_line() { local v; v=$(rand "$2") || exit 1; printf '%s=%s\n' "$1" "$v"; }  # 키 바이트 → "키=값"

seal_lines() {  # envfile ns name KEY...
  local f=$1 ns=$2 name=$3; shift 3
  [ -f "$CERT" ] || die "인증서 없음: $CERT"
  local k v c
  for k in "$@"; do
    key_ok "$k"
    v=$(get_val "$f" "$k") || exit 1
    c=$(printf '%s' "$v" | kubeseal --raw --cert "$CERT" --scope strict --namespace "$ns" --name "$name") || die "$k 봉인 실패"
    unset v
    [[ "$c" =~ ^Ag[A-Za-z0-9+/]+=*$ ]] || die "$k 암호문 형식 오류"
    printf '    %s: %s\n' "$k" "$c"
  done
}

write_sealed() {  # svc file secret-name comment KEY...
  local svc=$1 out=$2 name=$3 comment=$4 lines; shift 4
  lines=$(seal_lines "$SECRETS/$svc.env" "svc-$svc" "$name" "$@") || exit 1   # 모두 성공한 뒤에만 파일을 쓴다
  {
    echo "# 원본: 관리자 맥 ~/.infra-secrets/${svc}.env ($comment)"
    echo "apiVersion: bitnami.com/v1alpha1"
    echo "kind: SealedSecret"
    echo "metadata: { name: $name, namespace: svc-$svc }"
    echo "spec:"
    echo "  encryptedData:"
    printf '%s\n' "$lines"
    echo "  template:"
    echo "    metadata: { name: $name, namespace: svc-$svc }"
  } > "$out.tmp"
  chmod 644 "$out.tmp"; mv -f "$out.tmp" "$out"
  echo "작성: ${out#$INFRA/} ($# 키)"
}

tmp=; pat=; lock=
trap 'rm -f "$tmp" "$pat"; [ -z "$lock" ] || rmdir "$lock"' EXIT
cmd=${1:-}; shift || true
case "$cmd" in admin|app-*)   # 원본을 쓰는 명령은 한 번에 하나만 (맥에 flock 없음 → mkdir)
  mkdir "$SECRETS/.onboard.lock" 2>/dev/null || die "다른 실행이 진행 중이거나 비정상 종료됨. 실행 중인 것이 없으면: rmdir $SECRETS/.onboard.lock"
  lock=$SECRETS/.onboard.lock ;;
esac
case "$cmd" in
  admin)
    svc=${1:?svc}; svc_ok "$svc"
    shift; read_role=1; s3=1
    for o in "$@"; do case "$o" in --no-read) read_role=0 ;; --no-s3) s3=0 ;; *) die "알 수 없는 옵션: $o" ;; esac; done
    f="$SECRETS/$svc.env"; [ ! -e "$f" ] || die "$f 가 이미 있음 (덮어쓰지 않음)"
    [ -d "$INFRA/tenants/$svc" ] || mkdir -p "$INFRA/tenants/$svc"
    if [ $s3 = 1 ]; then
      garage status >/dev/null || die "Garage 접속 실패"
      garage bucket list | grep -qw "$svc-media" && die "버킷 $svc-media 가 이미 있음"
      garage key list | grep -qwE "$svc-media-(rw|ro)" && die "키 $svc-media-rw/ro 가 이미 있음"
    fi
    tmp=$(mktemp)
    {
      rand_line POSTGRES_PASSWORD 16
      rand_line OWNER_PASSWORD 16
      rand_line APP_PASSWORD 16
      [ $read_role = 0 ] || rand_line READ_PASSWORD 16
    } > "$tmp"
    if [ $s3 = 1 ]; then
    garage bucket create "$svc-media" >/dev/null
    garage bucket set-quotas "$svc-media" --max-size 5GiB >/dev/null
    for role in rw ro; do
      out=$(garage key create "$svc-media-$role")
      id=$(printf '%s\n' "$out" | sed -nE 's/^Key ID:[[:space:]]+([A-Za-z0-9]+)$/\1/p')
      sk=$(printf '%s\n' "$out" | sed -nE 's/^Secret key:[[:space:]]+([A-Za-z0-9]+)$/\1/p')
      unset out
      [[ -n "$id" && -n "$sk" ]] || die "키 $svc-media-$role 출력 해석 실패 (키는 생성됐을 수 있음: garage key list 확인)"
      R=$(echo "$role" | tr a-z A-Z)
      echo "S3_${R}_ACCESS_KEY_ID=$id" >> "$tmp"
      echo "S3_${R}_SECRET_ACCESS_KEY=$sk" >> "$tmp"
      unset sk
    done
    garage bucket allow --read --write "$svc-media" --key "$svc-media-rw" >/dev/null
    garage bucket allow --read "$svc-media" --key "$svc-media-ro" >/dev/null
    fi
    install -m 600 "$tmp" "$f"
    echo "원본 작성: $f (키 $(grep -c = "$f")개)"
    db_keys=(POSTGRES_PASSWORD OWNER_PASSWORD APP_PASSWORD)
    [ $read_role = 0 ] || db_keys+=(READ_PASSWORD)
    write_sealed "$svc" "$INFRA/tenants/$svc/sealed-db.yaml" "$svc-db" "docs/01 §9-4" "${db_keys[@]}"
    [ $s3 = 1 ] || exit 0
    write_sealed "$svc" "$INFRA/tenants/$svc/sealed-s3.yaml" "$svc-s3" "docs/04 §3-3" \
      S3_RW_ACCESS_KEY_ID S3_RW_SECRET_ACCESS_KEY S3_RO_ACCESS_KEY_ID S3_RO_SECRET_ACCESS_KEY
    garage bucket info "$svc-media" | grep -E "^(Bucket ID|Size|Maximum size|Global alias)|^(RW|R )" || true
    ;;
  app-random)
    svc=${1:?svc}; svc_ok "$svc"; shift
    f="$SECRETS/$svc-app.env"; touch "$f"; chmod 600 "$f"
    for k in "$@"; do key_ok "$k"; has_key "$f" "$k" && die "$k 가 이미 있음"; done
    for k in "$@"; do line=$(rand_line "$k" 32) || exit 1; printf '%s\n' "$line" >> "$f"; unset line; done
    echo "추가: $* → $f"
    ;;
  app-random43)
    svc=${1:?svc}; svc_ok "$svc"; shift
    [ $# -gt 0 ] || die "키 이름 없음"
    f="$SECRETS/$svc-app.env"; touch "$f"; chmod 600 "$f"
    for k in "$@"; do key_ok "$k"; has_key "$f" "$k" && die "$k 가 이미 있음"; done
    for a in "$@"; do n=0; for b in "$@"; do [ "$a" = "$b" ] && n=$((n+1)); done; [ $n = 1 ] || die "키 이름 중복: $a"; done
    for k in "$@"; do
      i=0
      while :; do
        v=$(rand43)
        [[ "$v" =~ ^[A-Za-z0-9_-]{43}$ ]] || die "생성 값 형식 오류"
        grep -qxF -- "$v" <(cut -d= -f2- "$f") || break   # 파일 안 다른 값과 같으면 다시
        i=$((i+1)); [ $i -lt 5 ] || die "중복 없는 값 생성 실패"
      done
      echo "$k=$v" >> "$f"; unset v
    done
    echo "추가: $* → $f (각 43자, 서로 다름)"
    ;;
  app-clip)
    svc=${1:?svc}; svc_ok "$svc"; k=${2:?KEY}; key_ok "$k"
    f="$SECRETS/$svc-app.env"; touch "$f"; chmod 600 "$f"
    has_key "$f" "$k" && die "$k 가 이미 있음"
    v=$(pbpaste)
    [[ -n "$v" && "$v" != *[\"\'[:space:]]* ]] || die "클립보드 값이 비었거나 공백·따옴표 포함 (복사 다시)"
    echo "$k=$v" >> "$f"; unset v
    printf '' | pbcopy
    echo "추가: $k → $f (길이 $(get_val "$f" "$k" | wc -c | tr -d ' ')자), 클립보드 비움"
    ;;
  seal)
    envf=${1:?envfile}; svc=${2:?svc}; name=${3:?secret-name}; shift 3; svc_ok "$svc"
    seal_lines "$SECRETS/$envf" "svc-$svc" "$name" "$@"
    ;;
  check)
    svc=${1:?svc}; shift; svc_ok "$svc"
    pat=$(mktemp)
    for f in "$SECRETS/$svc.env" "$SECRETS/$svc-app.env"; do [ -f "$f" ] && cut -d= -f2- "$f" >> "$pat"; done
    [ -s "$pat" ] || die "원본 없음"
    for t in "$@"; do
      if grep -rqFf "$pat" "$t"; then echo "있음(평문 노출!): $t"; else echo "없음: $t"; fi
    done
    ;;
  *) sed -n '2,17p' "$0"; exit 2 ;;
esac
