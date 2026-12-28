#!/bin/bash
# P5 백업 비밀값 준비 (docs/06-4 §3-7, Q2). 관리자 맥에서 사용자가 실행.
# 값은 화면·명령 인자·로그에 내지 않는다. 원본은 ~/.infra-secrets/backup.env(600), git에는 봉인한 암호문만.
# 이미 있는 키는 덮어쓰지 않는다(재실행 안전). 순서:
#
#   init                 CRYPT_PASSWORD·CRYPT_SALT, 서비스별 백업 DB 비밀번호 생성
#                        (backup.env의 <SVC>_BACKUP_PASSWORD = <svc>.env의 BACKUP_PASSWORD, 같은 값)
#   clip <KEY>           클립보드 값을 backup.env에 추가하고 클립보드를 비움. KEY:
#                          R2_ACCOUNT_ID  R2_ACCESS_KEY_ID  R2_SECRET_ACCESS_KEY  HC_BACKUP_URL  HC_DRILL_URL
#   garage               Garage 키 backup-ro 생성(또는 재개) + 서비스 버킷 읽기 권한 → GARAGE_BACKUP_KEY_ID/SECRET
#   check                키 이름·형식, healthchecks /log 핑(상태 변화 없음), R2 토큰 권한, Garage 키·권한
#   seal                 platform/backup/sealed-backup.yaml 작성 + tenants/<svc>/sealed-db.yaml에 BACKUP_PASSWORD 한 줄 추가
#   names                backup.env·<svc>.env의 키 이름만 출력
set +x                     # bash -x로 실행해도 값이 추적 로그에 나오지 않게
set -euo pipefail
umask 077
SECRETS=${BACKUP_SECRETS_DIR:-$HOME/.infra-secrets}   # 덮어쓰기는 시험 전용
ENV="$SECRETS/backup.env"
INFRA=$(cd "$(dirname "$0")/.." && pwd)
CERT="$INFRA/../infra-apps/sealed-secrets-cert.pem"
SERVICES=(jblog sample space-hub)                     # 백업 대상 (platform/backup/config.yaml 목록과 같게 유지)
BUCKET=u-server-backup
GKEY=backup-ro
K=(kubectl --kubeconfig ~/.kube/u-server.yaml)
garage() { "${K[@]}" -n storage exec garage-0 -- /garage -c /etc/garage/garage.toml "$@" 2>/dev/null; }
die() { echo "오류: $*" >&2; exit 1; }
up() { echo "$1" | tr 'a-z-' 'A-Z_'; }
has_key() { [ -f "$1" ] && grep -q "^$2=" "$1"; }
get_val() {  # 파일 키 → 값 (정확히 1개, 공백·따옴표 없음). 값은 호출한 쪽이 변수·파이프로만 쓴다
  local n; n=$(grep -c "^$2=" "$1" || true)
  [ "$n" = 1 ] || die "$2가 $(basename "$1")에 ${n}개"
  local v; v=$(grep "^$2=" "$1" | cut -d= -f2-)
  [[ -n "$v" && "$v" != *[\"\'[:space:]]* ]] || die "$2 값이 비었거나 공백·따옴표 포함"
  printf '%s' "$v"
}
rand_hex() {  # 바이트 수 → hex (실패·형식 오류면 중단)
  local v; v=$(openssl rand -hex "$1") || die "난수 생성 실패"
  [[ "$v" =~ ^[0-9a-f]+$ && ${#v} -eq $(( $1 * 2 )) ]] || die "난수 형식 오류"
  printf '%s' "$v"
}
ensure_env() { mkdir -p "$SECRETS"; chmod 700 "$SECRETS"; touch "$ENV"; chmod 600 "$ENV"; }
append() {  # 파일 KEY 값 → 추가 후 다시 읽어 확인
  printf '%s=%s\n' "$2" "$3" >> "$1"
  [ "$(get_val "$1" "$2")" = "$3" ] || die "$2 쓰기 확인 실패 ($(basename "$1"))"
}

# 키별 형식 (값은 출력하지 않음)
fmt_ok() {
  local k=$1 v=$2
  case "$k" in
    R2_ACCOUNT_ID|R2_ACCESS_KEY_ID) [[ "$v" =~ ^[0-9a-f]{32}$ ]] ;;
    R2_SECRET_ACCESS_KEY|CRYPT_PASSWORD|CRYPT_SALT) [[ "$v" =~ ^[0-9a-f]{64}$ ]] ;;
    HC_BACKUP_URL|HC_DRILL_URL) [[ "$v" =~ ^https://hc-ping\.com/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] ;;
    GARAGE_BACKUP_KEY_ID) [[ "$v" =~ ^GK[0-9a-f]{24}$ ]] ;;
    GARAGE_BACKUP_SECRET) [[ "$v" =~ ^[0-9a-f]{64}$ ]] ;;
    *_BACKUP_PASSWORD|BACKUP_PASSWORD) [[ "$v" =~ ^[0-9a-f]{32}$ ]] ;;
    *) return 1 ;;
  esac
}
expected_keys() {
  echo R2_ACCOUNT_ID R2_ACCESS_KEY_ID R2_SECRET_ACCESS_KEY CRYPT_PASSWORD CRYPT_SALT HC_BACKUP_URL HC_DRILL_URL GARAGE_BACKUP_KEY_ID GARAGE_BACKUP_SECRET
  for s in "${SERVICES[@]}"; do echo "$(up "$s")_BACKUP_PASSWORD"; done
}

# Garage: 서버의 backup-ro 키 ID (값은 변수로만), 버킷별 읽기 권한 확인
g_server_id() { garage key info "$GKEY" | sed -nE 's/^Key ID:[[:space:]]+(GK[0-9a-f]{24})$/\1/p'; }
g_perm_ok() {  # 버킷 → 읽기 전용(R)인지
  garage key info "$GKEY" | awk -v b="$1" '$1=="R" && $NF==b {f=1} END {exit !f}'
}
g_extra_perm() {  # 서비스 버킷 외 권한·쓰기 권한이 있으면 그 줄 수
  # 맥 awk는 -v 값에 줄바꿈이 있으면 오류 → 공백으로 구분해 넘김. awk 실패는 빈 출력 → 호출한 쪽에서 실패 처리
  local want="${SERVICES[*]/%/-media}"
  garage key info "$GKEY" | awk '/^==== BUCKETS/ {b=1; next} b && NF>=3 && $1!="Permissions"' \
    | awk -v want="$want" 'BEGIN { n=split(want, w, " "); for (i=1;i<=n;i++) ok[w[i]]=1 } !($1=="R" && ($NF in ok)) {c++} END {print c+0}'
}

cmd=${1:-}; shift || true
case "$cmd" in
  init)
    ensure_env
    for k in CRYPT_PASSWORD CRYPT_SALT; do
      if has_key "$ENV" "$k"; then echo "있음(건너뜀): $k"; else v=$(rand_hex 32); append "$ENV" "$k" "$v"; unset v; echo "생성: $k"; fi
    done
    for s in "${SERVICES[@]}"; do
      sf="$SECRETS/$s.env"; bk="$(up "$s")_BACKUP_PASSWORD"
      [ -f "$sf" ] || die "$sf 없음"
      a=0; b=0; has_key "$ENV" "$bk" && a=1; has_key "$sf" BACKUP_PASSWORD && b=1
      if [ $a = 1 ] && [ $b = 1 ]; then
        [ "$(get_val "$ENV" "$bk")" = "$(get_val "$sf" BACKUP_PASSWORD)" ] || die "$bk 와 $s.env BACKUP_PASSWORD 값이 다름 (수동 확인 필요)"
        echo "있음(건너뜀): $bk = $s.env BACKUP_PASSWORD"
      elif [ $a = 0 ] && [ $b = 0 ]; then
        v=$(rand_hex 16)
        append "$ENV" "$bk" "$v"; append "$sf" BACKUP_PASSWORD "$v"; unset v
        echo "생성: $bk (+ $s.env BACKUP_PASSWORD, 같은 값)"
      elif [ $a = 1 ]; then   # 이전 실행이 중간에 멈춤 → 있는 값으로 나머지 한쪽을 채움
        v=$(get_val "$ENV" "$bk"); append "$sf" BACKUP_PASSWORD "$v"; unset v
        echo "재개: $s.env BACKUP_PASSWORD ← $bk (같은 값)"
      else
        v=$(get_val "$sf" BACKUP_PASSWORD); append "$ENV" "$bk" "$v"; unset v
        echo "재개: $bk ← $s.env BACKUP_PASSWORD (같은 값)"
      fi
    done
    ;;
  clip)
    k=${1:?KEY}
    case "$k" in R2_ACCOUNT_ID|R2_ACCESS_KEY_ID|R2_SECRET_ACCESS_KEY|HC_BACKUP_URL|HC_DRILL_URL) ;; *) die "clip 대상이 아님: $k" ;; esac
    ensure_env
    has_key "$ENV" "$k" && die "$k 가 이미 있음 (덮어쓰지 않음)"
    trap 'printf "" | pbcopy' EXIT
    if [[ "$k" == HC_* ]]; then
      # 화면에서 URL 주변 글자까지 복사돼도 URL만 골라냄
      v=$(pbpaste | grep -oE 'https://hc-ping\.com/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' | sort -u || true)
      [ "$(printf '%s' "$v" | grep -c . || true)" = 1 ] || die "클립보드에서 핑 URL을 정확히 1개 찾지 못함"
      other=HC_BACKUP_URL; [ "$k" = HC_BACKUP_URL ] && other=HC_DRILL_URL
      if has_key "$ENV" "$other" && [ "$(get_val "$ENV" "$other")" = "$v" ]; then die "$other 와 같은 URL (다른 체크의 URL을 복사해 주세요)"; fi
    else
      v=$(pbpaste | tr -d '[:space:]')
    fi
    fmt_ok "$k" "$v" || die "$k 형식이 맞지 않음 (클립보드 $(printf '%s' "$v" | wc -c | tr -d ' ')자). 다시 복사해 주세요"
    append "$ENV" "$k" "$v"; unset v
    echo "추가: $k → $ENV, 클립보드 비움"
    ;;
  garage)
    ensure_env
    garage status >/dev/null || die "Garage 접속 실패"
    for s in "${SERVICES[@]}"; do garage bucket list | grep -qw "$s-media" || die "버킷 $s-media 없음"; done
    srv=0; loc=0
    garage key list | awk '{print $3}' | grep -qx "$GKEY" && srv=1   # 열: ID 생성일 이름 만료
    has_key "$ENV" GARAGE_BACKUP_KEY_ID && loc=1
    if [ $srv = 0 ] && [ $loc = 0 ]; then
      out=$(garage key create "$GKEY") || die "키 생성 실패"
      id=$(printf '%s\n' "$out" | sed -nE 's/^Key ID:[[:space:]]+([A-Za-z0-9]+)$/\1/p')
      sk=$(printf '%s\n' "$out" | sed -nE 's/^Secret key:[[:space:]]+([A-Za-z0-9]+)$/\1/p')
      unset out
      if ! fmt_ok GARAGE_BACKUP_KEY_ID "$id" || ! fmt_ok GARAGE_BACKUP_SECRET "$sk"; then
        die "키 출력 해석 실패. 서버에 키 $GKEY 가 생겼지만 저장하지 못함 → 아직 아무 데도 쓰지 않은 키이므로 폐기 후 재실행:
  kubectl --kubeconfig ~/.kube/u-server.yaml -n storage exec garage-0 -- /garage -c /etc/garage/garage.toml key delete --yes $GKEY"
      fi
      append "$ENV" GARAGE_BACKUP_KEY_ID "$id"; append "$ENV" GARAGE_BACKUP_SECRET "$sk"; unset sk id
      echo "생성: Garage 키 $GKEY (값은 $ENV)"
    elif [ $srv = 1 ] && [ $loc = 1 ]; then
      has_key "$ENV" GARAGE_BACKUP_SECRET || die "GARAGE_BACKUP_SECRET 없음 (키 ID만 있음) → 키 폐기 후 재실행(위 key delete 명령)"
      [ "$(g_server_id)" = "$(get_val "$ENV" GARAGE_BACKUP_KEY_ID)" ] || die "서버 키 $GKEY 와 저장된 키 ID가 다름 (수동 확인 필요)"
      echo "재개: 서버 키 $GKEY = 저장된 키 ID (일치)"
    elif [ $srv = 1 ]; then
      die "서버에 키 $GKEY 는 있는데 저장된 값이 없음(이전 실행이 저장 전에 멈춤). 아직 쓰지 않은 키이므로 폐기 후 재실행:
  kubectl --kubeconfig ~/.kube/u-server.yaml -n storage exec garage-0 -- /garage -c /etc/garage/garage.toml key delete --yes $GKEY"
    else
      die "저장된 GARAGE_BACKUP_KEY_ID는 있는데 서버에 키 $GKEY 가 없음. backup.env의 GARAGE_BACKUP_* 두 줄을 지운 뒤 재실행해 주세요"
    fi
    for s in "${SERVICES[@]}"; do   # 권한 부여는 반복해도 같은 결과
      garage bucket allow --read "$s-media" --key "$GKEY" >/dev/null || die "$s-media 읽기 권한 부여 실패"
      g_perm_ok "$s-media" && echo "확인: $GKEY → $s-media 읽기 전용(R)" || die "$s-media 권한이 R이 아님"
    done
    [ "$(g_extra_perm)" = 0 ] || die "$GKEY 에 예상 밖 권한(쓰기 또는 다른 버킷)이 있음"
    garage key info "$GKEY" | grep -q '^Can create buckets:[[:space:]]*false' || die "$GKEY 가 버킷 생성 가능"
    echo "확인: 버킷 생성 불가, 예상 밖 권한 없음"
    ;;
  check)
    [ -f "$ENV" ] || die "$ENV 없음"
    miss=0
    for k in $(expected_keys); do
      if ! has_key "$ENV" "$k"; then echo "없음: $k"; miss=1
      elif ! fmt_ok "$k" "$(get_val "$ENV" "$k")"; then echo "형식 오류: $k"; miss=1
      else echo "확인: $k"; fi
    done
    extra=$(cut -d= -f1 "$ENV" | grep -v '^$' | sort -u | grep -vxF -f <(expected_keys | tr ' ' '\n') || true)
    [ -z "$extra" ] || { echo "예상 밖 키: $extra"; miss=1; }
    for s in "${SERVICES[@]}"; do
      bk="$(up "$s")_BACKUP_PASSWORD"
      if has_key "$ENV" "$bk" && has_key "$SECRETS/$s.env" BACKUP_PASSWORD && [ "$(get_val "$ENV" "$bk")" = "$(get_val "$SECRETS/$s.env" BACKUP_PASSWORD)" ]; then
        echo "확인: $bk = $s.env BACKUP_PASSWORD"
      else echo "불일치·없음: $bk / $s.env BACKUP_PASSWORD"; miss=1; fi
    done
    [ $miss = 0 ] || die "키 확인 실패 (위 목록)"
    # healthchecks: /log 핑은 체크 상태를 바꾸지 않음. URL은 curl 설정(stdin)으로 넘겨 인자에 남기지 않음
    for k in HC_BACKUP_URL HC_DRILL_URL; do
      u=$(get_val "$ENV" "$k")
      printf 'url = "%s/log"\n' "$u" | curl -fsS -m 10 --data-raw "09-backup-secrets check" -o /dev/null -K - \
        || die "$k /log 핑 실패"
      unset u; echo "확인: $k 응답 OK (/log)"
    done
    # R2: 값은 이 서브셸의 환경변수로만 rclone에 전달 (설정 파일 없음)
    (
      export RCLONE_CONFIG_R2_TYPE=s3 RCLONE_CONFIG_R2_PROVIDER=Cloudflare RCLONE_CONFIG_R2_NO_CHECK_BUCKET=true
      RCLONE_CONFIG_R2_ACCESS_KEY_ID=$(get_val "$ENV" R2_ACCESS_KEY_ID); export RCLONE_CONFIG_R2_ACCESS_KEY_ID
      RCLONE_CONFIG_R2_SECRET_ACCESS_KEY=$(get_val "$ENV" R2_SECRET_ACCESS_KEY); export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY
      RCLONE_CONFIG_R2_ENDPOINT="https://$(get_val "$ENV" R2_ACCOUNT_ID).r2.cloudflarestorage.com"; export RCLONE_CONFIG_R2_ENDPOINT
      command -v rclone >/dev/null || { echo "rclone 없음" >&2; exit 1; }
      t="tokencheck/$(date -u +%Y%m%dT%H%M%SZ)-$$"
      rclone lsf --max-depth 1 "r2:$BUCKET" >/dev/null 2>&1 || { echo "R2 버킷 목록 실패 (토큰·계정 ID 확인)" >&2; exit 1; }
      echo "확인: R2 버킷 $BUCKET 목록 가능"
      { printf 'ok\n' | rclone rcat "r2:$BUCKET/$t" 2>/dev/null && rclone deletefile "r2:$BUCKET/$t" 2>/dev/null; } \
        || { echo "R2 쓰기·삭제 실패 (토큰 권한 Object Read & Write 확인)" >&2; exit 1; }
      echo "확인: R2 쓰기·삭제 가능 (시험 객체 정리됨)"
      if rclone lsd r2: >/dev/null 2>&1; then echo "경고: 버킷 목록이 보임 → 토큰이 계정 전체 권한일 수 있음. 이 버킷 전용 토큰으로 다시 발급해 주세요" >&2; exit 1; fi
      echo "확인: 버킷 목록 거부 (버킷 전용 토큰)"
    ) || die "R2 확인 실패"
    # Garage: 저장된 키 = 서버 키, 버킷별 읽기 전용
    garage status >/dev/null || die "Garage 접속 실패"
    [ "$(g_server_id)" = "$(get_val "$ENV" GARAGE_BACKUP_KEY_ID)" ] || die "Garage 서버 키 $GKEY ≠ 저장된 키 ID"
    for s in "${SERVICES[@]}"; do g_perm_ok "$s-media" || die "$GKEY → $s-media 읽기 권한 없음"; done
    [ "$(g_extra_perm)" = 0 ] || die "$GKEY 에 예상 밖 권한이 있음"
    garage key info "$GKEY" | grep -q '^Can create buckets:[[:space:]]*false' || die "$GKEY 가 버킷 생성 가능"
    echo "확인: Garage 키 $GKEY 일치, ${SERVICES[*]/%/-media} 읽기 전용, 버킷 생성 불가"
    echo "check 통과"
    ;;
  seal)
    [ -f "$CERT" ] || die "인증서 없음: $CERT"
    bash "$0" check >/dev/null || die "check 실패. 먼저 '$0 check'로 확인해 주세요"
    # 임시 파일은 비밀 원본 폴더 안(700)에 만들고 끝나면 지움. 결과는 모두 준비·검증한 뒤 한꺼번에 교체
    W=$(mktemp -d "$SECRETS/.seal.XXXXXX"); trap 'rm -rf "$W"' EXIT
    seal_one() {  # ns name → stdin 값을 봉인한 암호문 (실패·빈 결과면 중단)
      local c; c=$(kubeseal --raw --cert "$CERT" --scope strict --namespace "$1" --name "$2") || die "봉인 실패 ($1/$2)"
      [[ "$c" =~ ^Ag[A-Za-z0-9+/=]{100,}$ ]] || die "봉인 결과 형식 오류 ($1/$2)"
      printf '%s' "$c"
    }
    out="$INFRA/platform/backup/sealed-backup.yaml"
    {
      echo "# 원본: 관리자 맥 ~/.infra-secrets/backup.env (docs/06-4 §3-7)"
      echo "apiVersion: bitnami.com/v1alpha1"
      echo "kind: SealedSecret"
      echo "metadata: { name: backup-secrets, namespace: backup }"
      echo "spec:"
      echo "  encryptedData:"
    } > "$W/backup.yaml"
    for k in $(expected_keys); do
      c=$(get_val "$ENV" "$k" | seal_one backup backup-secrets) || die "봉인 실패: $k"
      printf '    %s: %s\n' "$k" "$c" >> "$W/backup.yaml"
    done
    printf '  template:\n    metadata: { name: backup-secrets, namespace: backup }\n' >> "$W/backup.yaml"
    [ "$(grep -cE '^    [A-Z0-9_]+: Ag' "$W/backup.yaml")" = "$(expected_keys | wc -w | tr -d ' ')" ] || die "backup-secrets 키 수 불일치"
    for s in "${SERVICES[@]}"; do
      f="$INFRA/tenants/$s/sealed-db.yaml"
      [ -f "$f" ] || die "$f 없음"
      if grep -q '^    BACKUP_PASSWORD:' "$f"; then cp "$f" "$W/$s-db.yaml"; echo "있음(건너뜀): ${f#$INFRA/} BACKUP_PASSWORD"; continue; fi
      c=$(get_val "$SECRETS/$s.env" BACKUP_PASSWORD | seal_one "svc-$s" "$s-db") || die "봉인 실패: $s BACKUP_PASSWORD"
      # encryptedData의 마지막 키 줄 뒤(= "  template:" 앞)에 한 줄 추가. 기존 키·암호문은 그대로
      awk -v line="    BACKUP_PASSWORD: $c" '/^  template:/ && !done { print line; done=1 } { print }' "$f" > "$W/$s-db.yaml"
      [ "$(grep -c '^    BACKUP_PASSWORD: Ag' "$W/$s-db.yaml")" = 1 ] || die "$s 추가 확인 실패"
      [ "$(grep -vc '^    BACKUP_PASSWORD:' "$W/$s-db.yaml")" = "$(wc -l < "$f" | tr -d ' ')" ] || die "$s 기존 줄이 바뀜"
    done
    # 평문 노출 검사: 원본 값이 결과에 그대로 있는지 (있음/없음만)
    cut -d= -f2- "$ENV" > "$W/pat"
    for s in "${SERVICES[@]}"; do cut -d= -f2- "$SECRETS/$s.env" >> "$W/pat"; done
    for t in "$W/backup.yaml" "${SERVICES[@]/%/-db.yaml}"; do
      [[ "$t" == /* ]] || t="$W/$t"
      grep -qFf "$W/pat" "$t" && die "평문 노출: $(basename "$t") (결과 파일을 쓰지 않음)"
    done
    # 모두 통과 → 교체
    mkdir -p "$(dirname "$out")"
    install -m 644 "$W/backup.yaml" "$out"; echo "작성: ${out#$INFRA/} ($(expected_keys | wc -w | tr -d ' ') 키, 평문 없음)"
    for s in "${SERVICES[@]}"; do
      install -m 644 "$W/$s-db.yaml" "$INFRA/tenants/$s/sealed-db.yaml"; echo "작성: tenants/$s/sealed-db.yaml (BACKUP_PASSWORD 포함, 평문 없음)"
    done
    echo "seal 완료. Claude에게 '봉인 끝'이라고 알려주세요."
    ;;
  names)
    for f in "$ENV" "${SERVICES[@]/#/$SECRETS/}"; do
      [[ "$f" == *.env ]] || f="$f.env"
      if [ -f "$f" ]; then echo "$(basename "$f"): $(cut -d= -f1 "$f" | tr '\n' ' ')"; fi
    done
    ;;
  *) sed -n '2,13p' "$0"; exit 2 ;;
esac
