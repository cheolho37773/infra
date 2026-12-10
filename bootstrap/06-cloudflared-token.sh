#!/bin/bash
# 터널 토큰 → ~/.infra-secrets/cloudflared.env + SealedSecret (docs/05 §4-1). 관리자 맥에서 사용자가 실행.
#   1) Cloudflare 대시보드에서 터널 토큰을 클립보드에 복사  2) bash bootstrap/06-cloudflared-token.sh
# - 토큰은 화면·명령 인자에 남기지 않음 (클립보드 → 파일 → 파이프)
# - 성공·실패와 관계없이 클립보드를 비움
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
CERT=../infra-apps/sealed-secrets-cert.pem
OUT=platform/cloudflared/sealed-token.yaml
DIR="$HOME/.infra-secrets"
ENV="$DIR/cloudflared.env"
TMP=$(mktemp)
trap 'rm -f "$TMP"; pbcopy < /dev/null' EXIT

[ -f "$CERT" ] || { echo "공개 인증서 없음: $CERT" >&2; exit 1; }
# 클립보드에 설치 명령 전체를 복사했어도 토큰(eyJ…)만 골라냄
pbpaste | grep -oE 'eyJ[A-Za-z0-9+/=_-]{50,}' | head -1 > "$TMP" || true
if [ ! -s "$TMP" ]; then
  # 진단: 토큰 내용은 출력하지 않고 클립보드의 모양만
  n=$(pbpaste | wc -c | tr -d ' ')
  e=$(pbpaste | grep -c 'eyJ' || true)
  echo "클립보드에서 토큰을 찾지 못함 (클립보드 ${n}바이트, 'eyJ' 포함 줄 ${e}개). 대시보드에서 설치 명령을 다시 복사한 뒤 바로 실행해 주세요." >&2
  exit 1
fi
python3 -I -c '
import base64, json, sys
t = open(sys.argv[1]).read().strip()
d = json.loads(base64.b64decode(t + "=" * (-len(t) % 4)))
assert {"a", "t", "s"} <= set(d), "형식 오류"
' "$TMP" 2>/dev/null || { echo "토큰 형식 확인 실패 (a, t, s 키 없음)" >&2; exit 1; }

mkdir -p "$DIR"; chmod 700 "$DIR"
printf 'TUNNEL_TOKEN=%s\n' "$(cat "$TMP")" > "$ENV"; chmod 600 "$ENV"

mkdir -p "$(dirname "$OUT")"
kubectl create secret generic cloudflared-token -n ingress --from-env-file="$ENV" --dry-run=client -o yaml \
  | kubeseal --cert "$CERT" --scope strict -o yaml > "$OUT"
grep -q 'TUNNEL_TOKEN:' "$OUT" && ! grep -qFf "$TMP" "$OUT" || { echo "봉인 결과 확인 실패" >&2; rm -f "$OUT"; exit 1; }
echo "완료: $ENV (600), $OUT 생성, 클립보드 비움. Claude에게 '토큰 봉인 끝'이라고 알려주세요."
