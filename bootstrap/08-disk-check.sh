#!/usr/bin/env bash
# 구축 8단계: VM 디스크 80% 감시 (docs/01 §13). 서버에서 root로 실행.
# 넘으면 healthchecks에 /fail ping → 즉시 알림. URL은 /etc/infra/healthchecks.env (root 600, 관리자가 복사)
set -euo pipefail
install -d -m 700 /etc/infra
[ -f /etc/infra/healthchecks.env ] || { echo "/etc/infra/healthchecks.env 필요" >&2; exit 1; }
chmod 600 /etc/infra/healthchecks.env
cat > /usr/local/sbin/disk-check <<'SH'
#!/bin/sh
# /, /srv/db, /srv/media, /srv/logs, (있으면) /srv/db-demo 중 하나라도 80% 이상이면 healthchecks /fail
. /etc/infra/healthchecks.env
demo=; mountpoint -q /srv/db-demo && demo=/srv/db-demo   # 데모 DB 전용 디스크 (docs/06-8 D5)
over=$(df --output=pcent,target / /srv/db /srv/media /srv/logs $demo | tail -n +2 | awk '{gsub("%","",$1); if ($1+0 >= 80) printf "%s=%s%% ", $2, $1}')
if [ -n "$over" ]; then
  logger -t disk-check "디스크 80% 초과: $over"
  curl -fsS -m 10 --retry 3 -o /dev/null --data-raw "disk over 80%: $over" "$HC_PING_URL/fail"
fi
SH
chmod 755 /usr/local/sbin/disk-check
cat > /etc/systemd/system/disk-check.service <<'U'
[Unit]
Description=VM 디스크 사용률 80% 감시
[Service]
Type=oneshot
ExecStart=/usr/local/sbin/disk-check
U
cat > /etc/systemd/system/disk-check.timer <<'U'
[Unit]
Description=VM 디스크 사용률 감시 (1시간마다)
[Timer]
OnBootSec=10min
OnUnitActiveSec=1h
[Install]
WantedBy=timers.target
U
systemctl daemon-reload
systemctl enable --now disk-check.timer
systemctl list-timers disk-check.timer --no-pager
