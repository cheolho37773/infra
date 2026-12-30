# P7a space-hub 온보딩 실행 계획 (v0.4, 2026-12-28) — **P7a 완료**(2026-12-31, Codex 4차 승인·결정 59 D1~D8 추천안)

근거: docs/06 §2·§3·§5·§6 P7·§6-1·§7 T-S·§8·§10, [06-2](06-2-p4-jblog-onboarding.md)(jblog P4: 절차·중단 규칙·시험 방법의 원본), [06-4](06-4-p5-backup.md) §3-4, [07](07-logs-ui-and-deploy-notify.md), comms [space-hub-1]~[space-hub-4]·[A-2]~[A-5], 차트 `charts/service`(main), `deploy-mono.yml@4027e63`, space-hub `dev` `850da8a`.

관리자 명령은 모두 `kubectl --kubeconfig ~/.kube/u-server.yaml`(아래 `k`)로 실행한다.

| 버전 | 내용 |
|---|---|
| v0.1 | 초안 → Codex 1차 **반려**(필수 7, 권장 1) |
| v0.2 | 1차 반영(§10): 백업 비밀값 순서, MFA 복구 Job env, 시험 순서·스크립트 관문, T-S3 판정, S11 백업 절차, T-S7 범위, T-S6 증거 기준, 공통 운영 규칙(§4-0). [space-hub-5]: `maxUploadMiB: 8`, 재발급 세션 무효화 시험 → Codex 2차 **반려**(1차 해결 6·부분 2, 새 권장 2) |
| v0.3 | 2차 반영(§10-2): HC_MODE yq 단언, T-S7 a·b·c·f를 실제 구현(WebP 재인코딩, nonce+tag+암호문)에 맞춤, 렌더링 기대값(image 없으면 Ingress 없음), 에이전트 context 명시 → Codex 3차 **반려**(2차 해결 3·부분 1, 새 필수 2) |
| v0.4 | 3차 반영(§10-3): yq 대상 파일·단언 실패 시 중단, c 컬럼 확정, 쿼터 복원을 판정과 분리(모든 경우 먼저 복원), MFA 복구 재사용·만료 시험을 별도 grant로 분리 → Codex 4차 **승인**(새 지적 없음, S11-3 단언 블록은 실제 dry-run 매니페스트로 실행 확인) |

## 0. 전제와 범위

- **P7a = 비공개 온보딩 + 플랫폼 수용 시험(합성 데이터).** Cloudflare route·Security rule은 만들지 않는다. Ingress는 첫 배포(image 반영) 뒤 생기지만 터널 route가 없어 외부에서 닿지 않는다.
- **P7b(공개)는 별도 계획**: DB·버킷 재초기화(결정 51 방식) → 실제 최초 운영자 → Google·Slack 켜기 → Cloudflare route·WAF·rate limit 결정 → UptimeRobot → 1주 관찰. 이 문서는 P7b를 다루지 않는다(§9에 넘길 일만 적는다).
- 앱 쪽 운영 전환(S1~S9)은 space-hub가 끝냈다([space-hub-4], `dev` `850da8a`). 이 계획은 그 결과를 클러스터에 올리고, 로컬에서 증명할 수 없던 부분([space-hub-4] 1절 "클러스터에서 시험할 것")을 확인한다.
- **Google·Slack은 끈 채로**(`GOOGLE_OAUTH_ENABLED=false`, `SLACK_ENABLED=false`) 진행한다. 해당 비밀값은 P7a에서 만들지 않는다.
- jblog와 다른 점:

| 항목 | jblog | space-hub |
|---|---|---|
| frontend | Next SSR, frontend↔backend 통신 | **정적 SPA**(nginx-unprivileged). frontend↔backend NetworkPolicy 없음, frontend 비밀값 없음 |
| DB | public 스키마, 기본 권한, `jblog_read` 있음 | 스키마 `app`, **기본 권한 없음**(migration이 GRANT), **`space_hub_read` 없음**(U5) |
| 앱 비밀값 형식 | hex 64자 | **"키43"**(32바이트 base64url, 패딩 없음), 서로 같은 값 금지 |
| 일회성 Job | migrate resolve(관리자) | + **최초 운영자 생성**, **운영자 MFA 복구**(관리자 실행) |
| backend replicas | 에이전트 값 | **관리자 고정 1**(Slack 발송 간격 제한이 프로세스 단위, [A-3] 2) |
| infra-apps 시작 상태 | P3b 시험 값(v0.0.10)이 있어 recovery로 시작 | **값 파일 없음** → image가 없으면 차트가 앱·migration을 만들지 않으므로 처음부터 `mode: normal` |
| 에이전트 설정 | jblog가 J9·12-2로 병합 완료 | **space-hub `.claude/settings.json`에 1_infra deny가 하나도 없음**(템플릿 70개 중 0개, 2026-12-28 확인), `CLAUDE.md`에 배포·플랫폼 절 없음 → **S0에서 먼저 병합** |

## 1. 사용자 결정 (추천안)

> **결정 59**(2026-12-28, 사용자): D1~D8 모두 추천안대로. 구축 지시.

| # | 질문 | 추천 | 이유 |
|---|---|---|---|
| D1 | 에이전트 설정 병합 시점 | **S0, 클러스터 작업 전에 먼저**(jblog 12-2와 같은 표·문구, space-hub가 자기 절차로 PR → 사용자 Merge) | 지금 space-hub 에이전트는 Edit 도구로 1_infra 전체를 고칠 수 있다(deny 없음). kubeconfig를 받기 전에 실수 방지 장치를 갖춰야 한다. 결정 11의 "보안 경계가 아님" 전제는 그대로 |
| D2 | 앱 비밀값 원본 | **관리자 맥 `~/.infra-secrets/space-hub-app.env`**(관리자 생성·봉인, jblog 결정 23과 같음) | 에이전트가 운영 값을 읽지 못하게 둔다 |
| D3 | 비밀값 생성 스크립트 | **`bootstrap/onboard-secrets.sh`에 두 기능 추가**: ① `admin <svc> --no-read`(READ_PASSWORD 생성·봉인 안 함, U5) ② `app-random43 <svc> KEY...`(32바이트 base64url 43자, 파일 안 기존 값과 중복이면 다시 생성) | 기존 `app-random`은 hex 64자라 space-hub 형식 검사에 걸린다. 쓰지 않는 READ 비밀번호를 남기지 않는다 |
| D4 | 첫 배포 태그 | **관리자가 `v0.1.0`**(space-hub에 comms로 미리 알림, jblog D5와 같음). 릴리스 PR(`dev` → `main`)은 space-hub가 만들고 **사용자가 Merge** | 첫 배포는 통합 시험의 일부. 태그 생성 권한은 계속 관리자 |
| D5 | 최초 운영자(합성) | P7a에서 **합성 운영자 1명**(`BOOTSTRAP_EMAIL`은 `example.invalid` 같은 가짜 주소)으로 T-S8 수행 → P7b에서 DB 재초기화 후 실제 운영자 | 실데이터·개인정보를 P7a에 넣지 않는다(U3) |
| D6 | 백업 연결 시점 | **P7a에서 연결**(합성 데이터 상태로 매일 덤프·사진 동기화가 돌게 함) | 공개 전에 덤프 권한(스키마 `app`, 기본 권한 없음)·사진 암호문 동기화를 실제로 검증한다. 합성 세트는 보관 정책대로 자연 만료 |
| D7 | 수용 시험 도구 | **space-hub에 "클러스터 수용 시험 스크립트"를 요청**(관리자 맥에서 port-forward로 실행, 비밀값은 파일에서 읽고 결과는 통과/실패만 출력) | T-S4·7·8·9는 로그인·MFA(TOTP)·CSRF 흐름이 길다. 앱을 아는 쪽이 만들고 관리자가 내용 검토 후 실행 |
| D8 | backend 크기 | 에이전트 값 `size: m`(512/768Mi)으로 시작, S8·T-S7에서 실사용 기록 후 조정 | 사진 처리(재인코딩) 순간 메모리를 아직 실측하지 않았다. 예산 안(§7) |

## 2. 사전 확인 (읽기만, 2026-12-28 조사값 → 실행 직전 다시 확인)

| # | 확인 | 조사값 / 기준 |
|---|---|---|
| E1 | 클러스터 | node Ready, 메모리 사용 4.67Gi/11Gi, requests 3198Mi·limits 6314Mi. `platform`·`tenants`·`svc-jblog`·`svc-sample` Synced/Healthy |
| E2 | 디스크·Garage | `/srv/db` 9.8G(사용 134M), `/srv/media` 20G, 버킷 `sample-media`·`jblog-media`만. `space-hub-media`·`/srv/db/space-hub` 없음 |
| E3 | space-hub GitHub | 기본 `main`, 공개. `main` 보호 필수 검사 = `verify (backend)`·`verify (frontend)`(`images` 없음). 태그 ruleset 없음. Actions 변수·시크릿 없음(`DEPLOY_BOT_*` 미등록). 태그 없음. `dev`가 `main`보다 164 앞, **8 뒤**(main에만 있는 커밋 8개 → 릴리스 PR 충돌 여부를 space-hub가 먼저 확인) |
| E4 | space-hub `dev` | `ci.yml` `deploy`: `deploy-mono.yml@4027e63`, `needs: [verify, images]`, `v*` 태그 push에서만. Dockerfile 2개(`USER 10001`, `EXPOSE 8080`), frontend nginx `listen 8080`·`location /api { return 404; }`·SPA fallback |
| E5 | infra-apps | `apps/space-hub/` 없음. values-check는 infra main에 `tenants/space-hub/application.yaml`이 있어야 통과 |
| E6 | ArgoCD syncPolicy | 06-2 E6과 같은 방식으로 저장(루트 복원 목표 = Git 값, 결정 30) |
| E7 | 백업 | `backup` CronJob 정상(12-28 03:00 성공), `SERVICES: "jblog sample"`, 덤프 스크립트가 `space-hub` → DB `space_hub`·`SPACE_HUB_BACKUP_PASSWORD`·호스트 `space-hub-postgres.svc-space-hub`로 변환함(하이픈 처리 확인) |
| E8 | 에이전트 kubeconfig | 현재 `sample`·`jblog` context. 만료 2027-01-09 전 갱신 예정(`renew-agent-kubeconfig.sh`) |

## 3. 절차

### S0. 에이전트 설정 병합 (space-hub 저장소, space-hub가 자기 절차로 적용, 관리자는 요청·확인)
- comms로 요청: jblog 12-2와 같은 구조로
  1. `.claude/settings.json`에 `agent/claude-settings.json`의 deny를 `<svc>` = `space-hub`로 넣는다. space-hub 절차상 빼야 하는 항목이 있으면 이유와 함께 `질문`으로(jblog는 `Edit(./.claude/**)`→settings 2파일로 좁힘, `Edit(./CLAUDE.md)`·`Edit(~/.claude/**)`는 현행 유지).
  2. `CLAUDE.md`에 템플릿 `CLAUDE.service.md`의 금지 규칙·가이드 연결·comms·태그 규칙과 **플랫폼 값 표**(아래)를 넣는다. 그리고 "관리자 요청 없이 하지 않는 변경"(배포·플랫폼 절 삭제·완화, settings deny·hooks, `ci.yml` deploy job) 문구를 넣는다.
  3. 에이전트 DB 조회 계정이 없음(U5)과, 실데이터 단계 이후 운영 데이터·로그 내용을 comms·이슈에 옮기지 않는 규칙을 넣는다.
- 플랫폼 값 표(space-hub):

| 항목 | 값 |
|---|---|
| 배포 방식 | 방식 2, 커밋 `deploy(space-hub): vX.Y.Z` |
| 상태 확인 경로 | backend live `/api/health/live`·ready `/api/health/ready`, frontend `/` |
| backend로 가는 경로 | `/api` |
| 업로드 한도 | NGINX 8MiB, 앱 사진 1장 5,000,000B·요청 6,000,000B(`PHOTO_TOO_LARGE`) |
| 비밀값 원본 | 관리자(D2). comms로 키 이름·용도만 요청 |
| replicas 고정 | backend 1(관리자 고정값) |
| 인터넷(backend) | 공인 IP TCP 443(사설 대역 제외). frontend·migration·일회성 Job은 차단 |
| 내부 통신 | 없음(정적 SPA) |
| migration | `node dist/scripts/prod-migrate.js`(Prisma `migrate deploy`), 이력 `app._prisma_migrations` |
| DB 조회 | 에이전트 계정 없음(U5). port-forward 권한은 있으나 인증 불가 |

- 관리자 확인: 병합 뒤 `dev`의 settings deny가 템플릿과 비교해 합의한 차이만 있는지(`comm` 비교), 표·문구 존재. **S10(kubeconfig 발급) 전 필수.**

### S1. space-hub에 요청 (comms, S0과 함께)
1. ~~[A-5] 답변~~ → **[space-hub-5] 수신**: 사진 1장 5,000,000B, 요청 1건 6,000,000B(약 5.73MiB), 초과 시 앱 413 `PHOTO_TOO_LARGE` → `maxUploadMiB: 8`. 재발급은 같은 트랜잭션에서 그 운영자의 세션을 모두 폐기(클러스터에서 T-S8 ⑤로 확인).
2. **클러스터 수용 시험 스크립트**(D7): 관리자 맥에서 실행, 입력 = port-forward 주소와 비밀값 파일 경로(값은 인자·화면에 내지 않음), `X-Real-IP` 직접 지정, 출력 = 항목별 통과/실패와 HTTP 상태 코드만. 범위: **T-S2**(합성 회원 가입 → 운영자 승인 → 공간 준비 → 예약 생성 → 겹치는 예약 409), T-S4(직접 로그인·비밀번호 변경 강제·MFA 등록·CSRF·Origin 거부·쿠키 속성), T-S7(사진 업로드·조회·삭제·앱 한도 초과), T-S8(운영자 로그인·세션 유지·재발급 뒤 같은 세션 401), T-S9(IP별·회원별 제한). 스크립트는 **운영자 세션을 파일로 받아** 이어 쓴다(시험 순서는 S9 §순서). 시험 데이터 정리 방법(생성한 회원·예약·사진 삭제 또는 P7b 재초기화로 대체)을 함께 적는다. **Secure 쿠키를 http port-forward로 다루는 방법**(curl이 Secure 쿠키를 http로 보내지 않음 → 쿠키를 파일에서 읽어 `Cookie` 헤더로 직접 보냄 등)을 스크립트에 포함. TOTP 계산 방법(맥에 `oathtool` 없음 → 스크립트 내장 또는 Node)을 명시. 스크립트는 space-hub 저장소 `qa/` 아래에 두고 `dev`에 병합한다. **S9 진입 조건 = 스크립트 병합 + 관리자 내용 검토 완료**(외부 주소 접속 없음, 비밀값을 인자·화면·파일 밖으로 내지 않음, 지우는 대상이 합성 데이터뿐).
3. 합성 운영자에 쓸 `BOOTSTRAP_EMAIL`·`BOOTSTRAP_NAME` 형식 제한(`example.invalid` 허용 여부).
4. 릴리스 PR 준비: `main`에만 있는 8개 커밋 처리 방법, PR은 만들되 **Merge는 사용자**, 태그는 만들지 않음.

### S2. 비밀값 준비 (관리자 맥)
- 스크립트 변경(D3)은 S4 커밋 전에 따로 커밋한다(사용자에게 diff를 먼저 보여 줌).
- `bash bootstrap/onboard-secrets.sh admin space-hub --no-read` → `~/.infra-secrets/space-hub.env`(POSTGRES·OWNER·APP 비밀번호, S3 RW·RO 키), Garage `space-hub-media`(5GiB 쿼터)·키 `space-hub-media-rw`·`-ro`, `tenants/space-hub/sealed-db.yaml`·`sealed-s3.yaml`.
- `bash bootstrap/onboard-secrets.sh app-random43 space-hub AUTH_SECRET MFA_ENCRYPTION_KEY MFA_RECOVERY_SECRET PHOTO_ENCRYPTION_KEY` → `~/.infra-secrets/space-hub-app.env`.
- 봉인(`seal`, strict, ns `svc-space-hub`, 이름 `space-hub-app-env`): 위 4개 → infra-apps `apps/space-hub/app-secret.yaml` `appSecret.encryptedData`. `frontendSecret`은 비움.
- 백업 비밀값(06-4 §3-4 2번, 순서 고정): `09-backup-secrets.sh`의 `SERVICES`에 `space-hub` 추가(D3 스크립트 커밋에 포함) → ① `init`(`backup.env` `SPACE_HUB_BACKUP_PASSWORD` = `space-hub.env` `BACKUP_PASSWORD`, 같은 값) → ② `garage`(기존 `backup-ro` 키에 `space-hub-media` **읽기** 권한 추가, 버킷은 바로 위 `admin`이 만듦) → ③ `check`(모든 버킷 읽기 전용·생성 불가 확인) → ④ `seal`(`seal`은 내부에서 `check`를 다시 실행: `tenants/space-hub/sealed-db.yaml`에 `BACKUP_PASSWORD` 한 줄 추가 + `platform/backup/sealed-backup.yaml` 재작성). DB가 새로 만들어지므로 초기화 SQL이 `space_hub_backup` 역할을 만든다(`db.backupRole: true`, postgres env `BACKUP_PASSWORD` ← `space-hub-db`). **`sealed-db.yaml`은 S4 커밋 전에 `BACKUP_PASSWORD`까지 들어 있어야 한다**(없으면 postgres가 Secret 키를 못 찾아 기동 실패, 나중에 넣으면 초기화가 이미 끝나 역할이 없음). `sealed-backup.yaml`은 **S4 커밋에 함께** 넣는다(Secret에 키 하나가 늘 뿐, CronJob이 참조하는 것은 S11부터). `backup-ro`의 새 버킷 읽기 권한도 S11 전까지 쓰이지 않는다.
- 검사(값 비출력): 키 개수·이름이 표와 일치, 암호문 `Ag` 시작, `gitleaks dir --redact`, `onboard-secrets.sh check`로 원본 평문 미포함 확인.

| Secret | 넣을 곳 | 키 |
|---|---|---|
| `space-hub-db` | `tenants/space-hub/sealed-db.yaml` | `POSTGRES_PASSWORD`, `OWNER_PASSWORD`, `APP_PASSWORD`(onboard `admin --no-read`), `BACKUP_PASSWORD`(09 `seal`). `READ_PASSWORD`는 없음 — `readRole: false`면 차트 postgres env가 `OWNER`·`APP`만 참조함(`postgres.yaml` ternary, 확인) |
| `space-hub-s3` | `tenants/space-hub/sealed-s3.yaml` | `S3_RW_ACCESS_KEY_ID`, `S3_RW_SECRET_ACCESS_KEY`, `S3_RO_ACCESS_KEY_ID`, `S3_RO_SECRET_ACCESS_KEY` |
| `space-hub-app-env` | infra-apps `app-secret.yaml` | `AUTH_SECRET`, `MFA_ENCRYPTION_KEY`, `MFA_RECOVERY_SECRET`, `PHOTO_ENCRYPTION_KEY` |
| `backup-secrets`(backup ns) | `platform/backup/sealed-backup.yaml`(S4 커밋) | 기존 + `SPACE_HUB_BACKUP_PASSWORD` |

- **복구 키트 갱신 요청**(사용자): S2가 끝나면 `10-recovery-kit.sh write` → Drive 업로드 → 종이 비밀번호로 `verify`. `PHOTO_ENCRYPTION_KEY`·`MFA_ENCRYPTION_KEY`는 잃으면 되살릴 수 없다.

### S3. 서버 DB 폴더 (사용자 실행)
`! ssh -t u-server sudo install -d -m 2770 -o 999 -g 999 /srv/db/space-hub` → `ssh u-server ls -ld /srv/db/space-hub`가 jblog와 같은 `drwxrws--- 999`인지 확인.

### S4. infra 커밋 ①: `tenants/space-hub/` (mode normal)
`tenants/jblog`를 복사해 다음만 바꾼다.

| 파일 | 내용 |
|---|---|
| `namespace.yaml` | `svc-space-hub`, 라벨 jblog와 같음 |
| `quota.yaml` | `requests.memory 2Gi`, `limits.memory 3Gi`, 나머지 jblog와 같음(§7 계산) |
| `db-pv.yaml` | `db-space-hub`, 5Gi, `/srv/db/space-hub`, claimRef `svc-space-hub/data-space-hub-postgres-0` |
| `networkpolicy.yaml` | jblog에서 **frontend↔backend 4개 제거**(SPA): `default-deny`, `allow-dns`, `web-from-ingress`, `postgres-in`(backend·migration + backup ns), `db-clients-out`, `backend-to-storage`, `log-proxy-to-loki`, `backend-internet` = 8개 |
| `rbac-agent.yaml` | `agent-space-hub`, Role 동일(port-forward 포함, U5 "인증 불가로 막음") |
| `rbac-dozzle.yaml` | ns만 변경 |
| `sealed-db.yaml`·`sealed-s3.yaml` | S2 |
| (같은 커밋) `platform/backup/sealed-backup.yaml` | S2 ④ 재작성본(키 `SPACE_HUB_BACKUP_PASSWORD` 추가). push 뒤 `backup` 앱 Synced, Secret 키 이름만 확인 |
| `appproject.yaml` | `svc-space-hub`, 목록 동일 |
| `application.yaml` | `svc-space-hub`, 라벨 `notify.u-server/deploy: "true"`, valueFiles `$apps/apps/space-hub/{frontend,backend,app-secret}.yaml`, valuesObject 아래 |
| `storage.md` | 버킷 `space-hub-media` 5GiB, 키 이름 2개, DB PV, 원본 파일 이름 2개, 사진은 앱이 AES-256-GCM으로 암호화해 저장(키는 `space-hub-app.env`) |

```yaml
valuesObject:
  platform:
    service: space-hub
    mode: normal              # infra-apps에 image가 없으면 앱·migration이 만들어지지 않음
    host: space-hub.jsnspace.com
    dbStorage: 5Gi
    db:
      schema: app
      appDefaultGrants: false # migration이 GRANT (C7)
      readRole: false         # space_hub_read 없음 (U5, C8)
      backupRole: true        # space_hub_backup (06-4 Q3)
    maxUploadMiB: 8           # 앱 요청 한도 6,000,000B + 여유 ([space-hub-5])
    ingress: { backendPaths: [/api] }
    frontend:
      repository: ghcr.io/cheolho37773/space-hub-frontend
      ssr: false
      probePath: /
    backend:
      repository: ghcr.io/cheolho37773/space-hub-backend
      runtime: node
      probes: { live: /api/health/live, ready: /api/health/ready }
      migration: { enabled: true, command: ["node", "dist/scripts/prod-migrate.js"] }
  backend:
    replicas: 1               # 관리자 고정 ([A-3] 2)
    env:                      # 관리자 고정 일반 값 (비밀값 키 ID·origin은 비밀값과 함께 관리자가 관리)
      APP_ORIGIN: https://space-hub.jsnspace.com
      MFA_KEY_ID: prod-v1
      PHOTO_KEY_ID: photos-prod-v1
```
- 확인 필요(커밋 전): valuesObject의 `backend.replicas`·`backend.env`가 값 파일과 **깊은 병합**되고 같은 키는 valuesObject가 이기는지 `helm template`으로 확인(에이전트 값 파일 env와 관리자 env가 함께 남아야 함). schema가 `backend.env` 값 형식을 제한하면 맞춘다. 차트 schema를 바꿔야 하면 **값과 schema를 한 커밋에 바꾸지 않는다**(CLAUDE.md 함정).
- 렌더링 확인(S5 값 파일 초안 + valuesObject): ① image 없음 → 앱 Deployment 0·migration Job 0·**Ingress 0**·log-proxy Deployment 1·StatefulSet 1·SealedSecret 1(`space-hub-app-env`) ② image 있음(가짜 digest) → migration Job(hook, wave 0, command 위와 같음, `PGUSER=space_hub_owner`, `DATABASE_URL`에 `?schema=app`), backend env `PGUSER=space_hub_app`, Ingress 경로 `/api` → backend, `/` → frontend. 초기화 SQL에 `space_hub_read` 없음, `CREATE SCHEMA "app" AUTHORIZATION space_hub_owner`, app 기본 권한 GRANT 없음, `space_hub_backup` 있음.
- tenants 매니페스트: cluster 범위(`namespace.yaml`·`db-pv.yaml`)만 `k apply --dry-run=server`, 나머지 `--dry-run=client`·`yq` 구문 검사.
- push 뒤: `tenants` Synced/Healthy, `svc-space-hub` ns·quota·LimitRange·PV(Available)·NetworkPolicy 8개·RBAC 2종·SealedSecret 2 → Secret 2(키 이름만). `svc-space-hub` Application은 값 파일이 없어 ComparisonError(S5까지, 예상).

### S5. infra-apps PR `change/space-hub/onboarding`
- `backend.yaml`: `size: m`(D8), env: `GOOGLE_OAUTH_ENABLED: "false"`, `SLACK_ENABLED: "false"`(그 밖의 일반 값은 [space-hub-4] 4절 기본값 사용, `RETENTION_CLEANUP_ENABLED`는 넣지 않음). `replicas`는 넣지 않음(관리자 고정). `image` 없음.
- `frontend.yaml`: `replicas: 1`, `size: xs`, env 없음.
- `app-secret.yaml`: S2 결과.
- values-check 통과 → 관리자 merge → `svc-space-hub` Synced/Healthy: `space-hub-postgres-0` Running, PVC Bound(`db-space-hub`), SealedSecret 3 Healthy, log-proxy Deployment 1, 앱 Deployment·migration Job·Ingress 없음.
- DB 초기화 확인: `k -n svc-space-hub exec space-hub-postgres-0 -- psql -U postgres -d space_hub -Atc "select rolname from pg_roles where rolname like 'space_hub_%' order by 1"` → `space_hub_app`, `space_hub_backup`, `space_hub_owner`(read 없음). 스키마 `app` 소유자 = `space_hub_owner`, `\ddp`에 app 대상 기본 권한 없음(backup SELECT만).

### S6. space-hub GitHub 준비 (관리자, 사용자 확인 후)
jblog 06 v0.3.2와 같은 설정:
- `main` 보호 필수 검사 = `verify (backend)`, `verify (frontend)`, **`images`**(추가). strict는 jblog와 같게 끔.
- 태그 ruleset `deploy-tags-immutable`(`v*` 수정·삭제 금지, jblog와 같은 규칙).
- Actions 변수 `DEPLOY_BOT_APP_ID`, 시크릿 `DEPLOY_BOT_PRIVATE_KEY`: jblog 때와 같은 방법(값은 파일 → `gh secret set` 표준입력, 화면·인자 없음). deploy-bot 토큰은 infra-apps 한정이라 space-hub 저장소에 App 설치는 필요 없음(jblog와 같은지 실행 전 확인).
- 각 설정 후 다시 조회해 기록.

### S7. 릴리스와 첫 배포 `v0.1.0`
1. space-hub가 릴리스 PR(`dev` → `main`)을 만들고 필수 검사 3개 통과 → **사용자 Merge**.
2. 관리자가 main 커밋 확인(`origin/main` HEAD, `ci.yml` deploy 호출부가 E4와 같음) → `v0.1.0` 태그 push.
3. deploy: 이미지 2개 빌드 → `deploy(space-hub): v0.1.0` → GHCR 패키지 `space-hub-backend`·`-frontend`가 public으로 생성됐는지 확인(jblog P3b: 첫 push 때 public).
4. 자동 sync: migration Job(wave 0) → backend(1) → frontend(2). 배포 결과 메일 1통(07 연결 확인).

### S8. 반영 확인 (T-S1·T-S2 플랫폼 부분)
- migration Job Complete, `app._prisma_migrations`에 **28개** 모두 `finished_at` 있음·`rolled_back_at` 없음(관리자 `psql -U postgres`, 행 수·이름만), `btree_gist` 확장 존재.
- Job 파드 spec: `runAsUser 10001`, 읽기 전용 루트, 쓰기 볼륨 `/tmp`만, `PGUSER=space_hub_owner`, `activeDeadlineSeconds 600`·`backoffLimit 1`.
- backend·frontend Ready, restartCount 0, 이미지 digest = infra-apps digest, backend env에 `APP_ORIGIN`·`MFA_KEY_ID`·`PHOTO_KEY_ID`(관리자 값)와 `GOOGLE_OAUTH_ENABLED=false` 있음(값 확인은 일반 값만).
- app 계정 권한(T-S2 DB 부분, 관리자 `psql -U postgres`로 `has_table_privilege` 등 메타데이터만): migration의 GRANT만 있고 DDL 권한 없음, `_prisma_migrations` 접근 없음.
- NGINX 직접(`k -n ingress port-forward svc/nginx-ingress-controller 18080:80`, `-H 'Host: space-hub.jsnspace.com'`): `/` 200(index.html), `/api/health/live` 200, `/api/health/ready` 200, `/api/없는경로`는 backend 응답(frontend의 404 HTML이 아님).
- `k top pod -n svc-space-hub`, `k describe quota -n svc-space-hub` 기록.

### S9. 플랫폼 수용 시험 (T-S, 합성 데이터)
**진입 조건**: S8 통과, S1-2 스크립트 병합·관리자 검토 완료, jblog 정상(§4-0).
공통: 06-2 §4-4의 시험 파드 규칙(`busybox:1.37` digest 고정, nonroot, 1회용, 대조군 먼저)을 따른다. 결과는 표(출발·대상·기대·실측)로 남기고 시험 리소스는 끝나면 지운다. **연결 시험은 매번 새 연결**(새 프로세스)로 한다(conntrack).

**순서**(앞 단계의 결과가 뒤 단계의 입력):
1. T-S1(S8 판정) → T-S3 → T-S6(앱 데이터 불필요)
2. **T-S8 ①~③**: 최초 운영자 생성(합성) → 재실행 거부 → (로그인 전) 재발급
3. **T-S4 + T-S8 ④~⑤**(한 흐름): 임시 비밀번호로 로그인 → 비밀번호 변경 강제 → 새 비밀번호로 바꾼 직후(MFA 등록 전) 세션 S를 파일로 저장·S로 요청 200 → **재발급 Job(④)** → S로 요청 401 → 새 임시 비밀번호로 다시 로그인 → 비밀번호 변경 → MFA 등록 → CSRF·Origin·쿠키 시험 → **재발급 Job(⑤)** 종료 코드 3·기존 세션 200 → 이후 시험용 운영자 세션 저장
4. T-S2 → T-S7 → T-S9 → T-S5(DB 중단은 마지막)
5. **T-S8 ⑥~⑧**(MFA 복구, Job마다 새 grant·10분 만료가 만들어짐 — `mfa-recovery-job.ts`): ⑥ Job A(grant GA) → GA로 복구 성공 → 새 MFA 등록 → **GA 재사용 거부** ⑦ Job B(grant GB) → GB를 쓰지 않고 10분 넘게 기다림 → **GB 거부(만료)** ⑧ Job C(grant GC) → GC로 복구 → MFA 재등록 → 운영자 정상 로그인(정상 상태 복원)

| T-S | 방법 | 통과 기준 |
|---|---|---|
| 1 | S8 결과 + migration 재실행(env만 바꾼 sync, T-M10과 같은 방식: backend env에 무해한 키 추가 PR → 원복 PR) | 두 번 모두 "적용할 것 없음"으로 Complete |
| 2 | 시험 스크립트: 합성 회원 가입 → 운영자 승인 → 예약 생성 → 같은 시간 예약 | 생성 성공, 겹치는 예약 409(제약 거부). app 계정 권한은 S8 메타데이터 확인과 함께 판정 |
| 3 | ① 관리자 카탈로그 조회 `select count(*) from pg_roles where rolname='space_hub_read'` = 0 ② `pg_hba.conf`(ConfigMap)에 `space_hub_read` 행이 없음 ③ `k -n svc-space-hub port-forward pod/space-hub-postgres-0 15432:5432` → `psql -h 127.0.0.1 -p 15432 -U space_hub_read -d space_hub -w` | ①·② 확인 **AND** ③ 터널 성립(포트 열림)·접속 거부. ③은 "터널은 열리나 접속 불가"만 판정한다(HBA 거부와 역할 없음을 이 시험으로 구분하지 않음, 역할 부재 증거는 ①) |
| 4 | 시험 스크립트(D7): 직접 로그인, 비밀번호 변경 강제, MFA 등록, CSRF 없는 요청 거부, 다른 Origin 거부, 응답 쿠키 속성 | 모두 기대대로, 쿠키 전부 `Secure; HttpOnly; SameSite=Lax`. **Google 왕복은 P7b**(Google 꺼짐) |
| 5 | 06-2 T-J3 방법(autosync 중지 → postgres 0 → 30초 이상 → 1 → 복원) | live 200 연속, ready 503 관측, 복구 후 200, backend 파드 UID 동일·restartCount 증가 없음 |
| 6 | 아래 표 | 아래 표 |
| 7 | 아래 "T-S7 세부" | 아래 |
| 8 | §3-1 일회성 Job, 위 순서 2·3·5(①~⑧) | ① 생성 0 ② 재실행 3 ③ 로그인 전 재발급 0 ④ 비밀번호 변경 후·MFA 전 재발급 0 **AND 그 전 세션 S가 200 → 재발급 뒤 S 401** ⑤ MFA 등록 뒤 재발급 3(`MFA_ALREADY_ENROLLED`), 기존 세션 유지 ⑥ Job A 0 → 복구·새 등록 성공, GA 재사용 거부 ⑦ Job B 0 → 쓰지 않은 GB가 만료 뒤 거부 ⑧ Job C 0 → 복구·재등록·정상 로그인. 매 Job 뒤 Job·1회용 Secret 없음 |
| 9 | 시험 스크립트: 서로 다른 `X-Real-IP` 2개로 회원별·IP별 제한, 위조 XFF 무시, 헤더 없음 400(상태 확인 2경로는 200) | [space-hub-4] 1절 기대와 같음. Cloudflare 경유 실제 IP·10초 100회 공유 제한은 **P7b** |

**T-S7 세부** (공유 Garage를 멈추거나 디스크를 채우는 시험은 하지 않는다 — 공개 중인 jblog가 같은 Garage를 쓴다. Garage 장애·재시도 경로는 [space-hub-4]의 로컬 증거로 갈음하고 "로컬 증거"로 표시)

| # | 시험 | 입력 | 기대 |
|---|---|---|---|
| a | 업로드·조회 | 합성 JPEG 1장(1MB 안팎) | 201, 조회 200·`image/webp`(앱이 WebP로 재인코딩, `photo-image.ts`). 스크립트가 **첫 조회 결과의 sha256**을 기준값으로 저장(출력은 저장 여부만) |
| b | 파드 교체 후 조회 | backend 파드 삭제 → 새 파드 Ready | 200, sha256이 a의 기준값과 일치 |
| c | 저장 형식 | 관리자가 `space-hub-media-ro` 키로 a의 객체 1개만 받음(관리자 맥 임시 파일, 끝나면 삭제). 저장 형식은 `sealPhoto()` = nonce 12B + tag 16B + 암호문(고정 머리말 없음) | 객체 크기 = (DB에 기록된 암호문 크기 — 관리자 `psql`로 `app.photo_storage_objects`의 해당 행 `"cipherByteSize"`·`"cipherSha256"`만 조회. `space_photos."byteSize"`는 복호화된 WebP 크기라 쓰지 않음) **AND** 객체 sha256 = `"cipherSha256"` **AND** 객체 앞부분에 이미지 서명(RIFF/WEBP·JPEG `FFD8FF`) 없음 **AND** a·b의 정상 복호화 조회 성공 |
| d | 앱 한도 | 5,000,001B 사진(요청 6,000,000B 이하가 되게) | 앱 413 `PHOTO_TOO_LARGE`(JSON 오류 본문) |
| e | ingress 한도 | 요청 본문 8MiB + 1B | NGINX 413(앱 로그에 요청 없음) |
| f | Garage 쿼터 | `bucket info`로 현재 사용량 U와 a 객체 크기 E(`"cipherByteSize"`) 확인 → **임시로** `--max-size <U + E/2>`(한 장도 들어가지 않는 크기) → a와 같은 사진 1장 업로드, 응답·DB·객체 수를 기록 → **결과와 관계없이(성공·실패·시간 초과·중단 모두) 즉시** `--max-size 5GiB` 복원 → `bucket info`로 5GiB 확인 → 그다음에 판정 → 같은 사진 업로드 | 기록된 쿼터 상태 업로드가 503(`PHOTO_STORAGE_UNAVAILABLE` 계열)·DB에 그 사진 기록 없음·객체 수 그대로 **AND** 복원 후 업로드 201(저장소 회복 대기 최대 60초, [space-hub-4] 5절 — 넘으면 불합격). 503을 못 봤으면 불합격 → **복원 확인 뒤에** 쿼터 값을 다시 계산해 재시험. 쿼터가 5GiB로 돌아왔는지는 §4 중단 시에도 먼저 확인한다(06-2 §4-5와 같은 "결과와 무관한 복원" 규칙) |
| g | 삭제 | a의 사진 삭제 | 200/204, Garage 객체 수 감소 |
| h | 삭제 실패 재시도·고아 정리 | 클러스터에서 실패를 만들지 않음 | **로컬 증거**([space-hub-4] T-S7, `qa/reports/B7/runs.md`)로 판정, 통과로 집계하려면 사용자 대체 검증 승인(jblog 결정 28과 같은 방식) |

**T-S6 NetworkPolicy** (출발 파드는 svc-space-hub에 같은 component 라벨, `app.kubernetes.io/name: nettest`. 대상 대조군 `nettest` ns·`target` 파드는 06-2 T-J6과 같음. 판정 전에 최종 정책 전체를 `k -n svc-space-hub get netpol -o yaml`로 받아 **component별 허용 합집합**을 표로 적고, 아래 기대가 그 합집합과 맞는지 먼저 확인)

| # | 출발 | 대상 | 기대 | 대조군 |
|---|---|---|---|---|
| 1 | component=backend | `oauth2.googleapis.com`·`www.googleapis.com`·`slack.com` IP:443 (IP는 관리자 맥에서 조회해 고정) | 성공 | — |
| 2 | component=frontend | #1 IP:443 | 실패 | #1 성공 |
| 3 | component=migration | #1 IP:443 | 실패 | #1 성공 |
| 4 | component=log-proxy | #1 IP:443 | 실패 | #1 성공 |
| 5 | component=backend | `nettest/target` 파드 IP:443·8080(다른 ns, 수신 제한 없음) | 실패 | nettest 안 → 같은 IP 성공. **space-hub egress의 사설 대역 차단 증거는 이 행** |
| 6 | component=backend | `jblog-postgres` Service:5432(다른 tenant) | 실패(참고) | — . 상대 tenant ingress 정책으로도 실패하므로 **egress 차단 증거로 집계하지 않는다**(#5가 증거) |
| 7 | component=backend | `10.43.0.1:443`, `192.168.64.2:6443` | 실패 기대 | nettest → 성공. **성공하면 시험을 멈추고** docs/06 차단 전제와 구현 차이로 기록 → 위험 수용 또는 보완을 별도 검수(06-2 #8, 편차 #44 참고) |
| 7b | component=backend | `192.168.x` 중 노드가 아닌 대상:443 | 실패 | 대상 없음 → jblog 결정 29와 같은 **대체 검증**(#5 실측 + 정책 `except` 정적 확인)을 사용자 승인 대상으로 둠 |
| 8 | component=frontend | `space-hub-backend` Service:8080 | 실패(SPA라 허용 없음) | ingress 경유(S8) 성공 |
| 9 | nettest 파드 | `space-hub-backend`·`-frontend` 파드 IP:8080 | 실패 | nettest → target 성공 |
| 10 | component=migration | `space-hub-postgres`:5432 | 성공 | — |
| 11 | component=frontend | `space-hub-postgres`:5432 | 실패 | #10 성공 |

#### 3-1. 관리자 일회성 Job (T-S8, 이후 운영 절차의 원본)
- 형식: 06-3 B5의 복사 방식 — 현재 `space-hub-migrate` Job spec을 복사해 `name`(`space-hub-admin-bootstrap-<n>` / `-mfa-recovery-<n>`)·라벨(`app.kubernetes.io/component: migration` 유지 → DB 허용·인터넷 차단)만 남기고, `command`를 [space-hub-4] 3절의 명령으로 바꾼다. 이미지 digest = 현재 backend digest. `activeDeadlineSeconds 600`, `backoffLimit 0`(같은 입력으로 자동 재시도하지 않음). 복사한 spec의 owner env(`PG*`·`DATABASE_URL`)는 그대로 둔다.
- 입력 연결(명시):
  - 1회용 Secret `space-hub-admin-input`: 관리자 맥 파일(600) → `k -n svc-space-hub create secret generic space-hub-admin-input --from-env-file=<파일>` → 파일 삭제. 컨테이너에는 `envFrom: [{ secretRef: { name: space-hub-admin-input } }]`(optional 아님 — 없으면 시작 실패가 맞음).
  - 최초 운영자 Secret 키: `BOOTSTRAP_EMAIL`·`BOOTSTRAP_NAME`(합성)·`BOOTSTRAP_PASSWORD`(키43)·`BOOTSTRAP_EXPIRES_AT`(지금부터 1시간 이내, UTC)·(재발급 때) `BOOTSTRAP_REISSUE=true`.
  - MFA 복구: Secret 키 `OFFLINE_MFA_USER_ID`·`OFFLINE_MFA_GRANT`(키43). 그리고 `env`에 `MFA_KEY_ID: prod-v1`(일반 값, S4 관리자 고정값과 같게), `MFA_ENCRYPTION_KEY`·`MFA_RECOVERY_SECRET`은 `valueFrom.secretKeyRef: { name: space-hub-app-env, key: … }`(값 복사 없음).
  - 생성 전 `k create --dry-run=server -o yaml`로 env 이름만 확인(값이 없는지).
- 판정: 종료 코드 + 로그의 결과 코드만 기록(stdout에 비밀값·개인정보가 없는지 로그를 한 번 훑어 확인, 있으면 중단·space-hub에 보고). 끝나면 `k delete job …`·`k delete secret space-hub-admin-input` → 둘 다 없음 확인.
- Job·Secret은 ArgoCD 관리 밖이다. `svc-space-hub`가 OutOfSync가 되지 않는지 확인하고, 되면 기록 후 지운다.

### S10. 에이전트 연결 (S0 확인 뒤)
- `bash bootstrap/renew-agent-kubeconfig.sh sample jblog space-hub`(스크립트는 인자로 준 서비스만 담은 `~/.kube/config`를 새로 만들므로 **기존 두 서비스를 반드시 함께** 적는다. 세 토큰 모두 30일 새로 발급 → 2027-01-09 갱신 일정도 이것으로 대체) → 스크립트는 기본 context를 첫 인자(`agent-sample`)로 두므로, 에이전트 세션의 확인 명령은 모두 **`kubectl --context agent-space-hub`**로 1회: `auth whoami` = `system:serviceaccount:svc-space-hub:agent-space-hub`, `get pods`, 가이드 §8 로그 조회, 다른 ns 조회 거부, `space-hub-postgres` port-forward는 열리나 DB 인증 불가(T-S3 에이전트 쪽), `.claude/settings.json` Edit 시도 deny 거부. 권한 우회 시험은 하지 않는다.

### S11. 백업·로그 화면 연결 (06 §6-1)
CronJob은 매일 03:00 KST(운영 백업, jblog 포함)다. 아래는 **예약 실행과 겹치지 않는 시간**(예: 10:00~20:00 KST)에 하고, 시작 전 오늘 03:00 실행이 Complete인지 확인한다.
1. **커밋 ②-a**: `platform/backup/cronjob.yaml` `suspend: true`만 → push → `backup` 앱 Synced → `k -n backup get cronjob backup -o jsonpath='{.spec.suspend}'` = `true` **AND** Active 0.
2. **커밋 ②-b**(suspend 유지): `config.yaml` `SERVICES: "jblog sample space-hub"`·`BUCKETS: "jblog-media sample-media space-hub-media"`, `cronjob.yaml` dump 컨테이너 env `SPACE_HUB_BACKUP_PASSWORD`(secretKeyRef `backup-secrets`), `platform/dozzle/deployment.yaml` `DOZZLE_NAMESPACE`에 `svc-space-hub`. → push → `backup`·`dozzle` 앱 Synced/Healthy, ConfigMap 값 확인.
3. 수동 Job: `k -n backup create job p7-check-1 --from=cronjob/backup --dry-run=client -o yaml > $SCRATCH/p7-check-1.yaml` → 아래 블록 그대로 실행(대상 파일 명시, 단언 하나라도 실패하면 `exit 1`로 생성까지 가지 않음, CLAUDE.md 함정: 문자열 고정)
```bash
F="$SCRATCH/p7-check-1.yaml"
HC=drill yq -i '(.spec.template.spec.initContainers[] | select(.name=="tools") | .env[] | select(.name=="HC_MODE") | .value) = strenv(HC)
  | (.spec.template.spec.containers[] | select(.name=="upload") | .env[] | select(.name=="HC_MODE") | .value) = strenv(HC)' "$F"
for path in '.spec.template.spec.initContainers[] | select(.name=="tools")' '.spec.template.spec.containers[] | select(.name=="upload")'; do
  [ "$(yq "[$path | .env[] | select(.name==\"HC_MODE\")] | length" "$F")" = 1 ] || exit 1
  [ "$(yq "$path | .env[] | select(.name==\"HC_MODE\") | .value | tag" "$F")" = '!!str' ] || exit 1
  [ "$(yq "$path | .env[] | select(.name==\"HC_MODE\") | .value" "$F")" = drill ] || exit 1
done
! grep -qw prod "$F" || exit 1
k create -f "$F"
```
4. 판정: Job Complete **AND** 로그에 `jblog`·`sample`·`space-hub` 덤프 3줄(TOC 개수)과 미디어 3줄 **AND** `완료: sets/<세트>` **AND** R2 세트에 `COMPLETE`·`backup-set.json`이 있고 그 안 대상 목록이 3개 서비스·3개 버킷(06-4 §3-2 형식, 키트 검증 규칙 — `10-recovery-kit.sh`의 세트 확인을 쓸 수 있으면 그것으로) **AND** healthchecks 운영 체크에 핑이 가지 않았음(drill 체크에만 기록).
5. 실패하면: 수동 Job 삭제 → ②-b를 되돌리는 커밋(suspend 유지) → 원인 확인. **suspend를 풀기 전에 운영 구성이 검증된 상태여야 한다.** 03:00 전까지 해결하지 못하면 ②-b를 되돌린 상태로 `suspend: false` 커밋(기존 jblog·sample 백업 유지)하고 다음 날 재시도.
6. 수동 Job 삭제 → **커밋 ②-c**: `suspend: false` → `{.spec.suspend}` = `false` 확인.
7. Dozzle(`https://u-server.<tailnet>.ts.net:8443`)에 svc-space-hub 파드가 보이는지 확인.
8. 다음 날 03:00 예약 실행 로그에 space-hub 덤프·미디어 줄, healthchecks 운영 체크 정상.

### S12. 마무리
- 문서: 이 문서 실행 기록, docs/06 §6 P7(P7a 완료), docs/01 §20(편차 번호), docs/README 결정 기록(D1~D8 → 결정 59~), CLAUDE.md "현재 상태".
- comms: P7a 완료, 다음 실제 릴리스 번호, P7b 준비 항목(사용자 준비: Google OAuth 운영 클라이언트, Slack 앱, 실제 운영자 정보, 개인정보 정책).

## 4. 중단 규칙과 복구

### 4-0. 모든 단계 공통 운영 규칙
- **infra push 관문**(편차 #29): 문서·comms·복구 커밋을 포함한 **모든 infra push 전에** `svc-space-hub`·`svc-jblog`·`svc-sample`의 operation이 Running이 아니고 실패 hook이 없음을 확인한다. 실패 대응·시험 중에는 로컬 커밋만 하고 끝난 뒤 push한다.
- **수동 refresh 금지**(편차 #39): 배포·값 반영 중 서비스 앱에 refresh annotation을 붙이지 않는다. 자연 반영(약 3분)을 기다리고, 관찰 제한은 단계별로 10분(배포·sync), 15분(migration 포함 sync)이다. 넘으면 §4 공통 중단 절차.
- **jblog 보호**: 각 단계 시작 전과 S8·S9 동안 30분마다 `svc-jblog` Synced/Healthy, 공개 사이트(`https://jblog.jsnspace.com/`·`/api/health`) 200, UptimeRobot 이상 알림 없음, 노드 메모리 사용 < 80%(약 8.8Gi). 하나라도 어긋나면 **새 시험을 시작하지 않고**, 진행 중 시험만 정리한 뒤 space-hub를 경로 A(`mode: recovery`)로 내려 원인을 본다. jblog 쪽은 건드리지 않는다.
- 차트 schema 변경이 필요해지면 값과 schema를 한 커밋에 바꾸지 않는다(CLAUDE.md 함정).

06-2 §5를 `svc-space-hub`·`space-hub-*` 이름으로 그대로 쓴다(공통 중단 절차 경로 A·B, autosync 중지·복원, DB 재생성은 합성 데이터 단계만). 차이:
- 경로 A의 "`mode: recovery` 커밋"은 그대로 쓸 수 있다(recovery = 앱 replicas 0, migration 없음).
- migration SQL 실행 중 실패(P3009)는 docs/06 §2-3 두 번째 행 → 관리자 resolve(06-3 B5 방식, 명령은 이미지 안의 Prisma CLI — 경로를 space-hub에 확인).
- 일회성 Job이 예상과 다른 결과(종료 코드·로그)면 Job·Secret을 지우고 중단, space-hub에 원인 보고 요청. 같은 입력으로 다시 실행하지 않는다.
- 사진 암호화 키를 잃는 상황을 만들지 않는다: `space-hub-app.env` 원본은 S2 직후 복구 키트에 들어가야 하고, 키트 `verify` 전에는 S7(첫 배포)로 넘어가지 않는다.
- 시험이 플랫폼 결함을 찾으면 그 자리에서 고치지 않고 기록 → 수정 계획 → Codex → 사용자 지시.

## 5. 완료 체크리스트 (P7a)
- [x] S0 에이전트 설정 병합 확인
- [x] S2 비밀값·복구 키트 `verify`(사용자 완료 보고)
- [x] S4·S5(역할 3개, read 없음)·S6·S7(`v0.1.0`, 메일 1통)·S8(migration 28개)
- [x] T-S1~9(T-S4 Google 왕복·T-S9 Cloudflare 경유는 P7b로 이월 표시)
- [x] S10 에이전트 연결, S11 백업 수동 1회
- [x] S11 예약 실행 포함(12-31 03:00)
- [ ] Dozzle 화면에서 `svc-space-hub` 확인(사용자, 권한은 관리자가 확인함)
- [x] svc-jblog·svc-sample 영향 없음(Synced/Healthy, jblog 공개 사이트 정상), 노드 메모리 기록, 시험 리소스·1회용 Secret 정리
- [x] 문서·comms

## 6. 위험

| 위험 | 대응 |
|---|---|
| 공개 중인 jblog에 영향(노드 메모리, NGINX 설정, 백업 실행 시간) | §7 예산, S8·S9 동안 jblog UptimeRobot 확인, NGINX 설정은 바꾸지 않음(Ingress 추가만) |
| 사진·MFA 키 분실 → 복구 불가 | S2 직후 키트 갱신·`verify`. 사진 키 교체는 `PHOTO_KEY_ID` `photos-prod-v<N>` 숫자 올림 + 옛 키 `PHOTO_READ_KEYS`(두 번 배포). **`MFA_KEY_ID`는 `prod-v1`만 허용, MFA 키 교체 미지원**([space-hub-6] 2): 값만 바꾸면 등록된 MFA를 못 읽음 → 교체가 필요하면 코드 변경 먼저(P7b 넘김) |
| 앱이 쓰지 않는 변수를 빈 문자열로 받으면 기동 거부([space-hub-6] 3: `GOOGLE_FLOW_ENCRYPTION_KEY`·`GOOGLE_REDIRECT_URI`·`PHOTO_READ_KEYS`·`RETENTION_CLEANUP_ENABLED`, `DEV_*` 존재, 값 끝 줄바꿈·공백·`APP_ORIGIN` 끝 `/`, 대문자 불 값) | 이 변수들은 valuesObject·값 파일에 **넣지 않음**(빈 값도 금지). 봉인은 `get_val`이 `printf '%s'`로 줄바꿈 없이 전달. 불 값은 소문자 문자열 `"false"`. S4 렌더링에서 확인 |
| 앱 비밀값끼리 같은 값 → 기동 거부 | `app-random43`이 중복 검사 |
| valuesObject `backend.env`와 값 파일 env 병합이 기대와 다름 | S4 렌더링 확인, 안 되면 관리자 env를 infra-apps PR로 옮기고 values-check로 지킴(재검수) |
| 일회성 Job이 개인정보를 로그에 남김 | P7a는 합성 데이터. 로그 확인 후 P7b 전 space-hub에 수정 요청 |
| GHCR 패키지가 private로 생성 → 이미지 pull 실패 | S7-3 확인, private면 사용자에게 공개 전환 요청(jblog는 자동 public) |
| `main`에만 있는 커밋 8개로 릴리스 PR 충돌 | S1-4에서 space-hub가 먼저 정리 |
| 에이전트가 deny 없이 1_infra를 고침(현재 상태) | S0을 맨 앞에, 그 전까지 comms 변경은 지금처럼 관리자가 diff 검토 후 커밋 |

## 7. 자원 예산 (차트 프리셋 기준)
- 평시 requests: postgres 256 + backend(m) 512 + frontend(xs) 64 + log-proxy 16 = **848Mi**, limits 512 + 768 + 128 + 32 = **1440Mi**.
- 최대(롤링 + migration 또는 일회성 Job): requests 848 + backend surge 512 + frontend surge 64 + Job(s) 256 = **1680Mi** < quota 2Gi, limits 1440 + 768 + 128 + 512 = **2848Mi** < 3Gi.
- 노드: 현재 requests 3198Mi + 848 = 약 4.0Gi / 11Gi, limits 6314 + 1440 = 약 7.6Gi(과다 할당 허용 범위, jblog 때와 같은 판단). 실사용은 S8에서 기록.

## 8. P7b로 넘길 일
- DB·버킷 재초기화(합성 데이터 제거, 결정 51 절차) → 실제 최초 운영자(사용자 정보, 1회용 Secret)
- Google OAuth 운영 클라이언트·Slack 앱 등록(사용자) → 비밀값 봉인 → 켜기 → T-S4 Google 왕복
- Cloudflare: route `space-hub.jsnspace.com`, WAF(내부 경로 없음 확인), **`/api` rate limit 결정**([space-hub-3]: 16명 동시 = 96회/10초), T-S9 Cloudflare 경유 실제 IP
- 개인정보 정책·접속기록 보존(`RETENTION_CLEANUP_ENABLED`) 결정
- space-hub 세트를 포함한 복원 확인, UptimeRobot, 1주 관찰
- **접속 로그의 query string**([space-hub-9]): Google callback `?code=…&state=…`가 NGINX 접속 로그(F5 기본 `log-format`, `$request`에 query 포함, 플랫폼에 별도 설정 없음 → Loki·Dozzle)에 남음. NGINX 설정은 jblog와 공유하므로 변경은 P7b 계획에서 따로 검수(서비스별 Ingress 주석 또는 전역 형식). Cloudflare 쪽도 P7b에서 확인
- MFA 키 교체 기능(`MFA_KEY_ID` 고정, [space-hub-6] 2)

## 10. Codex 1차 반영표 (반려 → v0.2)

| # | 구분 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 09 `seal`이 내부에서 `check`(모든 버킷 backup-ro 권한)를 실행 → S11로 미룬 권한 때문에 S2 중단 | S2를 `init → garage → check → seal`로 고정, `sealed-backup.yaml`은 S4 커밋에 포함 |
| 2 | 필수 | `MFA_KEY_ID`는 `space-hub-app-env`에 없음 → secretKeyRef면 CreateContainerConfigError | §3-1: `MFA_KEY_ID`는 일반 env, 나머지 2개만 secretKeyRef. 1회용 Secret은 `envFrom` 명시, dry-run으로 env 이름 확인 |
| 3 | 필수 | T-S2·4·7이 운영자 세션에 의존하는데 생성은 T-S8, 스크립트 범위에 T-S2 없음, 스크립트 관문 없음, [space-hub-5] 미반영 | S9 순서 1~6, S1-2 범위에 T-S2·세션 파일, S9 진입 조건 = 스크립트 병합·검토, `maxUploadMiB: 8`, T-S8 ④ 재발급 전 세션 200 → 뒤 401 |
| 4 | 필수 | `readRole: false`면 pg_hba에 read 행이 없어 역할과 무관하게 거부, `-d` 없음 | T-S3: 역할 부재는 카탈로그 조회(①)·pg_hba 확인(②), port-forward(③, `-d space_hub`)는 터널 성립·접속 거부만 |
| 5 | 필수 | S11이 구성 변경 뒤 suspend → 예약 실행과 경합, `--from`이 `HC_MODE=prod` 복사 | S11: suspend 커밋·Active 0 → 구성 커밋 → dry-run YAML에서 두 컨테이너 `HC_MODE: "drill"` 확인 → 생성, 판정에 `COMPLETE`·3개 대상 목록, 실패 시 되돌림, 예약 시간과 분리 |
| 6 | 필수 | T-S7 용량 시험 범위·복원 없음, 공유 Garage 중단 위험, 고아 정리 증거, 암호화 판정 약함 | T-S7 세부 a~h: 앱·ingress·쿼터 시험 분리, 쿼터는 임시 변경·복원 확인, Garage 중단·디스크 채우기 금지, h는 로컬 증거 + 대체 검증 승인, c는 저장 형식 + 정상 복호화 |
| 7 | 필수 | T-S6 #6은 상대 ingress로도 실패, 비노드 사설 IP·노드 접속 성공 시 처리 없음, 합집합 확인 없음 | #5를 egress 차단 증거로, #6은 참고, #7 성공 시 중단·검수, #7b 대체 검증, 합집합 표 먼저, 새 연결 |
| 8 | 권장 | 중단 규칙이 실행 지점과 분리, push 관문이 S11에만 | §4-0: 모든 push 관문, 수동 refresh 금지·관찰 제한, jblog 보호 기준과 space-hub만 내리는 기준 |

## 10-2. Codex 2차 반영표 (반려 → v0.3)

| # | 구분 | 지적 | 반영 |
|---|---|---|---|
| 5 | 필수(부분) | `grep -A0`로는 블록 YAML의 `value`가 안 보여 `drill` 검증 불가 | S11-3: yq로 `tools`(initContainer)·`upload`(container)의 `HC_MODE.value`를 `strenv`로 설정, 같은 경로를 읽어 개수·값·`!!str` 단언, 실패 시 생성 안 함 |
| 6 | 필수(부분) | WebP 재인코딩이라 원본 해시 비교 불가, 저장 형식에 머리말 없음, 쿼터 초과가 보장되지 않음 | T-S7 a·b: 첫 조회 해시를 기준값으로, c: 객체 크기·해시를 DB 기록과 비교 + 이미지 서명 없음 + 정상 조회, f: 실제 암호문 크기 E로 `U + E/2` 쿼터 → 503 관측 후에만 복원·회복(60초) 판정 |
| 9 | 권장 | image 없으면 Ingress 없음, log-proxy는 항상 1 | S4①·S5·§0 기대값 수정 |
| 10 | 권장 | 스크립트 기본 context가 `agent-sample` | S10: 확인 명령 모두 `--context agent-space-hub` |

## 10-3. Codex 3차 반영표 (반려 → v0.4)

| # | 구분 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수(부분) | `yq -i`에 입력 파일 없음, 단언 실패와 생성 연결 없음 | S11-3: 블록 명령(`F=…`, 모든 yq에 `"$F"`, 단언 실패 `exit 1` → `k create`까지 가지 않음) |
| 2 | 참고 | c의 컬럼 | `app.photo_storage_objects."cipherByteSize"`·`"cipherSha256"`로 확정, `space_photos."byteSize"` 미사용 |
| 5 | 필수 | 쿼터 복원이 503 관측에 묶임 | f: 결과와 무관하게 먼저 5GiB 복원·확인 → 판정, 재시험은 복원 확인 뒤, §4 중단 시에도 먼저 확인 |
| 6 | 필수 | 만료 시험이 사용한 코드의 재사용과 구별 안 됨 | T-S8 ⑥ 재사용(GA)·⑦ 만료(쓰지 않은 GB)·⑧ 정상 복원(GC)로 분리 |

## 11. 구축 기록

| 일시 (KST) | 단계 | 내용 |
|---|---|---|
| 2026-12-28 | S0·S1 | 결정 59. comms [A-6]으로 space-hub에 요청: ① 템플릿 deny 70개 병합(jblog와 같은 예외 3개) + `CLAUDE.md` 배포·플랫폼 절·플랫폼 값 표 ② `qa/` 클러스터 수용 시험 스크립트 ③ 합성 운영자 입력 형식 ④ 릴리스 PR 준비(Merge·태그 안 함). 다음: S2 스크립트 변경(D3) diff를 사용자에게 먼저 보임 |
| 2026-12-28 | S2 전 확인 | [A-7] 질문 → [space-hub-6] 답변: 키 이름·형식·값 일치(앱 설정 검사에 합성 키로 통과), `MFA_KEY_ID` 교체 미지원, 빈 문자열·줄바꿈 등 기동 거부 조건(§6 반영), 차트 `DATABASE_URL` `?schema=app` 한 개 확인. 합성 운영자 `p7a-admin@example.invalid` 허용(이메일 254자·로컬 64자, 이름 1~100자). space-hub는 [A-6] 1·2·4를 개발자 확인 뒤 시작 |
| 2026-12-28 22:23~22:25 | S2 | 스크립트 `1ce6e59`(D3). `admin space-hub --no-read` → `space-hub.env` 7키, Garage `space-hub-media`(쿼터 5.0GiB, 0객체)·`space-hub-media-rw`(RW)·`-ro`(R), `sealed-db.yaml`·`sealed-s3.yaml`. `app-random43` 4키(43자·서로 다름) → `space-hub-app-env` 봉인(4키, infra-apps 커밋 전이라 S5까지 scratchpad 보관, 원본으로 재봉인 가능). 09 `init`(SPACE_HUB_BACKUP_PASSWORD 생성) → `garage`(backup-ro → space-hub-media R) → `check` 통과 → `seal`(sealed-backup 12키, space-hub sealed-db에 BACKUP_PASSWORD, 4키). 평문 검사 없음, gitleaks(`-c .gitleaks.toml`) 없음. `tenants/space-hub/`·`sealed-backup.yaml`은 **S4 커밋까지 로컬 보관**(push하지 않음). 다음: 사용자 키트 write·verify, S3 |
| 2026-12-28 | S0 완료 | space-hub PR #129(`bb20534`) 관리자 검토 → **사용자 Merge**(`dev` `a0f2240`). `dev` settings deny 111개(기존 42 + 템플릿 69, 빠진 것은 합의한 3개뿐, settings 2파일 추가), allow·ask·hooks 그대로, `env.KUBECONFIG=""`. `CLAUDE.md` 배포·플랫폼 절·값 표 확인. S10 선행 조건 충족. [A-6] 2(시험 스크립트)는 space-hub B8 뒤, 4(릴리스 PR)도 B8 뒤 |
| 2026-12-28 22:34 | S3·S4 | 사용자: `/srv/db/space-hub`(`drwxrws--- 999`, jblog와 같음), 복구 키트 write·verify(22:28). S4 렌더링 확인(image 없음: 앱·migration·Ingress 0, image 있음: migrate `node dist/scripts/prod-migrate.js`·owner·`?schema=app`, Ingress `/api`·`/`·8m, backend replicas 1·512/768Mi·관리자 env 병합, 빈 값·금지 변수 0, 초기화 SQL read 없음·app 기본 권한 없음·backup 있음), dry-run 통과 → 커밋 `1ddfcc9` push. `tenants` Synced/Healthy, ns·quota·LimitRange·PV Available·NetworkPolicy 8·RBAC 2종·SealedSecret 2 → Secret 키 이름 일치, `backup-secrets` 12키. `svc-space-hub` Unknown(ComparisonError, 값 파일 없음, 예상). jblog 영향 없음 |
| 2026-12-28 22:41~22:47 | S5 | infra-apps PR #26(`change/space-hub/onboarding`, values-check 통과) → 관리자 squash merge `c6ad64a`. 자연 반영 약 4분 → `svc-space-hub` Synced/Healthy: `space-hub-postgres-0` Running, PVC Bound(`db-space-hub`), SealedSecret 3 True(`space-hub-app-env` 4키), log-proxy 1, 앱 Deployment·Job·Ingress 없음. DB: 역할 `space_hub_app`·`space_hub_backup`·`space_hub_owner`(read 없음), `app`·`public` 소유자 owner, `app` 권한 owner UC·app U·backup U, 기본 권한은 backup SELECT(app·public 표·시퀀스)와 함수 PUBLIC 실행 제거뿐(app 대상 없음). 노드 메모리 4694Mi(41%), 전체 앱 Synced/Healthy |
| 2026-12-28 22:48 | S6 | space-hub `main`은 ruleset이 아니라 **기존 브랜치 보호**(jblog는 ruleset) → 그 방식 그대로 필수 검사 `images` 추가(app 15368, strict 끔, enforce_admins·force push 금지·삭제 금지 유지). 태그 ruleset `deploy-tags-immutable`(id 30707892, jblog 29442777과 같은 규칙: `refs/tags/v*` update·deletion·non_fast_forward, bypass 없음). 변수 `DEPLOY_BOT_APP_ID`(jblog와 같은 값), 시크릿 `DEPLOY_BOT_PRIVATE_KEY`(`deploy-bot.pem` 표준입력). 다시 조회해 확인. deploy-bot 토큰은 `repositories: infra-apps`라 space-hub에 App 설치 불필요 |
| 2026-12-29 | S1·S7 준비 | [space-hub-9]: ① 릴리스 PR #132(`dev` `1db7366` → `main`, 충돌 없음, 필수 검사 3개 통과, `main`보다 0 뒤) 관리자 확인: `a0f2240` 이후 `.claude`·`CLAUDE.md`·`.github`·Dockerfile·`nginx.conf`·`backend/prisma`·`backend/scripts` 변경 없음, `850da8a` 이후 앱 코드는 `frontend/src/app/styles.css`만, deploy job 호출부 E4와 같음 → 사용자 Merge 요청. ② 수용 시험 스크립트 `qa/acceptance/`(PR #133, `dev`) 관리자 내용 검토 **통과**(S9 진입 조건): 접속 대상은 `http://127.0.0.1`·`localhost`만(redirect 안 따름), Node 내장 모듈만(의존성 없음), 출력은 통과/실패·상태 코드만, 비밀값은 저장소 밖 상태 폴더 `state.json`(600)·운영자 파일(600 강제)에만, 삭제는 이 실행이 만든 `P7A-<runId>-` 건물만. 실행 주의: `limits`는 backend Service 8080 port-forward(NGINX가 X-Real-IP 덮어씀), 재발급 Job은 `session`과 `reissued` 사이·MFA 전, 합성 회원·운영자는 P7b 재초기화로 제거. 맥 Node v24.22.3. ③ B8 결과 출시 차단 결함 없음 |
| 2026-12-29 21:56~22:02 | S7 | 사용자 PR #132 Merge(`379a819`, 트리 = 검토한 `1db7366`), `main` CI 통과 → 사용자 확인 후 관리자 태그 `v0.1.0`(annotated). 배포 워크플로 성공(약 3분) → infra-apps `1000ed9` `deploy(space-hub): v0.1.0` → 자연 반영, 22:02 `svc-space-hub` Synced/Healthy/Succeeded. GHCR 2개 익명 조회 200(공개) |
| 2026-12-29 | S8 통과 | migration Job Complete(40초), 28개 모두 finished·rollback 0, `btree_gist` 있음, `app` 표 57개 소유자 owner. app 계정: DDL 권한 없음(app·public·DB), `_prisma_migrations` 접근 없음. backup 계정: 57개 모두 SELECT, 쓰기 0. Job spec 10001·읽기 전용 루트·`/tmp`만·600초·backoff 1. backend·frontend Ready, 재시작 0, digest = infra-apps, 관리자 env 확인. NGINX 경유 `/`·SPA 경로 200, live·ready 200, `/api/없는경로` backend JSON 404. 외부 주소는 접속 안 됨(route 없음). 메모리 backend 121Mi·frontend 2Mi·postgres 59Mi·logs 4Mi, quota 848Mi/1440Mi. jblog 200 |
| 2026-12-29 22:07~22:31 | S9 완료(대체 검증 2건은 결정 60으로 승인) | 아래 §11-1 |
| 2026-12-30 | 결정 60 | 사용자: S9 대체 검증 2건 **승인**. ① T-S6 #7b(`192.168.x` 비노드 대상) = #5 실측 + 정책 `except` 정적 확인(jblog 결정 29와 같음) ② T-S7 h(삭제 실패 재시도·고아 정리) = space-hub 로컬 증거(jblog 결정 28과 같음, 공유 Garage를 멈추지 않음). S10 진행 지시 |
| 2026-12-30 04:35 | S10 관리자 확인 완료 | `renew-agent-kubeconfig.sh sample jblog space-hub` → `~/.kube/config` context 3개(기본 `agent-sample`), **만료 2027-01-29 04:35**. `--context agent-space-hub`: whoami 일치, 파드·`top`·로그 조회 됨. secrets 조회·exec·파드 삭제(dry-run)·nodes·다른 ns 5개 Forbidden, jblog·sample 계정은 svc-space-hub Forbidden. postgres port-forward는 열리나 app·owner·read 모두 `28000 no pg_hba.conf entry`. 로그 프록시는 svc-space-hub만 나오고 `svc-jblog` 질의는 0건. 에이전트 세션에서도 whoami·파드·로그 검색 성공([space-hub-10]) |
| 2026-12-30 04:43~04:58 | S11 수동 시험 통과, **12-31 03:00 예약 실행 확인 대기** | 오늘 03:00 예약 실행 Complete 확인 뒤 시작. ②-a `fe535eb`(중지, Active 0) → ②-b `b84d8a3`(SERVICES·BUCKETS·`SPACE_HUB_BACKUP_PASSWORD`·`DOZZLE_NAMESPACE`) → 수동 Job `p7-check-1`(drill) → ②-c `eb17fba`(재개, `suspend=false`). 세트 `2026-12-30T045228-p7-check-1`: 덤프 3개(TOC jblog 184·sample 23·space-hub 575), 미디어 38·0·1객체, 12초, 핑은 로그상 drill만. **R2에서 다시 읽어 확인**(읽기 전용 Job `p7-verify-1`): `COMPLETE`·`backup-set.json`(서비스 3·버킷 3), sha256 3개 일치, `pg_restore -l` 정상(space-hub 표 데이터 57개, 모두 `app`), `cryptcheck` 차이 0, 잠금 없음. Job 2개 삭제. Dozzle: 새 파드 Ready, SA가 svc-space-hub 파드·로그 조회 가능·Secret 불가(화면은 사용자 확인 대기). 합성 건물 1·사진 1장은 예약 실행 확인용으로 남김(P7b 재초기화 때 제거). 배포 결과 메일은 사용자가 수신 확인 |
| 2026-12-31 03:59 | **S11·S12 완료** | 예약 Job `backup-29977560`(03:00:00~03:00:20) Complete. 덤프 3개(TOC jblog 184·sample 23·space-hub 575), 미디어 jblog 38·sample 0·space-hub 1객체, `완료: sets/2026-12-31T030001-backup-29977560`(11초), `ping/success (prod)`. 전체 앱 Synced/Healthy. 로컬 시험 자격 증명 파일 삭제. 남은 것: Dozzle 화면 확인(사용자). 다음은 P7c [06-8](06-8-p7c-space-hub-demo.md) |

### 11-1. S9 수용 시험 결과 (2026-12-29, `v0.1.0`, 합성 데이터)

| T-S | 결과 | 실측 |
|---|---|---|
| 1 | 통과 | 첫 migration 28개. env만 바꾼 sync 2회(infra-apps PR #27 추가·#28 원복) 모두 새 Job Complete, `NO_CHANGE`(8·9초). 원복 뒤 값 파일이 배포 커밋 `1000ed9`과 같음 |
| 2 | 통과 | 합성 회원 2명 가입 → 승인 → 예약 201, 겹침 409 `SPACE_TIME_CONFLICT`, 취소 후 재예약 201. app 계정 DDL 없음(S8) |
| 3 | 통과 | `space_hub_read` 역할 0, pg_hba 줄 0, 터널 열림 후 `28000 no pg_hba.conf entry`. 맥에 `psql`이 없어 Node로 PostgreSQL 시작 메시지만 전송 |
| 4 | 통과 | 비밀번호 변경 강제 403, Origin·빈/위조 CSRF 403, MFA 등록 전 403, 쿠키 전부 Secure·HttpOnly·Lax. Google 왕복은 P7b |
| 5 | 통과 | DB 0개 22:17:26~22:18:02. live 200 연속 48회, ready 200×5 → 503×27 → 200×16, backend UID 동일·재시작 0. autosync 3개 앱 Git 값으로 복원 |
| 6 | 25/25 일치, #7b 대체 검증(결정 60) | busybox 1.37 digest 고정. 대조군 4 성공. backend만 Google·Slack 443 성공, frontend·migration·log-proxy 차단. backend → `nettest` 443·8080, API 서버 두 주소 차단. frontend → backend·postgres 차단, migration → postgres 성공, `nettest` → 앱 파드 차단 |
| 7 | a~g 통과, h 로컬 증거로 대체(결정 60) | a 201·조회 `image/webp` 211,110B / b 파드 교체 뒤 sha 동일 / c 객체 211,138B = `cipherByteSize`(+28B), sha = `cipherSha256`, 이미지 서명 없음 / d 413 `PHOTO_TOO_LARGE`(5,000,000B 초과·6,000,000B 초과) / e 8,744,394B → NGINX 413 / f 쿼터 316.7kB → 503 `PHOTO_STORAGE_UNAVAILABLE`, `space_photos`·객체 수 그대로 → 5GiB 복원 → 첫 시도 201. 추적용 `photo_storage_objects` `STAGED` 1행은 약 15분 안에 앱이 정리 / g 삭제 200, 객체 0 |
| 8 | ①~⑧ 통과 | ① 0 `CREATED` ② 3 `BOOTSTRAP_ALREADY_DONE` ③ 0 `REISSUED` ④ 0, 이전 세션 200 → 401 ⑤ 3 `MFA_ALREADY_ENROLLED`, 기존 세션 200 ⑥ GA 복구·재등록 성공, 재사용 401(재등록 뒤·복구 대기 중 두 상태) ⑦ GB 633초 뒤 401 ⑧ GC 복구·정상 로그인. Job·1회용 Secret 매번 0개, Job 로그에 입력 값 없음 |
| 9 | 통과 | 계정 6번째 429, 회원 검색 120회, IP 로그인 300회 뒤 429, 다른 계정·회원·IP 영향 없음. 헤더 없음·XFF만·잘못된 IP 400, 상태 확인 2경로 200 |

- 자원: backend 최대 관측 143Mi(20초 간격 `top`, 순간 최대는 놓쳤을 수 있음), 한도 768Mi, OOM·재시작 0 → 크기 `m` 유지, P7b 관찰 뒤 조정. 노드 42%. jblog 200·Synced/Healthy 유지, jblog 버킷 38객체 그대로.
- 정리: 시험 파드·`nettest` ns·건물·사진 삭제, 버킷 0객체. 합성 운영자 1·회원 2·감사 기록은 P7b 재초기화로 제거. 로그에 합성 이메일·비밀값 없음.
- 참고: ① migration Job의 `wait-db`(`pg_isready`)가 postgres 로그에 `rejects connection … user "postgres"` 1줄을 남긴다(정상, 차트 공통). ② 맥 `127.0.0.1:15432`는 space-hub 로컬 개발 DB(Docker) 포트 → port-forward에 쓰지 않는다. T-S3 첫 시도가 그쪽으로 갔다(시작 메시지만, 인증 시도 없음). ③ `mfa/reauth`는 `password`+`code`가 필요한데 space-hub `cluster-acceptance.mjs`는 `code`만 보낸다(운영자 MFA 확인 뒤 5분이 지나면 400) → [A-13]으로 전달, space-hub PR #135(`dev` `1f06d10`)에서 수정(관리자 diff 확인, `qa/`만 변경). P7b는 이 버전 이후를 쓴다.
