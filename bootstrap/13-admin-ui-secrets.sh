#!/bin/bash
# 관리 화면(ArgoCD·Dozzle) 비밀값 (docs/08 §3-3, 결정 56). 관리자 맥에서 **사용자가** 실행.
#   init                                   Dozzle·viewer 비밀번호 생성 → ~/.infra-secrets/admin-ui.env(600) + Dozzle SealedSecret
#   set-viewer    --kubeconfig <파일>      ArgoCD viewer 비밀번호 설정(admin으로 로그인, API)
#   restore-admin --kubeconfig <파일>      (새 VM 전용) 새 ArgoCD admin 비밀번호를 argocd.env 값으로
#   restore-local <키트의 infra-secrets 폴더>  (맥도 잃었을 때) 키트에서 argocd.env·admin-ui.env 복사
#   clip dozzle|viewer|admin               비밀번호를 클립보드에만(30초 뒤 비움). 로그인 화면을 먼저 띄운 뒤 실행
#   test-dozzle   --kubeconfig <파일>      저장된 비밀번호로 Dozzle 로그인 시도(HTTP 숫자만)
#   test-viewer   --kubeconfig <파일>      viewer 권한 시험(권한 질의 + 없는 앱에만 쓰기 시도, 운영 변경 없음)
#   rotate dozzle|viewer [--kubeconfig <파일>]  새 비밀번호(dozzle: 봉인 파일만 갱신, viewer: 바로 설정)
#   check                                  누출 검사(개수만)
# 비밀번호·해시·토큰은 화면·명령 인자에 내지 않는다(파일 → 파이프). 임시 파일은 성공·실패 모두 삭제.
set +x
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
DIR="$HOME/.infra-secrets"
ENV="$DIR/admin-ui.env"
AENV="$DIR/argocd.env"
CERT=../infra-apps/sealed-secrets-cert.pem
OUT=platform/dozzle/sealed-users.yaml
DZ_USER=admin
TMPD=$(mktemp -d)
PF=""
cleanup() {
  if [ -n "$PF" ]; then kill "$PF" 2>/dev/null || true; wait "$PF" 2>/dev/null || true; fi
  rm -rf "$TMPD"
}
trap cleanup EXIT INT TERM
die() { echo "오류: $*" >&2; exit 1; }

# ---- 값 다루기 (값은 python이 파일에서 직접 읽고 파일로 씀) ----
genpw() { python3 -I -c 'import secrets; print(secrets.token_urlsafe(24))'; }
# setval KEY : 표준 입력 한 줄을 ENV의 KEY 값으로 저장
PY_SETVAL=$(cat <<'PY'
import os, sys
path, key = sys.argv[1], sys.argv[2]
val = sys.stdin.readline().rstrip("\n")
assert val and "\n" not in val
lines = []
if os.path.exists(path):
    lines = [l for l in open(path).read().splitlines() if not l.startswith(key + "=")]
lines.append(f"{key}={val}")
fd = os.open(path + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w") as f: f.write("\n".join(lines) + "\n")
os.replace(path + ".tmp", path)
PY
)
setval() { python3 -I -c "$PY_SETVAL" "$ENV" "$1"; }
# writeval FILE KEY OUT : FILE의 KEY 값을 OUT 파일(600)에 씀. KEY가 ADMIN이면 argocd.env에서 PASS가 들어간 키 하나
PY_WRITEVAL=$(cat <<'PY'
import os, sys
src, key, out = sys.argv[1:4]
kv = {}
for l in open(src).read().splitlines():
    if "=" in l and not l.lstrip().startswith("#"):
        k, v = l.split("=", 1); kv[k.strip()] = v.strip().strip('"').strip("'")
if key == "ADMIN":
    c = [k for k in kv if "PASS" in k.upper()]
    if len(c) != 1: sys.exit(f"argocd.env에서 비밀번호 키를 하나로 고르지 못함(후보 {len(c)}개)")
    key = c[0]
if not kv.get(key): sys.exit(f"{os.path.basename(src)}에 {key} 없음")
fd = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w") as f: f.write(kv[key])
PY
)
writeval() { python3 -I -c "$PY_WRITEVAL" "$1" "$2" "$3"; }

# ---- Dozzle users.yml 봉인 ----
seal_dozzle() {
  [ -f "$CERT" ] || die "공개 인증서 없음: $CERT"
  command -v htpasswd >/dev/null || die "htpasswd 없음"
  writeval "$ENV" DOZZLE_PASSWORD "$TMPD/dz"
  # bcrypt 해시: 비밀번호는 표준 입력으로, 출력 '사용자:해시' 중 해시만
  htpasswd -niB "$DZ_USER" < "$TMPD/dz" 2>/dev/null | head -1 | cut -d: -f2- | tr -d '\r\n' > "$TMPD/hash"
  grep -qE '^\$2[aby]\$' "$TMPD/hash" || die "bcrypt 해시 생성 실패"
  { printf 'users:\n  %s:\n    name: %s\n    password: "' "$DZ_USER" "$DZ_USER"; cat "$TMPD/hash"; printf '"\n'; } > "$TMPD/users.yml"
  kubectl --kubeconfig /dev/null create secret generic dozzle-users -n dozzle --from-file=users.yml="$TMPD/users.yml" \
      --dry-run=client -o yaml 2>/dev/null \
    | kubeseal --cert "$CERT" --scope strict -o yaml > "$TMPD/sealed.yaml"
  grep -q 'users.yml:' "$TMPD/sealed.yaml" || die "봉인 결과 확인 실패"
  if grep -qF -f "$TMPD/hash" "$TMPD/sealed.yaml" || grep -qF -f "$TMPD/dz" "$TMPD/sealed.yaml"; then die "봉인 파일에 평문이 남음"; fi
  mv "$TMPD/sealed.yaml" "$OUT"; chmod 644 "$OUT"
  echo "봉인: $OUT"
}

# ---- 대상 클러스터 확인 게이트 ----
KC=""
parse_kc() {
  while [ $# -gt 0 ]; do
    case "$1" in --kubeconfig) KC=${2:?파일}; shift ;; *) die "알 수 없는 인자: $1" ;; esac; shift
  done
  [ -n "$KC" ] || die "--kubeconfig <파일> 필수(운영 ~/.kube/u-server.yaml, 훈련·새 VM은 해당 파일)"
  [ -f "$KC" ] || die "kubeconfig 없음: $KC"
  local abs; abs=$(cd "$(dirname "$KC")" && pwd -P)/$(basename "$KC")
  [ "$abs" != "$(cd "$HOME/.kube" 2>/dev/null && pwd -P)/config" ] || die "에이전트 kubeconfig(~/.kube/config)는 쓰지 않음"
  K=(kubectl --kubeconfig "$KC")
  [ "$("${K[@]}" auth can-i '*' '*' 2>/dev/null)" = yes ] || die "관리자 kubeconfig가 아님"
  local node; node=$("${K[@]}" get nodes -o jsonpath='{.items[0].metadata.name}' 2>/dev/null) || die "클러스터 접속 실패"
  echo "대상: $("${K[@]}" config view --minify -o jsonpath='{.clusters[0].cluster.server}') (노드 $node, kubeconfig $KC)"
  local a; read -r -p "이 클러스터가 맞으면 yes: " a; [ "$a" = yes ] || die "취소"
}
start_pf() {
  local p
  for p in 18181 18182 18183 18184 18185; do lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1 || break; done
  "${K[@]}" -n argocd port-forward --address 127.0.0.1 svc/argocd-server "$p:80" > "$TMPD/pf.log" 2>&1 &
  PF=$!
  for _ in $(seq 1 30); do grep -q "Forwarding from" "$TMPD/pf.log" && break; kill -0 "$PF" 2>/dev/null || break; sleep 0.3; done
  grep -q "Forwarding from" "$TMPD/pf.log" || die "port-forward 실패"
  BASE="http://127.0.0.1:$p"
}
# api METHOD PATH [본문 파일] → HTTP 상태 숫자(본문은 $TMPD/resp, 화면 출력 없음)
api() {
  local args=(-sS -o "$TMPD/resp" -w '%{http_code}' -X "$1" --max-time 20 -H 'Content-Type: application/json')
  [ -f "$TMPD/auth" ] && args+=(-H "@$TMPD/auth")
  [ -n "${3:-}" ] && args+=(--data "@$3")
  curl "${args[@]}" "$BASE$2" 2>/dev/null || echo 000
}
# body_session USER PWFILE → $TMPD/body
body_session() { python3 -I -c 'import json,sys; print(json.dumps({"username": sys.argv[1], "password": open(sys.argv[2]).read()}))' "$1" "$2" > "$TMPD/body"; }
# body_password NAME CURFILE NEWFILE → $TMPD/body
body_password() { python3 -I -c 'import json,sys; print(json.dumps({"name": sys.argv[1], "currentPassword": open(sys.argv[2]).read(), "newPassword": open(sys.argv[3]).read()}))' "$1" "$2" "$3" > "$TMPD/body"; }
login() { # USER PWFILE
  rm -f "$TMPD/auth"; body_session "$1" "$2"
  local c; c=$(api POST /api/v1/session "$TMPD/body"); rm -f "$TMPD/body"
  [ "$c" = 200 ] || { rm -f "$TMPD/resp"; die "$1 로그인 실패(HTTP $c)"; }
  python3 -I -c 'import json,sys; t=json.load(open(sys.argv[1]))["token"]; open(sys.argv[2],"w").write("Authorization: Bearer "+t+"\n")' "$TMPD/resp" "$TMPD/auth"
  rm -f "$TMPD/resp"; echo "$1 로그인: HTTP $c"
}
logout() { [ -f "$TMPD/auth" ] || return 0; local c; c=$(api DELETE /api/v1/session); rm -f "$TMPD/auth" "$TMPD/resp"; echo "로그아웃: HTTP $c (토큰 파일 삭제)"; }
change_pw() { # NAME CURFILE NEWFILE
  body_password "$1" "$2" "$3"
  local c; c=$(api PUT /api/v1/account/password "$TMPD/body"); rm -f "$TMPD/body" "$TMPD/resp"
  [ "$c" = 200 ] || die "$1 비밀번호 변경 실패(HTTP $c)"
  echo "$1 비밀번호 변경: HTTP $c"
}
verify_login() { # USER PWFILE
  local saved=""; [ -f "$TMPD/auth" ] && mv "$TMPD/auth" "$TMPD/auth.keep" && saved=1
  login "$1" "$2"; logout
  [ -n "$saved" ] && mv "$TMPD/auth.keep" "$TMPD/auth"; return 0
}

need_env() { [ -f "$ENV" ] || die "$ENV 없음(먼저 init)"; }
need_aenv() { [ -f "$AENV" ] || die "$AENV 없음"; }

do_set_viewer() {
  need_env; need_aenv; start_pf
  writeval "$AENV" ADMIN "$TMPD/admin"; writeval "$ENV" ARGOCD_VIEWER_PASSWORD "$TMPD/viewer"
  login admin "$TMPD/admin"
  change_pw viewer "$TMPD/admin" "$TMPD/viewer"
  logout
  verify_login viewer "$TMPD/viewer"
  echo "완료: viewer 비밀번호 설정. Claude에게 'set-viewer 끝'이라고 알려 주세요."
}

cmd=${1:-}; shift || true
case "$cmd" in
  init)
    [ ! -f "$ENV" ] || die "$ENV 이미 있음(교체는 rotate)"
    mkdir -p "$DIR"; chmod 700 "$DIR"
    genpw | setval DOZZLE_PASSWORD
    genpw | setval ARGOCD_VIEWER_PASSWORD
    chmod 600 "$ENV"
    seal_dozzle
    echo "완료: $ENV (600) 생성, $OUT 봉인. Claude에게 'init 끝'이라고 알려 주세요. (나중에 복구 키트 갱신 필요)"
    echo "주의: Dozzle·viewer 비밀번호는 방금 만든 무작위 32자입니다(직접 정한 값이 아님). 로그인할 때 '$0 clip dozzle|viewer'로 붙여넣고 브라우저에 저장하세요."
    ;;
  set-viewer) parse_kc "$@"; do_set_viewer ;;
  restore-admin)
    parse_kc "$@"; need_aenv
    "${K[@]}" -n argocd get secret argocd-initial-admin-secret >/dev/null 2>&1 \
      || die "argocd-initial-admin-secret 없음 — 새로 설치한 클러스터에서만 사용(운영 클러스터 보호)"
    "${K[@]}" -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d > "$TMPD/init"
    [ -s "$TMPD/init" ] || die "초기 비밀번호 읽기 실패"
    writeval "$AENV" ADMIN "$TMPD/admin"
    start_pf
    login admin "$TMPD/init"
    change_pw admin "$TMPD/init" "$TMPD/admin"
    logout
    verify_login admin "$TMPD/admin"
    "${K[@]}" -n argocd delete secret argocd-initial-admin-secret >/dev/null && echo "초기 비밀번호 Secret 삭제"
    echo "완료: admin 비밀번호 복원. 다음은 set-viewer."
    ;;
  restore-local)
    SRC=${1:?키트 안 infra-secrets 폴더 경로}; [ -d "$SRC" ] || die "폴더 없음: $SRC"
    mkdir -p "$DIR"; chmod 700 "$DIR"
    for f in argocd.env admin-ui.env; do
      [ -f "$SRC/$f" ] || die "키트에 $f 없음"
      [ ! -e "$DIR/$f" ] || die "$DIR/$f 이미 있음(덮어쓰지 않음)"
      cp "$SRC/$f" "$DIR/$f"; chmod 600 "$DIR/$f"
      echo "복사: $f ($(stat -f '%Lp' "$DIR/$f"))"
    done
    ;;
  test-viewer)
    # viewer 권한 시험(docs/08 T2-b). 운영 앱은 바꾸지 않음: 권한 질의(can-i) + 존재하지 않는 앱에만 쓰기 시도
    parse_kc "$@"; need_env
    writeval "$ENV" ARGOCD_VIEWER_PASSWORD "$TMPD/viewer"
    start_pf
    login viewer "$TMPD/viewer"
    app=platform/svc-jblog
    for q in "applications/get/$app:yes" "logs/get/$app:기록" "applications/sync/$app:no" "applications/update/$app:no" \
             "applications/delete/$app:no" "applications/action/$app:no" "applications/override/$app:no" \
             "exec/create/$app:no" "projects/update/platform:no" "clusters/update/*:no" "accounts/update/*:no"; do
      path=${q%:*}; want=${q##*:}
      c=$(api GET "/api/v1/account/can-i/$path")
      v=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("value",""))' "$TMPD/resp" 2>/dev/null || echo "?")
      printf '  can-i %-40s = %-4s (기대 %s, HTTP %s)\n' "$path" "$v" "$want" "$c"
    done
    echo '{}' > "$TMPD/empty"
    c=$(api POST /api/v1/applications/viewer-test-does-not-exist/sync "$TMPD/empty"); echo "  없는 앱 sync 시도: HTTP $c (기대 403)"
    c=$(api DELETE /api/v1/applications/viewer-test-does-not-exist); echo "  없는 앱 삭제 시도: HTTP $c (기대 403)"
    c=$(api GET /api/v1/applications); n=$(python3 -I -c 'import json,sys; print(len(json.load(open(sys.argv[1])).get("items") or []))' "$TMPD/resp" 2>/dev/null || echo "?")
    echo "  앱 목록 조회: HTTP $c, 앱 ${n}개 (기대 200)"
    rm -f "$TMPD/resp"
    logout
    ;;
  test-dozzle)
    # 저장된 비밀번호로 Dozzle 로그인을 직접 시도(HTTP 숫자만). 화면 로그인이 안 될 때 원인 구분용
    parse_kc "$@"; need_env
    writeval "$ENV" DOZZLE_PASSWORD "$TMPD/dz"
    # ① 클러스터 Secret의 해시 ↔ 맥의 비밀번호 (값은 파일로만)
    "${K[@]}" -n dozzle get secret dozzle-users -o jsonpath='{.data.users\.yml}' | base64 -d > "$TMPD/users.yml"
    sed -n 's/^ *password: "\(.*\)"$/\1/p' "$TMPD/users.yml" | head -1 > "$TMPD/hash"
    { printf '%s:' "$DZ_USER"; cat "$TMPD/hash"; } > "$TMPD/htp"
    if htpasswd -vi "$TMPD/htp" "$DZ_USER" < "$TMPD/dz" >/dev/null 2>&1; then echo "① 클러스터 해시 ↔ 맥 비밀번호: 일치"; else echo "① 클러스터 해시 ↔ 맥 비밀번호: 불일치"; fi
    p=18190; while lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1; do p=$((p + 1)); done
    "${K[@]}" -n dozzle port-forward --address 127.0.0.1 deploy/dozzle "$p:8080" > "$TMPD/pf.log" 2>&1 &
    PF=$!
    for _ in $(seq 1 30); do grep -q "Forwarding from" "$TMPD/pf.log" && break; kill -0 "$PF" 2>/dev/null || break; sleep 0.3; done
    grep -q "Forwarding from" "$TMPD/pf.log" || die "port-forward 실패"
    c=$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 -X POST --data-urlencode "username=$DZ_USER" \
        --data-urlencode "password@$TMPD/dz" "http://127.0.0.1:$p/api/token" 2>/dev/null || echo 000)
    echo "② 저장된 비밀번호로 Dozzle 로그인: HTTP $c (200 = 비밀번호·봉인 정상, 401 = 불일치)"
    ;;
  clip)
    need_env
    case "${1:-}" in
      dozzle) writeval "$ENV" DOZZLE_PASSWORD "$TMPD/c" ;;
      viewer) writeval "$ENV" ARGOCD_VIEWER_PASSWORD "$TMPD/c" ;;
      admin)  need_aenv; writeval "$AENV" ADMIN "$TMPD/c" ;;
      *) die "clip dozzle|viewer|admin" ;;
    esac
    pbcopy < "$TMPD/c"
    nohup sh -c 'sleep 30; pbcopy < /dev/null' >/dev/null 2>&1 &
    echo "클립보드에 복사(30초 뒤 비움). 로그인 아이디: $( [ "$1" = dozzle ] && echo "$DZ_USER" || echo "$1" )"
    ;;
  rotate)
    need_env; what=${1:-}; shift || true
    case "$what" in
      dozzle) genpw | setval DOZZLE_PASSWORD; seal_dozzle
              echo "다음: Claude가 봉인 파일 커밋 → Secret 갱신 확인 → dozzle-users-rev +1 커밋(docs/08 §3-3-1). 복구 키트 갱신 필요" ;;
      viewer) parse_kc "$@"
              genpw | setval ARGOCD_VIEWER_PASSWORD; do_set_viewer; echo "복구 키트 갱신 필요" ;;
      *) die "rotate dozzle|viewer" ;;
    esac
    ;;
  check)
    need_env
    python3 -I -c '
import sys
for l in open(sys.argv[1]).read().splitlines():
    if "=" in l: print(l.split("=",1)[1])' "$ENV" > "$TMPD/pat"
    total=0
    cnt() { # 설명, 명령... (표준 출력에서 패턴 일치 줄 수)
      local d=$1; shift; local n rc
      set +e; n=$("$@" 2>/dev/null | grep -c -F -f "$TMPD/pat"); rc=$?; set -e
      [ "$rc" -le 1 ] || die "검사 오류: $d"
      echo "$d: $n"; total=$((total + n))
    }
    for r in . ../infra-apps; do
      [ -d "$r/.git" ] || continue
      cnt "git 기록 $(basename "$(cd "$r" && pwd)")" git -C "$r" log -p --all
      cnt "작업 폴더 $(basename "$(cd "$r" && pwd)")" sh -c "cd '$r' && git ls-files -co --exclude-standard -z | xargs -0 cat"
    done
    echo "합계: $total (0이어야 정상)"
    [ "$total" -eq 0 ]
    ;;
  *) sed -n '2,12p' "$0"; exit 2 ;;
esac
