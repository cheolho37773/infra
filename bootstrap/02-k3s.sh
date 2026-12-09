#!/usr/bin/env bash
# 구축 2단계: k3s 설치 (버전 고정). 서버에서 root로 실행. 01-os.sh 이후.
set -euo pipefail
K3S_VERSION="v1.37.3+k3s1"
install -d -m 755 /etc/rancher/k3s
install -m 600 /tmp/k3s-config.yaml /etc/rancher/k3s/config.yaml
curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" sh -s - server
# 노드 Ready 대기
until k3s kubectl get node -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].status}' 2>/dev/null | grep -q True; do sleep 3; done
# local-path의 default 표시 해제 (의도하지 않은 PVC가 루트 디스크에 생기지 않게)
k3s kubectl patch storageclass local-path -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"false"}}}'
k3s kubectl get node -o wide
