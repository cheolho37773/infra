# P6: jblog 공개 계획 (v0.5, 2026-12-22) — Codex 1차 반려(필수 6) → v0.2 → 2차 반려(필수 5) → v0.3 → 3차 반려(필수 1) → v0.4 → **4차 승인**(§8). 구축 중 바뀐 점·추가한 점은 v0.5(§9-0). **진행: P6-0~P6-5 완료(2026-12-22 15:50 공개), P6-6 대기**

근거: docs/06 §3-4(Cloudflare 순서)·§6(P6 = T-J9~J11, 1주 관찰)·§7(T-J)·§10(롤백), docs/05(단계 6 외부 공개: §3 Cloudflare 설정, §6 시험, §9 되돌리기), docs/01 §12-0(실데이터 전 백업)·§13(감시)·결정 12(잠자기), [06-4](06-4-p5-backup.md)(백업 운영), [06-5](06-5-full-recovery-drill.md)(전체 복구 훈련 통과, 결정 46). 관리자 명령은 `kubectl --kubeconfig ~/.kube/u-server.yaml`(아래 `k`).

## 0. 목적과 범위

**jblog(`https://jblog.jsnspace.com`)를 인터넷에 공개하고, 관리자가 실제 글을 쓰기 시작한다.** 전제(백업 운영·전체 복구 훈련 통과)는 충족됐다.

| 포함 | 제외 |
|---|---|
| 합성 시험 데이터 정리(**DB 재초기화**, D4), Cloudflare 보안 규칙·route, 외부 시험(T-J4 Cloudflare 경유·T-J9·T-J10·T-J11), UptimeRobot, 첫 실제 글·업로드와 백업 반영 확인, 1주 관찰 | 기존 글 반입(D1: 없음), 서버 맥 잠자기 변경(D2: 유지), space-hub(P7 보류), `media.` 도메인(계속 보류), Cloudflare 유료 기능 |

**완료 기준**
1. 외부에서 `https://jblog.jsnspace.com/` 200, 글 페이지·`/uploads/…`·`/api` 정상, `http://` → `https://` 301.
2. `/internal/*` 외부 **403**(Cloudflare 규칙), 관리자 내부 시험(NGINX 직접) `GET /internal/posts/x` 404·`POST /internal/revalidate` 잘못된 비밀값 401 (T-J9).
3. `/admin` 비로그인 **307 → `/admin/login`**, `X-Robots-Tag`·`Cache-Control: no-store` (T-J10). GitHub 로그인 왕복(관리자 계정 성공), 관리자 외 계정 **302 → `/admin/login?error=not_allowed`·세션 쿠키 없음**(다른 계정이 없으면 "미검증" + jblog 단위 시험 근거로 기록), `/api` rate limit 429·Security Events 기록 (T-J11).
4. Cloudflare 경유에서 NGINX `$remote_addr` = 실제 공인 IP이고, NGINX가 backend로 보내는 `X-Forwarded-For`의 **마지막 값** = 그 IP라서 jblog `req.ip`(Express `trust proxy` = 1홉, XFF 마지막 값)도 실제 IP. 위조 `X-Forwarded-For`·`X-Real-IP`는 채택되지 않음, 위조 `CF-Connecting-IP`는 Cloudflare 403(1000) (T-J4 재확인, docs/05 §6-1 ⑥ 실측 기준).
5. 공개 시점 DB에 합성 데이터 없음(재초기화, D4). 첫 실제 글·업로드 1개가 다음 03:00 세트에 들어감: 그 세트 덤프를 임시 DB에 복원해 **해당 글·미디어 행이 운영과 같음**(md5 비교, 결과는 일치 여부만), `jblog-media` cryptcheck 0 differences.
6. UptimeRobot 모니터 동작·시험 알림 수신.
7. 1주 관찰: 오류 로그·재시작·자원(docs/01 §15 실측)·UptimeRobot 기록 이상 없음 또는 원인 기록. 백업은 P6-7 판정 규칙(성공 또는 잠자기로 확인된 누락)을 따르되, **완료 기준 5(첫 실데이터 세트 내용 검증)는 잠자기와 무관하게 반드시 성공**.

## 1. 사용자 결정 (2026-12-22)

| # | 결정 | 선택 | 이유·영향 |
|---|---|---|---|
| D1 | 실데이터 출처 | **반입 없음. 공개 후 관리자 화면에서 새로 작성** | 반입 도구·시험 불필요. 대신 합성 시험 데이터를 공개 전에 정리(§3 P6-1) |
| D2 | 서버 맥 잠자기(**결정 12 확정**) | **지금처럼 유지(멈춤 수용)** | 맥이 잠든 동안 jblog·heartbeat·백업이 멈춤 → 외부 접속 실패(Cloudflare 502/530). 개인 블로그라 수용. UptimeRobot·heartbeat 알림이 그때마다 올 수 있음 → 수용 |
| D3 | 외부 감시 | **UptimeRobot 무료**(docs/05 보류 해제) | 터널·Cloudflare·NGINX·앱 장애 감지. 사용자 가입·모니터 생성 |
| D4 | 합성 데이터 정리 | **DB 재초기화**(06-5 R8-4 절차: 복구 모드 → postgres 0 → 데이터 폴더 비움 → 차트 초기화 → 해제 → migration) | 관리자 로그인은 공개 주소로만 되므로 공개 전 화면 삭제 불가. 손 SQL 없이 흔적 0. 미디어 객체는 현재 0개(확인 후 진행, 있으면 중단·재검토) |
| D5 | 에이전트 DB 읽기(`jblog_read`) | **지금처럼 전체 허용(위험 수용)** | public 스키마 전 테이블 SELECT + 앞으로 만들 테이블 기본 권한(차트 `postgres.yaml`). 공개 후 읽히는 민감 컬럼: `users.github_id`·`github_login`, `login_audits.github_id`·`github_login`·`ip_hash`·`user_agent`, `refresh_tokens.token_hash`(SHA-256)·세션 정보, `post_likes.visitor_id`(익명 방문자 쿠키 UUID), `post_view_logs.visitor_hash`(IP+UA+일자 salt 해시), `post_drafts.title`·`content_md`·`seo_*`(미발행 초안). AI 제공자에게 갈 수 있음을 수용. 운용 규칙: 장애 분석에 필요할 때만 조회, 결과를 comms·이슈·로그·채팅에 옮기지 않음. 재검토: P7(space-hub) 또는 민감 테이블 추가 시 |

## 2. 현재 상태 (2026-12-22 확인)

| 항목 | 상태 |
|---|---|
| svc-jblog | `v0.1.5` Synced/Healthy, 비공개(route 없음), 합성 글 1개(`p4-alpha-…`) + P4 시험 흔적(세션·감사 기록 등 — 범위는 jblog 답변으로 확정). **구축 중: 공개 버전은 `v0.1.6`(robots.txt 추가, §9-0-1)** |
| 설정 | `GITHUB_CALLBACK_URL`·`NEXT_PUBLIC_SITE_URL` = `https://jblog.jsnspace.com…`, 관리자 GitHub ID(결정 49), Ingress host `jblog.jsnspace.com`, backend 경로 `/api`·`/uploads` |
| Cloudflare | 터널 `u-server` HEALTHY, route 없음(sample 공개 종료 뒤), 관리형 규칙·`api-rate-limit`(`/api` 10초 100회, zone 공유)·Always HTTPS·TLS 1.2·DNSSEC |
| 백업·복구 | 매일 03:00 백업 정상(06-4), 전체 복구 훈련 통과(06-5), 복구 키트 최신(12-20 이후 비밀값 변경 없음) |
| 감시 | heartbeat(30분)·디스크·백업 healthchecks, 배포 결과 메일(07) |

## 3. 절차

**(사)** 사용자, **(C)** Claude, **(j)** jblog 에이전트(comms). 단계마다 시각·판정 기록.

### P6-0. 준비 (comms, 공개 전)
1. (C) comms 요청 [A-28] → (j) 답변:
   ① **DB 재초기화(D4) 확인**: migration만으로 필요한 기본 데이터가 생기는지(`site_menus` 4행은 migration `20261209000000_site_menus`가 넣음), 앱 기동에 별도 seed·관리자 계정 사전 생성이 필요 없는지(관리자는 첫 GitHub 로그인 때 생성되는지), 재초기화 중 backend·frontend가 0이어도 되는지.
   ② 공개 준비 점검: `/robots.txt`는 **현재 미구현(404)** — 추가 여부(권장: 전체 허용 + `/admin` 제외 + sitemap 주소, 필수 아님, `/admin`은 이미 `X-Robots-Tag`), `sitemap.xml`·canonical·`feed.xml`이 `jblog.jsnspace.com` 기준인지, 관리자 외 GitHub 계정 거부 동작을 확인한 **단위 시험 이름**, 에러 페이지(`error.tsx`·`not-found`)에 내부 정보 없음.
   ③ 공개에 쓸 버전(현재 `v0.1.5` 또는 새 릴리스) — 새 릴리스면 P6-1 전에 태그 배포 완료·배포 메일 확인.
   ④ 실데이터 이후 규칙 재확인: D5(민감 테이블 목록 포함), `jblog_read` 조회 결과를 comms·이슈·로그에 옮기지 않음, 03:00 전후 배포 피하기.
2. (사) GitHub OAuth App(jblog용)의 **Authorization callback URL**이 `GITHUB_CALLBACK_URL`과 같은지 확인(GitHub → Settings → Developer settings → OAuth Apps). 값은 채팅에 적지 않고 "같음/다름"만.
3. (C) 공개 직전 점검: 앱 16개 Synced/Healthy, 최근 03:00 백업 Complete, `k -n svc-jblog` 재시작 0, Cloudflare 터널 HEALTHY(사용자 대시보드). **자원 기준**: 노드 메모리 available ≥ 2Gi, `/`·`/srv/*` 사용률 < 70%, svc-jblog quota 여유(requests 최대 1552Mi < 2Gi). 미달이면 중단·원인 기록.

### P6-1. 합성 데이터 정리 = DB 재초기화 (비공개 상태, D4)
합성 데이터는 지울 대상이라 별도 백업은 만들지 않는다(직전 03:00 세트에 남아 있음, 되돌릴 이유 없음). 06-5 R6·R8-4와 같은 절차.
1. (C) 전제: Garage `jblog-media` 객체 0(아니면 중단·재검토), 진행 중 jblog 배포·CI 없음, 03:00 백업과 겹치지 않는 시간.
2. (C) 커밋 ①: `tenants/jblog/application.yaml` `mode: recovery` + `syncPolicy: {}`(자동 동기화 끔) → push → **게이트**: 상위 `tenants` 앱이 커밋 ① 리비전으로 Synced, live `svc-jblog.spec.syncPolicy.automated` 없음, `svc-jblog` 진행 중 작업 없음 → svc-jblog 수동 sync → backend·frontend replicas 0 확인.
3. (C) `k -n svc-jblog scale sts jblog-postgres --replicas=0` → 파드 종료 확인(Git이 자동 동기화 해제를 선언하므로 tenants selfHeal도 되돌리지 않음).
4. (사) `! ssh -t u-server sudo find /srv/db/jblog -mindepth 1 -delete` → (C) 폴더 비었는지 확인(`2770 999:999` 유지).
5. (C) `scale --replicas=1` → 차트 초기화(역할 owner·app·read·backup, DB ACL·기본 권한) → 역할 기준표(06-4 §9-9)와 같음 확인.
6. (C) 커밋 ②: `mode: normal` + `automated` 복원 → **빈 DB에 전체 migration 적용**(06-5는 "복원 후 No pending" 경로였으므로 이 경로는 여기서 처음 실행 — migration Job 로그 확인) → backend·frontend Ready.
7. (C) 확인(행 수만 기록): `_prisma_migrations` 성공 행 수 = **배포 태그의 migration 디렉터리 수(`v0.1.5`: 8개)**이고 이름이 같음(`finished_at` 있음·`rolled_back_at` 없음), `site_menus` 4, 글·태그·카테고리·미디어·사용자·세션·감사·초안·조회 0(`job_states`는 앱 기동 후 생길 수 있음 — 값은 무시). 기능: `/api/health`·frontend `/healthz` 200.
7-2. (C) **백업 계정 확인(공개 전)**: 백업 CronJob과 같은 env의 임시 파드(backup ns, 06-5 R8 조회 파드 방식)에서 `jblog_backup`으로 TCP 접속·`pg_dump --schema-only` 성공(출력은 줄 수만). 수동 Job이 아니므로 suspend 커밋 없이 하는 읽기 확인이고, 실제 백업 Job은 P6-6의 03:00 세트로 확인.
8. 커밋 ①② 사이 1_infra push는 svc-jblog sync를 일으키지 않음(자동 동기화 꺼짐). 다른 서비스 영향 없음.

### P6-2. Cloudflare 보안 규칙·캐시 점검 (사용자 대시보드, route 전)
1. (사) Security → Security rules → Create rule(Custom): 이름 `jblog-internal-block`, 표현식 `(http.host eq "jblog.jsnspace.com" and starts_with(http.request.uri.path, "/internal"))` → Action **Block** → **Deploy**.
2. (C) 규칙 목록·표현식 확인(사용자 화면 캡처 또는 설명). `api-rate-limit` 그대로.
3. 무료 플랜 사용자 정의 규칙 개수 한도 안인지 확인(현재 0개 → 1개).
4. (사) Caching → Cache Rules·Configuration 확인: **사용자 캐시 규칙 없음**(관리자·인증·API를 강제 캐시하는 규칙 없음), 기본 캐시 동작(Cloudflare는 HTML·API를 기본 캐시하지 않고, 정적 확장자·`Cache-Control: public` 응답만). SSL/TLS → Edge Certificates의 **HSTS 설정 상태**를 기록(켜지 않음이 현재 기준이면 그대로 수용, 결정 기록).

### P6-3. route 추가 = 공개 시작
0. (C) 전제: jblog `v0.1.6` 배포 보고(comms) + 관리자 확인(이미지 digest·파드·migration Job) + 배포 메일(§9-0-1).
1. (사) Zero Trust → Networks → Tunnels → `u-server` → **Routes** 탭 → Add route → **Published application**: `jblog.jsnspace.com` → `http://nginx-ingress-controller.ingress.svc.cluster.local:80`(추가 설정 기본값). 2026-12 대시보드는 탭이 `Overview`·`Routes`·`Live logs`뿐(옛 이름 Published application routes·Public Hostname, §9-0-2).
2. (C) `dig jblog.jsnspace.com` → Cloudflare IP, `https://jblog.jsnspace.com/` 200.

### P6-4. 외부 시험 (공개 직후, 실패하면 §5 즉시 비공개)
**시험 공통(v0.5 추가, §9-0-3)**
- port-forward 전에 `lsof -nP -iTCP:<포트> -sTCP:LISTEN`으로 로컬 포트가 비었는지 확인한다(에이전트가 남긴 port-forward가 같은 포트를 잡고 있으면 NGINX가 아닌 다른 서비스를 시험하게 됨). NGINX 시험은 `28080` 사용.
- NGINX 로그를 라벨 셀렉터(`-l`)로 볼 때는 `--tail=-1`을 붙인다(기본 10줄이라 개수 판정이 틀어짐).
- 로그를 화면에 낼 때는 IP를 가린다(`sed`로 치환). 관리자 공인 IP는 변수로만 다룬다.
- E8의 관리자 공인 IP는 외부 IP 조회 서비스를 쓰지 않고, 표식 UA를 붙인 요청 1회를 보내 NGINX 로그의 `$remote_addr`(real_ip 적용 값)에서 변수로 얻는다(scratchpad `e8.sh`). DB 조회는 `psql -f -`(stdin)로 해시를 넘겨 명령 인자에 남기지 않는다.
- docs/05 ④ NXDOMAIN은 **권한 NS**(`dig @<zone NS>`)로 판정한다. 1.1.1.1 경유는 Cloudflare DNSSEC 최소 응답 때문에 `NOERROR`(답 없음)로 보일 수 있다.

| # | 시험 | 기대 |
|---|---|---|
| E1 | `curl -sI` + `curl -s`(GET) `https://jblog.jsnspace.com/`·`/api/health`·없는 경로(`/no-such-page`, `/api/no-such`) | 200 / 존재하지 않는 경로는 앱 404, **헤더와 오류 본문 모두** `nginx/<버전>`·스택 추적·내부 주소 없음 |
| E2 | `http://` | 301 → `https://` |
| E3 (T-J9) | 외부 `GET /internal/posts/x`·`POST /internal/revalidate` | **403**(Cloudflare 차단 페이지), Security Events에 `jblog-internal-block` 기록 |
| E4 (T-J9 내부) | 관리자 맥 → NGINX 직접(port-forward, Host 헤더 `jblog.jsnspace.com`): frontend `GET /internal/posts/x`, `POST /internal/revalidate`(잘못된 비밀값) | 404 / 401 (WAF가 없어도 앱이 막음) |
| E5 (T-J10) | `/admin` 비로그인 | **307 → `/admin/login`**, `X-Robots-Tag: noindex…`, `Cache-Control: no-store` |
| E6 (T-J11) | (사) 브라우저에서 GitHub 로그인 왕복 → 관리자 화면, 로그인 상태에서 `/admin`·`/api/admin/*` 응답 `no-store` / 관리자 외 GitHub 계정 | 성공 / **302 → `/admin/login?error=not_allowed`, 세션 쿠키 발급 없음, `/api/admin/*` 401**. 다른 계정이 없으면 "미검증" + jblog 단위 시험 이름(P6-0 ②)으로 기록 |
| E7 (T-J11) | `/api/health`에 초당 15~20회 40초 | 일정 시간 뒤 429, 그동안 `/`(프론트엔드) 200, 중단 후 회복. **Cloudflare Security Events에 `api-rate-limit` 기록**(앱 429가 아님을 구분) |
| E8 (T-J4) | 헤더별로 따로: ⓐ 일반 ⓑ `X-Forwarded-For: 1.2.3.4` ⓒ `X-Real-IP: 1.2.3.4` ⓓ `CF-Connecting-IP: 1.2.3.4` ⓔ `X-Forwarded-Proto: https`·`X-Forwarded-Host: evil.example`. **앱 `req.ip` 실측**: jblog는 로그인 콜백 실패도 `login_audits`에 `ip_hash = sha256(req.ip)`(소금 없음, `login-audit.ts` `hashClientIp`)로 남김 → ⓐⓑⓒ 각각 `GET /api/auth/github/callback?code=x&state=y`(state 쿠키 없음 → `?error=failed`, GitHub 통신 없음, 로그인 제한 10회/분 안) 1회 → 각 요청이 `302 Location: /admin/login?error=failed`인지 확인(429면 1분 기다려 그 요청만 다시) → 관리자가 운영 DB에서 **시험 시작~끝 시각 구간·`result = 'ERROR'`** 조건으로 `ip_hash = sha256(<관리자 공인 IP>)` 행 수(시험 전 대비 +3 기대, E6 로그인 기록이 있으므로 전체 행 수가 아니라 차이로 판정)와 `ip_hash = sha256('1.2.3.4')` 행 수(0 기대)만 조회. 공인 IP는 관리자 맥에서만 해시 계산에 쓰고 문서·채팅에 적지 않음. 보조 관측: NGINX 접근 로그 `$remote_addr`, 실행 중 설정(`nginx -T`: `real_ip_header CF-Connecting-IP`·`X-Forwarded-For $proxy_add_x_forwarded_for`), `trust proxy` 1홉. 남는 시험 행(ERROR 3행)은 보안 화면에 보이므로 시각을 기록 | ⓐⓑⓒ 실제 IP 해시 행 +3, `1.2.3.4` 해시 행 0 → `req.ip` = 실제 공인 IP, 위조값 미채택(일치 여부만 기록) / ⓓ **Cloudflare 403(1000)**, 앱 기록 없음(행 수 변화 없음으로 확인) / ⓔ NGINX가 `X-Forwarded-Host` 덮어씀, `X-Forwarded-Proto`는 `http`(앱은 `CF-Visitor` 기준, docs/05 §6-1 ⑥) |
| E9 | 업로드 상한: `/api/admin/media`(또는 `/api`)에 13MiB POST | **413**, NGINX 접근 로그에 413(앱 로그에 없음) — jblog Ingress `client-max-body-size 12m` |
| E10 | 응답 헤더를 경로별로 기록: ⓐ HSTS — Cloudflare 설정(P6-2-4)과 별개로 backend(Helmet)가 붙이는 `/api/*` 응답과 frontend 응답을 각각 기록(일치 요구 없음, 실제 값을 결정 기록) ⓑ `GET /api/admin/posts` 비로그인 → 401 + `no-store`(로그인 상태는 E6) ⓒ `cf-cache-status`: HTML·`/api` = `DYNAMIC`(또는 없음) ⓓ `/uploads/…` immutable은 **객체가 생긴 뒤 P6-6-2에서** | 기록한 값이 기대(ⓑⓒ)와 다르면 비공개 후 원인 확인 |

**docs/05 §6 시험 대응표** (재사용 조건: 해당 설정이 그 뒤로 바뀌지 않았음 — git 기록 `platform/cloudflared`·`platform/netpol`·`platform/nginx-ingress`·`tenants/*/networkpolicy.yaml` 변경 내역을 P6-0에서 확인. tenants 정책은 P5 백업 peer 추가(06-4)가 있었고 06-5 R10-3에서 재확인됨)

| docs/05 | 이번 처리 | 근거 |
|---|---|---|
| ① 200·버전 없음 | 재시험 E1(GET 본문 포함) | 새 호스트 |
| ② 301 | 재시험 E2 | 새 호스트 |
| ③ NetworkPolicy 46개 | **재사용** + 06-5 R10-3(훈련 VM에서 핵심 4개 재확인) | 정책 파일 변경 없음(git) |
| ④ 미등록 호스트 NXDOMAIN | 재시험(`nothere.jsnspace.com`) | 1분 |
| ④-2 터널 catch-all | **재사용** | 터널 설정 변경 없음 |
| ⑤ NGINX 기본 404 | 재시험: `curl -H 'Host: unknown.jsnspace.com'`을 관리자 맥 → NGINX port-forward로 | 새 route 추가 없이 확인 |
| ⑥ IP·헤더 | 재시험 E8 | 새 앱 |
| ⑦ 업로드 413 | 재시험 E9(12MiB 한도) | 서비스별 한도 |
| ⑧ rate limit | 재시험 E7 | 새 호스트 |
| ⑨ 서버 노출 | 재시험(NodePort·hostPort·LoadBalancer 없음, `ss`로 호스트 리슨 포트 = 기존) | 1분 |
| ⑩ 재연결 | **재사용** + 06-5 R10-5(재부팅 복귀) | cloudflared 변경 없음 |
| ⑩-2 단절 복구 | **재사용** | 정책·cloudflared 변경 없음 |
| ⑪ 토큰 미노출 | 재시험(`grep -c`: git 기록·cloudflared 로그) | 값은 보지 않음 |

### P6-5. UptimeRobot (D3)
1. (사) uptimerobot.com 무료 가입(2FA 권장) → 모니터 2개: ① HTTP(s) `jblog` `https://jblog.jsnspace.com/` 5분 ② HTTP(s) `jblog-api` `https://jblog.jsnspace.com/api/health` 5분(`/api` rate limit 카운터에 5분 1회 추가 — 무시 가능). 알림 = 가입 메일.
2. (사) 시험 알림: 모니터 ①을 잠시 `https://jblog.jsnspace.com/uptimerobot-test`(404)로 바꿔 Down 메일 수신 → 원복 → Up 메일. (C) NGINX 로그에서 UptimeRobot UA 요청(`/uptimerobot-test` 404·`/` 200)으로 교차 확인.
3. 잠자기(D2)로 인한 Down 알림은 수용. 알림이 너무 잦으면 1주 관찰 뒤 조정(모니터 간격·알림 조건, 결정 12 재검토).
4. Bot Fight Mode는 계속 끔(docs/05 §3-2, UptimeRobot 차단 방지).

### P6-6. 첫 실제 글 (사용자)
1. (사) 관리자 화면에서 첫 글 작성·발행, 이미지 1개 업로드.
2. (C) 확인: 외부에서 글 페이지·이미지(`/uploads/…` 200, `Cache-Control: public, max-age=31536000, immutable` = E10ⓓ), Garage 객체 +1, 오류 로그 0. 내용은 기록하지 않음(행 수·객체 수만).
2-2. (사) **첫 글·그 이미지·사용처는 다음 날 백업 내용 확인(3)이 끝날 때까지 수정·삭제하지 않음**(다른 새 글은 써도 됨).
3. (C) 다음 03:00 백업 확인(내용까지): ① 세트 COMPLETE·healthchecks 성공 ② 덤프 스트림 sha256 = `backup-set.json` ③ 그 덤프를 로컬 docker 임시 **postgres 18.7**(운영과 같은 버전)에 복원 — 초기화는 06-5 R0-3 계약(현재 차트가 렌더한 `10-roles.sh`로 역할·DB ACL 생성, 가짜 비밀번호) 위에 `postgres` 연결 `pg_restore --exit-on-error --single-transaction`, **rc 0이 비교의 전제**. 덤프는 파이프로만 흘리고, 임시 DB 데이터 경로는 **tmpfs**(`--tmpfs /var/lib/postgresql`)로 디스크에 남기지 않으며 비교 후 컨테이너 삭제 ④ 첫 글의 `posts`·`media`·`media_usages` 행 md5 = 운영 ⑤ `rclone cryptcheck garage:jblog-media r2crypt:media/current/jblog-media` 0 differences이고 그 이미지 객체 키가 양쪽 목록에 있음. 결과는 일치 여부만 기록. 2-2를 지키지 못해 행이 바뀌었으면 **다음 세트로 같은 비교를 다시**(통과할 때까지 완료 기준 5 보류).

### P6-7. 1주 관찰 (공개일 + 7일)
- (C) 매일(사용자가 물어볼 때 또는 하루 1회): 앱 상태, jblog 재시작·오류 로그(`level>=50`), 백업 Job·세트, heartbeat, 자원(`kubectl top`, 노드 메모리), 배포 메일 이상 여부. (사) UptimeRobot 기록·알림.
- 7일 뒤: docs/01 §15 자원 실측 갱신, 결정 12 재검토 여부 기록, P6 완료.
- **판정 규칙**: 하루 단위로 ① 03:00 백업 성공 또는 ② 실패·누락 원인이 맥 잠자기(D2)로 확인됨(healthchecks·UptimeRobot 기록 시각)이면 정상. 원인 미상 실패가 있으면 원인을 찾을 때까지 P6 완료 보류. 기록 담당 = Claude(06-6 §9에 날짜별 한 줄), 사용자는 UptimeRobot·메일 알림을 알려 줌.

## 4. 공개 후 운영 규칙 (추가)
- **공개 중인 서비스에 `kubectl scale`로 롤백하지 않는다**(CLAUDE.md). 먼저 route 삭제로 비공개 → 조치.
- `jblog_read` 조회 결과(실데이터)를 comms·이슈·로그·채팅에 옮기지 않는다. 관리자(Claude)도 운영 DB 조회는 행 수·구조만.
- 배포는 기존 태그 경로(`v0.1.6`부터), 03:00 전후 피함, 배포 결과 메일로 확인.
- 실데이터 이후 DB를 바꾸는 관리자 작업(SQL)은 **직전 수동 백업** 후에만.
- (v0.5 추가) 응답 헤더 후속: frontend `X-Powered-By: Next.js`(버전 없음) → jblog에 `poweredByHeader: false` 제안(다음 릴리스, 필수 아님). HSTS는 backend `/api/*`만(`max-age=31536000; includeSubDomains`), frontend 응답에는 없음 — Cloudflare HSTS는 켜지 않는 결정 유지(P6-2), 필요해지면 별도 결정(§9-0-4).
- (v0.5 추가) `login_audits`의 공개 시험 흔적 = ERROR 3행(2026-12-22 06:54Z, E8). jblog 보안 화면에서 보이면 이것으로 안다.

## 5. 중단·되돌리기

| 상황 | 조치 |
|---|---|
| 외부 시험 실패·보안 문제(E3·E4·E5·E8 등) | **즉시 route 삭제(비공개)** → 원인 조치 → P6-3부터 다시 |
| 앱 장애(공개 중) | route 삭제 → infra-apps 롤백 PR(이전 버전) 또는 조치 → 확인 후 route 복원 |
| DB 재초기화 실패(P6-1) | 비공개 상태라 서비스 영향 없음. 같은 절차를 처음부터 다시(06-5 R8-4). 합성 데이터가 필요하면 직전 03:00 세트로 복원(docs/01 §12-4) |
| 실데이터 이후 데이터 사고 | ① route 삭제(비공개) ② 복구 모드 커밋(backend·frontend 0 → 쓰기·예약 작업 정지) ③ **현재 상태 보존**: 파괴적 초기화 전에 `platform/backup/cronjob.yaml` suspend true 커밋 → 반영·Active 0 확인 → 수동 백업 Job 1회(`HC_MODE=drill`) 완료 → **복원이 끝날 때까지 suspend 유지**(⑦에서 해제)로 사고 시점 DB·미디어를 별도 세트로 남김(DB가 덤프 불가면 실패를 기록하고 사용자와 결정, `/srv/db/jblog`는 지우지 않고 보존 방법 결정) ④ 복원 세트를 **명시적으로** 고름(③ 세트가 최신이므로 "최신" 자동 선택 금지) — 복원 시점·잃는 범위(그 세트 이후 작성분)를 사용자에게 확인 ⑤ docs/01 §12-4로 DB 복원, 미디어는 §12-2대로 `media/current` + 세트 날짜 D **당일 포함** D 이후 `media/history` ⑥ DB의 미디어 참조 ↔ 객체 존재 확인, 적용한 세트·손실 범위 기록 ⑦ 해제 커밋(서비스 `normal`·자동 동기화) → 확인 → 백업 suspend false 커밋 → route 복원 |
| 잠자기 중 접속 불가 | 수용(D2). 맥을 깨우면 자동 복귀(06-5 재부팅 확인과 같은 경로) |
| Cloudflare 규칙 오작동(차단 실패·과차단) | **먼저 route 삭제(비공개)** → 원본 접근이 끊겼는지 확인(`https://jblog.jsnspace.com` 404/530) → 규칙 수정·Deploy·확인 → route 복원. 이미 캐시된 `/uploads` 객체는 필요 시 Cloudflare Purge(별도) |

## 6. 위험과 수용

| 위험 | 대응 / 수용 |
|---|---|
| 잠자기 중 서비스 중단(D2) | 수용. UptimeRobot·heartbeat로 기록 |
| rate limit을 zone 전체가 공유 | 수용(docs/05). 로그인·업로드 경로 남용이 보이면 규칙 경로 조정 |
| backend 인터넷 443(U4) | 기존 수용(SSRF 방어 아님) |
| 에이전트의 운영 DB 읽기(`jblog_read`) | **D5로 수용**(민감 테이블 목록·운용 규칙 §1). 재검토 시점 = P7 또는 민감 테이블 추가 |
| robots.txt 없음 | **해소**: jblog `v0.1.6`에서 추가(`Disallow: /admin`, sitemap 주소 포함, §9-0-1) |
| 프레임워크 노출(`X-Powered-By: Next.js`) | 수용(버전 없음). jblog 다음 릴리스에서 끄기 제안(§4) |
| frontend 응답에 HSTS 없음 | 수용(Always HTTPS 301로 http 접속은 넘어감, 첫 접속 http 구간만 남음). Cloudflare HSTS는 되돌리기 어려워 켜지 않음(P6-2) |
| 미디어 Cloudflare 캐시 잔존 | 수용(docs/06 §3-3), 필요 시 purge |
| 공개 후 첫 배포 실패 | 기존 migration 실패 절차(docs/06 §2-3), 배포 메일로 감지 |

## 7. Codex 검수 요청 항목
1. P6-1 합성 데이터 정리의 순서(로그인 가능 시점·백업 시점)와 방법의 안전성.
2. 외부 시험 E1~E10이 docs/06 T-J4·T-J9~J11과 docs/05 §6 기준을 빠짐없이 덮는지.
3. D2(잠자기 유지)와 UptimeRobot 조합의 운영상 문제.
4. 되돌리기(§5)와 공개 후 규칙(§4)의 충분성, `jblog_read` 민감 테이블 위험 처리.

## 8. Codex 1차 반영표 (반려 → v0.2)
| # | 지적 | 반영 |
|---|---|---|
| 1 | 정리가 공개 뒤로 밀릴 수 있음, 글 삭제가 미디어를 지우지 않음 | **D4 DB 재초기화**(공개 전 확정, 미디어 0 확인을 전제로) — P6-1 전면 교체 |
| 2 | E8 기대값이 docs/05 실측과 다름 | 헤더별 분리, `CF-Connecting-IP` 위조 = Cloudflare 403, 판정 = "위조값 미채택", `X-Forwarded-Proto/Host`·NGINX 로그 대조 |
| 3 | docs/05 §6 누락·재사용 근거 | 대응표 추가(재시험/재사용·근거), E1 GET 본문, E7 Security Events, E9 413(12MiB) |
| 4 | 관리자 외 로그인 기대값 | 302 `?error=not_allowed`·쿠키 없음·API 401, `/admin` 307, 미검증 시 처리 |
| 5 | 첫 백업 내용 증명·복원 참조 | 임시 DB 복원 후 md5 비교 + cryptcheck, docs/01 §12-4로 정정, 실데이터 이후 복원 절차 |
| 6 | `jblog_read` 위험을 공개 전에 결정 | **D5 위험 수용**(민감 테이블·컬럼 목록, 운용 규칙, 재검토 시점) |
| 권장 | 캐시·HSTS·robots·즉시 비공개·자원·관찰 | P6-2-4, E10, P6-0 ②(robots 미구현), §5 route 먼저, P6-0-3 자원 기준, P6-7 판정 규칙 |

### 8-2. Codex 2차 반영표 (반려 → v0.3)
| # | 지적 | 반영 |
|---|---|---|
| 1 | migration 수는 `v0.1.5` 기준 8개(운영 9행은 P4b 롤백 이력) | P6-1-7을 "배포 태그 migration 디렉터리 수·이름 = 성공 행"으로 |
| 2 | 앱은 `trust proxy` 1홉으로 XFF 마지막 값을 `req.ip`로 씀, 앱 로그는 `req.ip` 증거 아님 | 완료 기준 4·E8을 NGINX 로그 → `nginx -T` 전달 헤더 → `trust proxy` 3단 관측으로 |
| 3 | E10: HSTS는 Helmet도 붙임, `/uploads`는 P6-4에 객체 없음, `/api/admin` 경로 고정 | E10 경로별 분리, `GET /api/admin/posts`, `/uploads`는 P6-6-2 |
| 4 | 첫 백업 비교의 "바뀌었으면 개수만" 분기 | 제거, 첫 글·이미지 동결(P6-6-2-2), sha256·tmpfs·객체 키, 실패 시 다음 세트 |
| 5 | 사고 복원 전 현재 상태 보존·날짜 경계 | §5 사고 행을 7단계로(보존 세트, 명시적 세트 선택, D 당일 포함) |
| 권장 | 재초기화 게이트·백업 계정 접속·빈 DB migration 구분·D5 컬럼명·tenant 정책·완료 기준 7 | P6-1-2 게이트, P6-1-7-2, P6-1-6, D5, 대응표 조건, 완료 기준 7 |

### 8-3. Codex 3차 반영표 (반려 → v0.4)
| # | 지적 | 반영 |
|---|---|---|
| 1 | E8이 앱의 실제 `req.ip`를 관측하지 않음(설정 추론) | `login_audits.ip_hash = sha256(req.ip)`를 이용한 실측: 콜백 실패 요청 → 실제 IP 해시 행 +3·위조 IP 해시 행 0 (값 비기록) |
| 권장 | 임시 postgres 버전·초기화 계약, 사고 복원 중 suspend 시점 | P6-6-3 ③ 18.7·R0-3 계약·rc 0 전제, §5 ③·⑦ suspend 순서 |
- **Codex 4차 승인**(필수 0). 권장 1(E8 집계를 시험 구간·`ERROR`·전후 차이로, 302 Location 확인·429 재시험) 반영.

## 9. 진행 기록

### 9-0. 구축 중 변경·추가 (v0.5, 2026-12-22)

계획(v0.4 승인본)과 실제 진행이 달라진 점. 보안 기준·완료 기준은 바뀌지 않았다.

| # | 구분 | 계획(v0.4) | 실제 / 반영 |
|---|---|---|---|
| 9-0-1 | 변경 | 공개 버전 = P6-0 ③ 답변에 따름 | jblog 답변([jblog-24])으로 **`v0.1.6`**(robots.txt만 추가, migration·API 변경 없음)을 배포한 뒤 공개. jblog 요청 "배포 보고 전 공개 금지"에 따라 P6-3 전제에 배포 보고·관리자 확인 추가(P6-3 0번). 재초기화(05:01Z) 뒤 frontend 새 파드(06:23Z) 조건도 이 배포로 충족 |
| 9-0-2 | 변경 | 대시보드: Tunnels → `u-server` → Published application routes → Add | 2026-12 대시보드는 **Routes 탭 → Add route → Published application**(P6-3 1번 갱신) |
| 9-0-3 | 추가 | — | 시험 공통 규칙(P6-4 앞): 로컬 포트 점유 확인(에이전트 port-forward 18080과 충돌한 사례), NGINX 로그 `--tail=-1`, 로그 IP 가림, E8 공인 IP 획득 방법(외부 서비스 미사용), NXDOMAIN은 권한 NS로 판정 |
| 9-0-4 | 추가 | E10ⓐ "실제 값을 기록" | 실측: backend `/api/*` HSTS `max-age=31536000; includeSubDomains`, frontend 없음, `/robots.txt`는 Cloudflare 캐시 대상(`cf-cache-status: MISS`, `public, max-age=14400`, 문제 없음). frontend `X-Powered-By: Next.js` 발견 → §4·§6에 후속·수용 추가 |
| 9-0-5 | 추가 | E6 결과 확인 | 사용자 확인에 더해 DB 행 수로 교차 확인(`login_audits` 결과별 수, `users`·`refresh_tokens` 수 — 내용 비조회) |
| 9-0-6 | 추가 | P6-5 시험 경로 미지정 | `/uptimerobot-test`(404)로 Down 유도, NGINX 로그로 교차 확인 |

### 9-1. 날짜별 기록
- 2026-12-22: 06-5 완료 후 사용자 "다음 진행" → P6 계획 착수. 사용자 결정 D1(반입 없음)·D2(잠자기 유지, 결정 12 확정)·D3(UptimeRobot). v0.1 → Codex 1차 반려(필수 6) → 사용자 결정 D4(DB 재초기화)·D5(`jblog_read` 전체 허용 수용) → v0.2 → 2차 반려(필수 5) → v0.3 → 3차 반려(필수 1) → v0.4 → **4차 승인**. 구축 지시 대기.
- 2026-12-22 **구축 지시 → P6-0**: 공개 직전 점검(앱 16개 정상, 10:02 백업 성공, 노드 available 8Gi·디스크 ≤21%·jblog quota 여유, jblog-media 객체 0, 12-10 이후 관련 정책 변경은 P5 tenants 백업 peer뿐 — 06-5 R10-3 재확인). comms [A-28] → jblog [jblog-24]: 재초기화 가능(migration 8개로 충분, 관리자 계정은 첫 로그인 때 upsert, 순서 migration → backend → frontend·frontend 새 파드), robots.txt 추가해 **`v0.1.6`으로 공개**(배포 보고 전 공개 금지), sitemap·canonical·feed = `https://jblog.jsnspace.com`, 관리자 외 로그인 거부 시험 = `backend/test/auth-login.int-spec.ts` "허용되지 않은 ID (규약 6)" 282·293·307·466줄, 에러 페이지 내부 정보 없음, D5 규칙 확인. 사용자: GitHub OAuth 콜백 URL = `GITHUB_CALLBACK_URL` **같음**.
- 2026-12-22 **P6-1 DB 재초기화 완료**: 커밋 ①(`8b57f65`, recovery·자동 동기화 끔) → 게이트(tenants 반영, automated 없음, 작업 없음) → 수동 sync(backend·frontend 0) → postgres 0(20초 뒤에도 0 유지) → 사용자 `find /srv/db/jblog -mindepth 1 -delete` → postgres 1, **새 initdb**(`init process complete`), 역할·DB ACL·기본 권한·스키마 = 기준표 → 커밋 ②(`070613f`) → **빈 DB에 migration 8개 적용**(이름 = `v0.1.5` 태그, 성공 8·전체 8) → backend·frontend 새 파드 Ready(14:08). 행 수: posts·users·login_audits·refresh_tokens·media·post_drafts·revalidate_events 0, site_menus 4. health 200·healthz 200·오류 로그 0. 백업 계정: dump 컨테이너와 같은 env 임시 파드에서 `jblog_backup` TCP 접속·`pg_dump --schema-only` 성공(1,472줄).
- 2026-12-22 **P6-2 완료**(사용자 대시보드): Custom rule `jblog-internal-block` = `(http.host eq "jblog.jsnspace.com" and starts_with(http.request.uri.path, "/internal"))` → Block, **Deploy**. Cache Rules 없음. Cloudflare HSTS **꺼짐**(Enable 버튼 상태) → 그대로 둠(결정: Cloudflare 쪽 HSTS는 켜지 않음, 응답 HSTS는 backend Helmet 값을 E10에서 경로별로 기록). route는 jblog `v0.1.6` 배포 보고 뒤.
- 2026-12-22 **jblog `v0.1.6` 배포 확인**(P6-3 전제): comms [jblog-25] 검토 — robots.txt만 추가(migration·API 변경 없음), 태그 15:02 KST, infra-apps `917edfa`. 관리자 확인: svc-jblog Synced/Healthy, backend·frontend 이미지 `v0.1.6@sha256:91eef8d4…`·`d8d59f91…` = 보고, 파드 각 1개 06:23Z 생성(재초기화 05:01Z 뒤 → frontend 새 파드 조건 충족)·재시작 0, migrate Job Complete(대기 migration 없음).
- 2026-12-22 **P6-3 공개 시작**(15:50경, 사용자): 대시보드 메뉴가 터널 → `u-server` → **Routes** 탭 → Add route → Published application으로 바뀜. `dig` → Cloudflare IP 2개, `/` 200, cloudflared 로그에 `jblog.jsnspace.com` 반영.
- 2026-12-22 **P6-4 자동 시험(15:51~15:55 KST)**: 모두 기대대로.
  - E1: `/` 200·`/api/health` 200·`/no-such-page` 404(Next)·`/api/no-such` 404, 헤더 `server: cloudflare`, 본문에 `nginx/`·스택·내부 주소 0. 참고: frontend가 `X-Powered-By: Next.js`를 붙임(버전 없음, jblog에 끄기 제안).
  - E2: http → 301 `https://jblog.jsnspace.com/`.
  - E3: `GET /internal/posts/x`·`POST /internal/revalidate` 403.
  - E4(NGINX port-forward, Host 지정): 404 / 401. **주의**: 처음엔 로컬 18080이 jblog 에이전트의 frontend port-forward(15:24 시작, 남아 있음)라 NGINX가 아니었음 → 28080으로 다시 시험. 포트 점유를 먼저 확인할 것.
  - E5: `/admin` 307 → `/admin/login?next=%2Fadmin`, `x-robots-tag: noindex, nofollow`, `cache-control: no-store`. `/admin/login`도 같은 두 헤더.
  - E7: `/api/health` 약 18회/초 40초 → 7초째부터 429, 200 321·429 273, 그동안 `/` 200 9/9, 끝나자 200. NGINX 429 0·앱 429 0(429는 모두 Cloudflare). NGINX 로그 셀렉터 조회는 `--tail=-1` 필수(기본 10줄).
  - E8: 콜백 ⓐⓑⓒ 모두 302 `?error=failed`, 구간(06:54:18Z~06:54:25Z) ERROR: 실제 IP 해시 +3·`1.2.3.4` 해시 0·구간 전체 3 → `req.ip` = 실제 공인 IP(일치), 위조값 미채택. 공인 IP는 NGINX 표식 요청 로그에서 변수로만 얻음(비기록). ⓓ `CF-Connecting-IP` 위조 → 403 `error code: 1000`. ⓔ `nginx -T`: `real_ip_header CF-Connecting-IP`, `set_real_ip_from 10.42.0.0/16`, `X-Forwarded-For $proxy_add_x_forwarded_for`, `X-Forwarded-Host $host`(덮어씀), `X-Forwarded-Proto $scheme`(=http), `X-Real-IP $remote_addr`. 남는 시험 행: `login_audits` ERROR 3행(06:54Z).
  - E9: 13MiB POST `/api/admin/media` → 413, NGINX 로그 413, 앱 도달 없음.
  - E10: ⓐ HSTS `/api/*` = `max-age=31536000; includeSubDomains`(Helmet), frontend 응답 = 없음(Cloudflare HSTS 꺼짐, 결정대로 기록만) ⓑ `GET /api/admin/posts` 401 `private, no-store` ⓒ HTML·`/api` `cf-cache-status: DYNAMIC`(`/robots.txt`는 `MISS`, Cloudflare 기본 캐시 대상 확장자·`public, max-age=14400`) ⓓ P6-6.
  - docs/05 대응표: ④ `nothere` 권한 NS 응답 NXDOMAIN(1.1.1.1 경유는 NOERROR 빈 응답 — Cloudflare DNSSEC 최소 응답, 레코드 없음) ⑤ Host `unknown.jsnspace.com` → NGINX 404, `Server: nginx`(버전 없음) ⑨ Service 24개 모두 ClusterIP, hostPort 0, hostNetwork 0, 호스트 리슨 포트·ufw = 기존 ⑪ git 기록·cloudflared 24시간 로그 토큰 패턴 0.
  - 사용자 확인: Security Events에 Custom rules 2건(E3 `jblog-internal-block`)·Rate limiting rules(E7 `api-rate-limit`) 기록. **E6**: 관리자 GitHub 로그인 성공(재초기화 뒤 첫 로그인), 관리자 외 계정 로그인 거부. DB 행 수로 교차 확인: `login_audits` SUCCESS 1·DENIED 1·ERROR 3(E8), `users` 1, `refresh_tokens` 1(거부 계정은 사용자·토큰 생성 없음).
- **P6-4 완료** → P6-5.
- 2026-12-22 **P6-5 완료**(사용자): UptimeRobot 무료 가입, 모니터 2개(`/`·`/api/health`, 5분, 알림 = 가입 메일). 시험: 모니터 ① URL을 `/uptimerobot-test`로 → Down 메일 → 원복 → Up 메일 수신. NGINX 로그(16:27~16:33 KST) UptimeRobot UA: `/uptimerobot-test` 404 ×4, `/` 200, `/api/health` 200(그 밖에 `/admin` 307·`/blog`·`/search` 각 1회 — 처음 등록 때 링크 확인으로 보임). Bot Fight Mode 꺼진 상태 유지.
- 2026-12-23 **P6-7 1일차**: 03:00 백업 Job `backup-29966040` Complete(19초), 앱 16개 Synced/Healthy, jblog backend·frontend·postgres 재시작 0. 첫 글 아직 없음(posts 0·media 0) → P6-6 대기.
- 2026-12-23 **P6-6 첫 글 발행**(사용자, 업로드 10:21~11:02 KST) → (C) 확인(내용·slug·경로 비기록, scratchpad `p66.sh`·`p66b.sh`): posts 1(발행 1), media 8(모두 image/webp), media_usages 5(전부 첫 글, 표지 이미지 포함), **미사용 media 3**(편집 중 올렸다가 안 쓴 것으로 보임, 수용). Garage `jblog-media` 객체 8 = media 8행(189.9KiB). 외부: 글 페이지 200(`no-store`, `DYNAMIC`), 첫 글이 쓰는 이미지 5개 모두 페이지에 경로 있음·`/uploads` 200. **E10ⓓ**: `/uploads/…` `cache-control: public, max-age=31536000, immutable`, `content-type: image/webp`, 두 번째 요청 `cf-cache-status: HIT`. `/blog` 200, sitemap에 글 포함. 오류 로그(level≥50, 6시간) backend 0·frontend 0, 재시작 0. 계획은 이미지 1개였으나 실제 5개 → P6-6-2-2 동결 대상 = 첫 글 + 그 이미지 5개(+ 미사용 3개 삭제도 보류), P6-6-3 비교는 첫 글의 posts·media 8행·media_usages 5행 전체.
- 2026-12-23 저녁 사용자가 미사용 이미지 3개 삭제(관리자 화면) → (C) 확인: media 5·media_usages 5·미사용 0, Garage 객체 5(139.8KiB) = DB, backend 오류 0. 03:00 세트 전이라 P6-6-3 비교에 영향 없음(비교 대상 = 첫 글 posts 1·media 5·media_usages 5). 동결은 첫 글 + 이미지 5개.
- 2026-12-24 00:3x **jblog 긴급 패치 `v0.1.7`**(사용자·jblog, comms 보고 없음) → (C) 확인: v0.1.6..v0.1.7 = frontend만(마크다운 줄바꿈 `remark-breaks` 4.0.0 추가, 편집기 저장 알림, CSS)·migration 없음(`No pending migrations`). infra-apps `cf1c5f6`, sync Succeeded 15:35Z, backend·frontend `v0.1.7` digest 반영·새 파드 재시작 0. 외부 `/`·`/blog`·글·`/api/health`·`/robots.txt` 200, `/admin` 307, 오류 로그 0. **데이터 참고**: 첫 글이 12-23 22:37 KST에 수정됨(version 9), 편집 작업본(post_drafts 1행, 22:49 KST)과 그 미디어 사용 5행(post_draft) 생김 → 모두 12-24 03:00 세트 전이라 P6-6-3 비교 유효(비교 시점 상태 = 세트 상태여야 함). 비교 대상에 post_drafts 1행·media_usages 10행 추가.
- 2026-12-24 07:5x **P6-6-3 첫 실데이터 세트 내용 확인 통과 = 완료 기준 5 충족**(scratchpad `p663.sh`, 결과는 일치 여부·개수만): ① 세트 `2026-12-24T030001-backup-29967480` COMPLETE, Job 11초, `ping/success 전송 (prod)`. 세트(UTC 18:00:01) 뒤 운영 변경 posts 0·post_drafts 0·media 0 ② 덤프 스트림 sha256 = `backup-set.json` ③ 로컬 docker **postgres 18.7**, 데이터 `--tmpfs /var/lib/postgresql`, 차트가 렌더한 `10-roles.sh`(가짜 비밀번호) 초기화 위에 `pg_restore --exit-on-error --single-transaction` 스트림 rc 0·복원 rc 0 ④ 운영 = 복원본(행 수·md5): posts 1(전체 열·카운터 제외 둘 다)·post_drafts 1·media 5·media_usages 10·post_slugs 1·post_tags 2·users 1·`_prisma_migrations` 8 모두 같음 ⑤ `rclone cryptcheck garage:jblog-media r2crypt:media/current/jblog-media` **0 differences, 5 matching**, DB media 경로 5개가 Garage·R2 목록 모두에 있음(양쪽 전체 5). 임시 컨테이너·조회 파드·작업 폴더 삭제 확인. 첫 글 동결 해제. 남은 것: P6-7 1주 관찰(~12-29).
- 2026-12-24 **P6-7 2일차**: 03:00 백업 성공(위), 앱 정상, jblog `v0.1.7` 재시작 0, 오류 로그 0.
- 2026-12-24 **jblog `v0.1.8` migration 사전 알림**(comms [jblog-27]) 확인: `20261224000000_site_settings` = `CREATE TYPE public_theme`·`CREATE TABLE site_settings`만(행 없음, 기존 표·데이터 변경 없음), `dev` `cecbf41`과 `origin/dev` 사이 `backend/prisma/` 변경 없음, 새 표는 기본 권한으로 `jblog_backup`·`jblog_read` SELECT. 12-24 03:00 세트 Complete. **결정 53**(사용자): 배포 직전 수동 백업 생략, 03:00 전후 금지, migration이 바뀌면 재결정 → [A-31].
- 2026-12-25 00:15 KST **jblog `v0.1.8` 배포**(comms [jblog-28], 결정 53대로 수동 백업 없음, 기준 세트 = 12-24 03:00) → 관리자 확인: infra-apps `12718b3`, svc-jblog sync Succeeded 15:38:11Z·Synced/Healthy, backend·frontend 이미지 `v0.1.8@sha256:b217db0c…`·`a359a142…` = 값 파일, 새 파드 15:38Z 재시작 0, migrate Job Complete(40초), `_prisma_migrations` 9(완료 9·롤백 0, 최신 `20261224000000_site_settings`), `site_settings` 0행·소유자 `jblog_owner`·`jblog_backup`/`jblog_read` SELECT, 15분 오류 로그 0. 외부 `/`·`/blog`·`/api/health`·`/api/site-settings`·`/robots.txt` 200, **`X-Powered-By` 없음**(§4 응답 헤더 후속 해소).
- 2026-12-26 **P6-7 장애**(docs/01 편차 #43, 결정 55): 04:43경~11:18 VM 디스크 쓰기 멈춤 → jblog `/`는 200이나 **DB 기능 503**(`/api/health` 503), 11:18 VM 재시작으로 복구(PostgreSQL 자동 복구, 손실 없음, 03:00 백업 성공 상태). 11:29~11:35 서버 맥 잠자기로 전체 530. 11:38 앱 16개 Synced/Healthy, 외부 `/`·`/api/health` 200. 이후 서버 맥 잠자기 방지.
- 2026-12-25 14:50 KST **jblog `v0.1.9` 배포**(comms [jblog-29], frontend만: 로고 마크·탭 아이콘, migration·`backend/` 변경 0 → 수동 백업 불필요) → 관리자 확인: 태그 = `34dea89`, infra-apps `fa2b7b9`, svc-jblog sync Succeeded 06:17:27Z·Synced/Healthy, backend·frontend 이미지 `v0.1.9@sha256:c416f85a…`·`92441d90…` = 값 파일, 새 파드 재시작 0, migrate Job Complete(36초, pending 없음), 15분 오류 로그 0. 외부 `/`·`/blog`·`/api/health`·`/robots.txt`·`/admin/login`·`/icon.svg`·`/favicon.ico`·`/apple-icon.png` 200(형식 일치), `X-Powered-By` 없음.
- 2027-01-01 **jblog `v0.2.0` 배포**(comms [jblog-31]~[jblog-34], [A-36]~[A-39]): 03:00 예약 백업 `2027-01-01T030001-backup-29979000` 확인, 이후 쓰기 요청 0건 → 07:23 태그(`61869fe`), 07:41 롤아웃 완료. migration 3개 적용(`tech_stack_scope`는 자동으로 되돌릴 수 없지만 대상 행 0건), 글 6·미디어 38 유지, 공개 화면 200. 롤아웃 중 frontend 새 파드가 `exceeded quota`로 잠시 거절된 뒤 성공: limits.memory 1824Mi + backend 512Mi + frontend 768Mi = 3104Mi > 3Gi. 이전 파드가 내려가면 풀리므로 quota는 조정하지 않음.
- 2027-01-01 **jblog `v0.2.1` 배포**(comms [jblog-35], [A-40], 첫 화면 속도 개선, migration 없음): 태그 `fc318c86`, infra-apps `c7bdc1c`(16:17 KST). 01-02 21:13 확인: svc-jblog Synced/Healthy, digest = 값 파일, 새 파드 재시작 0(약 28시간), 공개 화면 200(`/about` 404는 프로필 입력 전), 01-02 03:00 백업 `backup-29980440` 성공.
