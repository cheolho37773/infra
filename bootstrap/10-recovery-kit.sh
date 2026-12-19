#!/bin/bash
# 복구 키트: AES-256 암호화 디스크 이미지 + Google Drive 사본 (docs/06-4 §3-8, 결정 40 변경). 관리자 맥에서 사용자가 실행.
#
#   write                               키트 작성: ~/.infra-secrets + 서비스 저장소 .env → 이미지 안 u-server-kit/<실행 ID>/
#                                       끝나면 ~/u-server-kit.dmg 를 Google Drive에 올린다 (detach 성공 뒤에만)
#   verify [--disaster] <내려받은 dmg>  Drive에서 새로 내려받은 이미지 검증 + 키트만으로 R2 백업 복호화 확인
#                                       --disaster: 맥 원본 없이 (로컬 이미지·원본 비교 생략, 재난 복구용)
#   selftest                            합성 자료로 실패 경로 시험 ①~⑦ (실제 비밀·R2 사용 안 함)
#   prompt-test                         합성 이미지로 hdiutil 비밀번호 입력이 터미널에서 비표시로 되는지 확인 (버릴 비밀번호)
#
# 이미지 비밀번호는 hdiutil이 터미널에서 직접 묻는다(스크립트는 받지 않음). 출력은 숫자·파일 이름·판정만.
# Claude는 이미지·마운트한 키트·Drive 파일의 내용을 읽거나 해시하지 않는다.
set +x                     # bash -x로 실행해도 값이 추적 로그에 나오지 않게
set -euo pipefail
umask 077
unset HISTFILE

IMG=${KIT_IMAGE:-$HOME/u-server-kit.dmg}
SRC_SECRETS=${KIT_SRC_SECRETS:-$HOME/.infra-secrets}
SRC_REPOS=${KIT_SRC_REPOS:-$HOME/IdeaProjects/toy_project}
MNT_BASE=${KIT_MNT_BASE:-$HOME/.u-server-kit-mnt}
BUCKET=u-server-backup
REQUIRED=(infra-secrets/backup.env infra-secrets/sealed-secrets-key.yaml)
ID_RE='^[0-9]{8}-[0-9]{6}-[0-9]+$'
PG_RESTORE=$(command -v pg_restore || echo /opt/homebrew/opt/libpq/bin/pg_restore)

# 시험 전용 (selftest가 설정. 평소에는 비어 있음)
T_PASS=""; T_STOP_STAGING=""; T_FAIL_DETACH=""; T_R2_LOCAL=""
if [ "${KIT_SELFTEST:-}" = 1 ]; then   # selftest가 만든 합성 경로에서만 시험 후크 허용 (실제 이미지에 시험 암호를 쓰지 않게)
  case "$IMG" in */kit-selftest.*/*) ;; *) echo "시험 후크는 selftest 경로에서만" >&2; exit 2 ;; esac
  T_PASS=${KIT_TEST_PASS:-}                       # 합성 이미지 비밀번호 (-stdinpass)
  T_STOP_STAGING=${KIT_TEST_STOP_AFTER_STAGING:-}
  T_FAIL_DETACH=${KIT_TEST_FAIL_DETACH:-}
  T_R2_LOCAL=${KIT_TEST_R2_LOCAL:-}               # R2 대신 로컬 폴더 (rclone local 원격)
fi
REQUIRE_DUMPS=(jblog)                 # 세트에 반드시 있어야 하는 덤프 (Q7-5: jblog 복호화 증명)

RC=1; DEV=""; MP=""; LOCKED=0; CLEANED=0; DL=""; MODE=""; TMPLIST=""; STAGING=""
say() { echo "$*"; }
fail() { echo "실패: $*" >&2; exit 1; }

# ---------- 정리 (trap) ----------
cleanup() {
  [ "$CLEANED" = 1 ] && return; CLEANED=1
  [ -n "$TMPLIST" ] && rm -f "$TMPLIST"
  # 실패한 write의 staging은 이미지 안에서 바로 지움 (확정 전이므로 LATEST와 무관)
  if [ $RC != 0 ] && [ -n "$STAGING" ] && [ -d "$STAGING" ]; then rm -rf "$STAGING" && say "실패한 staging 삭제"; fi
  # 장치를 못 알아냈어도 이번 마운트 경로가 붙어 있으면 그 경로로 detach
  if [ -z "$DEV" ] && [ -n "$MP" ] && mount | grep -qF " on $MP "; then DEV="$MP"; fi
  local detach_ok=1
  if [ -n "$DEV" ]; then
    if [ -n "$T_FAIL_DETACH" ]; then
      detach_ok=0
    elif hdiutil detach -quiet "$DEV" 2>/dev/null || { sleep 2; hdiutil detach -quiet -force "$DEV" 2>/dev/null; }; then
      detach_ok=1
    else
      detach_ok=0
    fi
  fi
  if [ $detach_ok = 0 ]; then
    echo "detach 실패: 장치 $DEV (마운트 $MP)" >&2
    echo "  수동 정리: hdiutil detach -force $DEV  → 그다음 rmdir \"$MP\" \"$MNT_BASE/lock\"" >&2
    echo "  업로드 금지. 내려받은 이미지는 지우지 않았습니다." >&2
    RC=1
  else
    if [ -n "$MP" ] && mount | grep -qF " on $MP "; then
      echo "마운트가 남아 있음: $MP → 잠금 유지, 업로드 금지. 수동 정리: hdiutil detach -force \"$MP\"" >&2
      RC=1; detach_ok=0
    else
      [ -n "$MP" ] && rmdir "$MP" 2>/dev/null || true
      [ $LOCKED = 1 ] && rmdir "$MNT_BASE/lock" 2>/dev/null || true
    fi
    if [ $RC = 0 ] && [ "$MODE" = verify ] && [ -n "$DL" ]; then rm -f "$DL"; say "내려받은 이미지 삭제(암호문)"; fi
  fi
  if [ $RC = 0 ]; then
    case "$MODE" in
      write)  say "통과: 키트 작성, detach 성공. 이제 $IMG 를 Google Drive에 올려 주세요(같은 이름 파일은 새 버전으로 교체)." ;;
      verify) say "통과: verify, detach 성공." ;;
      restore) say "통과: 키트 → 훈련 클러스터 복원, detach 성공." ;;
    esac
    exit 0
  fi
  echo "실패(통과 아님)." >&2
  exit 1
}
trap cleanup EXIT
trap 'RC=1; echo "중단됨" >&2; exit 130' INT TERM
trap 'echo "예상하지 못한 오류: 줄 $LINENO" >&2' ERR

lock() {
  mkdir -p "$MNT_BASE"; chmod 700 "$MNT_BASE"
  MNT_BASE=$(cd "$MNT_BASE" && pwd -P)   # /var → /private/var 같은 심볼릭 링크 해소 (mount 출력과 비교)
  mkdir "$MNT_BASE/lock" 2>/dev/null || fail "잠금 $MNT_BASE/lock 이 있음: 다른 실행 중이거나 이전 실행이 비정상 종료. 확인 후 rmdir 해 주세요"
  LOCKED=1
}

attach() {  # 이미지 [readonly]
  local img=$1 ro=${2:-} plist
  command -v python3 >/dev/null || fail "python3 없음 (attach 전에 확인)"
  MP="$MNT_BASE/m-$RUN_ID"; mkdir "$MP" || fail "마운트 경로 충돌: $MP"
  local args=(attach -nobrowse -noautoopen -owners on -mountpoint "$MP" -plist)
  [ -n "$ro" ] && args+=(-readonly)
  say "이미지 열기: $(basename "$img") — 비밀번호를 입력해 주세요(화면에 표시되지 않음)"
  if [ -n "$T_PASS" ]; then
    plist=$(printf '%s' "$T_PASS" | hdiutil "${args[@]}" -stdinpass "$img") || fail "이미지 열기 실패"
  else
    plist=$(hdiutil "${args[@]}" "$img") || fail "이미지 열기 실패(비밀번호 또는 파일 손상)"
  fi
  # 이번에 붙은 장치 중 최상위(/dev/diskN)를 기록 → 이 장치만 detach
  DEV=$(printf '%s' "$plist" | python3 -I -c '
import plistlib, sys, re
d = plistlib.loads(sys.stdin.buffer.read())
devs = [e["dev-entry"] for e in d.get("system-entities", []) if "dev-entry" in e]
top = sorted({re.match(r"(/dev/disk\d+)", x).group(1) for x in devs}, key=len)
print(top[0] if top else "")')
  [ -n "$DEV" ] || fail "장치 식별 실패"
  mount | grep -qF " on $MP " || fail "마운트 확인 실패"
}

enc_guard() {  # 이미지가 암호화돼 있지 않으면 중단 (알고리즘은 isencrypted에 안 나옴 → 생성 시 AES-256 지정으로 보장)
  local e
  e=$(hdiutil isencrypted -plist "$1" 2>/dev/null | python3 -I -c 'import plistlib,sys; d=plistlib.loads(sys.stdin.buffer.read()); print("yes" if d.get("encrypted") and d.get("passphrase-count",0)>=1 else "no")') || e=no
  [ "$e" = yes ] || fail "이미지가 암호화돼 있지 않음(또는 확인 실패): $1 → 비밀을 넣지 않음. 파일을 확인·이동한 뒤 다시 실행해 주세요"
}

tm_guard() {  # 복사 전 Time Machine 제외. 볼륨 최상위는 root(-v)가 필요하므로 이미지 안 키트 폴더에 표시(이미지에 저장됨)
  tmutil addexclusion "$1" 2>/dev/null || true
  tmutil isexcluded "$1" 2>/dev/null | grep -q '\[Excluded\]' || fail "Time Machine 제외 확인 실패 ($1)"
}

src_list() {  # 원본 상대 경로 목록 (값 아님)
  [ -d "$SRC_SECRETS" ] || fail "원본 없음: $SRC_SECRETS"
  ( cd "$SRC_SECRETS" && find . -type f ! -name '.DS_Store' | sed 's#^\./#infra-secrets/#' )
  if [ -d "$SRC_REPOS" ]; then
    for d in "$SRC_REPOS"/*/; do
      if [ -f "$d.env" ]; then echo "services/$(basename "$d")/.env"; fi
    done
  fi
}
src_path() {  # 상대 경로 → 원본 절대 경로
  case "$1" in
    infra-secrets/*) echo "$SRC_SECRETS/${1#infra-secrets/}" ;;
    services/*/.env) local r=${1#services/}; echo "$SRC_REPOS/${r%/.env}/.env" ;;
    *) return 1 ;;
  esac
}
kit_files() {  # 키트 폴더 안 파일 목록 (MANIFEST·RECOVERY 제외)
  ( cd "$1" && find . -type f ! -name MANIFEST.txt ! -name RECOVERY.md ! -name '.DS_Store' | sed 's#^\./##' | LC_ALL=C sort )
}
cmp_all() {  # 키트 폴더, 목록 파일 → 불일치 수 출력
  local dir=$1 list=$2 bad=0 rel src
  while IFS= read -r rel; do
    src=$(src_path "$rel") || { bad=$((bad+1)); continue; }
    if cmp -s "$src" "$dir/$rel"; then :; else bad=$((bad+1)); echo "  불일치: $rel" >&2; fi
  done < "$list"
  echo $bad
}

recovery_md() { cat <<'MD'
# u-server 복구 키트 (비밀 없음)

이 폴더의 파일은 관리자 맥 `~/.infra-secrets/`(infra-secrets/)와 서비스 저장소 `.env`(services/)의 사본이다.
최신 사본은 상위 폴더의 `LATEST`가 가리키는 폴더.

1. 이미지 열기: Google Drive에서 `u-server-kit.dmg` 내려받기 → 더블클릭(“키체인에 암호 기억” 끔) 또는
   `hdiutil attach -readonly -nobrowse u-server-kit.dmg` → 이미지 비밀번호(종이 사본).
2. 백업 위치: Cloudflare R2 버킷 `u-server-backup`, rclone crypt(파일 이름 암호화 끔).
   세트 `sets/<SET>/`(COMPLETE 있는 것만 사용), 미디어 `media/current/`·`media/history/<날짜>/`.
3. 백업 열기(맥): `infra-secrets/backup.env`의 R2_*·CRYPT_* 로 rclone 원격 구성
   (r2: s3 Cloudflare, endpoint https://<R2_ACCOUNT_ID>.r2.cloudflarestorage.com /
    r2crypt: crypt, remote r2:u-server-backup, password/password2 = rclone obscure(CRYPT_PASSWORD/CRYPT_SALT),
    filename_encryption off, directory_name_encryption false). 1_infra `bootstrap/10-recovery-kit.sh verify --disaster` 참고.
4. 새 클러스터: 1_infra 저장소(docs/01 §9-4·§12-4) 순서. Sealed Secrets 키 `infra-secrets/sealed-secrets-key.yaml`을
   먼저 복원하면 git의 SealedSecret을 그대로 쓴다. DB는 역할 생성 후 `pg_restore --exit-on-error --single-transaction`.
MD
}

# ---------- write ----------
do_write() {
  MODE=write
  lock
  RUN_ID="$(date +%Y%m%d-%H%M%S)-$$"
  if [ ! -f "$IMG" ]; then
    say "새 이미지 만들기: $IMG (AES-256) — 새 비밀번호를 두 번 입력해 주세요"
    if [ -n "$T_PASS" ]; then
      printf '%s' "$T_PASS" | hdiutil create -quiet -size 64m -fs APFS -encryption AES-256 -stdinpass -volname u-server-kit "$IMG" || fail "이미지 생성 실패"
    else
      hdiutil create -size 64m -fs APFS -encryption AES-256 -volname u-server-kit "$IMG" >/dev/null || fail "이미지 생성 실패"
    fi
    chmod 600 "$IMG"
  fi
  command -v python3 >/dev/null || fail "python3 없음"
  enc_guard "$IMG"
  attach "$IMG"
  [ -f "$MP/.metadata_never_index" ] || touch "$MP/.metadata_never_index"
  local root="$MP/u-server-kit" st list n bad
  mkdir -p "$root"
  tm_guard "$root"
  st="$root/.staging-$RUN_ID"; [ ! -e "$st" ] || fail "staging 충돌"; STAGING=$st
  [ ! -e "$root/$RUN_ID" ] || fail "실행 ID 충돌"
  TMPLIST=$(mktemp); list=$TMPLIST
  src_list | LC_ALL=C sort > "$list"
  n=$(grep -c . "$list" || true); [ "$n" -gt 0 ] || fail "원본 목록 0개"
  mkdir "$st"
  while IFS= read -r rel; do
    mkdir -p "$st/$(dirname "$rel")"
    cp -p "$(src_path "$rel")" "$st/$rel" || fail "복사 실패: $rel"
  done < "$list"
  cp "$list" "$st/MANIFEST.txt"
  recovery_md > "$st/RECOVERY.md"
  if [ -n "$T_STOP_STAGING" ]; then kill -INT $$; sleep 1; fi
  kit_files "$st" | diff -q - "$list" >/dev/null || fail "staging 파일 목록 ≠ MANIFEST"
  for r in "${REQUIRED[@]}"; do grep -qxF "$r" "$list" || fail "필수 파일 없음: $r"; done
  bad=$(cmp_all "$st" "$list"); [ "$bad" = 0 ] || fail "원본과 불일치 ${bad}개"
  # 확정: 폴더 rename → LATEST 원자적 교체 → 그 뒤에만 이전 세대 정리
  mv "$st" "$root/$RUN_ID"; STAGING=""
  printf '%s\n' "$RUN_ID" > "$root/LATEST.tmp"; sync
  mv -f "$root/LATEST.tmp" "$root/LATEST"
  local keep=0 d
  for d in $(ls -1 "$root" | grep -E "$ID_RE" | LC_ALL=C sort -r); do
    keep=$((keep+1)); [ $keep -le 2 ] && continue
    [ "$d" = "$RUN_ID" ] && continue
    rm -rf "${root:?}/$d"; say "이전 세대 삭제: $d"
  done
  rm -rf "$root"/.staging-* 2>/dev/null || true
  say "목록 ${n}개 / 일치 ${n} / 불일치 0, 확정 $RUN_ID"
  RC=0
}

# ---------- verify ----------
r2_check() {  # 키트 폴더 → 최신 COMPLETE 세트: 덤프 목록 = backup-set.json 서비스 목록, 필수 덤프, 해시·pg_restore -l
  # 서브셸에서 실행(값이 든 환경변수가 이 함수 밖으로 상속되지 않게). backup-set.json 형식은 docs/06-4 §3-2
  local kit=$1 env="$1/infra-secrets/backup.env"
  [ -f "$env" ] || fail "키트에 backup.env 없음"
  command -v rclone >/dev/null || fail "rclone 없음 (brew install rclone)"
  [ -x "$PG_RESTORE" ] || fail "pg_restore 없음"
  gv() { local v; v=$(grep "^$1=" "$env" | cut -d= -f2-); [ -n "$v" ] || fail "backup.env에 $1 없음"; printf '%s' "$v"; }
  export RCLONE_CONFIG_R2_TYPE=s3 RCLONE_CONFIG_R2_PROVIDER=Cloudflare RCLONE_CONFIG_R2_NO_CHECK_BUCKET=true
  RCLONE_CONFIG_R2_ACCESS_KEY_ID=$(gv R2_ACCESS_KEY_ID); export RCLONE_CONFIG_R2_ACCESS_KEY_ID
  RCLONE_CONFIG_R2_SECRET_ACCESS_KEY=$(gv R2_SECRET_ACCESS_KEY); export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY
  RCLONE_CONFIG_R2_ENDPOINT="https://$(gv R2_ACCOUNT_ID).r2.cloudflarestorage.com"; export RCLONE_CONFIG_R2_ENDPOINT
  local base="r2:$BUCKET"
  if [ -n "$T_R2_LOCAL" ]; then export RCLONE_CONFIG_R2_TYPE=local; base="r2:$T_R2_LOCAL/$BUCKET"; fi
  export RCLONE_CONFIG_R2CRYPT_TYPE=crypt RCLONE_CONFIG_R2CRYPT_REMOTE="$base" \
         RCLONE_CONFIG_R2CRYPT_FILENAME_ENCRYPTION=off RCLONE_CONFIG_R2CRYPT_DIRECTORY_NAME_ENCRYPTION=false
  RCLONE_CONFIG_R2CRYPT_PASSWORD=$(gv CRYPT_PASSWORD | rclone obscure -); export RCLONE_CONFIG_R2CRYPT_PASSWORD
  RCLONE_CONFIG_R2CRYPT_PASSWORD2=$(gv CRYPT_SALT | rclone obscure -); export RCLONE_CONFIG_R2CRYPT_PASSWORD2
  local sets set="" s
  sets=$(rclone lsf --dirs-only r2crypt:sets/ 2>/dev/null | sed 's#/$##' | LC_ALL=C sort -r) || fail "R2 세트 목록 실패"
  for s in $sets; do
    if rclone lsf "r2crypt:sets/$s/COMPLETE" 2>/dev/null | grep -qx COMPLETE; then set=$s; break; fi
    say "  COMPLETE 없음(건너뜀): $s"
  done
  [ -n "$set" ] || fail "COMPLETE 있는 세트 없음"
  say "최신 세트: $set (COMPLETE 있음)"
  local meta; meta=$(rclone cat "r2crypt:sets/$set/backup-set.json") || fail "backup-set.json 읽기 실패"
  local dumps d svc want got st names
  dumps=$(rclone lsf "r2crypt:sets/$set/db/" | grep '\.dump$' | LC_ALL=C sort) || fail "덤프 목록 실패"
  names=$(printf '%s' "$meta" | python3 -I -c 'import json,sys; print("\n".join(sorted(json.load(sys.stdin)["services"])))') || fail "backup-set.json에 services 없음"
  [ "$(printf '%s\n' "$dumps" | sed 's/\.dump$//' | LC_ALL=C sort)" = "$(printf '%s\n' "$names" | LC_ALL=C sort)" ] \
    || fail "세트의 덤프 목록 ≠ backup-set.json services"
  for svc in "${REQUIRE_DUMPS[@]}"; do printf '%s\n' "$dumps" | grep -qx "$svc.dump" || fail "필수 덤프 없음: $svc.dump"; done
  say "덤프 $(printf '%s\n' "$dumps" | grep -c .)개 = backup-set.json services, 필수(${REQUIRE_DUMPS[*]}) 있음"
  for d in $dumps; do
    svc=${d%.dump}
    want=$(printf '%s' "$meta" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["services"][sys.argv[1]]["sha256"])' "$svc") || fail "backup-set.json에 $svc sha256 없음"
    # 1회차: 끝까지 읽은 해시 (두 단계 모두 0)
    got=$(rclone cat "r2crypt:sets/$set/db/$d" | shasum -a 256 | cut -d' ' -f1; echo "${PIPESTATUS[0]} ${PIPESTATUS[1]}")
    st=$(printf '%s\n' "$got" | tail -1); got=$(printf '%s\n' "$got" | head -1)
    [ "$st" = "0 0" ] || fail "$d 읽기·해시 실패 ($st)"
    [ "$got" = "$want" ] || fail "$d 해시 불일치 (backup-set.json)"
    # 2회차: 형식. pg_restore -l 은 TOC만 읽고 끝날 수 있음 → rclone 0 또는 141(SIGPIPE)만 허용
    set +e
    rclone cat "r2crypt:sets/$set/db/$d" 2>/dev/null | "$PG_RESTORE" -l >/dev/null 2>&1
    local p=("${PIPESTATUS[@]}"); set -e
    [ "${p[1]}" = 0 ] || fail "$d pg_restore -l 실패 (${p[1]})"
    case "${p[0]}" in 0|141) ;; *) fail "$d rclone 읽기 실패 (${p[0]})" ;; esac
    say "  $d: 해시 일치, pg_restore -l 성공 (디스크에 평문 없음)"
  done
}

do_verify() {
  MODE=verify
  local disaster=0 no_r2=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --disaster) disaster=1 ;;
      --no-r2) [ "${KIT_SELFTEST:-}" = 1 ] || fail "--no-r2 는 selftest 전용"; no_r2=1 ;;
      -*) fail "옵션: $1" ;; *) DL=$1 ;;
    esac; shift
  done
  [ -n "$DL" ] && [ -f "$DL" ] || fail "내려받은 이미지 경로를 주세요"
  DL=$(cd "$(dirname "$DL")" && pwd)/$(basename "$DL")
  [ "$DL" != "$IMG" ] || fail "로컬 이미지가 아닌, Drive에서 새로 내려받은 파일을 주세요"
  lock
  RUN_ID="$(date +%Y%m%d-%H%M%S)-$$"
  say "모드: $([ $disaster = 1 ] && echo '재난 복구(--disaster, 원본 비교 생략)' || echo '제작 검증')"
  if [ $disaster = 0 ]; then
    [ -f "$IMG" ] || fail "로컬 이미지 없음: $IMG (원본 없는 상황이면 --disaster)"
    cmp -s "$DL" "$IMG" || fail "내려받은 이미지 ≠ 로컬 이미지"
    say "이미지 일치(로컬 = Drive)"
  else
    say "이미지 비교 생략"
  fi
  attach "$DL" readonly
  local root="$MP/u-server-kit" latest kit list n
  [ -f "$root/LATEST" ] || fail "LATEST 없음"
  latest=$(head -1 "$root/LATEST"); [[ "$latest" =~ $ID_RE ]] || fail "LATEST 형식 오류"
  kit="$root/$latest"; [ -d "$kit" ] || fail "LATEST 폴더 없음"
  [ -s "$kit/MANIFEST.txt" ] || fail "MANIFEST 없음·비어 있음"
  kit_files "$kit" | diff -q - <(LC_ALL=C sort "$kit/MANIFEST.txt") >/dev/null || fail "키트 파일 목록 ≠ MANIFEST (누락 또는 남는 파일)"
  for r in "${REQUIRED[@]}" ; do [ -f "$kit/$r" ] || fail "필수 파일 없음: $r"; done
  [ -f "$kit/RECOVERY.md" ] || fail "RECOVERY.md 없음"
  n=$(grep -c . "$kit/MANIFEST.txt")
  say "키트 $latest: 파일 ${n}개, 누락 0, 남는 파일 0, 필수 파일 있음"
  if [ $disaster = 0 ]; then
    TMPLIST=$(mktemp); list=$TMPLIST
    src_list | LC_ALL=C sort > "$list"
    diff -q "$list" <(LC_ALL=C sort "$kit/MANIFEST.txt") >/dev/null || fail "현재 원본 목록 ≠ MANIFEST (원본이 바뀜 → write 다시)"
    local bad; bad=$(cmp_all "$kit" "$list"); [ "$bad" = 0 ] || fail "원본과 불일치 ${bad}개 (키트가 낡음 → write 다시)"
    say "원본 비교: 일치 ${n} / 불일치 0"
  else
    say "원본 비교 생략"
  fi
  if [ $no_r2 = 0 ]; then ( r2_check "$kit" ) || fail "R2 복호화 확인 실패"; else say "R2 확인 생략(--no-r2, 시험 전용)"; fi
  RC=0
}

# ---------- selftest ----------
do_selftest() {
  MODE=selftest
  local T; T=$(mktemp -d "${TMPDIR:-/tmp}/kit-selftest.XXXXXX"); T=$(cd "$T" && pwd -P)
  local me; me=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
  export KIT_SELFTEST=1 KIT_IMAGE="$T/kit.dmg" KIT_SRC_SECRETS="$T/secrets" KIT_SRC_REPOS="$T/repos" KIT_MNT_BASE="$T/mnt" KIT_TEST_PASS="selftest-synthetic-not-secret"
  mkdir -p "$T/secrets" "$T/repos/svc-a" "$T/repos/svc-b"
  # 합성 backup.env (형식만 맞춘 가짜 값. ⑧에서 로컬 R2 대신 폴더의 crypt 키로 씀)
  {
    echo "R2_ACCOUNT_ID=$(openssl rand -hex 16)"; echo "R2_ACCESS_KEY_ID=$(openssl rand -hex 16)"; echo "R2_SECRET_ACCESS_KEY=$(openssl rand -hex 32)"
    echo "CRYPT_PASSWORD=$(openssl rand -hex 32)"; echo "CRYPT_SALT=$(openssl rand -hex 32)"
  } > "$T/secrets/backup.env"
  printf 'fake-key\n' > "$T/secrets/sealed-secrets-key.yaml"
  printf 'A=1\n' > "$T/secrets/other.env"
  printf 'X=1\n' > "$T/repos/svc-a/.env"
  local pass=0 failc=0
  ok()  { say "selftest $1 통과"; pass=$((pass+1)); }
  bad() { say "selftest $1 실패: $2"; failc=$((failc+1)); }
  run() { "$me" "$@" > "$T/out" 2>&1; }
  dl() { cp "$KIT_IMAGE" "$T/dl.dmg"; }
  # ① 정상 write → verify(--no-r2)
  if run write && grep -q '통과: 키트 작성' "$T/out" && dl && run verify --no-r2 "$T/dl.dmg" && grep -q '통과: verify' "$T/out" && [ ! -f "$T/dl.dmg" ]; then ok ①; else bad ① "$(tail -3 "$T/out")"; fi
  # ② 원본 추가 → verify 실패 / 원본 삭제 → verify 실패
  dl; printf 'new\n' > "$T/secrets/added.env"
  if ! run verify --no-r2 "$T/dl.dmg" && grep -q '현재 원본 목록 ≠ MANIFEST' "$T/out" && ! grep -q '^통과:' "$T/out"; then ok ②a; else bad ②a "$(tail -3 "$T/out")"; fi
  rm -f "$T/secrets/added.env" "$T/secrets/other.env"
  if ! run verify --no-r2 "$T/dl.dmg" && grep -q '현재 원본 목록 ≠ MANIFEST' "$T/out"; then ok ②b; else bad ②b "$(tail -3 "$T/out")"; fi
  printf 'A=1\n' > "$T/secrets/other.env"
  # ②c 같은 목록, 값만 바뀜 → cmp 불일치
  printf 'A=changed\n' > "$T/secrets/other.env"
  if ! run verify --no-r2 "$T/dl.dmg" && grep -q '원본과 불일치' "$T/out"; then ok ②c; else bad ②c "$(tail -3 "$T/out")"; fi
  printf 'A=1\n' > "$T/secrets/other.env"
  # ③ staging 중 중단 → LATEST 유지(이전 키트로 verify --disaster 통과) → 다음 write가 staging 정리
  KIT_TEST_STOP_AFTER_STAGING=1 run write || true
  if grep -q '중단됨' "$T/out" && [ ! -d "$T/mnt/lock" ]; then
    dl
    if run verify --disaster --no-r2 "$T/dl.dmg" && grep -q '통과: verify' "$T/out" && run write; then
      local m="$T/chk"; mkdir "$m"
      printf '%s' "$KIT_TEST_PASS" | hdiutil attach -quiet -readonly -nobrowse -mountpoint "$m" -stdinpass "$KIT_IMAGE"
      local stg; stg=$(ls -a "$m/u-server-kit" | grep -c '^\.staging-' || true)
      local gens; gens=$(ls -1 "$m/u-server-kit" | grep -cE "$ID_RE" || true)
      hdiutil detach -quiet "$m"; rmdir "$m"
      if [ "$stg" = 0 ] && [ "$gens" = 2 ]; then ok ③; else bad ③ "staging ${stg}개, 세대 ${gens}개"; fi
    else bad ③ "$(tail -3 "$T/out")"; fi
  else bad ③ "중단 처리 안 됨: $(tail -3 "$T/out")"; fi
  # ④ detach 실패 → 통과 미출력·이미지 보존·장치 안내·잠금 유지
  dl
  KIT_TEST_FAIL_DETACH=1 run verify --no-r2 "$T/dl.dmg" || true
  if grep -q 'detach 실패: 장치 /dev/disk' "$T/out" && ! grep -q '^통과:' "$T/out" && [ -f "$T/dl.dmg" ] && [ -d "$T/mnt/lock" ]; then ok ④; else bad ④ "$(tail -4 "$T/out")"; fi
  local dev; dev=$(sed -nE 's/^detach 실패: 장치 (\/dev\/disk[0-9]+).*/\1/p' "$T/out")
  [ -n "$dev" ] && hdiutil detach -quiet -force "$dev" || true
  rmdir "$T"/mnt/m-* "$T/mnt/lock" 2>/dev/null || true
  # ⑤ --disaster: 원본 없이 통과, 비교 생략 출력
  dl
  if KIT_SRC_SECRETS="$T/none" KIT_IMAGE="$T/none.dmg" run verify --disaster --no-r2 "$T/dl.dmg" && grep -q '원본 비교 생략' "$T/out" && grep -q '이미지 비교 생략' "$T/out" && grep -q '통과: verify' "$T/out"; then ok ⑤; else bad ⑤ "$(tail -3 "$T/out")"; fi
  # ⑥ 잠금 중복 실행 거부
  mkdir -p "$T/mnt/lock"
  if ! run write && grep -q '잠금' "$T/out"; then ok ⑥; else bad ⑥ "$(tail -3 "$T/out")"; fi
  rmdir "$T/mnt/lock"
  # ⑦ 잘린 이미지(내려받기 중단) → 제작 검증은 바이트 비교 실패, 재난 모드는 열기 실패
  #   (절반만 잘린 경우는 키트가 앞부분에 있어 열리고 내용 검사로 판정된다 → 키트 파일이 온전하면 통과가 맞음)
  head -c $(( $(stat -f %z "$KIT_IMAGE") / 2 )) "$KIT_IMAGE" > "$T/dl.dmg"
  if ! run verify --no-r2 "$T/dl.dmg" && grep -q '내려받은 이미지 ≠ 로컬 이미지' "$T/out"; then ok ⑦a; else bad ⑦a "$(tail -3 "$T/out")"; fi
  head -c 65536 "$KIT_IMAGE" > "$T/dl.dmg"
  if ! run verify --disaster --no-r2 "$T/dl.dmg" && ! grep -q '^통과:' "$T/out"; then ok ⑦b; else bad ⑦b "$(tail -3 "$T/out")"; fi
  rm -f "$T/dl.dmg"
  # ⑧ R2 경로(로컬 폴더로 대체, 같은 crypt 설정): 정상·COMPLETE 없는 최신 세트 건너뜀·필수 덤프 없음·목록 불일치·해시 불일치·손상 덤프
  local PG_IMG=postgres@sha256:64c8b0d31e4ab6ea665e8426ea406a94bf52de3c05b3a4a8bf713704eefa9328
  if command -v docker >/dev/null && docker info >/dev/null 2>&1 && docker run --rm --platform linux/amd64 --user 999 --entrypoint sh "$PG_IMG" -c \
      'initdb -D /tmp/d -U postgres >/dev/null 2>&1 && pg_ctl -D /tmp/d -o "-k /tmp -c listen_addresses=" -w start >/dev/null 2>&1 && psql -h /tmp -U postgres -qc "create table t(a int); insert into t values (1)" >/dev/null && pg_dump -h /tmp -U postgres -Fc postgres' \
      > "$T/good.dump" 2>/dev/null && [ -s "$T/good.dump" ]; then
    export KIT_TEST_R2_LOCAL="$T/r2"
    local W="$T/r2/$BUCKET"; mkdir -p "$W"
    r2put() {  # 논리 경로 ← 파일 (스크립트와 같은 crypt 설정)
      ( export RCLONE_CONFIG_L_TYPE=local RCLONE_CONFIG_C_TYPE=crypt RCLONE_CONFIG_C_REMOTE="l:$W" \
          RCLONE_CONFIG_C_FILENAME_ENCRYPTION=off RCLONE_CONFIG_C_DIRECTORY_NAME_ENCRYPTION=false
        RCLONE_CONFIG_C_PASSWORD=$(grep ^CRYPT_PASSWORD= "$T/secrets/backup.env" | cut -d= -f2 | rclone obscure -); export RCLONE_CONFIG_C_PASSWORD
        RCLONE_CONFIG_C_PASSWORD2=$(grep ^CRYPT_SALT= "$T/secrets/backup.env" | cut -d= -f2 | rclone obscure -); export RCLONE_CONFIG_C_PASSWORD2
        rclone copyto "$2" "c:$1" )
    }
    mkset() {  # 세트 이름, 서비스=덤프파일 ... [--json-extra svc] [--bad-hash] [--no-complete]
      local set=$1; shift; local js='{"set":"'"$set"'","services":{' first=1 nc=0 bh=0 extra=""
      while [ $# -gt 0 ]; do
        case "$1" in
          --no-complete) nc=1 ;; --bad-hash) bh=1 ;; --json-extra) extra=$2; shift ;;
          *=*) local svc=${1%%=*} f=${1#*=} h; h=$(shasum -a 256 "$f" | cut -d' ' -f1); [ $bh = 1 ] && h=$(printf '%064d' 0)
               r2put "sets/$set/db/$svc.dump" "$f"
               [ $first = 1 ] || js+=","; first=0; js+='"'"$svc"'":{"sha256":"'"$h"'","size":'"$(stat -f %z "$f")"'}' ;;
        esac; shift
      done
      [ -n "$extra" ] && js+=',"'"$extra"'":{"sha256":"'"$(printf '%064d' 0)"'","size":0}'
      js+='}}'; printf '%s' "$js" > "$T/meta.json"; r2put "sets/$set/backup-set.json" "$T/meta.json"
      [ $nc = 1 ] || { : > "$T/empty"; r2put "sets/$set/COMPLETE" "$T/empty"; }
    }
    head -c 4096 /dev/urandom > "$T/bad.dump"
    write_fresh() { rm -rf "$W"; mkdir -p "$W"; }
    # 키트는 ⑤까지 쓴 이미지 그대로(원본 비교는 ⑧에서 --disaster로 생략)
    write_fresh; mkset 2026-12-18T030000-backup-1 jblog="$T/good.dump" sample="$T/good.dump"; dl
    if run verify --disaster "$T/dl.dmg" && grep -q '해시 일치, pg_restore -l 성공' "$T/out" && grep -q '^통과: verify' "$T/out"; then ok ⑧a; else bad ⑧a "$(tail -3 "$T/out")"; fi
    mkset 2026-12-18T040000-backup-2 jblog="$T/good.dump" --no-complete; dl
    if run verify --disaster "$T/dl.dmg" && grep -q 'COMPLETE 없음(건너뜀): 2026-12-18T040000' "$T/out" && grep -q '최신 세트: 2026-12-18T030000' "$T/out"; then ok ⑧b; else bad ⑧b "$(tail -3 "$T/out")"; fi
    write_fresh; mkset S-c sample="$T/good.dump"; dl
    if ! run verify --disaster "$T/dl.dmg" && grep -q '필수 덤프 없음: jblog.dump' "$T/out" && ! grep -q '^통과:' "$T/out"; then ok ⑧c; else bad ⑧c "$(tail -3 "$T/out")"; fi
    write_fresh; mkset S-d jblog="$T/good.dump" --json-extra sample; dl
    if ! run verify --disaster "$T/dl.dmg" && grep -q '덤프 목록 ≠ backup-set.json' "$T/out"; then ok ⑧d; else bad ⑧d "$(tail -3 "$T/out")"; fi
    write_fresh; mkset S-e --bad-hash jblog="$T/good.dump"; dl
    if ! run verify --disaster "$T/dl.dmg" && grep -q '해시 불일치' "$T/out"; then ok ⑧e; else bad ⑧e "$(tail -3 "$T/out")"; fi
    write_fresh; mkset S-f jblog="$T/bad.dump"; dl
    if ! run verify --disaster "$T/dl.dmg" && grep -q 'pg_restore -l 실패' "$T/out"; then ok ⑧f; else bad ⑧f "$(tail -3 "$T/out")"; fi
    unset KIT_TEST_R2_LOCAL
  else
    say "selftest ⑧ 건너뜀: docker로 합성 덤프를 만들 수 없음 (R2 경로는 Q7-5 실제 확인)"
  fi
  # ⑨ 기존 이미지가 암호화돼 있지 않으면 write 거부 (비밀 복사 없음)
  hdiutil create -quiet -size 8m -fs APFS -volname plain "$T/plain.dmg"
  if ! KIT_IMAGE="$T/plain.dmg" run write && grep -q '암호화돼 있지 않음' "$T/out" && ! grep -q '^통과:' "$T/out"; then ok ⑨; else bad ⑨ "$(tail -3 "$T/out")"; fi
  # ⑩ --no-r2 는 selftest 밖에서 거부
  if ! KIT_SELFTEST= "$me" verify --no-r2 "$T/plain.dmg" > "$T/out" 2>&1 && grep -q 'selftest 전용' "$T/out"; then ok ⑩; else bad ⑩ "$(tail -3 "$T/out")"; fi
  # 정리
  hdiutil info | grep -F "$T" >/dev/null && echo "경고: 시험 이미지가 아직 붙어 있음" >&2
  rm -rf "$T"
  say "selftest: 통과 ${pass} / 실패 ${failc}"
  [ $failc = 0 ] && RC=0 || RC=1
}

# ---------- prompt-test ----------
do_prompt_test() {
  MODE=prompt-test
  local T; T=$(mktemp -d "${TMPDIR:-/tmp}/kit-prompt.XXXXXX"); T=$(cd "$T" && pwd -P)
  say "합성 이미지로 시험합니다. 버릴 비밀번호(실제 키트 비밀번호 말고)를 입력해 주세요."
  say "1) 새 비밀번호 두 번:"
  hdiutil create -size 8m -fs APFS -encryption AES-256 -volname kit-prompt-test "$T/t.dmg" >/dev/null || { rm -rf "$T"; fail "생성 실패"; }
  say "2) 같은 비밀번호로 열기:"
  mkdir "$T/m"
  if hdiutil attach -nobrowse -noautoopen -mountpoint "$T/m" "$T/t.dmg" >/dev/null; then
    hdiutil detach -quiet "$T/m"; say "열기·닫기 성공"
  else rm -rf "$T"; fail "열기 실패"; fi
  rm -rf "$T"
  say "확인해 주세요: 입력한 글자가 화면에 보이지 않았나요? 터미널이 아닌 팝업 창으로 묻지 않았나요?"
  RC=0
}

# 라이브러리 모드: 11-restore-kit-to-cluster.sh가 attach·잠금·정리(trap)를 재사용 (06-5 §3-1)
if [ "${KIT_LIB:-}" = 1 ]; then return 0; fi

case "${1:-}" in
  prompt-test) do_prompt_test ;;
  write) shift; do_write "$@" ;;
  verify) shift; do_verify "$@" ;;
  selftest) shift; do_selftest ;;
  *) MODE=usage; RC=0; sed -n '2,13p' "$0" ;;
esac
