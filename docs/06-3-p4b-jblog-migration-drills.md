# P4b jblog migration 시험 계획 (v0.7, 2026-12-17) — **Codex 5차 승인**(v0.6 `@ignore` 변경은 §10-5, Codex 6차 승인. v0.7 시간 기준 T는 §10-6, Codex 7차 반려 → 8차 **승인**), 사용자 결정 F1~F6 추천안 확정(결정 31~36), 사용자 지시로 진행

v0.1 → Codex 1차 **반려**(필수 4: B3 최초 실패 증거 보존, B5 시간 초과 시 실행 중 작업 종료, B1 실패 분기 분리, 중단 단계별 복구 목표 / 권장 4: 관리자 Job 비추적 검증, 판정 기준 강화, 기록 파일 취급, 개수 정정) → v0.2 반영(§10) → Codex 2차 **반려**(1차 해결 3·부분 5. 새 필수 5: L 셀렉터, D의 pg_dump `\restrict` 무작위 키, B5 시간 초과 경로가 복사할 Job을 지움, 원본 백업 편집 금지, B4·B6 대기·복구 분기 / 권장 3) → v0.3 반영(§10-2) → Codex 3차 **반려**(2차 해결 3·부분 5. 새 필수 5: 카탈로그 D가 타입 수식자·정의를 못 봄, Loki 행 필터, 대체 렌더링 리비전 쌍, B3 시간 초과 분기, 복원 후 재개 순서 / 권장 3) → v0.4 반영(§10-3) → Codex 4차 **반려**(3차 해결 7·부분 1. 새 필수 1: status Job의 정상 exit 1을 실패로 중단) → v0.5 반영(§10-4) → Codex 5차 **승인**(새 지적 없음) → 사용자: F1~F6 추천안 확정·진행 지시(2026-12-16).

근거: docs/06 §2-1(호환 규칙)·§2-3(migration 실패와 복구)·§7 T-M9·T-M11, [06-2](06-2-p4-jblog-onboarding.md) §7(P4b 초안)·§5(중단 규칙·autosync 중지/복원)·§11(T-M9①·T-M11①·S10 결과)·§12-4(P4a 완료), 결정 25(P4b 완료 = P4 완료 = P5 착수 조건)·27(다음 실제 릴리스 `v0.1.3`부터), 차트 `charts/service/templates/migration.yaml`, jblog `origin/main` `1c0b3b9`·`origin/dev` `1163536`(Prisma 7.10.1, `prisma.config.ts` migrations `prisma/migrations`), 아래 §1 로컬 사전 확인.

관리자 명령은 모두 `kubectl --kubeconfig ~/.kube/u-server.yaml`(아래 `k`)로 실행한다.

## 0. 목적과 범위

P4a가 남긴 두 시험을 **실제 배포 경로**(jblog 태그 → `deploy-mono.yml` → infra-apps → ArgoCD Sync hook)로 증명한다.

| 시험 | docs/06 §7 기준 | P4a에서 한 것 | P4b에서 할 것 |
|---|---|---|---|
| T-M11② | 호환 가능한 DB 변경 후 revert → 이전 backend가 새 DB에서 정상 | ① DB 변경 없는 revert | expand migration이 든 릴리스 → revert → **이전 이미지의 migration hook 통과**·이전 backend 정상 |
| T-M9② | 실패 migration 포함 태그 → Job 실패·이전 버전 유지 / Prisma failed 이력 → 관리자 `migrate resolve` 리허설 | ① 실행 전 실패(명령 오류) | **SQL 실행 중 실패** → failed 이력 → 새 태그만으로는 안 됨(P3009) → 관리자 resolve → 고친 버전 성공 |

- 데이터는 **합성 데이터만**(운영 DB의 합성 글 1개 `p4-alpha-104751`). 공개하지 않는다(Cloudflare 변경 없음).
- 플랫폼(infra) 파일은 바꾸지 않는다. 관리자가 만드는 것은 일회성 Job 2개(§5 B5)와 infra-apps revert PR 1개(B2)뿐이다.
- 끝 상태: DB 스키마는 지금(v0.1.0)과 같고 `_prisma_migrations`에 시험 이력 3행이 더해진다. 값 파일은 `v0.1.5`, **다음 실제 릴리스는 `v0.1.6`부터**.

## 1. 로컬 사전 확인 R0 (2026-12-16 실행, 클러스터·GitHub 변경 없음)

관리자 맥 docker: `postgres:18.7` + 운영 이미지 `ghcr.io/cheolho37773/jblog-backend:v0.1.0`(Prisma 7.10.1). 이미지의 migrations 6개를 복사하고 시험용 migration을 더한 폴더를 `/app/backend/prisma/migrations`에 읽기 전용으로 붙여 `node_modules/.bin/prisma migrate …`를 실행했다. 합성 글(slug `p4-alpha-104751`) 1행을 넣고 시작했다.

| # | 상황 | 결과 (실측) | 계획에 주는 의미 |
|---|---|---|---|
| 1 | expand(`ADD COLUMN p4b_probe TEXT`) 적용 | "Applying migration", exit 0 | B1 |
| 2 | **이전 이미지**(그 migration을 모름)로 `migrate deploy`·`status` | "6 migrations found … No pending migrations to apply." exit 0 / status "Database schema is up to date!" | B2 revert의 hook이 통과할 것으로 예상. 실측이 다르면 중단(§6) |
| 3 | 실패 migration(`DROP COLUMN` 다음 `DO` 블록 `RAISE EXCEPTION`) | exit 1, "A migration failed to apply", `P0001`. **컬럼 그대로**(스크립트 전체가 한 트랜잭션), 이력 `finished_at` null·`rolled_back_at` null·`applied_steps_count` 0 | 부분 적용 없음 → `--rolled-back`이 맞는 판단. 클러스터에서 다시 확인(B3) |
| 4 | 고친 새 버전으로 `migrate deploy` | **`P3009`** "migrate found failed migrations … new migrations will not be applied" exit 1 | "새 태그만으로 해결 안 됨"(docs/06 §2-3) 확인 |
| 5 | 실패 migration을 모르는 이전 이미지로 `migrate deploy` | 역시 **`P3009`** exit 1 | 실패 이력이 남으면 **revert로도 sync가 안 된다** → 관리자 resolve가 유일한 길 |
| 6 | `migrate status` | exit 1, resolve 안내(`--rolled-back` / `--applied`) | B5 진단 |
| 7 | `migrate resolve --rolled-back <이름>` → 고친 버전 `migrate deploy` | "marked as rolled back" → "Applying migration" → 컬럼 삭제, 이력에 rolled_back 행 + 완료 행. 재실행 "No pending", status "up to date" | B5·B6 |

R0는 postgres 슈퍼유저로 했다. 클러스터는 owner 계정(`jblog_owner`)으로 한다(권한 차이는 B1에서 확인).

## 2. 사용자 결정 (2026-12-16 전부 추천안으로 확정 → 결정 31~36)

| # | 질문 | 추천 | 이유 | 대안 |
|---|---|---|---|---|
| F1 | 시험 방법 | **jblog 실제 시험 릴리스 3개**(`v0.1.3`~`v0.1.5`) | 실제 경로(이미지 안 migration, Sync hook, 값 파일 반영, 에이전트 원인 보고, 관리자 resolve)를 한 번에 연습한다. 실데이터 전에 운영 절차를 실제로 돌려 보는 것이 P4b의 목적 | 관리자 리허설(이미지 migrations 폴더에 시험 migration을 덮어 붙인 일회성 Job). jblog 변경·버전 소모가 없지만 "이미지에 든 실패 migration이 hook에서 실패"하는 실제 경로를 거치지 않고, docs/06 §7 기준 변경이 필요 |
| F2 | 고친 버전(v0.1.5) 만드는 법 | **실패한 migration 파일을 같은 이름으로 고친다**(Prisma 안내 방식, R0 7 확인) | 이력이 "실패 → rolled back → 같은 이름 완료"로 남아 원인 추적이 쉽다 | 새 이름 migration + 실패 파일 삭제(이력에 저장소에 없는 이름이 남음, R0 미확인) |
| F3 | "새 태그만으로 안 됨" 실증 | **resolve 전에 `v0.1.5`를 태그**해 P3009를 클러스터에서 확인 | docs/06 §2-3의 핵심 주장. 운영에서 에이전트가 고친 버전부터 올리는 실수를 그대로 재현 | resolve 후 태그(시험 1개 줄지만 R0 로컬 증거만 남음) |
| F4 | 태그를 다는 쪽 | **관리자**(06-2 D5 유지), comms로 미리 알림 | 시험 시점을 관리자가 맞춘다. 에이전트 태그 경로는 첫 실제 릴리스(`v0.1.6`)에서 쓴다 | jblog 에이전트(개발자 지시) |
| F6 | 다음 실제 릴리스 번호 | **`v0.1.6`부터**(결정 27의 `v0.1.3`을 갱신, 승인 후 comms로 공지) | `v0.1.3`~`v0.1.5`를 시험이 쓴다 | — |
| F5 | 실패 단계에서 jblog 에이전트 원인 보고 | **한다**(조회만, comms 보고) | 가이드 §9 "에이전트는 원인 보고까지"를 실제로 연습. 관리자 진행은 보고를 기다리지 않는다 | 생략 |

## 3. jblog 작업 (comms [A-15] 요청, jblog 절차: 브랜치 → Codex → push → 개발자 Merge)

세 변경은 **순서대로 `main`에 들어가야 한다**(릴리스 PR은 개발자가 merge). 각 릴리스 PR은 해당 단계 직전에 관리자가 comms로 "이제 merge해도 된다"고 알린다.

| 릴리스 | 변경 | `main` 반영 시점 |
|---|---|---|
| R1 → `v0.1.3` | migration `<시각>_p4b_probe`: `ALTER TABLE "posts" ADD COLUMN "p4b_probe" TEXT;` + `schema.prisma` Post에 `p4bProbe String? @map("p4b_probe") @ignore`(주석: P4b 시험용, v0.1.5에서 제거). `@ignore`라 생성 Client가 이 컬럼을 SELECT하지 않는다([jblog-14]). 앱 코드는 이 필드를 쓰지 않는다 | 지금(B1 전) |
| R2 → `v0.1.4` | migration `<시각>_p4b_contract`: `ALTER TABLE "posts" DROP COLUMN "p4b_probe";` 다음에 §3-1 `DO` 블록. `schema.prisma`에서 필드 삭제 | B2 통과 후 |
| R3 → `v0.1.5` | R2의 **같은 migration 파일**에서 `DO` 블록만 삭제(F2). 다른 변경 없음 | B3 실패 확인 후 |

### 3-1. 운영에서만 실패하는 SQL (R2)
jblog CI는 빈 DB에 `migrate deploy`를 두 번 돌린다(`ci.yml` "backend 이미지 migrate deploy 두 번"). 무조건 실패하는 SQL은 CI가 막아 배포가 일어나지 않는다. 그래서 **운영 DB에만 있는 합성 글**을 조건으로 쓴다(R0 3과 같은 SQL).
```sql
ALTER TABLE "posts" DROP COLUMN "p4b_probe";
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM "posts" WHERE "slug" = 'p4-alpha-104751') THEN
    RAISE EXCEPTION 'P4b T-M9 intended failure';
  END IF;
END $$;
```
- 이 slug는 jblog 저장소(seed·시험)에 없다(`git grep` 0건). jblog는 CI·로컬 시험에서 이 slug를 만들지 않는다.
- 개발자 로컬 DB에 R2를 적용했다면 R3가 같은 파일을 고치므로 로컬 `migrate dev`가 "적용 후 수정됨"을 알린다 → 로컬 DB 초기화(jblog 판단). 운영 영향 없음.
- R1~R3는 jblog `main` 이력에 영구히 남는다(시험 릴리스로 표시). 최종 스키마는 지금과 같다.

## 4. 사전 확인 (읽기만, 실행 직전)

| # | 확인 | 기준 |
|---|---|---|
| P1 | 클러스터 | node Ready, `k top node` 기록, `platform`·`tenants`·`svc-jblog`·`svc-sample` Synced/Healthy, svc-jblog syncPolicy `{prune: true, selfHeal: true}`, operation 진행 중 아님 |
| P2 | jblog 운영 상태 | infra-apps `apps/jblog/*.yaml` = v0.1.0(HEAD `5912c3e`), 파드 v0.1.0 digest, `_prisma_migrations` 6행·failed 0, **합성 글 `p4-alpha-104751` 존재**(없으면 R2가 실패하지 않음 → 중단) |
| P3 | jblog | 태그 `v0.1.3`~`v0.1.5` 없음, `main` = R1 반영 릴리스 머지 커밋, ci.yml deploy가 `deploy-mono.yml@4027e63` |
| P4 | 합성 데이터만 | `users`·`refresh_tokens`·`media`·`login_audits` 0행, `posts` 1행(`p4-alpha-104751`). 다르면 중단(실데이터 금지, U3) |
| P5 | 기준 스냅샷 | ① 전체 백업 `pg_dump -Fc`(postgres) ② 스키마 `schema-S0.raw.sql`(`pg_dump --schema-only --no-owner`, 원본) → 비교용 `schema-S0.sql`(아래 D 정규화, **연속 2회가 같아야 함** — 2026-12-16 사전 확인: 원본 2회는 다르고 정규화 2회는 같음, 1364행) ③ 합성 글 기준값(id·slug·title·`md5(content_md)`·status)과 **렌더링 확인 문구**(본문에서 마크다운 기호가 없는 한 문장, 합성 데이터) ④ `HIST` ⑤ `argocd-cm` 원시 값: `application.resourceTrackingMethod` **미설정**(→ ArgoCD 3 기본 annotation `argocd.argoproj.io/tracking-id`), `application.instanceLabelKey` **`argocd.argoproj.io/instance`로 설정됨**(미설정 시 기본은 `app.kubernetes.io/instance`). 모두 §4-1 기록 폴더 |

### 4-1. 기록 파일 취급
- 기록 폴더 = scratchpad 아래 `p4b/`(700), 파일 600. 저장소 밖이며 커밋하지 않는다. 셸 `set -x` 금지.
- **원본(백업 archive·스키마 dump·Job JSON·로그)은 고치지 않는다**(복구·증거용). 접근 제한만 한다.
- 공개 문서(이 문서 §9·comms)에 옮길 때는 **요약 사본**만 만든다(오류 코드·문구, 행 수, 해시 일치 여부). 사본에 `grep -E 'postgres(ql)?://|password|PASSWORD|secret'`가 걸리면 공개 출력을 멈추고 내용을 확인한 뒤 그 사본에서만 뺀다. 결과 커밋 전 `gitleaks git --staged`.
- B7에서 백업 archive는 `rm -P`, 나머지 원본은 결과 문서 작성 후 삭제.

DB 조회는 `k -n svc-jblog exec jblog-postgres-0 -c postgres -- psql -U postgres -d jblog -Atc "<SQL>"`(아래 `pq`). 이력 조회 SQL(아래 `HIST`): `select migration_name, finished_at is not null, rolled_back_at is not null, applied_steps_count from _prisma_migrations order by started_at`.

## 5. 절차

각 단계 뒤 기록: run ID, infra-apps 커밋, svc-jblog operationState·sync/health, 파드 UID·이미지 digest, migration Job 로그 요약, `HIST`, `p4b_probe` 컬럼 존재(`information_schema.columns`).

**공통 판정 도구**
- 셀렉터(모든 명령 `-n svc-jblog`): migration `MIG=app.kubernetes.io/name=jblog,app.kubernetes.io/component=migration`, backend `…,app.kubernetes.io/component=backend`, frontend `…,app.kubernetes.io/component=frontend`(시험 파드 제외).
- **기능 확인 F**: backend·frontend **파드에 직접** port-forward. backend `/api/health` 200, 공개 글 목록에 slug `p4-alpha-104751` 포함, 상세의 slug·title = P5 ③, 검색 API(제목 단어) 결과에 같은 slug. frontend `/healthz` 200, 글 페이지 200·제목과 P5 ③ 렌더링 확인 문구 포함. 본문 원문 무결성은 DB로: `pq "select md5(content_md) from posts where slug='p4-alpha-104751'"` = P5 ③(공개 API는 원문을 주지 않음). backend 로그(backend 셀렉터, 확인 시작 시각부터)에 `"level":50` 이상 0건.
- **스키마 비교 D(x)**: `pg_dump --schema-only --no-owner`(postgres) 원본을 저장하고, 비교용 사본은 **`^\\restrict ` / `^\\unrestrict `로 시작하는 줄만** 뺀다(PostgreSQL 18이 매번 다른 키를 넣는 줄. 그 밖은 손대지 않음 → 타입 수식자 `timestamp(3)`·함수·트리거·시퀀스 정의까지 비교). 정규화 사본을 기대 스냅샷 x와 `diff`. 차이 없음 = 0줄.
  - **B1 기대(S0 → S1)**: S1 사본에 `    p4b_probe text` 줄이 정확히 1개 **AND** S1 사본에서 그 줄을 빼고 각 줄 끝 쉼표를 지운 결과 = S0 사본에서 줄 끝 쉼표를 지운 결과(`ADD COLUMN`은 `posts` 마지막 열 뒤에 붙어 바로 앞 줄에 쉼표만 생김).
- **시간 기준 T**(결정 37, v0.7): 태그로 시작하는 단계(B3·B4)는 세 구간을 따로 잰다. 각 시간은 **관찰 제한**이며, 넘어도 그것만으로 중단을 확정하지 않는다. operation(hook) 관찰 제한은 T3를 적용한다.
  - **T1 CI**: 태그 → `deploy(jblog): vX` 커밋까지 30분(관측: 태그 → deploy 커밋 B1 13분 4초·B3 14분 15초. 커밋 시각은 push 완료 시각의 대용 지표).
  - **T2 Sync 시작**: deploy 커밋 시각 → 그 infra-apps 리비전(`syncResult.revisions[1]` 또는 `operation.sync.revisions[1]` = deploy SHA)을 담은 operation의 `startedAt`까지 10분(관측: B1 4분 12초·B3 48초. 설정 `timeout.reconciliation` 180초 + jitter 30초는 참고값이며 상한이 아님).
  - **T1·T2 초과 시**: 관찰을 계속한다(수집기 L·operation 폴링 유지). 그동안 CI 재실행·다른 태그·infra-apps 변경·다음 단계로 가지 않는다. 늦게라도 deploy 커밋이 생기고 그 리비전의 operation이 시작되면 실제 `startedAt`부터 T3를 적용한다. 사용자 확인으로 **실제 중단**을 정하면: ① CI run이 끝났는지(완료·취소) 확인, 아직 돌면 사용자 확인 후 취소 ② deploy 커밋이 있으면 X 1(autosync 중지)을 먼저 하고 ③ operation이 Running이면 X 2 이후로 전환, 아니면 operation·hook Job·migration 파드 Running·Pending 0 확인 → 기록·재계획. 중단 상태에서 다시 진행할 때는 X 6(autosync 복원)과 함께 정한다.
  - **T3 operation**: `startedAt` → 기대 phase(B3·B4 Failed)까지 15분(관측 B3 9분 24초). 시도 6회(최초 + 재시도 5) × Job `backoffLimit` 1의 완료를 보장하는 시간은 아니다(Job `activeDeadlineSeconds` 600, 재시도 대기). 넘으면 정지 판정이 아니라 관찰 제한 도달로 보고 **X**로 전환(§6 해당 시간 초과 행). B6은 기존대로 수동 Sync 시각부터 15분.
- **migration 수집기 L**: **B1 태그 전에** 시작해 B6 끝까지 도는 관리자 맥 백그라운드 루프(기록 폴더에 저장).
  - 2초마다 `k get pods -l "$MIG" -o json`, `k get job jblog-migrate -o json`. 처음 보는 **파드 UID**마다 별도 백그라운드로 `k logs -f pod/<이름> -c migrate`를 `migration-<UID>.log`에 저장(컨테이너가 시작되기 전이면 2초 간격 재시도, 한 파드의 `-f`가 다른 파드 발견을 막지 않음). 처음 보는 **Job UID**마다 Job JSON을 `job-<UID>.json`으로 저장(B5 일회성 Job의 원본).
  - L이 첫 파드를 놓친 경우 대체 증거: `_prisma_migrations.logs`(그 행) + Loki(14일 보존, log-proxy `query_range`). Loki는 **행 필터 없이** 라벨만으로 `{namespace="svc-jblog", app="migration", container="migrate"}`(Alloy 라벨: `app` = component), 태그 시각 ~ operation 종료 시각으로 제한해 **전체 로그**를 파드(`pod` 라벨)별로 저장한 뒤, 첫 파드의 로그 안에서 migration 이름·`P0001`·문구를 함께 찾는다. 판정은 L·`_prisma_migrations.logs`·Loki 중 **두 곳 이상**에서 같은 오류가 확인되면 유효.

**작업 종료 절차 X** (hook이 제한 시간 안에 끝나지 않을 때. 앱 축소·recovery는 하지 않음 — 실행 중 파드는 hook 실패와 무관하게 계속 동작)
1. 06-2 §5 "autosync 중지"(루트 → tenants → svc-jblog, syncPolicy 저장).
2. `operationState.phase`가 **Running일 때만** 사용자 확인 후 ArgoCD UI svc-jblog **Terminate** → Running 아님 확인.
3. hook Job `jblog-migrate`가 **있으면** JSON이 L 저장분에 있는지 확인(없으면 저장) → 그 파드 로그 보존 → `k -n svc-jblog delete job jblog-migrate`. 관리자 Job(`jblog-migrate-admin-*`)은 X에서 지우지 않는다(B5-6에서 처리).
4. 확인: `k get pods -l "$MIG"`에 **Running·Pending 0**(완료·실패 파드는 남아도 됨).
5. 상태 조사: `HIST`·D(마지막 기대 스냅샷)·파드 이미지 → §6 표로 복구 목표 결정.
6. 다음 수동 Sync 또는 복구가 끝난 뒤 06-2 §5 "autosync 복원".

### B1. `v0.1.3` 배포 (expand)
1. comms로 태그 예고 → 관리자가 R1 릴리스 머지 커밋에 `v0.1.3` 태그 push.
2. 통과 = run 성공(9잡) → `deploy(jblog): v0.1.3` → hook 로그 "Applying migration `…_p4b_probe`" → backend·frontend v0.1.3 롤링·Ready → `HIST` 7행 → D의 **B1 기대(S0 → S1)** 만족 → 이 상태를 `schema-S1.sql`(정규화 사본, 연속 2회 동일 확인)로 저장 → 기능 확인 F.

### B2. T-M11② revert
1. infra-apps 브랜치 `change/jblog/rollback-v0.1.3`에서 `deploy(jblog): v0.1.3` 커밋 revert → PR(values-check) → merge.
2. 통과 = hook(v0.1.0 이미지) "No pending migrations to apply"·Job Complete **AND** backend·frontend가 v0.1.0 digest(`d9177aef…`·`de1bd0fe…`)로 롤링·Ready **AND** D(S1) 차이 없음·`HIST` 7행 그대로 **AND** 새 v0.1.0 파드로 기능 확인 F.

### B3. `v0.1.4` 실패 (T-M9② 전반)
1. 수집기 L 실행 확인 → comms로 R2 merge 허용 → 개발자 merge → 관리자 `v0.1.4` 태그.
2. ArgoCD는 자동 sync operation 안에서 hook 실패를 최대 5회 재시도하고(2부 T-M9①에서 관측), 재시도마다 `BeforeHookCreation`으로 이전 Job을 지운다. 첫 시도만 SQL 오류(`P0001`)이고 이후는 `P3009`다. 그래서 판정을 나눈다.
   - **(a) 최초 SQL 실패**: `P0001`·"P4b T-M9 intended failure"·migration 이름 `…_p4b_contract`가 L의 첫 파드 로그·`_prisma_migrations.logs`·Loki 중 **두 곳 이상**에서 확인.
   - **(b) 재시도 차단**: 이후 파드 로그는 `P3009`.
   - **(c) 최종 상태**: operationState Failed(재시도 소진) **AND** backend·frontend 파드 UID·digest = B2 그대로 **AND** D(S1) 차이 없음(부분 적용 없음) **AND** `HIST`에 `…_p4b_contract` finished 없음·rolled_back 없음·steps 0.
3. (a)~(c)를 기록 폴더에 저장한 뒤에만 B4로 간다. 시간 기준 T(§5 공통): T1·T2 초과는 그 항목대로, T3(operation 시작 후 15분) 안에 Failed가 되지 않으면 **X** → 증거 보존 → **중단·재계획**(§6 B3 시간 초과 행).
4. 이 동안 Git(v0.1.4)과 실행 중인 파드(v0.1.0)가 다르다 → svc-jblog OutOfSync. 공개 서비스가 없어 수용. 이 구간에 jblog 관련 다른 infra·infra-apps 변경을 하지 않는다.
5. (F5) comms로 jblog에 원인 조사 요청: agent-jblog로 Loki(가이드 §8 로그 조회) → 실패 migration 이름·오류 코드 보고. 관리자 진행은 기다리지 않지만, **보고 수신은 B7 마무리 조건**이다.

### B4. `v0.1.5`만으로 안 됨 (F3)
1. comms로 R3 merge 허용 → 개발자 merge → 관리자 `v0.1.5` 태그.
2. 통과 = 값 반영(v0.1.5) **AND** v0.1.5 migration 파드 로그가 모두 `P3009`(실패 이름 `…_p4b_contract`) **AND** operationState Failed **AND** 파드 UID·digest 그대로 **AND** `HIST`·D(S1) 변화 없음.
3. 시간 기준 T(§5 공통): T1·T2 초과는 그 항목대로, T3(operation 시작 후 15분) 안에 Failed가 되지 않으면 **X** → §6 B4 시간 초과 행.

### B5. 관리자 resolve (docs/06 §2-3)
1. 전제: svc-jblog operationState가 Running이 아님, **그 operation의 infra-apps 리비전 = B4 deploy 커밋 SHA**(B3의 Failed를 B4 종료로 오인하지 않음), `k get pods -l "$MIG"`에 Running·Pending 없음. (B4가 Failed로 끝났으면 성립. 아니면 B4-3의 X를 거쳤고 §6 B4 시간 초과 행의 계속 조건을 만족.) B4 operation의 **리비전 쌍** `status.operationState.syncResult.revisions`(`[0]` = infra, `[1]` = infra-apps)를 기록.
2. 일회성 Job 만들기(`bootstrap`에 두지 않는 일회성 jq, 명령은 결과 기록에 남김):
   - **원본**: L이 저장한 **B4(v0.1.5) hook Job JSON**(`job-<UID>.json`, 값 파일 + 관리자 valuesObject가 모두 반영된 실제 렌더링). 저장분이 없으면 대체 경로(**해당 operation의 리비전 쌍으로 고정**): infra `[0]` SHA의 `charts/service`와 `tenants/jblog/application.yaml`의 `valuesObject`(live `spec.sources[0].helm.valuesObject`와 같은지 확인), infra-apps `[1]` SHA의 `apps/jblog/{frontend,backend,app-secret}.yaml`(`git worktree`로 그 커밋을 꺼냄) → `helm template jblog charts/service -n svc-jblog -f frontend.yaml -f backend.yaml -f app-secret.yaml -f valuesObject.yaml -s templates/migration.yaml` → 결과의 image(digest)·owner env(Secret 참조)·securityContext·라벨이 기대와 같음을 검증. §6 B1 분기는 **B1 operation의 리비전 쌍**으로 같은 방법.
   - **이미지는 단계별로 명시**: B5 = infra-apps 값 파일의 **v0.1.5 backend digest**(고친 contract 포함). §6 B1 분기 = **v0.1.3 digest**(probe 포함). 원본 Job의 image가 이 값과 다르면 바꾸고 기록.
   - 바꾸는 것: `metadata`는 `name`(`jblog-migrate-admin-status` / `-resolve`)·`namespace`·`labels`(`app.kubernetes.io/part-of`·`managed-by`)만 남김(주석·finalizers·ownerReferences·uid·resourceVersion 삭제), `spec.selector` 삭제, pod template 라벨에서 `batch.kubernetes.io/controller-uid`·`controller-uid`·`job-name`·`batch.kubernetes.io/job-name` 삭제(`app.kubernetes.io/name`·`component`·`part-of`·`managed-by` 유지 → NetworkPolicy·admission 그대로), `status` 삭제, 컨테이너 `migrate`의 `command`, **`spec.backoffLimit: 0`**(진단·resolve는 한 번만 실행). securityContext·owner env·resources·`/tmp`·init `wait-db`는 그대로.
   - 적용 전 검증: 원본과 `diff`(위 항목만 다름) **AND** 결과 전체에 `argocd.argoproj.io/` 키 0개 **AND** P5 ⑤의 설정 라벨 키 `argocd.argoproj.io/instance`와 미설정 기본 키 `app.kubernetes.io/instance`가 모두 없음 **AND** `k apply --dry-run=server` 통과.
3. status Job: `node_modules/.bin/prisma migrate status` → **정상 진단** = 컨테이너 exit 1 **AND** 로그에 실패 migration `…_p4b_contract`와 resolve 안내(`--rolled-back` / `--applied`)가 나옴(R0 6과 같음). Job은 Failed가 되지만 이 경우는 실패로 보지 않는다. exit 1이어도 다른 오류(접속 실패 등)·다른 이름이면 이상.
4. 판단(§2-3, **contract 전용**): D(S1) 차이 없음(= 컬럼·제약·인덱스·다른 테이블 모두 B1 직후와 같음) → "변경이 DB에 남지 않음" → `--rolled-back`. **차이가 있으면 resolve하지 않고 중단**(§6).
5. resolve Job: `node_modules/.bin/prisma migrate resolve --rolled-back <이름>` → 통과 = 로그 "marked as rolled back"·`HIST`에 rolled_back 표시.
6. 각 관리자 Job은 끝날 때까지 기다린다(복사한 spec의 `activeDeadlineSeconds: 600`, 관찰 제한 12분). 판정: status Job은 3의 정상 진단이면 통과(그 밖의 결과·시간 초과는 이상), resolve Job은 **exit 0·Complete AND `HIST` rolled_back 표시**만 통과. 이상이면 로그 보존 후 중단(§6 B5 행). 두 Job 로그를 기록 폴더에 보존 → `k -n svc-jblog delete job jblog-migrate-admin-status jblog-migrate-admin-resolve` → 그 이름의 Job·파드 0.

### B6. 고친 버전 반영
1. 사용자가 ArgoCD UI에서 `svc-jblog` → **SYNC** → 리소스 선택 없이(전체, selective sync는 hook을 건너뜀) 기본 옵션 → **SYNCHRONIZE**. 최종 실패한 같은 리비전은 selfHeal이 켜져 있어도 자동으로 다시 sync되지 않기 때문이다(B5-1에서 autosync를 껐다면 이 수동 Sync 뒤 복원).
2. 통과 = hook "Applying migration `…_p4b_contract`"·Complete **AND** backend·frontend v0.1.5 롤링·Ready·Synced/Healthy **AND** **D(S0) 차이 없음**(최종 스키마 = 시작 전) **AND** `HIST` 9행(6 + probe 완료 + contract rolled_back + contract 완료) **AND** 기능 확인 F.
3. 확인용 재sync는 하지 않는다(R0 7에서 재실행 "No pending" 확인, 다음 sync 때 자연히 확인).
4. Sync 후 15분 안에 Succeeded가 아니면 **X** → §6(hook 실패·시간 초과·롤링 실패를 상태 조사로 구분).

### B7. 마무리 점검
- 관리자 Job·시험 파드 없음, 세 앱 syncPolicy = 06-2 E6(결정 30 이후 값), `svc-jblog`·`svc-sample` Synced/Healthy, postgres Ready, `k top node` 기록, quota.
- 수집기 L 종료, 기록 파일 정리(§4-1).
- [F5] jblog 원인 보고 수신 확인(내용이 B3 (a)와 일치).
- comms: 결과·다음 실제 릴리스 `v0.1.6`부터·에이전트 태그 규칙 복귀 공지.

## 6. 중단 규칙과 복구 목표

원칙
- 실패 이력 정리는 **Prisma `migrate resolve`로만**(SQL로 `_prisma_migrations`를 고치지 않음).
- 복구 동작(PR·resolve·복원) 전에 **operation이 Running이 아니고 migration 파드가 없음**을 확인한다(아니면 X).
- 복구가 필요해지면 그 시험은 **통과로 집계하지 않고**, 원인 정리·재계획(Codex) 뒤 해당 단계부터 재시험한다.
- DB를 되살리는 방법은 **P5 ① 백업 복원만** 쓴다(06-2 §5 "DB 재생성"은 migration 6개 기준이라 P4b에서는 쓰지 않음).

| 상황 | 상태 | 조치·복구 목표 |
|---|---|---|
| B1 hook 실패 | 파드 v0.1.0, probe 이력 failed일 수 있음 | **B1 전용 판단**: L 로그·`HIST`·D(S0). ① failed + D(S0) 차이 없음(컬럼 미생성) → B5-2 방식 Job(**v0.1.3 digest**)으로 probe 이름 `--rolled-back` ② 컬럼이 생겼는데 failed(R0 3상 없음) → resolve하지 않고 중단·재계획 ③ 실행 전 실패(이력 없음) → 원인 기록. 복구 목표: failed 이력 없음, 파드 v0.1.0, 값은 v0.1.3으로 남음 → 원인 해결 후 새 버전으로 재시험 |
| B1 롤링 실패(migration 성공) | 컬럼 있음, 파드 일부 v0.1.3 | operation 종료 확인 → revert PR(B2와 같음)로 v0.1.0 = B2 상태. 기능 확인 F, T-M11② 집계는 재계획 후 |
| **B2 hook 실패**(R0 2와 다름) | 파드 v0.1.3(hook 실패가 롤링을 막음) | revert의 revert PR로 값을 v0.1.3에 맞춤 → 목표: 파드·값 v0.1.3, D(S1). "DB 변경 뒤 revert 불가"는 가이드 §7 결함 → 기록·재계획 |
| B2 이전 backend 기능 실패 | 파드 v0.1.0 + 컬럼 | revert의 revert PR(v0.1.3) → 목표 위와 같음. jblog 호환 규칙 위반으로 기록 |
| B3 migration 성공(실패 안 함) | 컬럼 삭제, 파드 v0.1.4 | 일관된 상태(D(S0)), 복구 불필요. T-M9② 미달 → 재계획 |
| B3 부분 적용(D(S1)과 다름 + failed) | 앱 v0.1.0 | resolve하지 않음. docs/06 §2-3 `--applied`/정리 SQL 판단을 재계획에서 Codex와 정함 |
| B3·B4 T1(CI)·T2(Sync 시작) 초과 | T1: 값·파드·DB 직전 단계 그대로(deploy 커밋 없음). T2: 값은 새 버전(deploy 커밋 있음), 파드·DB 직전 그대로(hook 미실행) | 중단 확정 아님 → §5 "T1·T2 초과 시"대로 관찰 계속, 늦은 operation은 T3. 실제 중단은 사용자 확인 후 그 절차(CI 정리 → autosync 중지 → 실행 0 확인). T1·T2 초과 자체는 B5 진입 근거가 아님 |
| B3 시간 초과(T3) | 아직 R3·v0.1.5 없음 | X → 증거 보존 → **중단·재계획**(B5로 바로 가지 않음: B4 실증을 건너뛰고 고친 이미지도 없음). 앱은 v0.1.0으로 계속 |
| B4 시간 초과(T3) | — | X → 상태 조사. **계속 조건**: failed 이력 + D(S1) **AND** v0.1.5 파드 로그의 `P3009`가 두 곳 이상(L·Loki)에서 확인 **AND** L에 v0.1.5 hook Job JSON 저장(또는 B4 리비전 쌍 기록) → B5(기록에 X 사용 표시). 아니면 중단·재계획 |
| B4 결과가 P3009가 아님(예: 적용 성공) | — | 기록 후 중단. `HIST`·D 조사 뒤 재계획 |
| B5 관리자 Job 이상(status: 정상 진단이 아닌 결과, resolve: exit 0·Complete·rolled_back이 아님) 또는 시간 초과 | failed 이력, 앱 v0.1.0 | 로그 보존 → 관리자 Job 삭제 → 중단·기록. 앱은 계속 동작(공개 없음) |
| B6 hook 실패·시간 초과 | 앱 v0.1.0 | X → `HIST`·D. ① 다시 failed + D(S1) → 원인 조사(jblog 보고), 같은 B5 절차는 재계획 후 ② contract 완료 + D(S0) → 아래 롤링 실패 행 |
| B6 migration 성공 후 롤링 실패 | 스키마 S0, 파드 일부 v0.1.5 | operation 종료 확인 → 앱 문제면 **값을 v0.1.0으로 되돌리는 rollback PR**(`change/jblog/…`, v0.1.0은 S0와 정확히 맞음. v0.1.3은 S1 기준 릴리스이므로 복구 목표로 쓰지 않음) → 목표: 파드 v0.1.0, D(S0), 이력 9행 |
| 앱을 멈춰야 함 / DB 손상 | — | 06-2 §5 경로 A·B로 앱·migration 0 → **복원**(아래) |

**P5 백업 복원** (원본 archive 그대로 사용, 06-2 §5 복구 순서와 같음)
1. 06-2 §5 경로 A 또는 B로: 앱·migration 파드 0, Git `tenants/jblog/application.yaml`과 live svc-jblog 모두 `mode: recovery`, autosync 중지 상태.
2. `k -n svc-jblog exec -i jblog-postgres-0 -c postgres -- pg_restore -U postgres -d jblog --clean --if-exists --single-transaction --exit-on-error < <기록 폴더>/backup-P5.dump 2> restore.err; echo $?` → 0이 아니면 DB는 트랜잭션으로 원래대로 → recovery 유지·중단·재계획.
3. 확인: `HIST` 6행·failed 0, D(S0) 차이 없음, 합성 글 기준값 일치. `--clean`은 archive에 있는 객체만 지우므로 **D(S0)에 차이가 남으면** 중단·재계획.
4. 값 파일을 v0.1.0으로 맞추는 rollback PR(`change/jblog/…`, 2부 #18과 같은 경로) merge → infra-apps HEAD 기록.
5. ArgoCD UI svc-jblog 수동 **Sync**(recovery 상태: migration Job 없음, 앱 0) → Synced/Healthy 확인.
6. 06-2 §5 **"autosync 복원"**(전제: Git·live mode 모두 recovery로 같음, migration 실행 없음) → 세 앱 syncPolicy 복원 확인.
7. 별도 **`mode: normal` 커밋** → 부모가 자식 Application을 갱신 → hook "No pending migrations"·backend·frontend v0.1.0 Ready → 기능 확인 F. P4b 전체 재시험.

## 7. 위험

| 위험 | 대응 |
|---|---|
| 버전 3개 소모 | 결정으로 기록. 다음 실제 릴리스 `v0.1.6`부터 |
| jblog `main`에 시험 migration 파일 2개(probe·contract)와 시험 릴리스 3개가 영구히 남음 | 이름에 `p4b` 표시, 최종 스키마는 지금과 같음. 새 DB에서도 두 파일 순서로 성공(contract는 R3에서 고친 내용) |
| B3~B6 동안 Git ≠ 실행 상태, svc-jblog OutOfSync·Degraded | 공개 서비스 없음 → 수용. 이 구간 jblog 관련 다른 변경 금지 |
| R2 조건이 운영 외 환경에서 실패 | slug가 운영 DB에만 있음. P2에서 존재 확인 |
| 관리자 Job이 ArgoCD에 잡혀 prune됨 | B5-2 검증(`argocd.argoproj.io/` 키 0개, P5 ⑤의 실제 추적 라벨 키·기본 키 없음, server dry-run), 이름이 차트 리소스와 다름 |
| 개발자 로컬 DB 체크섬 경고 | jblog에 미리 안내(§3-1) |

## 8. 문서·comms
- 실행 결과는 이 문서 §9(실행 후 추가), docs/06 구축 기록·§6 P4 완료, docs/01 §20(편차가 있으면 번호), docs/README 결정 기록(F1~F6 → 결정 31~), CLAUDE.md "현재 상태"(P4 완료, 다음 P5).
- comms: [A-15] jblog 작업 요청(§3, F2·F5) → 단계별 merge 허용·태그 예고 → 결과 공지.

## 9. 실행 기록

### 9-1. 사전 확인·B1 `v0.1.3` (2026-12-17, **통과**)
- **P1** node Ready, `k top node` 358m·3818Mi(33%). `platform`·`tenants`·`svc-jblog`·`svc-sample` Synced/Healthy, svc-jblog syncPolicy `{"automated":{"prune":true,"selfHeal":true}}`, operation 없음.
- **P2** infra-apps `5912c3e`, backend·frontend 값과 파드 digest `d9177aef…`·`de1bd0fe…`(v0.1.0), `HIST` 6행·failed 0, 합성 글 `p4-alpha-104751` 존재.
- **P3** jblog `origin/main` = `23425d0`(R1 릴리스 머지 커밋, 부모 `1c0b3b9`·`913a9a3`), 태그 `v0.1.3`~`v0.1.5` 없음, `ci.yml` deploy `deploy-mono.yml@4027e63`. 코드 변경은 migration `20261217000000_p4b_probe`와 `schema.prisma` 2줄(`@ignore`)뿐.
- **P4** `users`·`refresh_tokens`·`media`·`login_audits` 0행, `posts` 1행(합성 글).
- **P5** ① `pg_dump -Fc` 59,887바이트(`pg_restore -l` 정상, TABLE DATA 23개) ② `schema-S0` 원본 2회 다름·정규화 2회 같음(1364행) ③ 합성 글 기준값(id 1, title·`md5(content_md)`·PUBLISHED)과 렌더링 확인 문구 ④ `HIST` ⑤ `argocd-cm`: `resourceTrackingMethod` 미설정, `instanceLabelKey` = `argocd.argoproj.io/instance`(계획과 같음).
- 기능 확인 F를 v0.1.0에서 먼저 실행해 도구를 확인(통과). 수집기 L 시작 01:47:30Z.
- **태그** 01:47:46Z `v0.1.3` → `23425d0`(주석 태그. 이전 태그는 경량 태그였으나 대상 커밋만 쓰므로 배포 경로 영향 없음).
- **CI** run 49953741194 9잡 성공(`deploy / deploy` 포함) → infra-apps `0315de1 deploy(jblog): v0.1.3`(deploy-bot), backend `6cd0c5d9…`, frontend `b12457b0…`.
- **ArgoCD** 자동 sync operation 02:05:02Z~02:06:00Z Succeeded, 리비전 쌍 `[e2cd9af, 0315de1]`. 태그부터 sync 시작까지 17분 16초(정정 2026-12-17: 처음에 "infra-apps 커밋부터 약 15분"으로 적었으나, 실제는 태그 → deploy 커밋 13분 4초(CI run 자체 13분 39초) + deploy 커밋 `0315de1` 02:00:50Z → sync 시작 4분 12초. 설정 감시 주기 180초 + jitter 30초보다 길다).
- **hook** 파드 `jblog-migrate-lv6l6`(v0.1.3 digest, owner 계정): "7 migrations found" → "Applying migration `20261217000000_p4b_probe`" → "All migrations have been successfully applied.", Job Complete. owner 계정에서도 권한 문제 없음(R0는 슈퍼유저).
- **롤링** backend `jblog-backend-5578f85c4d-5qjc6`·frontend `jblog-frontend-6876789f67-bxtnh` v0.1.3 digest, Ready, restart 0.
- **`HIST`** 7행, 모두 finished·rolled_back 없음.
- **D(S0 → S1)** 기대 만족: S1에 `    p4b_probe text` 1줄, 그 줄을 빼고 끝 쉼표를 지우면 S0와 같음(차이는 `posts.updated_at` 뒤 쉼표 1개와 새 줄). `schema-S1` 정규화 2회 같음.
- **기능 확인 F** 통과(backend health·목록·상세·검색, frontend healthz·글 페이지 제목·문구, md5 일치, `"level":50` 이상 0건). 첫 시도는 전부 연결 실패(000), 다시 실행해 통과. 원인은 B2에서 밝혀짐(§9-2 도구 결함): 기준 F의 port-forward가 남아 롤링 전(삭제된) 파드를 가리켰다. 통과한 응답은 v0.1.3 새 파드로 가는 port-forward에서만 나올 수 있으므로(삭제된 파드로는 000만 나옴) 판정은 유효. 앱 문제 아님.

### 9-2. B2 T-M11② revert (2026-12-17, **통과**)
- 전제: svc-jblog Synced/Healthy·operation Succeeded, migration 파드는 B1 완료 파드뿐(Running·Pending 0).
- infra-apps 브랜치 `change/jblog/rollback-v0.1.3`에서 `0315de1` revert → 결과가 `5912c3e`(v0.1.0) 값 파일과 같음 → PR #19 values-check 통과 → squash merge 02:22:08Z → `7b98ca8`.
- **ArgoCD** 자동 sync 02:23:07Z~02:23:37Z Succeeded, 리비전 쌍 `[07d2ca2, 7b98ca8]`(이번에는 merge 후 약 1분 만에 시작).
- **hook** 파드 `jblog-migrate-b8jch`(v0.1.0 digest `d9177aef…`): "6 migrations found in prisma/migrations" → "No pending migrations to apply.", Job Complete. 이미지가 모르는 `p4b_probe` 이력이 DB에 있어도 Prisma가 통과시킴(R0 2와 같음).
- **롤링** backend `jblog-backend-586c954c57-dldh9`(`d9177aef…`)·frontend `jblog-frontend-86c99d5cd5-87qk5`(`de1bd0fe…`), Ready, restart 0.
- **`HIST`** 7행 그대로(B1과 같음), **D(S1)** 차이 없음(컬럼 유지).
- **기능 확인 F**(새 v0.1.0 파드) 통과. 이전 backend가 컬럼이 추가된 DB에서 정상 → **T-M11② 통과**.
- **도구 결함과 수정(기능 확인 F 스크립트, 관리자 scratchpad)**: `kill`이 셸 함수 래퍼만 끝내 kubectl port-forward가 남았다. 다음 실행은 포트를 열지 못하고(`address already in use`) 남은 port-forward로 요청이 갔다. 롤링 뒤에는 남은 것이 삭제된 파드를 가리켜 000. 수정: kubectl을 직접 실행해 종료, 시작 전 포트 사용 중이면 중단, 자기 port-forward의 "Forwarding from" 확인을 통과 조건에 추가. 남은 프로세스를 정리한 뒤 다시 실행해 통과(이 결과로 판정).

### 9-3. B3 `v0.1.4` 실패 (2026-12-17, **통과**)
- 전제: svc-jblog Synced/Healthy·operation Succeeded, 파드 UID·digest = B2, `HIST` 7행, D(S1) 차이 없음, 합성 글 있음, 수집기 L 동작 중.
- R2: [A-20] 허용 → jblog PR #204(head `5e21876` 그대로) → 릴리스 PR #205 merge commit `cfdef9f`(부모 `23425d0`·`c7272ed`), main CI run 49996380728 8개 통과([jblog-18], GitHub에서 확인). 변경은 migration `20261217100000_p4b_contract`(SQL이 [A-15]과 같음)·`schema.prisma` 2줄 삭제뿐.
- **태그** 07:22:58Z `v0.1.4` → `cfdef9f`(주석 태그). CI run 50000206195 9잡 성공 → infra-apps `5e315ed deploy(jblog): v0.1.4`(07:38Z 무렵).
- **ArgoCD** 자동 sync operation 07:38:01Z~07:47:25Z **Failed** "one or more synchronization tasks completed unsuccessfully (retried 5 times)", 리비전 쌍 `[265aa06, 5e315ed]`. svc-jblog OutOfSync/Healthy(§5 B3-4대로 수용).
- hook Job `backoffLimit` 1 × 시도 6회(최초 + 재시도 5) = migration 파드 12개(v0.1.4 backend digest `ab3d6eba…`), 모두 Error, Running·Pending 0.
- **(a) 최초 SQL 실패** 첫 파드 `jblog-migrate-cf84w`: "Applying migration `20261217100000_p4b_contract`" → `P0001` "P4b T-M9 intended failure". L 파드 로그·`_prisma_migrations.logs`·Loki(라벨만, 행 필터 없이, 태그 시각~07:48Z, 파드 12개) **세 곳 모두** 같은 오류.
- **(b) 재시도 차단** 나머지 파드 11개 모두 `P3009`(실패 이름 `…_p4b_contract`, started 07:38:42Z). L·Loki 같음.
- **(c) 최종 상태** operation Failed(재시도 소진) **AND** backend `4f821e84…`(`d9177aef…`)·frontend `aaebeb70…`(`de1bd0fe…`) = B2, restart 0 **AND** D(S1) 차이 없음, `p4b_probe` 컬럼 그대로(부분 적용 없음, R0 3과 같음) **AND** `HIST` 8행, `…_p4b_contract` finished 없음·rolled_back 없음·steps 0.
- **시간 기준 어긋남(B3-3)**: Failed는 태그 후 24분 27초. "태그 후 15분" 기준을 넘었다. 원인은 CI 실행 시간(태그 → deploy 커밋 약 15분)이고, operation은 deploy 커밋 직후 시작해 9분 24초 만에 끝났다. 넘은 동안 클러스터를 바꾸지 않고 관찰만 했다(X는 hook이 멈춘 경우의 절차인데, 이번에는 재시도가 정상 진행 중이었다). B1도 태그 → sync 시작 17분이었다. → 사용자 A안(결정 37): 기준을 T1·T2·T3로 나눔(§5 공통, v0.7). 새 기준으로 B3은 T1 14분 15초(태그 → deploy 커밋 `5e315ed` 07:37:13Z)·T2 48초·T3 9분 24초로 모두 안.
- (F5) jblog 원인 조사 요청 [A-21] → **[jblog-20] 수신, (a)(b)·파드 이름과 일치**(agent-jblog Loki 조회만). B7 마무리 조건 충족.
- R3 준비 확인([jblog-19]): `chore/P4B-R3-remove-do-block` head `7ec4b7f`(`dev` `c7272ed` + 3), 코드 변경은 `DO` 블록 6줄 삭제뿐, CI run 50001938078 통과(앞선 run 49997226271은 e2e 화면 비교 간헐 실패로 재실행 통과).
- **B3 뒤 추가 operation(관리자 실수, 영향 없음)**: svc-jblog는 infra 저장소 전체(`[0]`)를 원본으로 쓰므로 관리자가 문서만 push해도 새 리비전 쌍으로 자동 sync가 다시 시작된다. `f0a936e`·`7a8cb1e`·`408bde9` push마다 v0.1.4 hook이 다시 실행됐고(예: 08:01:58Z~08:10:54Z Failed, 리비전 `[7a8cb1e, 5e315ed]`), 추가 migration 파드는 모두 `P3009`. DB 변화 없음(`p4b_probe` 그대로, 이력 8행), backend·frontend 그대로. B3 판정 (a)~(c)는 첫 operation 기준이라 영향 없음. 같은 리비전 쌍은 "will not retry"로 다시 시도하지 않는다.
  - 조치: **B4~B6 동안 infra `main`에 push하지 않는다**(문서·comms는 로컬 커밋만, jblog 에이전트는 로컬 파일을 읽음. B6 통과 뒤 한 번에 push. 실제로 13:41Z `decfa98` push 뒤 svc-jblog는 Synced 그대로였고 새 operation·hook 없음). B4 operation은 B5-1 전제대로 리비전 `[1]` = v0.1.5 deploy SHA로 식별하고, B4 시작 전 svc-jblog에 Running operation이 없음을 확인한다. §5 B3-4 "다른 변경 금지"에 infra 문서 push도 포함된다는 점을 계획 작성 때 놓쳤다.
  - 수집기 L 공백: 08:10Z에 생긴 파드 2개를 09:29Z에 처음 기록(호스트 맥 잠자기 등으로 루프가 멈춘 것으로 보임). 로그는 끝난 파드에서 받아 보존됨. B4 동안은 맥이 깨어 있어야 한다.

### 9-4. B4 `v0.1.5`만으로 안 됨 (2026-12-17, **통과**)
- 전제: svc-jblog Running operation 없음(마지막은 `408bde9` 문서 push로 생긴 추가 operation, 11:28:58Z Failed, §9-3), migration 파드 Running·Pending 0, 파드·`HIST` 8행·D(S1) = B3.
- R3: [A-23] 허용 → PR #207(head `7ec4b7f` 그대로) → 릴리스 PR #208 merge commit `3006b4a`(부모 `cfdef9f`·`1e231b3`), main CI run 50051897529 8개 통과([jblog-21], GitHub에서 확인). migration 파일은 `DROP COLUMN` 1줄과 주석만 남음.
- **태그** 12:48:10Z `v0.1.5` → `3006b4a`(주석 태그). CI run 50056474493 성공 → infra-apps `e6111de deploy(jblog): v0.1.5`(backend `d82d5798…`).
- **시간 기준 T**: T1 14분 19초(→ deploy 커밋 13:02:29Z), T2 2분 23초, T3 9분 23초. 모두 안.
- **ArgoCD** 자동 sync 13:04:52Z~13:14:15Z **Failed**(retried 5 times), 리비전 쌍 `[408bde9, e6111de]`(`[1]` = B4 deploy SHA, B5-1 전제). OutOfSync/Healthy.
- **판정** 값 반영(v0.1.5) **AND** v0.1.5 migration 파드 12개(digest `d82d5798…`) 모두 `P3009`, 실패 이름 `…_p4b_contract`(started 07:38:42Z, v0.1.4의 그 행) **AND** operation Failed **AND** backend·frontend UID·digest·restart 0 = B3 **AND** `HIST` 변화 없음·D(S1) 차이 없음. 고친 이미지도 실패 기록이 있으면 적용되지 않음을 확인(F3).
- B5 원본: 수집기 L이 v0.1.5 hook Job JSON 6개 저장(마지막 `job-4b065857….json`, 이미지 `d82d5798…`).

### 9-5. B5 관리자 resolve (2026-12-17, **통과**)
- 전제: operation Failed(Running 아님), 리비전 쌍 `[408bde9, e6111de]`(`[1]` = B4 deploy SHA), migration 파드 Running·Pending 0.
- 원본: L 저장 B4 hook Job JSON `job-4b065857…`(이미지 v0.1.5 `d82d5798…` = infra-apps `e6111de` 값). 대체 렌더링 불필요.
- 바꾼 것(jq): `metadata` → name·namespace·labels(`part-of`·`managed-by`)만, `spec.selector`·`status` 삭제, pod 라벨에서 controller-uid·job-name 4개 삭제, `backoffLimit` 0, 명령. 원본과 경로 비교에서 이 항목만 다름. 결과에 `argocd.argoproj.io/` 키 0개, `argocd.argoproj.io/instance`·`app.kubernetes.io/instance` 0개, `--dry-run=server` 통과. securityContext·owner env(Secret 참조)·`activeDeadlineSeconds` 600·init `wait-db` 그대로.
- **status Job**(`jblog-migrate-admin-status`, 13:18:47Z): exit 1, "Following migration have failed: 20261217100000_p4b_contract" + `--rolled-back`/`--applied` 안내 → **정상 진단**(R0 6과 같음).
- **판단**: D(S1) 차이 없음(13:19Z 다시 확인) → 변경이 DB에 남지 않음 → `--rolled-back`.
- **resolve Job**(`jblog-migrate-admin-resolve`, 13:19:11Z): exit 0·Complete, "Migration 20261217100000_p4b_contract marked as rolled back." `HIST` 해당 행 `f|t|0`(finished 없음·rolled_back 있음·steps 0).
- 두 Job 로그·최종 JSON 기록 폴더 보존(L도 두 파드를 수집) → 두 Job 삭제 → 그 이름의 Job·파드 0. svc-jblog는 OutOfSync/Healthy, operation Failed 그대로(B6 수동 Sync 대기). autosync는 끄지 않았다(X를 거치지 않음).

### 9-6. B6 고친 버전 반영 (2026-12-17, **통과**)
- 사용자가 ArgoCD UI에서 svc-jblog 전체 SYNC(기본 옵션). operation 13:34:10Z~13:34:40Z **Succeeded**(initiatedBy admin), 리비전 쌍 `[408bde9, e6111de]`.
- **hook** 파드 `jblog-migrate-fz55z`(v0.1.5 `d82d5798…`): "8 migrations found" → "Applying migration `20261217100000_p4b_contract`" → "All migrations have been successfully applied.", Job Complete.
- **롤링** backend `jblog-backend-7f649f4fc9-rf2pr`(`d82d5798…`)·frontend `jblog-frontend-bc4cc8fc9-qm5qn`(`901b477d…` = infra-apps `e6111de`), Ready, restart 0. svc-jblog **Synced/Healthy**.
- **D(S0) 차이 없음**(최종 스키마 = P4b 시작 전), `p4b_probe` 컬럼 없음. **`HIST` 9행**: 6 + probe 완료 + contract `f|t|0`(rolled back) + contract `t|f|1`(완료).
- **기능 확인 F**(새 v0.1.5 파드, 13:35:01Z) 통과 → **T-M9② 통과**(실패 → 막힘 확인 → resolve → 같은 이름 고친 파일로 복구).

### 9-7. B7 마무리 (2026-12-17)
- 관리자 Job·시험 파드 없음(남은 것은 B6 hook Job Complete 1개, 다음 sync에서 BeforeHookCreation으로 교체). syncPolicy: `platform`·`tenants` `{prune: false, selfHeal: true}`, `svc-jblog`·`svc-sample` `{prune: true, selfHeal: true}` = E6(결정 30 이후). 네 앱 Synced/Healthy, postgres Ready. `k top node` 799m(19%)·3666Mi(32%). svc-jblog quota 사용 pods 4·requests.memory 1040Mi·limits.memory 1824Mi.
- 수집기 L 종료(13:3xZ). [F5] [jblog-20] 수신·B3 (a)와 일치(§9-3).
- 이 시험 중 X(작업 종료 절차)는 한 번도 쓰지 않았고 autosync도 끄지 않았다.
- 기록 파일: 결과 문서 push(`decfa98`) 뒤 백업 archive `rm -P`, 나머지 원본(기록 폴더 전체) 삭제(§4-1).
- **P4b 완료 = P4 완료**(결정 25) → 다음 P5 백업. jblog 다음 실제 릴리스는 `v0.1.6`(결정 36), 태그 경로는 에이전트 규칙으로 복귀([A-24]).

## 10. Codex 1차 반영표

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | B3 최초 SQL 실패 증거가 재시도·BeforeHookCreation으로 사라짐 | 수집기 L(태그 전 시작, 파드별 로그 파일) + Loki·`_prisma_migrations.logs` 보조, B3 판정 (a)(b)(c) 분리, 증거 저장 후 B4 |
| 2 | 필수 | B5 시간 초과 시 실행 중 operation을 끝내지 않음 | B5-1 작업 종료 경로(autosync 중지 → Terminate → 로그 보존 → hook Job 삭제 → 파드 0), 앱 축소 없음, B6 뒤 복원 |
| 3 | 필수 | B1 실패에 contract 판정 재사용 | §6 B1 전용 분기(컬럼 생성 여부로 판단, 생겼으면 resolve 안 함) |
| 4 | 필수 | 중단 단계별 복구 목표 없음 | §6 표에 단계별 상태·복구 목표(이미지·값·스키마·이력), B4·B6 분기, 백업 복원 순서, 복구 시 재시험 원칙 |
| 5 | 권장 | 관리자 Job 비추적 검증 | 실패 hook Job의 실제 spec 복사(valuesObject 포함) + `argocd.argoproj.io/` 키 0개·추적 방식(주석 tracking-id, 라벨 `argocd.argoproj.io/instance`) 확인·server dry-run |
| 6 | 권장 | 판정 기준 강화 | 기능 확인 F(합성 글 포함·제목·본문 md5·검색 포함·로그 error 0, 파드·시간 구간 지정), 스키마 비교 D(S0/S1) |
| 7 | 권장 | 기록 파일 취급 | §4-1(700/600, 저장소 밖, xtrace 금지, 비밀 문자열 검사, 공개 문서는 요약, gitleaks), P4 합성 데이터만 재확인 |
| 8 | 권장 | 개수 표현 | §7 "migration 파일 2개, 시험 릴리스 3개" |

### 10-2. Codex 2차 반영표

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | L 셀렉터가 실제 라벨과 다름, `logs -f`가 발견을 막음, B1 전 시작 필요 | `MIG` 전체 셀렉터·ns 고정, B1 태그 전 시작, 파드 UID별 별도 `-f`·컨테이너 시작 전 재시도, 놓쳤을 때 `_prisma_migrations.logs`·Loki 중 두 곳 이상으로 판정 |
| 2 | 필수 | pg_dump 텍스트 비교는 `\restrict` 무작위 키로 항상 다름 | D를 카탈로그 조회 비교로 교체(2026-12-16 연속 2회 동일 확인), dump는 원본 증거로만, B1 기대 = 추가 1줄·삭제 0줄 |
| 3 | 필수 | B5 시간 초과 경로가 복사할 Job을 지움, 이미지 v0.1.5 고정 전제 | L이 Job UID마다 JSON 저장, 없으면 valuesObject + 값 파일(동기화 리비전) `helm template` 대체 경로, 단계별 이미지 명시(B5 v0.1.5, B1 분기 v0.1.3) |
| 4 | 필수 | 원본 백업을 줄 단위로 지우면 안 됨 | 원본 불변·접근 제한, 공개용 요약 사본만 검사·정리, 복원은 원본 archive |
| 5 | 필수 | B4·B6 대기·실패 분기, 롤백 전 operation 종료, DB 재생성 기준 | 공통 작업 종료 절차 X(B3·B4·B5·B6), §6 원칙에 "복구 전 operation 종료 확인", B6 hook 실패·시간 초과 행, DB는 P5 백업 복원만(06-2 재생성 제외) |
| 6 | 권장 | 공개 상세에 본문 원문 없음 | 본문 무결성은 DB `md5(content_md)`, 공개 API는 slug·title, frontend는 제목 |
| 7 | 권장 | 추적 설정을 실제로 읽을 것 | P5 ⑤ `argocd-cm` 두 설정 기록(현재 없음/`argocd.argoproj.io/instance`), 그 키와 기본 키 모두 없음 검증 |
| 8 | 권장 | 복원 명령 입력·실패 처리 | `exec -i` 표준입력, postgres 사용자, `--single-transaction --exit-on-error`, stderr 파일·종료 코드, 실패 시 recovery 유지, `--clean` 한계 → D(S0) 확인 |

### 10-3. Codex 3차 반영표

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 카탈로그 D가 타입 수식자·함수/트리거/시퀀스 정의를 못 봄 | D를 `pg_dump --schema-only` 정규화 비교로 되돌림: `\restrict`·`\unrestrict` 줄만 제거(2026-12-16 확인: 원본 2회 다름, 정규화 2회 같음). B1 기대식을 줄·쉼표 기준으로 명시 |
| 2 | 필수 | Loki `|= "p4b"` 행 필터가 오류 행을 뺌 | 행 필터 없이 Alloy 라벨 `{namespace, app="migration", container="migrate"}`·시간 제한으로 전체 로그 저장 후 파드별로 판정 |
| 3 | 필수 | 대체 렌더링의 저장소별 리비전 미고정 | operation `syncResult.revisions` `[0]` infra·`[1]` infra-apps 기록, 차트·valuesObject는 `[0]`, 값 파일은 `[1]`, 렌더 결과 검증. B1 분기는 B1 리비전 쌍 |
| 4 | 필수 | B3 시간 초과에서 B5로 직행 불가 | B3 시간 초과 = 증거 보존 후 중단·재계획. B4 시간 초과 행에 계속 조건(failed + S1 + P3009 두 곳 + Job JSON) |
| 5 | 필수 | 복원 후 normal 커밋만으로 재개 안 됨 | 복원 ①~⑦: recovery 확인 → 복원 → v0.1.0 rollback PR → recovery 수동 Sync → autosync 복원 → 별도 normal 커밋 → hook·F (06-2 §5 순서) |
| 6 | 권장 | X를 상태에 따라, 관리자 Job 구분 | X: Running일 때만 Terminate, 있는 hook Job만 보존·삭제, 관리자 Job 제외, "Running·Pending 0"으로 확인. B5-6 관리자 Job 완료 대기·실패 정리 |
| 7 | 권장 | 추적 설정 기본값 표기 | P5 ⑤에 원시 값(추적 방식 미설정 → annotation, `instanceLabelKey` = `argocd.argoproj.io/instance` 설정됨)과 미설정 기본 키 분리 |
| 8 | 권장 | frontend 본문 렌더링 | P5 ③ 렌더링 확인 문구, F에 글 페이지 문구 포함 |
| 참고 | — | v0.1.6은 제안 | F6 사용자 결정으로 추가 |

### 10-4. Codex 4차 반영표

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | status Job의 정상 exit 1이 B5-6 "Failed면 중단"에 걸려 resolve에 못 감 | 관리자 Job `backoffLimit: 0`, status 정상 진단(exit 1 + 실패 이름 + resolve 안내)과 resolve 통과(exit 0·Complete·rolled_back)를 분리, §6 B5 행 같은 기준 |
| 참고 | — | 표기 `P5 ⑥`, `F1~F5` | `P5 ⑤`, `F1~F6` |

### 10-5. v0.6 변경 ([jblog-14], 2026-12-16)
- jblog 지적: Prisma Client는 `select` 없는 조회에서 모델의 스칼라 필드를 모두 SELECT한다 → R1 필드가 일반 필드면 **v0.1.3 backend가 실행 중일 때** contract(컬럼 삭제)가 그 조회를 깨뜨린다(가이드 §4 호환 규칙 위반).
- 본 경로에서는 B2가 v0.1.0으로 되돌린 뒤 B3~B6이 진행되므로 실행 중 backend는 v0.1.0(컬럼을 모름) → 영향 없음. 그러나 §6 분기(B2 hook 실패·기능 실패 → v0.1.3 복귀) 뒤에는 v0.1.3이 실행 중일 수 있다.
- 반영: R1 필드에 `@ignore`(생성 Client에서 제외, migration 대상은 그대로). migration SQL·순서·판정 기준은 바꾸지 않는다. T-M11②는 v0.1.0 기준이라 영향 없음. B1의 v0.1.3 기능 확인 F도 그대로.
- [jblog-14] 질문 2(R2 실패 시 전체 롤백): R0 3과 같다(컬럼 유지, steps 0). B3 (c)에서 클러스터로 다시 확인.
- Codex 6차(이 변경만) **승인**: Prisma 7.10.1 `@ignore`는 migration·CI(빈 DB deploy 2회)·generate와 충돌 없음, 판정 기준 변경 불필요. 권장 1(§6 B6 행 문구) 반영.

### 10-6. v0.7 변경 (시간 기준 T, 결정 37, 2026-12-17)
- 문제: B3-3·B4-3 "태그 후 15분"에 CI 시간(약 14분)이 들어가 hook 정지와 무관하게 초과된다(B3 실측 24분 27초, §9-3).
- 사용자 A안: 기준점을 deploy 커밋 이후로 옮긴다. 시간 증거를 보니 deploy 커밋 → sync 시작도 수 분 걸려(B1 4분 12초) 세 구간으로 나눴다: T1 CI 30분, T2 Sync 시작 10분, T3 operation 15분(§5 공통). 모두 관찰 제한이다. T1·T2 초과는 관찰을 계속하고 늦은 operation에 T3를 적용하며, 실제 중단은 사용자 확인 후 CI 정리·autosync 중지·실행 0 확인으로 한다. §6에 T1·T2 초과 행 추가, B5 전제에 리비전 = B4 deploy SHA 추가.
- B1 기록(§9-1)의 "infra-apps 커밋부터 sync 시작까지 약 15분" 정정(실제 4분 12초).
- B6-4(수동 Sync 후 15분)는 바꾸지 않는다.
- Codex 7차 **반려**(필수 1: T1·T2 초과 뒤 늦은 CI·autosync 실행 경로 누락 / 권장 3: T3는 관찰 제한, B5 진입 리비전 확인, 시간 값 통일·감시 주기는 상한 아님) → 모두 반영.
- Codex 8차 **승인**(새 필수 없음). 권장 2(§9-1 시간 구간 표기, §5 T3 문구) 반영.
