#!/bin/bash
# 관리 화면 tailnet 주소 (docs/08 §3-1, 결정 56). u-server에서 사용자가 sudo로 실행.
#   sudo bash /home/jason/bootstrap/13-admin-ui-serve.sh apply   443 → ArgoCD, 8443 → Dozzle (tailnet 안에서만)
#   sudo bash /home/jason/bootstrap/13-admin-ui-serve.sh check   설정이 기대값과 같은지 판정(Funnel 없음 포함)
#   sudo bash /home/jason/bootstrap/13-admin-ui-serve.sh reset   긴급 차단(모든 serve 설정 삭제)
# 대상 ClusterIP는 platform/admin-ui/services.yaml과 같아야 한다. Funnel(인터넷 공개)은 절대 쓰지 않는다.
set -euo pipefail
ARGO=http://10.43.0.200:80
DOZZLE=http://10.43.0.201:80
die() { echo "오류: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "sudo로 실행"

check() {
  tailscale serve status --json | python3 -I -c '
import json, sys
want = {"443": sys.argv[1], "8443": sys.argv[2]}
d = json.load(sys.stdin)
bad = []
if d.get("AllowFunnel") and any(d["AllowFunnel"].values()): bad.append("Funnel 켜짐")
tcp = d.get("TCP") or {}
if set(tcp) != set(want): bad.append("포트 %s (기대 443·8443)" % sorted(tcp))
for p, v in tcp.items():
    if not v.get("HTTPS"): bad.append(p + " HTTPS 아님")
web = d.get("Web") or {}
got = {}
for hp, v in web.items():
    h = v.get("Handlers") or {}
    if list(h) != ["/"]: bad.append(hp + " 경로 " + str(list(h)))
    got[hp.rsplit(":", 1)[1]] = (h.get("/") or {}).get("Proxy")
if got != want: bad.append("대상 %s" % got)
for k in ("Services", "Foreground"):
    if d.get(k): bad.append(k + " 설정 있음")
if bad: print("실패: " + "; ".join(bad)); sys.exit(1)
print("정상: 443 → %s, 8443 → %s, Funnel 없음" % (want["443"], want["8443"]))
' "$ARGO" "$DOZZLE"
}

case "${1:-}" in
  apply)
    tailscale serve --bg --https=443 "$ARGO" >/dev/null
    tailscale serve --bg --https=8443 "$DOZZLE" >/dev/null
    check ;;
  check) check ;;
  reset)
    tailscale serve reset
    [ "$(tailscale serve status --json | tr -d ' \n')" = "{}" ] && echo "정상: serve 설정 0개(차단됨)" || die "serve 설정이 남아 있음" ;;
  *) sed -n '2,6p' "$0"; exit 2 ;;
esac
