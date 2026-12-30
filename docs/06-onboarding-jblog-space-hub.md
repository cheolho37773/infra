# 06. jblog · space-hub 온보딩 계획 (v0.3)

> 상태: **구축 중** (Codex 2차 조건부 승인 → 조건 반영, 2026-12-11 사용자: U1~U7 추천안 확정 + 구축 지시). 근거: docs/01(A안 v4.0), docs/04(NAS), docs/05(외부 공개), agent/DEPLOY-GUIDE.md
> 조사 기준: 2026-12-11, `jblog` dev `bd80829`, `space-hub` dev `41f139e`

| 버전 | 내용 |
|---|---|
| v0.1 | 초안. Codex 1차: **반려** (필수 10, 권장 6, 참고 2) |
| v0.4.6 | 2026-12-28: **P7 재개**(결정 58). space-hub 에이전트에 [A-2] 요청: S1~S9 현황 보고 → 운영 전환 계획. 12-11 이후 확정된 플랫폼 사항(백업·공개 경로·Slack 발신) 안내 |
| v0.4.5 | 2026-12-19: **P5 완료**(백업 단계 11, [06-4](06-4-p5-backup.md) §9). §6-1 새 서비스 백업 연결 체크리스트. 다음 P6(jblog 실데이터·공개)은 사용자 지시 대기 |
| v0.4.4 | 구축(2026-12-17): **P4b 완료 = P4 완료**([06-3](06-3-p4b-jblog-migration-drills.md) §9). B1 v0.1.3 expand → B2 infra-apps #19 revert(T-M11② 통과) → B3 v0.1.4 운영 의도 실패(P0001, 전체 롤백) → B4 v0.1.5도 P3009 → B5 관리자 `resolve --rolled-back` → B6 수동 Sync로 v0.1.5 반영(T-M9② 통과, 스키마 = 시작 전, 이력 9행). jblog 원인 보고 [jblog-20] 일치. 결정 37(시간 기준 T), 편차 #29. 다음 P5 |
| v0.4.3 | 2026-12-16: **P4b 계획** [06-3](06-3-p4b-jblog-migration-drills.md)(Codex 5차 승인, 결정 31~36). jblog 시험 릴리스 v0.1.3~v0.1.5로 T-M11②·T-M9②. jblog에 [A-15] 요청 |
| v0.4.2 | 구축(2026-12-16): **P4a 완료**([06-2](06-2-p4-jblog-onboarding.md) §12-4). S11 가이드 방식 2 반영(Codex 4차 승인), jblog 설정 병합(PR #199, `dev` `1163536`) 관리자 확인, jblog 에이전트 연결 확인([jblog-13]: whoami·pods·로그 조회·settings Edit deny). 다음 P4b(별도 계획) |
| v0.4.1 | 구축(2026-12-16): **P4 2부 실행**([06-2](06-2-p4-jblog-onboarding.md) §11, Codex 10차 2부 승인, 사용자 지시). T-J1~J4·J7, T-M10, T-M11①, T-M12(새 태그 + 재실행), T-M9① 통과. T-J5 #7·T-J6 #8b는 대체 검증 승인(결정 28·29), T-J8은 권한 통과·`jblog_read` DB 확인 대기, 가이드 병합은 별도 검수. 시험 리소스 전부 정리 |
| v0.4.0 | 구축(2026-12-16): **P4 1부 완료**([06-2](06-2-p4-jblog-onboarding.md), Codex 6차 1부 승인, 결정 22~27). `tenants/jblog`(recovery로 생성 → `v0.1.0` 반영 확인 → normal), Garage `jblog-media`, 비밀값 4개 봉인(`bootstrap/onboard-secrets.sh`), infra-apps PR #8(env·size·app-secret), `v0.1.0` 첫 배포(T-M3: migration 6개 → backend → frontend Ready), T-M4②(`v0.0.11` 태그 검사 실패) 통과. 2부(앱 시험·롤백 게이트·에이전트)는 jblog 답변 반영 후 재검수, P4b는 별도 계획 |
| v0.3.4 | 2026-12-16: **P3b 완료.** 사용자 결정 20(B4 GHCR 읽기 거부: 패키지 public이라 실환경 재현 불가 → 하니스 L2-4를 대체 검증으로 승인), 결정 21(T-M6: B3 + L4b 부분 증거를 대체 검증으로 승인). jblog에 결과 공지([A-9]). 다음은 P4 |
| v0.3.3 | 구축(2026-12-15): **P3b 워크플로 시험 실행**([06-1](06-1-p3b-test-procedure.md) §8, 절차서 Codex 4차 승인). 태그 v0.0.1~v0.0.10, T-M1·2·4①·5·5b·7·8 통과(C2에서 대기 실행 취소 재현·rerun 복구). B4(GHCR 읽기 거부)는 패키지가 이미 public이라 보류, T-M6은 부분 증거 → 사용자 대체 검증 승인 대기. GHCR 패키지는 첫 push 때 public으로 생성됨(공개 작업 불필요). infra-apps `apps/jblog` = v0.0.10 → P4는 `v0.1.0` 반영 뒤 tenants 추가 |
| v0.3.2 | 구축(2026-12-14): **P3b 준비 일부.** jblog `main 보호`에 필수 검사 8개 추가(strict 끔, J8 dev 머지 후, [A-8]). jblog에 `DEPLOY_BOT_APP_ID`(변수)·`DEPLOY_BOT_PRIVATE_KEY`(시크릿) 등록, 태그 ruleset `deploy-tags-immutable`(`v*` 수정·삭제 금지, sample과 같은 규칙) 추가. §4 backend env에 `MEDIA_STORAGE=s3` 추가(누락, [jblog-8]). infra-apps `apps/jblog/` 빈 값 파일(`backend: {}`·`frontend: {}`, env는 P4): main 규칙(PR + values-check)과 values-check의 "온보딩된 서비스만" 검사 때문에 PR로 못 넣음 → **사용자 결정 A**: ruleset `main-protection`을 잠깐 끄고 커밋 1개(`c1487ad`) push 후 즉시 다시 켬(약 1분, 다시 조회해 `active`·규칙 4개·bypass deploy-bot만 확인). values-check는 그대로 둠. GHCR 공개는 첫 push 후 |
| v0.3.1 | 구축: P1(차트 C1~C8)·P2(`deploy-mono.yml`) 완료, Codex 구현 검수 조건부 승인 → checksum 주석 문자열 고정·스키마 식별자 인용·actionlint 통과 반영 |
| v0.3 | Codex 2차: **조건부 승인** (1차 18건 중 해결 10·부분 8·미해결 0, 새 지적 필수 5·권장 2·참고 1). 조건 전부 반영 (§11-2) |
| v0.2 | 1차 지적 반영 (반영표 §11). 주요 변경: space-hub 운영 전환을 "space-hub 쪽 계획·검수 완료"를 시작 조건으로 분리하고 완료 조건 명시, jblog quota requests 포함 재계산, Next 캐시 설계 확정 조건, 방식 2 호환성·migration 실패 복구·writer 전환 규칙, CI 필수 검사 의존, 재사용 워크플로 호출 계약, 양방향 NetworkPolicy·거부 시험, 롤백·취소 절차 재작성, C3+C9를 `platform.db.schema`로 통합 |

## 0. 요약

| 항목 | jblog | space-hub |
|---|---|---|
| 내용 | 개인 기술 블로그 (공개 읽기 + 관리자 1명) | 사내 회의실·상담실 예약 (회원 가입·승인·MFA, 개인정보) |
| 저장소 | `cheolho37773/jblog` 공개, 기본 `dev`, `main`은 머지 안 함 | `cheolho37773/space-hub` 공개, 기본 `main`, 작업 `dev` |
| 구조 | 한 저장소: pnpm 워크스페이스(turbo), Node 24 | 한 저장소: 폴더별 pnpm 잠금 파일, Node 24 |
| backend | NestJS 12 + Prisma 7 + PostgreSQL (public 스키마) | NestJS 12 + Prisma 7 + PostgreSQL (스키마 `app`, 테이블·컬럼 단위 GRANT) |
| frontend | **Next.js 16 SSR** (standalone) | **React 19 + Vite 정적 SPA** |
| 배포 준비 | Dockerfile 2개·CI 있음 (배포 "보류" 상태) | Dockerfile·CI 없음, **실행 설정·인증·사진·bootstrap이 로컬(dev/test) 전용** |

핵심 결론:
1. 두 서비스는 **한 저장소에서 backend·frontend를 함께 배포하는 방식 2**가 필요하다. 기존 분리형(방식 1, sample)은 그대로 둔다.
2. 플랫폼 차트에 **관리자 고정값**을 추가한다 (C1~C8, 기본값 = 현재 동작).
3. 앱 작업: jblog는 중간 규모(§4), space-hub는 **운영 전환 자체가 큰 작업**(§5) → space-hub 쪽 계획·검수 완료가 온보딩 시작 조건.
4. **실데이터 최초 반입 전에 백업(단계 11)** 완료 (docs/01 §12-0). 그 전 비공개 시험은 합성 데이터만.
5. 순서: **플랫폼 변경 → jblog(비공개·합성 데이터) → 백업 단계 11 → jblog 실데이터·공개 → space-hub(앱 준비 확인 후 같은 순서)**.

## 1. 사용자 결정 (2026-12-11 전부 추천안으로 확정)

| # | 질문 | 추천 | 이유 |
|---|---|---|---|
| U1 | 주소 | `jblog.jsnspace.com`, `space-hub.jsnspace.com` | 결정 19(서비스마다 DNS), 서비스 이름 = 서브도메인 |
| U2 | jblog 릴리스 흐름 | `dev` → `main` **릴리스 PR**(사용자 머지, main 대상 CI 필수 통과) → main 커밋에 태그 | 플랫폼 규칙(main 커밋만 배포) 유지. jblog의 "main = 릴리스용"과 일치. jblog `CLAUDE.md`·README의 "dev→main 머지 안 함" 규칙을 **먼저 수정** |
| U3 | 실데이터·공개 시점 | **백업 단계 11 완료 후 실데이터 반입·공개**. 그 전은 합성 데이터로 비공개 검증만 | 백업 없이 실데이터를 넣으면 VM·SSD 고장 시 복구 불가 |
| U4 | backend 인터넷 통신 | backend 파드만 **공인 IP의 TCP 443** 허용 | OAuth(GitHub·Google) 필수. NetworkPolicy는 도메인 제한 불가. **도메인 제한·SSRF 방어 아님** (위험 수용, 대안 §9) |
| U5 | space-hub 에이전트 DB 조회 | **`space_hub_read` 계정 없음** (jblog는 기존대로) | 직원 개인정보가 AI 제공자에게 갈 수 있음. 단 RBAC의 port-forward 권한은 그대로라 "DB 인증 불가"로 막는 것 |
| U6 | svc-sample | 유지 (플랫폼 변경 시험장) | 예산 안 (§8). 백업 도입 후 재계산 |
| U7 | jblog "PR 머지 금지" 규칙과 infra-apps 설정 PR | jblog 규칙은 jblog 저장소에만 적용, infra-apps 설정 PR은 가이드대로 자동 머지. **jblog CLAUDE.md에 이 예외를 명시한 뒤 적용** | 가이드 §6 흐름 유지 |

## 2. 배포 방식 2종 (플랫폼)

| | 방식 1: 분리형 (기존, sample) | 방식 2: 한 저장소형 (신규) |
|---|---|---|
| 태그 | 저장소마다 `vX.Y.Z` | 저장소에 `vX.Y.Z` 하나 → backend·frontend 함께 |
| 워크플로 | 서비스 `ci.yml`에 deploy job 포함 (sample 복사) | 서비스 `ci.yml`의 필수 검사 job들 → **infra 재사용 워크플로** `deploy-mono.yml`을 **커밋 SHA 고정 호출** |
| infra-apps 커밋 | 컴포넌트별 `deploy(<svc>/<comp>): vX` | 커밋 1개에 두 파일, 제목 `deploy(<svc>): vX` |
| 역대 최고 버전 | 자기 파일의 `deploy(<svc>/<comp>)` | 두 파일 이력의 `deploy(<svc>)`·`deploy(<svc>/(backend|frontend))` 전체 최댓값 |
| 배포 순서 | 에이전트가 backend 먼저 | sync wave: migration Job(0) → backend(1) → frontend(2), 한 sync |

### 2-1. 규칙
- **한 서비스의 writer는 하나.** 서비스는 방식 1 또는 2 중 하나만 쓴다. 전환할 때는 ① 구형 deploy job 제거 머지 ② 실행 대기·진행 중인 구형 실행이 없음을 확인 ③ 신형 첫 태그는 기존 최고보다 높게. jblog·space-hub는 처음부터 방식 2라 구형 writer가 없다. sample(다른 서비스)은 방식 1 유지 — 서비스가 달라 충돌 없음.
- **원자성 없음 → 호환성 필수.** wave는 순서만 보장한다. migration 동안 이전 backend가, backend 교체 동안 이전 frontend가 돈다. 따라서 가이드 §5 expand → migrate → contract를 방식 2에도 적용: **이전 backend ↔ 새 DB**, **이전 frontend ↔ 새 backend**가 동작해야 한다. 깨지는 변경(컬럼 삭제·이름 변경, API 계약 삭제)은 두 번의 릴리스로 나눈다.
- 한쪽 컴포넌트만 바뀌어도 둘 다 새 버전으로 배포된다 (수용).

### 2-2. 재사용 워크플로 호출 계약
```yaml
# 서비스 저장소 .github/workflows/ci.yml (발췌)
on:
  push: { branches: [main], tags: ['v*.*.*'] }
  pull_request: { branches: [dev, main] }        # 릴리스 PR(main 대상)도 전체 검사
jobs:
  # lint, test, integration, build, docker … (서비스 자체 job)
  deploy:
    if: startsWith(github.ref, 'refs/tags/v')
    needs: [lint, test, integration, e2e, build, contract, docker, ownership-check]   # jblog 기존 필수 검사 8개 전부 (J8)
    permissions: { contents: read, packages: write }
    uses: cheolho37773/infra/.github/workflows/deploy-mono.yml@<40자 SHA>
    with:
      service: jblog
      backend-dockerfile: backend/Dockerfile
      frontend-dockerfile: frontend/Dockerfile
      frontend-build-args: |
        NEXT_PUBLIC_SITE_URL=https://jblog.jsnspace.com
    secrets:
      deploy-bot-private-key: ${{ secrets.DEPLOY_BOT_PRIVATE_KEY }}
```
`deploy-mono.yml` (infra):
- `on: workflow_call` — inputs: `service`(`^[a-z][a-z0-9-]{1,20}$` 검사), `backend-dockerfile`, `frontend-dockerfile`, `context`(기본 `.`), `frontend-build-args`(`^[A-Z][A-Z0-9_]*=[^[:space:]]+$` 줄만 허용, 이름에 SECRET·TOKEN·PASSWORD·PRIVATE·_KEY 금지, 비밀값 금지). secrets: `deploy-bot-private-key`(required). App ID는 호출 저장소의 `vars.DEPLOY_BOT_APP_ID` (재사용 워크플로에서 `vars`는 호출 측 값). `GITHUB_TOKEN`은 자동 제공.
- 모든 입력은 `env:`로 받아 검증한 뒤 셸에서 변수로만 사용 (`${{ inputs.* }}`를 `run:` 본문에 직접 넣지 않음).
- 이미지 경로: `ghcr.io/cheolho37773/<service>-backend`, `-frontend` (차트 `repository`와 같은 규칙).
- concurrency: `deploy-<service>` (cancel-in-progress false). **주의**: GitHub concurrency는 그룹당 대기 실행을 1개만 남긴다 → 태그 3개 이상이 몰리면 대기 중이던 실행(높은 버전일 수도 있음)이 취소될 수 있다. 정책: **배포 태그는 하나씩**(이전 실행 완료 후) push. 취소된 실행이 있으면 `gh run rerun`(같은 커밋·같은 버전이라 안전). 시험 T-M5b.
- checkout: 호출 저장소를 **태그 SHA(`github.sha`)로 전체 이력**(`fetch-depth: 0`) checkout, `persist-credentials: false`.
- 단계: ① 태그 형식·main 조상 검사 ② 이미지별 존재 확인(같은 커밋 → 빌드 생략, 다른 커밋 → 실패, 조회 오류 → 실패) ③ 없는 이미지만 빌드·push ④ Trivy(보고만) ⑤ deploy-bot 토큰(infra-apps 한정) → **시도마다 최신 `origin/main`을 fetch·reset 후 최고 버전 재계산 → 두 파일 재작성 → 커밋 1개 → push**, 3회 재시도 (sample 방식과 동일). 두 digest가 모두 있어야 ⑤ 진행.
- 재사용 워크플로는 에이전트가 수정할 수 없는 infra에 있으나, 호출부(SHA·입력)는 에이전트가 바꿀 수 있다 → **실수 방지이지 보안 경계가 아님** (방식 1과 같은 수준).

### 2-3. migration 실패와 복구 (방식 1·2 공통, 가이드 §5·§9 보강)
| 상황 | 결과 | 복구 |
|---|---|---|
| migration **실행 전** 실패 (DB 접속 실패, 이미지·명령 오류) — 실패 이력 없음 | sync 실패, 이전 backend·frontend 유지 | 원인 해결 후 재sync 또는 고친 **새 버전** 태그 |
| migration **SQL 실행 중** 실패 (트랜잭션이 롤백돼도 `_prisma_migrations`에 failed 이력이 남을 수 있음, 부분 적용 가능) | 이후 `migrate deploy`가 계속 거부 → **새 태그만으로 해결 안 됨** | **관리자**: `migrate status`로 상태 확인 → 부분 적용 정리 SQL 또는 백업 복원 → 일회성 Job(owner)으로 `prisma migrate resolve`. `--rolled-back`은 변경이 DB에 남지 않았을 때, `--applied`는 **그 migration의 의도한 변경을 모두 수동 완료했을 때만** → 고친 migration으로 새 버전 배포. 에이전트는 원인 보고까지 |
| 배포 후 문제, DB 변경 없음 | — | 가이드 §7 revert PR (커밋 1개) |
| 배포 후 문제, 호환 가능한 DB 변경 있음 | 이전 이미지가 새 DB와 동작 (§2-1 규칙) | revert PR. DB는 그대로 (contract는 다음 릴리스) |
| 호환 불가 DB 변경 | 규칙 위반 | 백업 복원 (단계 11 이후에만 가능) — 그래서 단계 11 전 실데이터 금지 |

## 3. 플랫폼 변경 (관리자, infra 저장소)

### 3-1. 서비스 차트 (관리자 고정값, 기본값 = 현재 동작)

| # | 값 | 기본 | 용도 |
|---|---|---|---|
| C1 | `platform.backend.probes.{live,ready}` | `/healthz`, `/healthz` | startup·liveness = `live`, readiness = `ready` |
| C2 | `platform.frontend.probePath` | `/` | SSR frontend의 가벼운 경로 |
| C3 | `platform.db.schema` | `public` | `public`이 아니면: init에서 `CREATE SCHEMA <s> AUTHORIZATION <db>_owner`, app(+read) `USAGE`, `DATABASE_URL`에 `?schema=<s>`. 형식 `^[a-z][a-z0-9_]{0,30}$` |
| C4 | `frontendSecret.encryptedData` (값 파일 `app-secret.yaml`의 새 최상위 키) | `{}` | `platform.frontend.ssr: true`일 때만 SealedSecret `<svc>-frontend-env` 생성(이름·ns·타입 고정, wave -3, 키는 envKey 규칙·예약 키 금지), frontend `envFrom`. backend 비밀값과 분리 |
| C5 | 비밀값 checksum 주석 | — | backend 파드에 `appSecret.encryptedData` sha256, frontend에 `frontendSecret` sha256 → 비밀값 PR 머지 시 해당 컴포넌트만 롤링 재시작 |
| C6 | `platform.ingress.backendPaths` | `[/api]` | backend로 보낼 경로. `^/[a-z0-9-]+$`, 최대 4개. jblog `[/api, /uploads]` |
| C7 | `platform.db.appDefaultGrants` | `true` | `false`면 app 기본 권한(ALTER DEFAULT PRIVILEGES … TO app)을 **public과 C3 스키마 모두** 생략 → 서비스 migration이 GRANT |
| C8 | `platform.db.readRole` | `true` | `false`면 `<db>_read` 역할·pg_hba 줄·`READ_PASSWORD` Secret 참조·log 외 DB 조회 절차 모두 생략 (U5) |

- 적용 순서(docs/05 교훈): **schema에 새 키를 기본값과 함께 추가** → svc-sample `helm template` 결과 비교(차이는 C5 주석만) → sample 롤링 1회 정상 → 그 다음 tenants 값.
- C3·C7·C8은 postgres-init(빈 DB 최초 초기화 1회)에만 영향. svc-sample은 변화 없음.
- jblog frontend **replicas 1은 운영 규칙**(가이드·CLAUDE에 명시)으로 둔다. schema 강제는 하지 않는다(과설계). 롤링 중 두 파드가 잠시 공존하는 것은 T-J1에서 확인.

### 3-2. 테넌트 매니페스트 `tenants/<svc>/`
sample과 같은 구성(namespace, quota, PV, AppProject, Application, RBAC, SealedSecret DB·S3, storage.md) + 다음.

| 항목 | jblog | space-hub |
|---|---|---|
| 서비스 / ns / DB | `jblog` / `svc-jblog` / `jblog` | `space-hub` / `svc-space-hub` / `space_hub` (`space_hub_owner`·`space_hub_app`) |
| host | `jblog.jsnspace.com` | `space-hub.jsnspace.com` |
| frontend | `ssr: true`, size m, probePath `/healthz` | `ssr: false`, size xs |
| backend | probes `/api/health/live`·`/api/health`, migration `["node_modules/.bin/prisma","migrate","deploy"]` | probes `/api/health/live`·`/api/health/ready`, migration 명령은 §5 결과로 확정 |
| db | 기본 (public, 기본 권한, read 있음) | `schema: app`, `appDefaultGrants: false`, `readRole: false` |
| backendPaths | `[/api, /uploads]` | 기본 |
| Quota | **requests.memory 2Gi, limits.memory 3Gi** (§8) | 기본 (1536Mi / 2Gi) |
| 버킷 | `jblog-media` 5GiB | `space-hub-media` 5GiB |
| DB 비밀번호 | hex 32자 (URL 인코딩 불필요) | 같음 (space-hub 24자 이상 검사 충족) |

NetworkPolicy (default-deny Ingress·Egress 위에 추가, 같은 namespace, component selector·TCP 8080):

| 정책 | 대상 | 허용 | 서비스 |
|---|---|---|---|
| `frontend-to-backend` (egress) + `backend-from-frontend` (ingress) | frontend → backend | 8080 | jblog |
| `backend-to-frontend` (egress) + `frontend-from-backend` (ingress) | backend → frontend (캐시 갱신) | 8080 | jblog |
| `backend-internet` (egress) | backend → `0.0.0.0/0` except 10/8·172.16/12·192.168/16·100.64/10·169.254/16·127/8 | TCP 443 | 둘 다 |

- 기존 DNS·DB·Garage·NGINX 허용과 합집합. frontend·migration·log-proxy에는 인터넷 허용 없음.
- 버킷: sample·jblog·space-hub 3개 × 5GiB = 15GiB ≤ layout **16GiB** (docs/04, 여유 1GiB → 5GiB 버킷 추가 여유 없음). 다음 서비스 전 `/srv/media` 확장.

### 3-3. 미디어 제공 방식 (docs/04 예외 기록)
docs/04의 기본은 Presigned GET + `media.` 도메인이다. 두 서비스는 **backend 경유 조회**를 쓴다 (docs/04에 예외로 기록).
- jblog: 기존 URL `/uploads/…` 유지, 공개 이미지. backend가 RO 키로 읽어 스트리밍 응답, `Cache-Control: public, max-age=31536000, immutable`(UUID 파일명). 삭제 후 Cloudflare 캐시 잔존은 **수용** (필요 시 수동 purge).
- space-hub: 인증·복호화가 필요하므로 backend 경유가 필수. `no-store`.
- 업로드는 현재처럼 메모리(Buffer) 처리 유지 (jblog 10MB 한도, space-hub 사진 한도). "조회 스트리밍"만 요구.
- `media.` 도메인은 계속 보류.

### 3-4. Cloudflare (공개 단계, U3 이후)
| 항목 | 내용 |
|---|---|
| 순서 | ① Security rule 생성·**Deploy** → ② 규칙 시험(route 없이도 규칙 목록·표현식 확인) → ③ route 추가 → ④ 외부 시험 |
| route | `<host>` → `http://nginx-ingress-controller.ingress.svc.cluster.local:80` |
| jblog `/internal` | `http.host eq "jblog.jsnspace.com" and starts_with(http.request.uri.path, "/internal")` → Block |
| rate limit | 기존 `/api` 규칙 유지 (전 서비스 공유) |
| UptimeRobot | 첫 실사용자 서비스 공개 때 (docs/05 보류 해제 조건) |

### 3-5. 에이전트 연결
- `DEPLOY-GUIDE.md`: §4를 방식 1/2로 분리, §2-1 규칙(writer 하나, 호환성), §2-3 표를 §5·§9에 반영, §6에 `frontendSecret` 봉인(`--name <svc>-frontend-env`, 공유 키는 Secret 이름별로 **각각 재봉인**), C5로 "머지 시 재시작"으로 수정.
- 공유 비밀값 회전(jblog `INTERNAL_API_KEY`·`JWT_ACCESS_SECRET`·`REVALIDATE_SECRET`): backend·frontend 암호문을 **한 PR**로 변경 → 두 컴포넌트 롤링 사이 수십 초 불일치(관리자 재로그인·캐시 갱신 1회 실패 가능) 수용.
- 두 저장소의 기존 `CLAUDE.md`·`.claude/settings.json`·`AGENTS.md`는 **덮어쓰지 않고** 템플릿의 금지 규칙·가이드 연결·deny를 합친다 → 사용자 확인.
- `~/.kube/config`에 `agent-jblog`, `agent-space-hub` context (갱신 스크립트 대상 추가).
- 서비스 저장소: `DEPLOY_BOT_PRIVATE_KEY`·`DEPLOY_BOT_APP_ID`, 태그 ruleset(`v*` 수정·삭제 금지), GHCR 패키지 2개 공개.

## 4. jblog 앱 작업 (서비스 에이전트, jblog PR)

| # | 작업 | 완료 조건 |
|---|---|---|
| J1 | backend Dockerfile: CMD에서 `prisma migrate deploy` 제거, `USER 10001`, HEALTHCHECK 제거 | 런타임은 app 계정으로 기동. migration은 이미지의 Prisma CLI(운영 의존성)로 Job에서 실행 |
| J2 | `GET /api/health/live` (DB 확인 없음). `/api/health`는 ready | DB 중단 시 live 200, ready 503 |
| J3 | frontend 읽기 전용 실행: Next **custom `cacheHandler`**(ISR·fetch·route 캐시를 `/tmp` 또는 메모리에 저장), 이미지 최적화 캐시도 `/tmp` 또는 `images.unoptimized`. 이미지 루트에 쓰는 경로 없음. `USER 10001`, `NEXT_PUBLIC_SITE_URL` 빌드 인자 | T-J1 전 과정 통과 |
| J4 | frontend `GET /healthz` 라우트 (backend 호출 없음) | backend 중단 시에도 200 |
| J5 | 업로드 저장소 → Garage S3 (`S3_RW_*` 저장, `S3_RO_*` 조회), `/uploads/*` backend 경유 응답(§3-3). 기존 저장 후 DB 기록·보상 삭제 흐름을 S3에도 유지 | T-J5 |
| J6 | 실제 IP: **`trust proxy 1` 유지** (docs/05 실측: XFF 오른쪽 값 = NGINX가 붙인 실제 IP). 시험만 수행 | T-J4 |
| J7 | `/admin/**` 헤더는 **이미 구현**(`proxy.ts`, `admin/layout.tsx`) → 운영 응답·리다이렉트 회귀 확인만 | T-J10 |
| J8 | CI: `pull_request` 대상에 `main` 추가, `push` main·태그 처리, `deploy` job(§2-2, `needs`에 배포 필수 검사 전부). 기존 소유권·SHA 검사 스크립트가 main PR·태그 이벤트에서 의미 있게 동작하는지 확인(아니면 이벤트별 조건) | 릴리스 PR에서 전체 검사 실행, 태그에서 검사 후 배포 |
| J9 | 릴리스 흐름 문서화(U2), `CLAUDE.md` 규칙 수정(U2·U7) | 사용자 확인 |

값 (infra-apps `apps/jblog/`):
- backend env: `NODE_ENV=production`, `API_PORT=8080`, `GITHUB_CALLBACK_URL=https://jblog.jsnspace.com/api/auth/github/callback`, `ADMIN_GITHUB_ID`, `MEDIA_STORAGE=s3`, `PUBLIC_UPLOAD_BASE_URL=/uploads`, `WEB_REVALIDATE_URL=http://jblog-frontend:8080/internal/revalidate` (J5 후 `UPLOAD_DIR` 제거. `MEDIA_STORAGE`를 빼면 기본값 `local`이 되어 `UPLOAD_DIR`이 필수 → 기동 실패, [jblog-8])
- backend 비밀값: `INTERNAL_API_KEY`, `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `GITHUB_CLIENT_ID`, `GITHUB_CLIENT_SECRET`, `REVALIDATE_SECRET`
- frontend env: `API_INTERNAL_URL=http://jblog-backend:8080`, `NEXT_PUBLIC_SITE_URL=https://jblog.jsnspace.com`
- frontend 비밀값(C4): `INTERNAL_API_KEY`, `JWT_ACCESS_SECRET`, `REVALIDATE_SECRET`
- 사용자: 운영용 GitHub OAuth App 등록, 비밀값 생성·`.env` 보관

## 5. space-hub 운영 전환 (space-hub 쪽 계획·검수 → 완료가 온보딩 시작 조건)

space-hub는 실행 설정뿐 아니라 인증·Google·MFA·사진·bootstrap 코드가 로컬 dev/test 대상을 전제로 한다 (`runtimeConfig`, `auth-security.ts`, `google-provider.ts`, 쿠키 `secure: false`, `PrismaService`의 F02 marker, `prisma.config.ts`의 `MIGRATION_DATABASE_URL`, bootstrap CLI의 로컬·Docker·migrator 검사). 이 문서는 **플랫폼이 요구하는 완료 조건**만 정하고, 설계는 space-hub 저장소의 계획(자체 Codex 검수)에서 한다.

| # | 완료 조건 |
|---|---|
| S1 | 운영 대상(`prod`): 모든 설정을 **환경변수**에서 읽음(파일·`.private/` 없음). `API_HOST=0.0.0.0`, `API_PORT=8080`. DB URL 검사 = 호스트 `space-hub-postgres`, DB `space_hub`, 계정 `space_hub_app`, `schema=app` |
| S2 | 인증 운영 전환: HTTPS origin(`https://space-hub.jsnspace.com`), Google redirect URI, **모든 인증 쿠키 Secure**, 운영에서 개발용 MFA freshness·rate-limit 예외 거부 |
| S3 | readiness: 빈 DB에서 **migration → readiness 성공**. 개발용 marker(F02) 의존 제거 또는 운영 marker를 migration으로 생성. 개발 seed 전체 실행 금지 |
| S4 | migration 계약: Job은 차트가 주는 owner `DATABASE_URL`(+`?schema=app`)만으로 `migrate deploy` 실행(`MIGRATION_DATABASE_URL` 필요 시 운영에서 `DATABASE_URL`로 대체). Prisma CLI·엔진·설정 파일이 **운영 이미지에 포함**. 런타임 backend는 owner 자격정보 없음. 기존 migration 파일은 수정하지 않음(checksum) — `space_hub_migrator` 이름 정리는 설정·DB·bootstrap 스크립트에서 |
| S5 | 사진 → Garage S3: 암호화 AAD(target·keyId·객체 ID)의 운영 target 정의, 삭제 재시도·고아 정리 유지, 쿼터 초과·저장소 장애 처리. 운영 시작이므로 기존 자료 이전 없음. **암호화 키를 복구 키트에 포함**(단계 11 복원 훈련 대상) |
| S6 | 최초 운영자 생성: **관리자 실행 일회성 Job**(owner 자격정보 임시 주입, 입력 비밀값은 SealedSecret 또는 1회용 Secret, 실행 후 Job·Secret 삭제), 중복 실행 거부, 최초 비밀번호 변경·MFA 등록까지 |
| S7 | 실제 IP: `trust proxy false` → `X-Real-IP`(또는 trust proxy 1) — 모든 IP 소비 지점 |
| S8 | Dockerfile 2개(backend `USER 10001`, frontend `nginx-unprivileged` + SPA fallback, 8080) + CI(§2-2) |
| S9 | 비밀값 목록: Google(`GOOGLE_CLIENT_ID/SECRET`, `GOOGLE_FLOW_ENCRYPTION_KEY`), MFA(`MFA_KEY_ID`, `MFA_ENCRYPTION_KEY`, `MFA_RECOVERY_SECRET`), 세션, `PHOTO_*` → backend 비밀값 |

## 6. 진행 순서

| 단계 | 내용 | 통과 기준 |
|---|---|---|
| P1 | 차트 C1~C8 + schema (기본값) | §7 T-C |
| P2 | `deploy-mono.yml` 작성 | 정적 검사(actionlint, 입력 검증 거부 사례). 실행 시험은 P3 이후 |
| P3 | jblog 앱 작업 J1~J9 (J8로 호출부 추가) | jblog CI 통과, 로컬 `docker run --read-only --tmpfs /tmp --user 10001` |
| P3b | **워크플로 시험 (클러스터 미배포)**: 관리자가 infra-apps `apps/jblog/` 빈 값 파일만 먼저 만듦(Application 없음 → 배포 안 됨) | 절차서 [06-1](06-1-p3b-test-procedure.md)(Codex 검수). T-M1·2·4①·5·5b·7·8 + T-M3 플랫폼 부분, 로컬 하니스(값 반영·조회 블록). 시험 태그 `v0.0.1`~`v0.0.10`. 실환경 미재현(GHCR 권한·경합)은 "보류 — 대체 검증 승인 필요". T-M6은 부분 증거(frontend push 거부 + 하니스) → 사용자 대체 검증 승인. **완료 2026-12-16**(결정 20·21) |
| P4 | jblog 온보딩(tenants·버킷·DB·시크릿·에이전트), **합성 데이터**만 → **통합 게이트** | T-M3·9·10·11 (첫 실배포 `v0.1.0`) + T-J1~J8 (port-forward). **P3b 이월 게이트**: T-M4②(dev에만 있는 커밋에 `v0.0.11` → deploy "태그 검사" 단계 failure여야 통과, 버전 비교 스킵이면 불합격), T-M12(높은 버전 → revert PR → 낮은 태그 재실행 → 반영 거부·revert 값 유지). **순서**: `v0.1.0` 반영·값 파일 확인 → tenants/jblog 추가(v0.0.x가 배포되지 않게). **실행 계획 [06-2](06-2-p4-jblog-onboarding.md)**: P4a ✅ 2026-12-16(1부·2부·에이전트 연결) / P4b 계획 [06-3](06-3-p4b-jblog-migration-drills.md) / **P4b ✅ 2026-12-17**(T-M9②·T-M11② 통과, 06-3 §9) → **P4 완료** |
| P5 | ✅ **백업 단계 11 완료(2026-12-19)**. 계획 [06-4](06-4-p5-backup.md)(Codex 5차 승인 → v0.6 키트 변경 8차 승인, 결정 38~45·40 변경). 2026-12-17 보류 → 12-18 재개 → 복원 훈련·실패 주입 통과 → 12-19 활성화 | 복원 훈련 통과 ✅ |
| P6 | jblog 실데이터 반입·공개 (§3-4 순서) | T-J9~J11, 1주 관찰 |
| P7 | 🔨 **재개 (2026-12-28 결정 58, 12-11 보류 해제)**: space-hub 쪽 운영 전환 **완료**(12-28 [space-hub-4], S1~S9 구현·T-S 로컬 증거, `dev` `850da8a`) → 관리자 온보딩 계획 **[06-7](06-7-p7-space-hub-onboarding.md) P7a**(Codex 4차 승인, **구축 중** 결정 59·60, 12-29 `v0.1.0` 첫 배포·수용 시험, 12-30 에이전트·백업 연결, 12-31 03:00 예약 백업 확인 후 완료). **결정 62**: 데모 서비스를 먼저 공개, 실서비스 공개는 그 뒤. space-hub §5 완료 확인 → 온보딩(합성) → 실데이터·공개 | P4·P6 수준 + T-S |

### 6-1. 새 서비스를 백업에 연결하는 체크리스트 (P5 이후, 06-4 §3-4)
1. **전제 확인**: 서비스 DB 객체는 `<db>_owner`만 만든다(기본 권한이 owner 객체에만 적용), 미디어 객체 키는 불변(UUID, 같은 키 덮어쓰기 없음).
2. 비밀값: `bootstrap/09-backup-secrets.sh`의 `SERVICES`에 추가 → `init`(새 `<SVC>_BACKUP_PASSWORD` = `<svc>.env` `BACKUP_PASSWORD`) → `seal`.
3. 차트: `tenants/<svc>/application.yaml` valuesObject `db.backupRole: true`(새 DB면 초기화 SQL이 계정 생성, 기존 DB면 06-4 Q4 방식으로 렌더된 블록을 stdin 실행). `tenants/<svc>/networkpolicy.yaml` `postgres-in`에 `{ns backup, pod component=backup}` 5432.
4. Garage: `backup-ro`에 새 버킷 읽기 권한(`garage bucket allow --read <bucket> --key backup-ro`).
5. `platform/backup/config.yaml` `SERVICES`·`BUCKETS`, `cronjob.yaml` dump 컨테이너 env에 `<SVC>_BACKUP_PASSWORD`(secretKeyRef). 수동 실행 규칙(suspend true → Active 0 → 수동 Job → false)으로 1회 확인.
6. 복구 키트 갱신: `10-recovery-kit.sh write` → Drive → 종이 비밀번호로 `verify`.
7. (2026-12-19, docs/07) **로그 화면·배포 메일 연결**: `tenants/<svc>/rbac-dozzle.yaml`(`tenants/sample` 복사, ns만 변경), `platform/dozzle/deployment.yaml` `DOZZLE_NAMESPACE`에 `svc-<svc>` 추가, `tenants/<svc>/application.yaml` `metadata.labels` `notify.u-server/deploy: "true"`. 확인: `bootstrap/logs-ui.sh`에 새 서비스 보임, 첫 배포 때 메일 1통.

## 7. 시험

**T-C (차트)**: ① svc-sample 렌더링 차이 = C5 주석만 ② sample 롤링 정상 ③ schema 거부: 잘못된 probe 경로·schema 이름·backendPaths `/`·frontendSecret 예약 키 ④ C3·C7·C8 조합을 빈 DB 시험 namespace에서 init → 역할·권한·스키마 확인 후 삭제.

**T-M (방식 2)**:
1. 태그 없는 push → 배포 없음 / 릴리스 PR(main 대상) → 전체 검사 실행
2. 필수 검사 하나 실패 시 태그 → deploy 실행 안 됨
3. `v0.1.0` → 이미지 2개, 커밋 1개(`deploy(jblog): v0.1.0`), migration → backend → frontend Ready
4. 역대 최고 이하 → 반영 안 함(정상 종료) / main에 없는 커밋 → 실패
5. 두 버전 동시 태그 → 높은 버전만 남음
5b. 태그 3개 연속 push → 대기 실행 취소 여부 확인, 취소된 실행 `gh run rerun` → 최종 값이 최고 버전
6. frontend 빌드 실패 → infra-apps 변경 없음
7. 재실행 4경우: 이미지 하나만 존재 / 둘 다 존재 / 이미 값 반영 완료(정상 스킵) / 레지스트리 조회 실패(실패 종료)
8. 오류 주입: 잘못된 GHCR 인증·버전 비교 실패·deploy-bot 키 오류 → **실패** 종료
9. 실패 migration 포함 태그 → Job 실패, 이전 버전 유지, Job 로그 조회 / Prisma failed 이력 상태 → 관리자 `migrate resolve` 절차(§2-3) 리허설
10. env만 바꾼 sync → migration "적용할 것 없음" 통과
11. 롤백: DB 변경 없는 revert / 호환 가능한 DB 변경 후 revert(이전 backend가 새 DB에서 정상)
12. revert 후 지연된 낮은 버전 실행 → 반영 안 됨

**T-J (jblog)**:
1. 읽기 전용 루트: 공개 페이지 최초 조회 → 재조회(캐시) → 글 수정 → revalidate → 새 내용 → frontend 롤링 중 갱신 → 파드 교체 후 정상. 쓰기 오류 로그 없음
2. migration Job(owner) 성공·`pg_trgm` 생성, backend app 계정 기동, 검색 쿼리 성공, Job 조건 = UID 10001·읽기 전용·`/tmp`·인터넷 차단
3. DB 재시작 → backend live 유지, ready만 일시 실패, 재시작 없음
4. 실제 IP: NGINX 경유 요청의 `req.ip` = `X-Real-IP` 값, 위조 XFF 앞부분 무시 (P6에서 Cloudflare 경유 재확인)
5. 업로드 → Garage 객체 → `/uploads/…` 200·캐시 헤더 → 파드 교체 후 조회 / 업로드 중 S3 장애 → 오류 응답·DB 기록 없음 / 쿼터 초과 → 오류 / 삭제 → 객체 삭제 / **S3 저장 성공 → DB 기록 실패 → 보상 삭제** / 보상 삭제 실패·일반 삭제 실패 → 고아 객체가 구조화 로그(객체 키 포함)로 남음. 고아 정리: J5에서 앱의 관리 기능(DB에 없는 객체 목록·삭제) 또는 관리자 수동 절차 중 하나로 확정, 담당 = 관리자 요청 시 에이전트
6. NetworkPolicy: frontend→backend·backend→frontend 성공 / frontend·migration·log-proxy 인터넷 443 거부 / backend의 `api.github.com:443` 성공, API 서버(10.43.0.1·192.168.64.2)·다른 tenant·`10.x`·`192.168.x` 거부 / 다른 namespace → frontend `/internal/revalidate` 거부
7. 비밀값: frontendSecret 변경 PR → frontend만 재시작·**새 값이 파드 env에 들어감** / backend 쪽도 동일 / 잘못된 암호문 → SealedSecret 오류, 기존 Secret·파드 유지 / ArgoCD(v3.6.4)의 SealedSecret health가 `observedGeneration == generation`을 확인하는지 확인 — 아니면 custom health 추가 (복호화 전 새 파드가 이전 값을 읽는 것 방지)
8. 에이전트: `agent-jblog`로 조회·로그·DB 읽기, 다른 ns 거부
9. 외부(WAF): `/internal/revalidate`·`/internal/posts/x` → **403** / 관리자 내부 시험(WAF 우회, NGINX 직접): frontend `GET /internal/posts/x` → 404, **`POST /internal/revalidate`** 잘못된 비밀값 → 401
10. `/admin` 응답 `X-Robots-Tag`·`no-store`, 비로그인 리다이렉트 회귀
11. GitHub 로그인 왕복, `/api` rate limit

**T-S (space-hub, P7)** — space-hub 측 검수 결과에서 받을 증거 + 플랫폼 수용 시험:
1. 빈 DB → migration Job 성공 → ready. Job 조건 = UID 10001·읽기 전용 루트·`/tmp`만 쓰기·인터넷 차단, `btree_gist` 생성
2. app 계정 권한 = migration의 GRANT만(기본 권한 없음), **app 계정으로 예약 생성 성공·중복 예약은 제약으로 거부**
3. `space_hub_read` 없음: port-forward 터널은 열리나 DB 인증 거부(둘을 구분해 기록)
4. 로그인·CSRF·Google callback·MFA 등록·Secure 쿠키
5. DB 재시작 → backend live 유지, ready만 일시 실패
6. NetworkPolicy: backend → Google(`oauth2.googleapis.com`·`www.googleapis.com`) 443 성공 / API 서버·노드·다른 tenant·사설 대역 거부 / frontend·migration·log-proxy 인터넷 거부
7. 사진 업로드·조회·파드 교체 후 유지, Garage 객체 암호화, 삭제 실패 시 재시도·고아 정리
8. 최초 운영자 Job 1회 성공, 재실행 거부, 실행 후 Job·임시 Secret 없음
9. `X-Real-IP` 기반 제한이 클라이언트별 동작

## 8. 자원 예산 (차트 프리셋 기준)

| ns | requests 평시 | requests 최대 | limits 평시 | limits 최대 | quota (req / lim) |
|---|---|---|---|---|---|
| svc-sample | 64+256+256+16 = 592Mi | +256 = 848Mi | 128+512+512+32 = 1184Mi | +512 = 1696Mi | 1536Mi / 2Gi |
| svc-jblog | 512+256+256+16 = **1040Mi** | +512 (frontend surge) = **1552Mi** | 768+512+512+32 = **1824Mi** | +768 = **2592Mi** | **2Gi / 3Gi** |
| svc-space-hub | 592Mi | 848Mi | 1184Mi | 1696Mi | 1536Mi / 2Gi |

- 최대 = 평시 + max(migration, backend surge, frontend surge). migration Job(wave 0)은 backend 롤링(wave 1) 전에 끝나고, 완료된 Job 파드는 quota에서 빠진다.
- 서비스 limits 평시 합 4192Mi (docs/01 §15 서비스용 약 5.2GiB 안). 현재 노드 사용 4.2Gi / 11Gi. 백업 Job 도입 후 재계산, 1주 실측 후 §15 갱신.

## 9. 위험과 대안

| 위험 | 대응 / 수용 |
|---|---|
| backend 인터넷 443 (U4) | 공인 IP·443만. 도메인 제한·SSRF 방어 아님. 대안: egress 프록시(도메인 허용 목록) — 서비스 증가·민감도 상승 시 별도 계획 |
| 백업 전 데이터 | 합성 데이터만 (U3) |
| 방식 2 비원자성 | §2-1 호환 규칙, §2-3 복구 |
| 재사용 워크플로 변경 영향 | 호출 측 SHA 고정 → 서비스별로 올릴 때만 반영 |
| Next 캐시 파드별·휘발성 | replicas 1, 재시작 시 재생성 |
| 미디어 캐시 잔존(jblog) | 수용, 필요 시 purge |
| 버킷 상한 도달 | 다음 서비스 전 `/srv/media` 확장 |
| space-hub 운영 전환 범위 큼 | §5를 시작 조건으로 분리 |

## 10. 롤백과 온보딩 취소

| 대상 | 방법 | 주의 |
|---|---|---|
| 차트 (tenants에 새 값 넣기 전) | infra 커밋 revert | 기본값이 현재 동작 |
| 차트 (새 값 넣은 뒤) | ① 새 키를 요구하지 않는 **앱 버전으로 먼저 복귀**(예: frontendSecret이 없으면 SSR frontend가 기동 못 함) ② **infra-apps 새 키(`frontendSecret`) 제거 + tenants 관리자 값(C1~C8) 제거** ③ 구 차트·schema 복귀 | 구 schema는 `additionalProperties: false`라 infra-apps·tenants 어디든 새 키가 남으면 렌더링 실패 |
| postgres-init (C3·C7·C8) | git revert로 취소 안 됨 (초기화 1회 실행) | 별도 SQL 또는 DB 재생성(합성 데이터 단계) / 백업 복원(실데이터) |
| 서비스 배포 | 가이드 §7, §2-3 | |
| 온보딩 취소 | ① infra-apps `apps/<svc>/`·infra `tenants/<svc>/` 제거 커밋(자동 재생성 방지) ② Application 삭제 확인(finalizer 없음 → 리소스가 남으면 수동 삭제) ③ namespace 삭제 ④ PV(Retain)·`/srv/db/<svc>` 데이터, 버킷·키, `~/.infra-secrets/<svc>.env` 각각 **보존/삭제 결정** ⑤ 터널 route·Security rule 삭제 ⑥ 에이전트 context·저장소 시크릿 제거 | PV Retain은 "데이터가 디스크에 남음"이지 DB 롤백이 아님 |

## 11. Codex 1차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | space-hub 운영 전환이 runtimeConfig만으로 안 됨 (인증·Google·쿠키) | §5 S1·S2, 시작 조건 분리, T-S④ |
| 2 | 필수 | readiness F02 marker | §5 S3, T-S① |
| 3 | 필수 | migration env (`MIGRATION_DATABASE_URL`, CLI devDependency) | §5 S4 |
| 4 | 필수 | 최초 운영자 생성 (app 권한 없음, 로컬 CLI) | §5 S6, T-S⑥ |
| 5 | 필수 | jblog quota requests | §8 재계산, §3-2 |
| 6 | 필수 | Next 캐시가 `.next/cache` 외 `server/app` 등에도 씀 | J3 cacheHandler, T-J1 확대 |
| 7 | 필수 | sync wave는 원자성·DB 롤백 아님 | §2-1 호환 규칙, §2-3, T-M9·11 |
| 8 | 필수 | 구형/신형 writer 경합 | §2-1 writer 하나 규칙, T-M5·12 |
| 9 | 필수 | 시험·CI 의존성 약화 | §2-2 `needs`·main PR, T-M 1~12, J8 |
| 10 | 권장 | 재사용 워크플로 호출 계약 | §2-2 |
| 11 | 권장 | NetworkPolicy 양방향·거부 시험 | §3-2 표, T-J6 |
| 12 | 권장 | frontendSecret 조건·검증·회전 | C4, §3-5, T-J7 |
| 13 | 권장 | `/internal` 기대 결과 충돌 | T-J9 (외부 403 / 내부 404·401), §3-4 순서 |
| 14 | 권장 | 업로드 전환·복구 범위 | §3-3 (docs/04 예외), J5, S5, T-J5 |
| 15 | 필수 | 롤백·취소 과장 | §10 재작성 |
| 16 | 참고 | trust proxy 판단·migrator 참조 위치·J7 이미 구현 | J6 유지+시험, S4 대상 정정, J7 회귀 확인 |
| 17 | 참고 | trusted extension 맞음 | T-J2·T-S① 실제 확인 |
| 18 | 권장 | C3 좁히기, C7 추가 스키마 적용, C8 Secret 참조, U3 게이트, U5 시험 구분, replicas 1 | C3=`db.schema`로 통합, C7·C8 문구, U3 "실데이터 반입 전", T-S③, §3-1 운영 규칙 |

### 11-2. Codex 2차 반영표 (조건부 승인 조건)

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | SQL 실패도 Prisma failed 이력이 남을 수 있음 | §2-3 첫 두 행: "실행 전 실패"와 "SQL 실행 중 실패"로 구분, `--applied` 사용 조건 |
| 2 | 필수 | 차트 롤백에 infra-apps 새 키 제거·앱 버전 복귀 누락 | §10 차트 행 3단계 |
| 3 | 필수 | P2에서 클러스터가 필요한 T-M을 달성할 수 없음 | §6: P2 정적 검사, P3b 워크플로 시험(미배포), P4 통합 게이트(T-M3·9·10·11), 버전 대역 정리 |
| 4 | 필수 | `needs` 예시가 jblog 필수 검사 8개와 불일치 | §2-2 `needs` 8개 (실제 job 이름 확인) |
| 5 | 필수 | space-hub 플랫폼 수용 시험 누락 | T-S 1·2·5·6 추가 (Job 제한 조건, 예약·중복 제약, live/ready, Google·거부 시험) |
| 6 | 권장 | checkout·재시도 계약, concurrency 대기 실행 교체 | §2-2 checkout·시도마다 재계산, 태그 하나씩 정책·rerun, T-M5b |
| 7 | 권장 | jblog 보상 삭제·고아 객체 시험 | T-J5 확대, 고아 정리 담당 |
| 8 | 참고 | Garage 단위 | §3-2 16GiB, "추가 여유 없음" |
| (1차 #13 부분) | — | revalidate 내부 시험은 POST | T-J9 |
