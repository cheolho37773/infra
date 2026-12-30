#!/usr/bin/env bash
# 데모 DB 전용 디스크 (docs/06-8 D5). 서버에서 root로 실행. 여러 번 실행해도 결과가 같다.
# 데모가 디스크를 가득 채워도 다른 서비스 DB(/srv/db)에 영향이 없게 고정 크기로 분리한다.
# k3s 시작 조건(10-require-mounts.conf)에는 일부러 넣지 않는다: 이 디스크 문제로 다른 서비스까지 멈추면 안 됨.
#   마운트가 빠지면 아래 DIR가 없어 데모 DB 파드만 시작하지 못한다.
set -euo pipefail
die() { echo "오류: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "root로 실행"
IMG=/var/lib/udisks/db-demo.img
MNT=/srv/db-demo
DIR=$MNT/space-hub-demo
SIZE=$((3 * 1024 * 1024 * 1024))
OPTS=loop,nofail,noatime,X-fstrim.notrim
LINE="$IMG $MNT ext4 $OPTS 0 0"

exec 9> /run/lock/demo-disk.lock
flock -n 9 || die "이미 실행 중"

check_mount() {  # 지금 마운트된 것이 우리 이미지인지 (확인만, 변경 없음)
  [ "$(findmnt -no FSTYPE "$MNT")" = ext4 ] || die "$MNT 파일시스템이 ext4가 아님"
  local src back; src=$(findmnt -no SOURCE "$MNT")
  back=$(losetup -nO BACK-FILE "$src" | xargs) || die "$MNT 가 loop 장치가 아님: $src"
  [ "$back" = "$IMG" ] || die "$MNT 의 원본이 $IMG 이 아님: $back"
}

# 1) 이미 있는 것부터 검사한다. 하나라도 예상과 다르면 아무것도 바꾸지 않고 중단
if [ -e "$IMG" ] || [ -L "$IMG" ]; then
  [ -f "$IMG" ] && [ ! -L "$IMG" ] || die "$IMG 이 일반 파일이 아님"
  [ "$(stat -c %s "$IMG")" = "$SIZE" ] || die "$IMG 크기가 3GiB가 아님"
  [ "$(du -B1 "$IMG" | cut -f1)" -ge "$SIZE" ] || die "$IMG 이 sparse 상태"
  [ "$(blkid -p -s TYPE -o value "$IMG")" = ext4 ] || die "$IMG 이 ext4가 아님"
  [ "$(blkid -p -s LABEL -o value "$IMG")" = srv-db-demo ] || die "$IMG 라벨이 다름"
fi
have=$(awk -v m="$MNT" -v i="$IMG" '$1 !~ /^#/ && ($2 == m || $1 == i)' /etc/fstab)
[ -z "$have" ] || [ "$have" = "$LINE" ] || die "/etc/fstab에 다른 내용의 $MNT 항목이 있음"
if mountpoint -q "$MNT"; then
  check_mount
else
  [ ! -e "$DIR" ] || die "마운트 전인데 $DIR 가 있음 (루트 디스크에 쓰인 데이터일 수 있음). 지우지 말고 확인"
  echo "확인: 마운트 전 $DIR 없음"
fi

# 2) 없는 것만 만든다. 도중에 실패한 이미지를 완성본으로 보지 않게 임시 이름으로 만든 뒤 바꾼다
if [ ! -e "$IMG" ]; then
  [ -d /var/lib/udisks ] || die "/var/lib/udisks 없음 (01-os.sh 먼저)"
  rm -f "$IMG.tmp"
  fallocate -l "$SIZE" "$IMG.tmp"
  chmod 600 "$IMG.tmp"
  mkfs.ext4 -q -E nodiscard -L srv-db-demo -m 1 "$IMG.tmp"
  [ "$(du -B1 "$IMG.tmp" | cut -f1)" -ge "$SIZE" ] || die "$IMG.tmp 이 sparse 상태"
  mv "$IMG.tmp" "$IMG"
fi
[ -n "$have" ] || echo "$LINE" >> /etc/fstab
systemctl daemon-reload
if ! mountpoint -q "$MNT"; then
  install -d -m 755 "$MNT"
  mount "$MNT"
fi
mountpoint -q "$MNT" || die "$MNT 마운트 실패"
check_mount
install -d -m 2770 -o 999 -g 999 "$DIR"

echo "== 결과"
findmnt "$MNT"
df -h /srv/db "$MNT" /srv/media /srv/logs
ls -ld "$DIR"
