#!/usr/bin/env bash
# 구축 7단계: Garage 최초 1회 레이아웃 초기화 (docs/04 §3-2). 관리자 맥에서 실행.
set -euo pipefail
g() { kubectl -n storage exec garage-0 -- /garage -c /etc/garage/garage.toml "$@"; }
if g layout show 2>/dev/null | grep -q "^Current cluster layout version: 0"; then
  NODE=$(g node id -q | cut -d@ -f1)
  g layout assign -z dc1 -c 16GiB "$NODE"   # /srv/media 20GiB의 80%. "16G"는 GB(14.9GiB)로 해석되므로 GiB 단위로 지정
  g layout apply --version 1
fi
g status
