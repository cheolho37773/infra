#!/usr/bin/env bash
# 01-os.sh가 다루지 않는 서버 설정 (docs/00 §2-1-1·§2-2·§2-3, docs/06-5 §1·§3-1). 서버에서 root로 실행. 여러 번 실행해도 같음.
#   sudo bash 01b-host-extra.sh <svc>...       ① 데이터 폴더 ② ufw ③ sshd 하드닝 ④ sudoers(읽기 점검만 비밀번호 없이) ⑤ lxd 제거
#   sudo bash 01b-host-extra.sh --healthchecks  ~jason/.hc.env → /etc/infra/healthchecks.env (root 600, 값만 꺼내 다시 씀) 후 원본 삭제
#   sudo bash 01b-host-extra.sh --confirm-ssh   새 ssh 접속 확인 뒤 sshd 자동 되돌림 타이머 해제 (③에서 설정이 바뀐 경우)
# 순서(01-os.sh 다음): 폴더 → sshd(공개키 검사, 15분 자동 되돌림) → ufw(예상 밖 허용 규칙 있으면 중단) → lxd → sudoers(마지막)
# 값은 출력하지 않는다. 새 VM(06-5 R3·R5) 또는 같은 설정 재적용에 사용.
set +x
set -euo pipefail
umask 022
U=jason
NIC=enp0s1
HOSTMAC=192.168.64.1
die() { echo "오류: $*" >&2; exit 1; }
ok() { echo "  ✓ $*"; }
[ "$(id -u)" = 0 ] || die "root로 실행 (sudo bash $0 …)"
id "$U" >/dev/null 2>&1 || die "사용자 $U 없음"
HOME_U=$(getent passwd "$U" | cut -d: -f6)

SSHD_CONF=/etc/ssh/sshd_config.d/10-hardening.conf
SSHD_BAK=/root/.10-hardening.conf.prev
RB_UNIT=ssh-hardening-rollback

if [ "${1:-}" = --confirm-ssh ]; then
  systemctl stop "$RB_UNIT.timer" 2>/dev/null || true
  systemctl list-timers --all 2>/dev/null | grep -q "$RB_UNIT" && die "되돌림 타이머가 아직 있음"
  rm -f "$SSHD_BAK" "$SSHD_BAK.none"
  ok "sshd 자동 되돌림 해제 (하드닝 유지)"; exit 0
fi

if [ "${1:-}" = --healthchecks ]; then
  # 이 파일은 root가 source함(08-disk-check.sh) → 정확히 1줄, URL 문자만 허용, 값만 꺼내 새로 씀
  src="$HOME_U/.hc.env"
  [ -f "$src" ] || die "$src 없음 (11-restore-kit-to-cluster.sh가 먼저 놓아야 함)"
  [ "$(grep -c '' "$src")" = 1 ] || die "$src 형식 오류 (정확히 1줄)"
  url=$(sed -nE 's#^HC_PING_URL=(https://[A-Za-z0-9.-]+(/[A-Za-z0-9_-]+)+)$#\1#p' "$src")
  [ -n "$url" ] || die "$src 형식 오류 (HC_PING_URL=https://<호스트>/<경로>, 다른 문자 없음)"
  install -d -m 700 -o root -g root /etc/infra
  tmp=$(mktemp /etc/infra/.hc.XXXXXX); printf 'HC_PING_URL=%s\n' "$url" > "$tmp"; unset url
  chown root:root "$tmp"; chmod 600 "$tmp"; mv -f "$tmp" /etc/infra/healthchecks.env
  rm -f "$src"
  [ "$(stat -c '%a %U' /etc/infra/healthchecks.env)" = "600 root" ] || die "권한 확인 실패"
  ok "/etc/infra/healthchecks.env (600 root), 원본 삭제"
  exit 0
fi

[ $# -ge 1 ] || die "사용: $0 <svc>... | --healthchecks"
for s in "$@"; do [[ "$s" =~ ^[a-z][a-z0-9-]{1,20}$ ]] || die "서비스 이름 형식: $s"; done

echo "== ① 데이터 폴더 (PV local.path, docs/06-5 §1)"
for m in /srv/db /srv/logs /srv/media; do mountpoint -q "$m" || die "$m 마운트 없음 (01-os.sh 먼저)"; done
for s in "$@"; do install -d -m 2770 -o 999 -g 999 "/srv/db/$s"; ok "/srv/db/$s 2770 999:999"; done
install -d -m 2770 -o 10001 -g 10001 /srv/logs/loki; ok "/srv/logs/loki 2770 10001:10001"
install -d -m 700 -o 10010 -g 10010 /srv/media/garage /srv/media/garage/meta /srv/media/garage/data
ok "/srv/media/garage(+meta·data) 700 10010:10010"

echo "== ③ sshd 하드닝 (docs/00 §2-2) — 공개키 검사 → 적용 → 15분 뒤 자동 되돌림(새 접속 확인 후 --confirm-ssh)"
AK="$HOME_U/.ssh/authorized_keys"
[ -f "$AK" ] || die "$AK 없음 → 비밀번호 로그인을 끄면 잠김. 공개키부터 등록"
nk=$(ssh-keygen -l -f "$AK" 2>/dev/null | grep -c . || true)
[ "$nk" -ge 1 ] || die "$AK 에 쓸 수 있는 공개키가 없음(주석·손상)"
for f in "$HOME_U" "$HOME_U/.ssh" "$AK"; do
  [ "$(stat -c %U "$f")" = "$U" ] || [ "$(stat -c %U "$f")" = root ] || die "$f 소유자가 $U 아님 (sshd StrictModes가 무시)"
  [ $(( 0$(stat -c %a "$f") & 022 )) = 0 ] || die "$f 가 그룹·기타 쓰기 가능 (sshd StrictModes가 무시)"
done
ok "공개키 ${nk}개, 소유·권한 정상"
install -d -m 755 /etc/ssh/sshd_config.d
tmp=$(mktemp)
cat > "$tmp" <<'CONF'
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
AllowUsers jason
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
CONF
restore_sshd() { if [ -f "$SSHD_BAK" ]; then install -m 600 "$SSHD_BAK" "$SSHD_CONF"; else rm -f "$SSHD_CONF"; fi; }
if [ -f "$SSHD_CONF" ] && cmp -s "$tmp" "$SSHD_CONF"; then
  rm -f "$tmp"; ok "10-hardening.conf 이미 같음 (변경 없음)"
else
  # 확인 안 된 이전 변경이 있으면(되돌림 타이머 대기 중) 복귀 지점을 잃지 않게 중단
  if systemctl list-timers --all 2>/dev/null | grep -q "$RB_UNIT"; then
    rm -f "$tmp"; die "이전 sshd 변경이 아직 확인 전(되돌림 대기) → 새 접속 확인 후 --confirm-ssh, 또는 15분 기다린 뒤 다시"
  fi
  if [ -f "$SSHD_CONF" ]; then install -m 600 "$SSHD_CONF" "$SSHD_BAK"; else rm -f "$SSHD_BAK"; fi
  install -m 600 -o root -g root "$tmp" "$SSHD_CONF"; rm -f "$tmp"
  sshd -t || { restore_sshd; die "sshd 설정 검사 실패 → 이전 설정으로 되돌림"; }
  # 15분 뒤 자동 되돌림 (새 접속이 안 되면 기다리기만 하면 비밀번호 로그인 복귀). 확인 후 --confirm-ssh로 해제
  systemctl stop "$RB_UNIT.timer" 2>/dev/null || true
  if [ -f "$SSHD_BAK" ]; then rb="install -m 600 $SSHD_BAK $SSHD_CONF"; else rb="rm -f $SSHD_CONF"; fi
  systemd-run --quiet --unit="$RB_UNIT" --on-active=15min /bin/sh -c "$rb; systemctl reload ssh" \
    || { restore_sshd; die "자동 되돌림 타이머 설정 실패 → 이전 설정으로 되돌림"; }
  systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || { restore_sshd; die "sshd reload 실패 → 되돌림"; }
  echo "  ! 지금 **다른 터미널**에서 새 ssh 접속이 되는지 확인한 뒤 15분 안에: sudo bash ~/bootstrap/01b-host-extra.sh --confirm-ssh"
  echo "    (안 하면 15분 뒤 이전 sshd 설정으로 자동 복귀)"
fi
T=$(sshd -T -C user=$U,host=x,addr=127.0.0.1 2>/dev/null)
for kv in "passwordauthentication no" "kbdinteractiveauthentication no" "permitrootlogin no" "pubkeyauthentication yes" "allowusers jason" "maxauthtries 3" "x11forwarding no"; do
  grep -qxF "$kv" <<<"$T" || die "sshd 적용값 불일치: $kv"
done
ok "10-hardening.conf (600), sshd -T 적용값 확인"

echo "== ② ufw (docs/00 §2-3)"
ip link show "$NIC" >/dev/null 2>&1 || die "NIC $NIC 없음"
ufw default deny incoming >/dev/null
ufw default allow outgoing >/dev/null
ufw allow in on tailscale0 to any port 22 proto tcp comment "SSH via Tailscale" >/dev/null
ufw allow in on "$NIC" from "$HOSTMAC" to any port 22 proto tcp comment "SSH from host Mac (fallback)" >/dev/null
ufw --force enable >/dev/null
st=$(ufw status verbose)
grep -q "^Status: active" <<<"$st" || die "ufw 비활성"
grep -q "deny (incoming), allow (outgoing)" <<<"$st" || die "ufw 기본 정책 불일치"
grep -qE "^22/tcp on tailscale0 +ALLOW IN +Anywhere" <<<"$st" || die "ufw tailscale0 22 규칙 없음"
grep -qE "^22/tcp on $NIC +ALLOW IN +$HOSTMAC" <<<"$st" || die "ufw $NIC 22 규칙 없음"
# 허용 규칙 = 예상 목록만 (01-os.sh의 k3s 대역 포함). routed 정책은 k3s가 ip_forward를 켠 뒤 deny로 보임(기존 서버와 같음) → 설정 안 함
extra=$(ufw status | grep -E 'ALLOW' | sed -E 's/ +# .*$//; s/ +/ /g' \
  | grep -vxE "22/tcp on tailscale0 ALLOW Anywhere|22/tcp \(v6\) on tailscale0 ALLOW Anywhere \(v6\)|22/tcp on $NIC ALLOW $HOSTMAC|Anywhere ALLOW 10\.42\.0\.0/16|Anywhere ALLOW 10\.43\.0\.0/16" || true)
[ -z "$extra" ] || die "예상 밖 ufw 허용 규칙: $(printf '%s' "$extra" | tr '\n' ';') (확인 후 ufw delete)"
ok "deny in / allow out, 22 tailscale0, 22 $NIC from $HOSTMAC (+k3s 대역 01-os.sh), 다른 허용 없음"

echo "== ⑤ lxd 경로 제거 (docs/00 §2-1-1 ③)"
if id -nG "$U" | tr ' ' '\n' | grep -qx lxd; then gpasswd -d "$U" lxd >/dev/null; fi
for p in lxd-installer lxd-agent-loader; do
  if dpkg -s "$p" >/dev/null 2>&1; then DEBIAN_FRONTEND=noninteractive apt-get purge -y -qq "$p" >/dev/null; fi
done
id -nG "$U" | tr ' ' '\n' | grep -qx lxd && die "$U가 아직 lxd 그룹"
for p in lxd-installer lxd-agent-loader; do dpkg -s "$p" >/dev/null 2>&1 && die "$p 남아 있음"; done
systemctl list-unit-files 2>/dev/null | grep -q '^lxd-installer' && die "lxd-installer 유닛 남아 있음"
ok "lxd 그룹·lxd-installer·lxd-agent-loader 없음"

echo "== ④ sudoers (docs/00 §2-1-1 ①②) — 마지막: 이후 sudo는 비밀번호 필요"
tmp=$(mktemp)
printf '%s\n' 'jason ALL=(root) NOPASSWD: /usr/sbin/aa-status "", /usr/sbin/ufw status, /usr/sbin/ufw status verbose' > "$tmp"
visudo -cf "$tmp" >/dev/null || { rm -f "$tmp"; die "sudoers 검사 실패"; }
install -m 440 -o root -g root "$tmp" /etc/sudoers.d/50-jason-readonly; rm -f "$tmp"
visudo -c >/dev/null || die "전체 sudoers 검사 실패"
bad=$(grep -lE 'NOPASSWD' /etc/sudoers /etc/sudoers.d/* 2>/dev/null | grep -vx /etc/sudoers.d/50-jason-readonly || true)
[ -z "$bad" ] || die "다른 NOPASSWD 파일 있음: $bad (확인 후 직접 삭제)"
ok "50-jason-readonly (440), 다른 NOPASSWD 없음"

echo "완료. 확인(jason 셸): sudo -k; sudo -n true → 실패, sudo -n ufw status → 성공"
