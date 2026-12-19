#!/bin/bash
# 관리자 전용 실시간 로그 화면 Dozzle 열기 (docs/07 §3, 결정 47). 관리자 맥에서 실행.
#   bash bootstrap/logs-ui.sh [--kubeconfig <파일>] [--port <로컬 포트>]
# - 기본은 관리자 kubeconfig(~/.kube/u-server.yaml). 06-5 훈련 때는 --kubeconfig ~/.kube/u-server-drill.yaml
# - 에이전트 kubeconfig(~/.kube/config)는 거부. port-forward는 127.0.0.1에만 열고, 끝나면(Ctrl+C) 정리
set +x
set -euo pipefail
KC="$HOME/.kube/u-server.yaml"
PORT=8888
while [ $# -gt 0 ]; do
  case "$1" in
    --kubeconfig) KC=${2:?파일}; shift ;;
    --port) PORT=${2:?포트}; shift ;;
    *) echo "사용: $0 [--kubeconfig <파일>] [--port <포트>]" >&2; exit 2 ;;
  esac; shift
done
die() { echo "오류: $*" >&2; exit 1; }
[[ "$PORT" =~ ^[0-9]{4,5}$ ]] && [ "$PORT" -ge 1024 ] && [ "$PORT" -le 65535 ] || die "포트 형식(1024~65535)"
[ -f "$KC" ] || die "kubeconfig 없음: $KC"
abs=$(cd "$(dirname "$KC")" && pwd -P)/$(basename "$KC")
[ "$abs" != "$(cd "$HOME/.kube" 2>/dev/null && pwd -P)/config" ] || die "에이전트 kubeconfig(~/.kube/config)는 쓰지 않음"
K=(kubectl --kubeconfig "$KC")
# 대상 확인: 관리자 권한이고 노드 이름이 u-server인지
[ "$("${K[@]}" auth can-i '*' '*' 2>/dev/null)" = yes ] || die "관리자 kubeconfig가 아님"
node=$("${K[@]}" get nodes -o jsonpath='{.items[0].metadata.name}' 2>/dev/null) || die "클러스터 접속 실패"
[ "$node" = u-server ] || die "노드 이름이 u-server가 아님($node)"
echo "대상: $("${K[@]}" config view --minify -o jsonpath='{.clusters[0].cluster.server}') (노드 $node)"
"${K[@]}" -n dozzle get deploy dozzle >/dev/null 2>&1 || die "dozzle Deployment 없음"
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then die "로컬 포트 $PORT 사용 중 (--port로 바꾸세요)"; fi
LOG=$(mktemp)
"${K[@]}" -n dozzle port-forward --address 127.0.0.1 deploy/dozzle "$PORT:8080" >"$LOG" 2>&1 &
PF=$!
trap 'kill $PF 2>/dev/null; wait $PF 2>/dev/null; rm -f "$LOG"; echo; echo "port-forward 종료"' EXIT INT TERM
for _ in $(seq 1 30); do grep -q "Forwarding from" "$LOG" && break; kill -0 $PF 2>/dev/null || break; sleep 0.3; done
grep -q "Forwarding from" "$LOG" || { cat "$LOG" >&2; die "port-forward 실패"; }
echo "열림: http://127.0.0.1:$PORT  (Ctrl+C로 종료)"
command -v open >/dev/null && open "http://127.0.0.1:$PORT" || true
wait $PF
