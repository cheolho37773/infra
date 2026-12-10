#!/bin/bash
# 에이전트 kubeconfig 토큰 재발급 (docs/01 §8-4). 관리자 맥에서 수동 실행: 30일 만료 전에.
#   bash bootstrap/renew-agent-kubeconfig.sh sample [다른 서비스 ...]
# - 관리자 kubeconfig(~/.kube/u-server.yaml)로 서비스별 30일 토큰 발급
# - 서비스별 context(agent-<svc>)를 담은 ~/.kube/config 를 새로 만들고, 모두 에이전트 SA인지 확인한 뒤에만 교체
# - 실패하면 기존 파일을 그대로 둔다. 토큰은 화면에 출력하지 않는다.
set -euo pipefail
[ $# -ge 1 ] || { echo "사용: $0 <svc> [<svc> ...]" >&2; exit 2; }
ADMIN=~/.kube/u-server.yaml
DEST=~/.kube/config
DURATION=720h
SERVER=$(kubectl --kubeconfig "$ADMIN" config view --minify -o jsonpath='{.clusters[0].cluster.server}')
CA=$(kubectl --kubeconfig "$ADMIN" config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT; chmod 600 "$TMP"

kubectl --kubeconfig "$TMP" config set-cluster u-server --server="$SERVER" >/dev/null
kubectl --kubeconfig "$TMP" config set clusters.u-server.certificate-authority-data "$CA" >/dev/null
for svc in "$@"; do
  TOKEN=$(kubectl --kubeconfig "$ADMIN" -n "svc-$svc" create token "agent-$svc" --duration="$DURATION")
  kubectl --kubeconfig "$TMP" config set-credentials "agent-$svc" --token="$TOKEN" >/dev/null
  kubectl --kubeconfig "$TMP" config set-context "agent-$svc" --cluster=u-server --user="agent-$svc" --namespace="svc-$svc" >/dev/null
done
kubectl --kubeconfig "$TMP" config use-context "agent-$1" >/dev/null

for svc in "$@"; do
  WHO=$(kubectl --kubeconfig "$TMP" --context "agent-$svc" auth whoami -o jsonpath='{.status.userInfo.username}')
  [ "$WHO" = "system:serviceaccount:svc-$svc:agent-$svc" ] || { echo "확인 실패: agent-$svc → $WHO (교체 안 함)" >&2; exit 1; }
done
install -m 600 "$TMP" "$DEST"
echo "교체 완료: $DEST (context: $(printf 'agent-%s ' "$@"), 만료 $DURATION 후 = $(date -v+30d '+%Y-%m-%d %H:%M'))"
