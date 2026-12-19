#!/bin/bash
# 배포 결과 메일 발송 키 (docs/07 §4-3, 결정 48). 관리자 맥에서 사용자가 실행.
# 값은 화면·명령 인자·로그에 내지 않는다. 원본 ~/.infra-secrets/argocd-notify.env(600), git에는 봉인한 암호문만.
#   clip      클립보드의 Resend 발송 전용 API 키 → SMTP_PASSWORD (이미 있으면 덮어쓰지 않음), 클립보드 비움
#   seal      platform/argocd-notify/sealed-notifications.yaml 작성 (argocd/argocd-notifications-secret, 키 smtp-password)
#   names     키 이름만 출력
# 값을 바꿀 때: argocd-notify.env의 SMTP_PASSWORD 줄을 지운 뒤 clip → seal. 끝나면 복구 키트 갱신(write → Drive → verify)
set +x
set -euo pipefail
umask 077
SECRETS=${NOTIFY_SECRETS_DIR:-$HOME/.infra-secrets}   # 덮어쓰기는 시험 전용
ENV="$SECRETS/argocd-notify.env"
INFRA=$(cd "$(dirname "$0")/.." && pwd)
CERT="$INFRA/../infra-apps/sealed-secrets-cert.pem"
OUT="$INFRA/platform/argocd-notify/sealed-notifications.yaml"
die() { echo "오류: $*" >&2; exit 1; }
has_key() { [ -f "$1" ] && grep -q "^$2=" "$1"; }
get_val() {
  local n; n=$(grep -c "^$2=" "$1" || true); [ "$n" = 1 ] || die "$2가 ${n}개"
  local v; v=$(grep "^$2=" "$1" | cut -d= -f2-)
  [[ -n "$v" && "$v" != *[\"\'[:space:]]* ]] || die "$2 값이 비었거나 공백·따옴표 포함"
  printf '%s' "$v"
}
fmt_ok() { [[ "$1" =~ ^re_[A-Za-z0-9_]{20,100}$ ]]; }   # Resend API 키 형식

case "${1:-}" in
  clip)
    mkdir -p "$SECRETS"; chmod 700 "$SECRETS"; touch "$ENV"; chmod 600 "$ENV"
    has_key "$ENV" SMTP_PASSWORD && die "SMTP_PASSWORD 가 이미 있음 (바꾸려면 그 줄을 지운 뒤 다시)"
    trap 'printf "" | pbcopy' EXIT
    v=$(pbpaste | tr -d '[:space:]')
    fmt_ok "$v" || die "Resend API 키 형식이 아님 (클립보드 $(printf '%s' "$v" | wc -c | tr -d ' ')자). 다시 복사해 주세요"
    printf 'SMTP_PASSWORD=%s\n' "$v" >> "$ENV"
    [ "$(get_val "$ENV" SMTP_PASSWORD)" = "$v" ] || die "쓰기 확인 실패"
    unset v; echo "추가: SMTP_PASSWORD → $ENV, 클립보드 비움"
    ;;
  seal)
    [ -f "$CERT" ] || die "인증서 없음: $CERT"
    v=$(get_val "$ENV" SMTP_PASSWORD); fmt_ok "$v" || die "저장된 값 형식 오류"
    W=$(mktemp -d "$SECRETS/.seal.XXXXXX"); trap 'rm -rf "$W"' EXIT
    c=$(printf '%s' "$v" | kubeseal --raw --cert "$CERT" --scope strict --namespace argocd --name argocd-notifications-secret) || die "봉인 실패"
    [[ "$c" =~ ^Ag[A-Za-z0-9+/=]{100,}$ ]] || die "봉인 결과 형식 오류"
    cat > "$W/out.yaml" <<EOF
# 원본: 관리자 맥 ~/.infra-secrets/argocd-notify.env (docs/07 §4-3). ArgoCD Notifications가 --secret-name으로 읽음
apiVersion: bitnami.com/v1alpha1
kind: SealedSecret
metadata: { name: argocd-notifications-secret, namespace: argocd }
spec:
  encryptedData:
    smtp-password: $c
  template:
    metadata: { name: argocd-notifications-secret, namespace: argocd }
EOF
    printf '%s\n' "$v" > "$W/pat"; unset v
    grep -qFf "$W/pat" "$W/out.yaml" && die "평문 노출 (결과 파일을 쓰지 않음)"
    mkdir -p "$(dirname "$OUT")"; install -m 644 "$W/out.yaml" "$OUT"
    echo "작성: ${OUT#$INFRA/} (평문 없음). Claude에게 '봉인 끝'이라고 알려주세요."
    ;;
  names) [ -f "$ENV" ] && echo "$(basename "$ENV"): $(cut -d= -f1 "$ENV" | tr '\n' ' ')" || echo "없음" ;;
  *) sed -n '2,9p' "$0"; exit 2 ;;
esac
