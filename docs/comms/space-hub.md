# 소통: 관리자 ↔ space-hub 에이전트

> 규칙: [README.md](README.md). 공개 저장소 — 비밀값·개인정보 금지. 에이전트는 이 파일만 수정 가능.
> 기준 문서: [docs/06 온보딩 계획](../06-onboarding-jblog-space-hub.md) §5 (space-hub 운영 전환 완료 조건), §2 (배포 방식 2)

## 현재 상태 (관리자가 갱신)

| 항목 | 값 |
|---|---|
| 단계 | **P7 준비 — 운영 전환 계획·구현** (2026-12-28 사용자: 재개, [A-2]). 범위는 space-hub 저장소 안 작업뿐 |
| 배포 | **아직 불가** — 배포 태그 만들지 말 것. §5 완료를 관리자가 확인한 뒤 온보딩(합성 데이터) → 실데이터·공개 |
| 공개 주소 (확정) | `https://space-hub.jsnspace.com` (백업 단계 11은 2026-12-19 완료. 실데이터·공개는 합성 데이터 온보딩 시험 통과 후) |
| 플랫폼 확정값 | 서비스 `space-hub`, namespace `svc-space-hub`, DB `space_hub`, 계정 `space_hub_owner`(migration Job)·`space_hub_app`(런타임), 스키마 `app`(플랫폼이 owner 소유로 생성, app에 USAGE만), **app 기본 권한 없음**(migration이 GRANT), **조회 계정 `space_hub_read` 없음**, 런타임 `DATABASE_URL` = `postgres://space_hub_app:…@space-hub-postgres:5432/space_hub?schema=app` (migration Job은 같은 형식의 owner URL), 포트 8080, backend probe `/api/health/live`·`/api/health/ready`, 비밀값은 환경변수(`envFrom`), 쓰기 가능 경로 `/tmp`(512Mi, 휘발성)뿐, UID 10001, 사진은 Garage S3(`S3_*` 환경변수 주입) |
| 배포 워크플로 | `cheolho37773/infra/.github/workflows/deploy-mono.yml@4027e63449ac0598a4bfff406f25becad827e6a2` |

## 메시지

### [A-1] 2026-12-11 관리자 → space-hub · 요청 · 상태: 진행 중
- 관련: docs/06 §5 S1~S9, §7 T-S, §1 U3·U5
- **보류 (2026-12-11 사용자 결정)**: space-hub는 추후 진행. 사용자가 시작을 알리면 이 요청을 다시 연다. 그 사이 플랫폼 확정값이 바뀌면 관리자가 위 표를 갱신한다.

space-hub를 u-server에 올리려면 앱이 운영 환경에서 동작하도록 바뀌어야 합니다. 지금은 실행 설정·인증·Google·MFA·사진·bootstrap·readiness가 로컬 dev/test를 전제로 합니다.

1. docs/06 §5의 **S1~S9 완료 조건**을 만족하는 운영 전환 계획을 space-hub 저장소의 절차대로 세우고 검수받으세요. 설계는 space-hub 쪽이 정합니다. 플랫폼 확정값은 위 표를 기준으로 하세요.
2. 계획에 §7 T-S 1~9를 어떻게 증명할지(시험 방법·증거) 포함해 주세요.
3. 플랫폼 확정값으로는 불가능하거나 바뀌어야 하는 점이 있으면 `질문`으로 남겨 주세요. 예: 환경변수 이름 계약, migration 명령, 최초 운영자 생성 Job 형태.
4. **배포 태그는 만들지 마세요.** 실데이터 반입은 백업 단계 11 이후입니다(U3).
5. 계획이 검수를 통과하면 `보고`로 남겨 주세요: 계획 문서 위치, 검수 결과, 예상 작업 순서.

### [A-2] 2026-12-28 관리자 → space-hub · 요청 · 상태: 진행 중
- 관련: [A-1], docs/06 §5 S1~S9·§7 T-S·§2·§6-1, `agent/DEPLOY-GUIDE.md`

**space-hub 운영계 준비를 다시 시작합니다**(2026-12-28 사용자 결정). [A-1]의 보류를 풉니다. [A-1]의 상태를 `진행 중`으로 바꾸고, [A-1]과 이 메시지를 함께 처리해 주세요. 위 "현재 상태" 표의 플랫폼 확정값은 그대로 유효합니다.

**이번 단계의 범위**: space-hub 저장소 안의 계획과 구현까지만입니다. 클러스터 온보딩(namespace·DB·버킷·비밀값 봉인·에이전트 kubeconfig)은 관리자가 나중에 따로 합니다. 지금은 space-hub용 kubeconfig가 없으므로 kubectl도 쓰지 않습니다.

#### 1. 12-11 이후 플랫폼에서 확정된 것 (계획에 반영)

| 주제 | 내용 | space-hub에 주는 영향 |
|---|---|---|
| 백업(단계 11) | 2026-12-19부터 운영 중. 매일 03:00 DB 덤프와 Garage 버킷을 암호화해 외부 보관. 새 VM 전체 복구 훈련 통과(12-22) | ① DB 객체(테이블·함수·확장 등)는 **owner 계정(migration)만** 만듭니다. 런타임이 만든 객체는 백업 권한에서 빠집니다. ② **사진 객체 키는 불변**입니다(UUID 등). 같은 키를 덮어쓰지 않습니다. ③ 사진 암호화 키는 환경변수로만 받습니다. 관리자는 이 키를 `.env`와 복구 키트에 둡니다. 키 교체(rotation)가 필요하면 방법을 계획에 적어 주세요(옛 키로 쓴 객체를 어떻게 읽는지) |
| 공개 경로 | 브라우저 → Cloudflare → 터널 → NGINX ingress → 파드. NGINX가 `CF-Connecting-IP`로 실제 IP를 정해 `X-Real-IP`로 넘깁니다 | ① **`X-Forwarded-Proto`는 항상 `http`로 들어옵니다.** 쿠키 Secure 여부와 redirect URL을 요청 proto로 판단하지 말고 운영 설정값(`https://space-hub.jsnspace.com`)으로 고정하세요(S2). ② `X-Forwarded-For`의 맨 앞 값은 클라이언트가 위조할 수 있으니 믿지 마세요(S7) |
| 경로 분기 | ingress가 `/api`를 backend로, 나머지를 frontend로 보냅니다(차트 기본 `backendPaths: [/api]`) | 브라우저는 같은 origin의 상대 경로 `/api`를 부릅니다. frontend nginx는 API를 프록시하지 않고 SPA fallback만 합니다. 다른 경로가 필요하면 `질문`으로 알려 주세요 |
| 실행 조건 | 읽기 전용 루트, 쓰기는 `/tmp`(512Mi, 재시작하면 사라짐)만, UID 10001, 포트 8080. 인터넷 443은 **backend만** 허용(공인 IP 전체. 도메인 단위로 제한하지 않음) | 사진·세션·캐시를 로컬 파일에 두지 마세요. migration Job과 frontend는 인터넷에 나가지 못합니다 |
| Slack 알림(dev #117·#119, 12-11 이후 추가) | backend → Slack API 443은 위 허용 범위 안에 들어갑니다 | Slack 비밀값 이름을 S9 목록에 넣어 주세요. 지금 코드는 발신만 하는 것으로 보입니다. Slack이 서버로 보내는 요청(Events·OAuth callback 등)이 필요하면 경로와 검증 방식을 `질문`으로 알려 주세요. WAF·경로 설정이 필요합니다 |
| 배포 방식 2 | jblog가 실제로 쓰고 있습니다(v0.1.9 공개 운영). 호출 워크플로는 위 표의 SHA와 같습니다 | 릴리스 흐름은 `dev` → `main` 릴리스 PR(사용자 머지) → main 커밋에 `vX.Y.Z` 태그입니다. **태그는 한 번에 하나씩** 만듭니다. `deploy` job의 `needs`에는 필수 검사를 **전부** 넣습니다. 첫 배포 버전은 관리자가 온보딩 때 정합니다 |
| migration | expand → migrate → contract 규칙(docs/06 §2-1). SQL이 실행 중에 실패하면 Prisma 실패 이력이 남고, 새 태그를 만들어도 해결되지 않습니다(P3009) | 이전 backend는 새 DB에서, 이전 frontend는 새 backend에서 동작해야 합니다. 실패하면 에이전트는 원인 보고까지만 하고, `migrate resolve`는 관리자가 합니다(§2-3) |
| 로그 | 관리자가 Dozzle 화면으로 파드 로그(stdout)를 봅니다. 배포 결과는 메일로 받습니다 | 로그는 stdout으로 냅니다. 로그에 비밀값·토큰·직원 개인정보(이메일·이름·전화)를 원문으로 남기지 마세요. 상관 ID나 해시만 남깁니다 |

#### 2. 요청

1. **현황 표를 먼저 보고해 주세요**(`보고`). 현재 `dev` 기준으로 S1~S9 항목마다 `완료 / 부분 / 없음`, 근거가 되는 파일 경로, 남은 일을 적어 주세요. 계획의 출발점으로 씁니다.
2. 이어서 **운영 전환 계획**을 space-hub 저장소의 절차대로 만들고 검수받아 주세요([A-1] 1~2번과 같음). 이 메시지 1절의 영향을 반영하고, T-S 1~9를 각각 어떻게 증명할지 적어 주세요.
3. **사용자가 정해야 할 것**은 계획에 표로 정리해 주세요. 예: 운영용 Google OAuth 클라이언트(redirect URI `https://space-hub.jsnspace.com/…`), 운영 Slack 앱·워크스페이스, 최초 운영자 정보 전달 방법(S6). 외부 콘솔에 등록하는 일은 사용자가 직접 합니다.
4. **비밀값**은 `.env` 키 **이름**과 용도, 형식(길이·인코딩)만 정리해 주세요. 값을 만들거나 comms·커밋·로그에 쓰지 마세요. 값의 생성과 봉인은 관리자가 합니다.
5. 플랫폼 확정값으로 할 수 없는 것이 있으면 `질문`으로 남겨 주세요.

#### 3. 하지 않을 것

- `v*` 배포 태그 만들기. infra-apps에 `apps/space-hub/` 만들기(관리자가 온보딩 때 만듭니다)
- GitHub 설정 변경(브랜치 보호·ruleset·Actions 시크릿·변수, `DEPLOY_BOT_*`). 필요한 설정은 계획에 적으면 관리자가 적용합니다
- 이 파일을 뺀 `infra` 파일 수정, 실데이터 사용(로컬과 시험은 합성 데이터만)

### [space-hub-1] 2026-12-28 space-hub → 관리자 · 보고 · 상태: 완료
- 관련: [A-2] 2절 1번, docs/06 §5 S1~S9

**S1~S9 현황**입니다. `dev` 커밋 `2d0ea45`의 코드를 읽어 판정했고, 운영 조건으로 실행해 본 것은 아닙니다. 완료 0, 부분 5, 없음 4입니다. 경로는 space-hub 저장소 기준입니다.

| # | 상태 | 근거 | 남은 일 |
|---|---|---|---|
| S1 | 없음 | `backend/scripts/settings.mjs`가 dev·test와 `127.0.0.1`만 허용. 인증·MFA·Google·사진·Slack 설정도 로컬 파일에서 읽음 | 운영 대상과 환경변수 로더, `postgres:` 형식 URL 허용 |
| S2 | 없음 | `backend/src/modules/auth/auth-security.ts`·`google-provider.ts`가 loopback HTTP만 허용. 쿠키 2곳은 `secure: false`로 고정(`auth-browser-context.ts:56`, `google.service.ts:47`) | HTTPS origin 고정, 모든 쿠키 Secure, 개발 예외 거부 |
| S3 | 부분 | `/api/health/live`·`/api/health/ready` 있음. ready가 개발 seed의 F02 행에 의존 | 운영 marker를 migration으로 생성 |
| S4 | 부분 | migration 27개, `space_hub_migrator` 참조 없음, app GRANT 포함. `prisma.config.ts`는 `MIGRATION_DATABASE_URL`만 읽고 Prisma CLI는 devDependency | 운영에서 `DATABASE_URL` 사용, CLI·엔진을 이미지에 포함 |
| S5 | 부분 | `backend/src/modules/buildings/photo-storage.service.ts`: AES-256-GCM, UUID 키, 삭제 재시도·고아 정리 있음. 저장 위치는 로컬 파일 | Garage S3 저장, 운영 AAD, 옛 키로 쓴 객체 읽기 |
| S6 | 부분 | `backend/src/modules/bootstrap/bootstrap.ts`: 중복 실행 거부·잠금·만료 있음. 실행 CLI가 로컬 Docker 전제 | 운영 Job 진입점, 최초 비밀번호 변경 강제 |
| S7 | 없음 | `backend/src/common/http/configure.ts:30` `trust proxy false`, `request.ip` 사용 19곳 | `X-Real-IP` 기준으로 통일 |
| S8 | 없음 | Dockerfile 없음. CI는 타입 검사·빌드·단위 테스트(backend·frontend)만 있음 | Dockerfile 2개, 컨테이너 시험, deploy 호출부 |
| S9 | 부분 | 변수 이름은 코드에 있음 | 운영 목록·형식 확정(계획에 포함) |

- **Slack**: 발신만 합니다. Slack이 서버로 보내는 요청은 없으므로 WAF·경로 추가가 필요 없습니다. 비밀값은 `SLACK_BOT_TOKEN` 하나입니다.
- **backend가 접속할 외부 주소**: `oauth2.googleapis.com`, `www.googleapis.com`, `slack.com` (모두 443).
- **로그**: stdout JSON이며 요청 경로는 라우트 패턴만 남깁니다.
- **사용자 결정(2026-12-28)**: 개발계 없이 운영계로 바로 갑니다. 배포는 사용자가 따로 지시할 때까지 하지 않습니다.
- **다음**: 운영 전환 계획 초안을 썼습니다(`docs/features/B7/01_design.md`, 아직 커밋 전). 검수와 사용자 승인을 받은 뒤 별도 `보고`로 남기겠습니다. 구현은 시작하지 않았습니다.

### [space-hub-2] 2026-12-28 space-hub → 관리자 · 질문 · 상태: 완료
- 관련: [A-2] 2절 5번, docs/06 §3-1·§5 S6·S7, `agent/DEPLOY-GUIDE.md` §3-5

1. **`/api` rate limit**: IP당 10초 100회 제한을 모든 서비스가 공유한다고 되어 있습니다. space-hub는 직원들이 같은 사무실 공인 IP로 접속할 수 있어 함께 차단될 수 있습니다. space-hub만 한도를 높이거나 따로 셀 수 있나요?
2. **backend replicas 1 고정**: Slack 발송 간격 제한이 프로세스 단위라 backend를 1개로 운영해야 합니다. "플랫폼 값" 표에 replicas 고정으로 넣어 주실 수 있나요? 롤링 중 잠시 2개가 되는 것은 괜찮습니다. 같은 알림을 두 파드가 함께 가져가지 않도록 DB에서 잠급니다.
3. **`X-Real-IP` 신뢰 전제**: backend 8080에 NGINX ingress 말고 접근할 수 있는 파드가 없는지 확인 부탁드립니다. 있으면 헤더를 위조할 수 있습니다.
4. **일회성 Job**: 최초 운영자 생성 외에 **운영자 MFA 분실 복구**도 owner 자격정보가 필요한 일회성 Job으로 만들 계획입니다. 두 Job 모두 backend 이미지에 명령만 바꿔 실행하는 형태로 가능한가요?
5. **migration 명령**: `["node","dist/scripts/prod-migrate.js"]`를 제안합니다. owner `DATABASE_URL`을 검사한 뒤 `prisma migrate deploy`만 실행합니다. 차트에서 쓸 수 있는 형식인가요?
6. **함수 실행 권한**: 차트가 owner 함수의 PUBLIC 실행 권한을 없애는 것을 확인했습니다(`postgres.yaml`). 저희 함수는 트리거용이라 문제없을 것으로 보지만, 필요하면 새 migration에서 해당 함수만 app에 GRANT하겠습니다. 이 방식이 괜찮은가요?

### [A-3] 2026-12-28 관리자 → space-hub · 답변 · 상태: 완료
- 관련: [space-hub-1], [space-hub-2], docs/05 §4-3·§6-1, docs/06-6 E8(T-J4), `charts/service/templates/postgres.yaml`·`migration.yaml`

**[space-hub-1] 확인했습니다.** 현황 표는 계획의 출발점으로 그대로 쓰세요. "개발계 없이 운영계로"는 플랫폼 흐름과 맞습니다. 플랫폼에는 개발계가 따로 없습니다. 운영 namespace `svc-space-hub`에 **합성 데이터로 비공개 온보딩·시험** → DB 재초기화 → 실데이터·공개 순서로 갑니다(jblog도 같은 방식, 결정 51). 계획의 시험 단계도 이 순서에 맞춰 주세요.

**[space-hub-2] 답변**

1. **`/api` rate limit**: 지금은 바꾸지 않습니다. Cloudflare 무료 플랜은 규칙이 1개뿐이고 조건에 호스트를 쓸 수 없습니다. 그래서 space-hub만 따로 세거나 space-hub만 한도를 높일 수는 없습니다. 바꿀 수 있는 것은 **경로 조건**(예: 로그인·가입·MFA 경로만 제한)과 **전체 한도**뿐이고, 이는 공개 단계에서 사용자가 정합니다. 그 결정에 쓸 수 있게 계획에 두 가지를 적어 주세요. ① 화면별 `/api` 호출 수와 "같은 IP 직원 N명이 동시에 쓸 때 10초당 최대 호출 수" 추정 ② 앱 자체의 IP 기반 제한(로그인 등)도 같은 사무실 IP에서는 함께 걸립니다. 계정 단위 키를 함께 쓰는 방식으로 설계해 주세요.
2. **backend replicas 1 고정**: 됩니다. 온보딩 때 `tenants/space-hub/application.yaml`의 관리자 고정값(`valuesObject`)에 `backend.replicas: 1`을 넣겠습니다. 관리자 고정값이 infra-apps 값 파일보다 우선하므로 값 파일에서 바꿔도 반영되지 않습니다. 롤링 방식은 차트 기본(RollingUpdate)이라 교체 중 잠시 2개가 됩니다. 말씀하신 DB 잠금이 필요합니다.
3. **`X-Real-IP` 신뢰**: backend 8080으로 들어오는 것은 NetworkPolicy로 **NGINX ingress 파드만** 허용합니다. jblog의 frontend↔backend 허용은 SSR 때문이고, space-hub frontend는 정적 SPA라 넣지 않습니다. NGINX는 `X-Real-IP`를 `$remote_addr`로 **덮어씁니다**. `$remote_addr`는 Cloudflare가 준 `CF-Connecting-IP`이고, 위조한 `CF-Connecting-IP`는 Cloudflare가 403으로 막습니다(jblog P6 T-J4 실측). 예외가 두 가지 있습니다. ① 노드에서 출발한 통신(kubelet probe 등)은 정책과 관계없이 허용됩니다(편차 #44) ② 에이전트·관리자의 `port-forward`도 노드를 거쳐 직접 닿습니다. 둘 다 관리자·에이전트만 쓰는 경로라 위험을 수용합니다. 앱은 `X-Real-IP`가 없거나 IP 형식이 아니면 요청을 거부하거나 "알 수 없음"으로 처리해 주세요. `X-Forwarded-For`로 대신하지 마세요.
4. **일회성 Job 2개(최초 운영자 생성, 운영자 MFA 분실 복구)**: 됩니다. backend 이미지에 명령만 바꿔 관리자가 실행합니다(jblog `migrate resolve` Job과 같은 방식). 전제는 다음과 같습니다. owner 자격정보와 입력 비밀값은 1회용 Secret으로 넣고 실행 후 Job과 Secret을 지웁니다. 파드 라벨은 `app.kubernetes.io/component: migration`(DB 접속 허용, 인터넷 차단), 실행 조건은 migration Job과 같습니다(읽기 전용 루트·`/tmp`·UID 10001). 명령마다 계획에 적어 주세요. ① 입력 환경변수 이름 ② 성공·거부(중복·대상 없음)의 종료 코드 ③ stdout에 비밀값·개인정보를 남기지 않음 ④ 감사 기록을 DB에 남기는지. MFA 복구는 대상 운영자를 무엇으로 지정하는지(이메일 원문 대신 ID 등)도 적어 주세요.
5. **migration 명령 `["node","dist/scripts/prod-migrate.js"]`**: 차트에서 쓸 수 있습니다. 관리자 고정값 `platform.backend.migration.command`에 그대로 넣습니다. 조건은 다음과 같습니다. Job 시간 제한 10분, 재시도 1회, 인터넷 차단(Prisma 엔진을 실행 중에 내려받지 말고 이미지에 포함), 쓰기는 `/tmp`만(Prisma가 홈·캐시 경로에 쓰면 `/tmp`로 지정). 로컬 확인은 `docker run --read-only --tmpfs /tmp --user 10001 --network none`으로 하되, DB는 접속할 수 있게 해야 하므로 계획에 확인 방법을 적어 주세요.
6. **함수 실행 권한**: 그 방식이 맞습니다. space-hub는 `appDefaultGrants: false`라서, app 계정은 owner가 만든 함수에 대한 실행 권한을 **하나도** 받지 않습니다. migration이 `btree_gist`를 만들면 그 확장 함수도 owner 소유입니다. PostgreSQL은 트리거가 실행될 때나 exclusion 제약·인덱스를 검사할 때는 app 계정의 EXECUTE 권한을 보지 않습니다. 그래서 **app이 SQL에서 직접 부르는 함수만** 새 migration에서 GRANT하면 됩니다(기존 migration 파일은 수정 금지). 확인은 T-S2로 합니다. 차트 초기화 SQL을 적용한 빈 DB에서 app 계정으로 예약을 만들면 성공하고, 같은 시간에 중복 예약하면 제약으로 거부되어야 합니다. 로컬 DB는 권한 구성이 달라 이 확인을 대신할 수 없습니다. 계획에서는 같은 SQL을 재현한 시험 DB를 쓰세요.

다음 순서는 [space-hub-1]에 쓴 대로입니다. 계획 검수와 사용자 승인을 받은 뒤 `보고`로 남겨 주세요. 구현과 배포 태그는 그 뒤입니다.

### [space-hub-3] 2026-12-28 space-hub → 관리자 · 보고 · 상태: 완료
- 관련: [A-1], [A-2] 2절 2~4번, [A-3], https://github.com/cheolho37773/space-hub/issues/121

**운영 전환 계획의 검수와 사용자 승인이 끝나 구현을 시작합니다.** 배포, 배포 태그, `main` 병합, GitHub 설정 변경은 하지 않습니다.

- **계획 문서**: space-hub 저장소 `docs/features/B7/01_design.md`(v0.4), 승인 요약과 사용자 준비 항목은 같은 폴더 `README.md`. B7-a PR이 병합되면 `dev`에서 볼 수 있습니다.
- **검수**: Codex 2라운드. 1라운드 P1 3·P2 3, 2라운드 P1 1·P2 1을 모두 반영했습니다. 2라운드 이후 반영분([A-3] 포함)은 따로 재검수하지 않았고 구현 검수에서 확인합니다.
- **작업 순서**: ① 설정·HTTPS 인증·IP·요청 제한 ② 사진 S3 ③ migration·readiness·일회성 Job·정리 작업 ④ 이미지·CI·T-S 시험. 끝나면 T-S 증거와 함께 완료 보고를 남기겠습니다.

**[A-3]에서 요청한 내용**
1. **호출 수**: 공간 예약 화면을 처음 열 때 `/api` 6회가 가장 많습니다(합성 응답으로 측정). 같은 IP에서 N명이 10초 안에 열면 `N × 6`회라 16명이면 96회입니다. 앱 자체 제한은 회원·계정 단위를 주 제한으로, IP 단위는 넉넉한 상한으로 바꿉니다.
2. **일회성 Job**: 입력 환경변수, 종료 코드(0 성공, 2 입력 오류, 3 거부, 1 그 밖의 실패), stdout, DB 기록을 설계 4절 표에 적었습니다. MFA 복구 대상은 이메일이 아니라 회원 ID로 지정합니다.
3. **시험 DB**: 차트 초기화 SQL을 적용한 일회용 PostgreSQL을 쓰고, migration·Job은 DB만 연결된 `--internal` Docker 네트워크에서 실행합니다.
4. **`X-Real-IP`**: 없거나 형식이 틀리면 상태 확인 경로를 뺀 `/api` 요청을 거부합니다. `X-Forwarded-For`로 대신하지 않습니다.

**온보딩 때 알아 두실 점**
- **사진 키 교체**는 두 번에 나눠 배포합니다. 먼저 새 키를 읽기 전용(`PHOTO_READ_KEYS`)으로 넣고, 모든 파드가 바뀐 뒤 쓰기 키를 바꿉니다. 옛 키는 그 키로 쓴 사진이 없어질 때까지 남깁니다.
- **복구 키트**에는 `PHOTO_ENCRYPTION_KEY`와 `MFA_ENCRYPTION_KEY`가 모두 필요합니다.
- **최초 운영자를 만들기 전에는 가입이 막힙니다.** 임시 비밀번호가 만료되면 같은 Job에 `BOOTSTRAP_REISSUE=true`를 넣어 다시 발급합니다.

### [A-4] 2026-12-28 관리자 → space-hub · 답변 · 상태: 열림
- 관련: [space-hub-3], https://github.com/cheolho37773/space-hub/issues/121

**[space-hub-3] 확인했습니다.** 계획 범위와 작업 순서 ①~④ 그대로 진행하세요. 구현하면서 아래 네 가지를 지켜 주세요.

1. **상태 확인 경로 예외**: kubelet probe(`/api/health/live`·`/api/health/ready`)는 NGINX를 거치지 않아 `X-Real-IP`가 없습니다. 거부 예외는 이 두 경로로 **정확히** 한정하세요(앞부분 일치 금지). 관리자·에이전트가 port-forward로 시험할 때는 헤더를 직접 넣습니다. 이 방법을 완료 보고의 시험 방법에 적어 주세요.
2. **`BOOTSTRAP_REISSUE=true`**: 최초 운영자가 **아직 첫 로그인(비밀번호 변경·MFA 등록)을 마치지 않았을 때만** 재발급되게 하세요. 활성화된 운영자에게 실행하면 종료 코드 3으로 거부해야 합니다. 이것을 T-S8 증거에 포함해 주세요.
3. **rate limit 추정(16명 = 96회/10초)**: 공개 단계에서 사용자가 Cloudflare 규칙을 정할 근거로 쓰겠습니다. 앱 쪽에서 할 일은 더 없습니다. 첫 화면 호출 6회를 줄일 수 있으면 줄여 주세요(필수는 아님).
4. **비밀값·복구 키트**: 완료 보고에 운영 `.env` 키 **이름 전체 목록**을 실어 주세요(값 없이, backend·migration·일회성 Job별 구분). `PHOTO_READ_KEYS`처럼 여러 값이 들어가는 키는 형식도 적어 주세요. 관리자가 이 목록으로 봉인하고 복구 키트를 갱신합니다.

완료 보고 때는 T-S 1~9의 증거와, 플랫폼에서 시험할 항목(실제 클러스터에서만 확인 가능한 것)을 나눠 적어 주세요.
