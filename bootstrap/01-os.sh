#!/usr/bin/env bash
# 구축 1단계: OS 준비 (docs/01 §11, §17 단계 1, docs/00 §2-3·2-4)
# 서버에서 root로 실행. 여러 번 실행해도 결과가 같도록 작성.
set -euo pipefail

IMG_DIR=/var/lib/udisks
declare -A SIZE=([db]=10G [media]=20G [logs]=5G)

# 1) 고정 크기 loop 파일시스템 (fallocate: 공간을 미리 예약. truncate 금지)
install -d -m 700 "$IMG_DIR"
for n in db media logs; do
  img="$IMG_DIR/$n.img"; mnt="/srv/$n"
  if [ ! -f "$img" ]; then
    fallocate -l "${SIZE[$n]}" "$img"
    chmod 600 "$img"
    # nodiscard: mkfs가 파일의 빈 블록을 되돌려(구멍 뚫기) sparse로 만들지 않게
    mkfs.ext4 -q -E nodiscard -L "srv-$n" -m 1 "$img"
  fi
  install -d -m 755 "$mnt"
  grep -qE "^[^#]*[[:space:]]$mnt[[:space:]]" /etc/fstab \
    || echo "$img $mnt ext4 loop,nofail,noatime,X-fstrim.notrim 0 0" >> /etc/fstab   # 주간 fstrim도 구멍을 뚫으므로 제외
done
systemctl daemon-reload
mount -a

# 예약 확인: 실제 할당량(du)이 이미지 크기와 같아야 함 (sparse 아님)
for n in db media logs; do
  img="$IMG_DIR/$n.img"
  [ "$(du -B1 "$img" | cut -f1)" -ge "$(stat -c %s "$img")" ] || { echo "오류: $img 이 sparse 상태" >&2; exit 1; }
done

# 2) k3s는 세 마운트가 있을 때만 시작 (루트 디스크에 데이터가 쌓이는 것 방지)
install -d /etc/systemd/system/k3s.service.d
cat > /etc/systemd/system/k3s.service.d/10-require-mounts.conf <<'UNIT'
[Unit]
RequiresMountsFor=/srv/db /srv/media /srv/logs

[Service]
ExecStartPre=/usr/bin/mountpoint -q /srv/db
ExecStartPre=/usr/bin/mountpoint -q /srv/media
ExecStartPre=/usr/bin/mountpoint -q /srv/logs
UNIT
systemctl daemon-reload

# 3) journald 용량 제한
install -d /etc/systemd/journald.conf.d
printf '[Journal]\nSystemMaxUse=1G\n' > /etc/systemd/journald.conf.d/10-size.conf
systemctl restart systemd-journald

# 4) 자동 보안 업데이트 (자동 재부팅 끔)
printf 'Unattended-Upgrade::Automatic-Reboot "false";\n' > /etc/apt/apt.conf.d/52unattended-no-reboot
systemctl enable --now unattended-upgrades >/dev/null

# 5) ufw: k3s 파드·서비스 대역 허용 (6443은 tailscale0의 ts-input이 이미 허용)
ufw allow from 10.42.0.0/16 to any comment "k3s pods" >/dev/null
ufw allow from 10.43.0.0/16 to any comment "k3s services" >/dev/null

# 6) AppArmor: containerd 컨테이너 프로필 보정 (컨테이너 안 프로세스 간 시그널 허용, bootstrap/apparmor-cri-containerd 참고)
#    부팅 시 apparmor.service가 k3s보다 먼저 로드 → containerd가 이 프로필을 그대로 사용
install -m 644 "$(dirname "$0")/apparmor-cri-containerd" /etc/apparmor.d/cri-containerd.apparmor.d
apparmor_parser -r -W /etc/apparmor.d/cri-containerd.apparmor.d

echo "== 결과"
df -h / /srv/db /srv/media /srv/logs
