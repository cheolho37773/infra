# P4 jblog 온보딩 실행 계획 (v0.13, 2026-12-16) — **P4a 완료**: 1부(§10)·2부(§11)·S11 에이전트 연결(§12-4). 남은 것은 P4b(§7)

근거: docs/06 §2-3·§3-2·§4·§6 P4·§7(T-M·T-J)·§8·§10, [06-1](06-1-p3b-test-procedure.md) §3(P4 게이트)·§8(P3b 결과), docs/01 §9-4·§16, docs/04 §3-3, 차트 `charts/service`(main), `deploy-mono.yml`(jblog 고정 `4027e63`), jblog main `1c0b3b9`.
v0.1 → Codex 1차 **반려**(필수 12, 권장 2, 참고 1) → v0.2 반영(§9) → Codex 2차 **반려**(1차 해결 10·부분 5, 새 필수 5·권장 1. 2단계 승인 구조는 인정, 1부는 N1·N2 보완 필요) → v0.3 반영(§9-2) → Codex 3차 **반려**(N2·4·5·6 해결, N1·3 부분, 새 필수 N7·N8·N9) → v0.4 반영(§9-3) → Codex 4차 **반려**(N8·N9 해결, N7 부분 → 새 필수 N10, 권장 N11) → v0.5 반영(§9-4) → Codex 5차 **반려**(N11 해결, N10 부분 → 새 필수 N12) → v0.6 반영(§9-5) → Codex 6차 **1부 승인**(2부는 T-J1·4·5 세부 확정 후 재검수, 권장 N13 → 반영) → 1부 실행(§10) → v0.7: [jblog-10] 답변으로 T-J1·T-J4·T-J5 확정(§4-0·4-1·4-2·4-3) → Codex 7차 **2부 반려**(필수 6, 권장 2) → v0.8 반영(§9-6) → Codex 8차 **2부 반려**(7차 해결 6·부분 2, 새 필수 4·권장 1) → v0.9 반영(§9-7) → Codex 9차 **2부 반려**(8차 해결 4·부분 1, 새 필수 2) → v0.10 반영(§9-8) → Codex 10차 **2부 승인**(새 지적 없음) → 사용자 지시로 2부 실행(§11, v0.11). → S11 계획(§12, v0.12, Codex 4차 승인) → jblog 병합·에이전트 연결 확인 → **P4a 완료**(§12-4, v0.13).

관리자 명령은 모두 `kubectl --kubeconfig ~/.kube/u-server.yaml`(아래 `k`)로 실행한다.

## 0. 전제와 범위

- 클러스터에 **처음으로 jblog를 올린다.** 데이터는 **합성 데이터만**(U3). Cloudflare route·Security rule은 만들지 않는다(공개는 P6). Ingress는 생기지만 터널 route가 없어 외부에서 접근할 수 없다.
- 현재 infra-apps `apps/jblog/*.yaml` = 시험 값 `v0.0.10`(P3b). 차트는 `image`가 있으면 앱을 배포하므로 **`tenants/jblog`를 `mode: recovery`로 먼저 만든다**(D3).
  - recovery 렌더링(Codex 확인): backend·frontend Deployment `replicas: 0`, migration Job·Ingress 없음. **PostgreSQL과 log-proxy(1개)는 실행된다.** SealedSecret은 S5 뒤 4개(`jblog-db`·`jblog-s3`는 tenants, `jblog-app-env`·`jblog-frontend-env`는 차트).
  - `v0.1.0`이 infra-apps에 반영된 것을 확인한 뒤 `mode: normal`로 바꾼다 → v0.0.x 앱 파드는 한 번도 실행되지 않는다.
- infra-apps `main`은 PR + `values-check` 필수이고, values-check는 `infra` main에 `tenants/jblog/application.yaml`이 있어야 통과한다 → **infra 커밋(tenants) 먼저, infra-apps PR 다음.** 그 사이 **자식 Application `svc-jblog`만** ComparisonError(`app-secret.yaml` 없음, 렌더링 실패)다. 부모 `tenants`는 namespace·quota·PV·NetworkPolicy·RBAC·관리자 SealedSecret 2개·AppProject·Application을 실제로 만든다. 수용(수 분).
- **P4a / P4b 분리(D4).** P4a 완료는 **부분 완료**이고 docs/06 P4는 P4b까지 끝나야 완료다. P4 전체 완료가 P5(백업 단계 11) 착수 조건이다(docs/06 §6 순서 유지). §7.
- 실행은 **두 번에 나눠 승인**받는다.
  - **1부(S1~S8, S6′)**: 온보딩·첫 배포·T-M3·T-M4②. 이 문서로 Codex 승인 → 사용자 지시 → 실행.
  - **2부(S9~S11)**: 앱 시험·롤백 게이트·에이전트 연결. jblog 답변(S1)으로 T-J1·T-J4·T-J5 세부를 확정한 다음 버전을 **Codex 재검수 → 사용자 지시** 후 실행. 그 외 2부 시험은 이 문서에 판정 기준을 확정해 둔다.

## 1. 사용자 결정 (추천안)

| # | 질문 | 추천 | 이유 |
|---|---|---|---|
| D1 | GitHub OAuth App | **운영용을 지금 등록**(Homepage `https://jblog.jsnspace.com`, callback `https://jblog.jsnspace.com/api/auth/github/callback`). Client ID·Secret은 클립보드 → 스크립트 | backend는 `GITHUB_CLIENT_ID/SECRET`이 비면 기동 실패(`env.validation.ts`). 가짜 값이면 P6에서 재봉인 필요. 콜백은 공개 전이라 동작 안 하지만 P4 범위 밖(T-J11은 P6) |
| D2 | 앱 비밀값 원본 위치 | **관리자 맥 `~/.infra-secrets/jblog-app.env`**(관리자 생성·봉인) | jblog 저장소 `.env`는 개발 값. 운영 값을 섞지 않고 에이전트가 읽지 못하게 둠. 회전은 관리자(에이전트는 요청) |
| D3 | v0.0.10 배포 방지 | **recovery로 생성 → v0.1.0 반영 확인 → normal** | 보호 규칙을 끄지 않고 정상 PR 경로로 env·비밀값을 넣음. 대안(ruleset 일시 해제, 결정 A 방식)은 보호 규칙을 다시 끔 |
| D4 | 범위 분리 | **P4a(코드 변경 없음) / P4b(jblog 시험 릴리스 필요)**, P4b 완료 = P5 착수 조건 | T-M9②·T-M11②는 실패하는 migration·DB 변경을 담은 jblog 릴리스가 필요 |
| D5 | 태그를 만드는 쪽 | **관리자**(P3b와 같음), comms로 미리 알림 | 첫 배포는 통합 시험의 일부. 에이전트 연결(T-J8)은 2부 마지막 |
| D6 | T-M12 버전 | **`v0.1.2` 배포 → revert(값 v0.1.0) → 새 태그 `v0.1.1` → 반영 거부**. jblog 다음 실제 릴리스는 `v0.1.3`부터 | `현재 값(v0.1.0) < 시험 버전(v0.1.1) < 이력 최고(v0.1.2)`라서 "현재 값만 비교"하는 잘못된 구현이면 반영돼 버림 → 이력 기반 차단을 구별해 증명. 번호 2개 소모, v0.0.10으로 되돌리는 것보다 안전(같은 v0.1.x 이미지 유지) |

## 2. 사전 확인 (읽기만, 1부 실행 직전)

| # | 확인 | 기준 |
|---|---|---|
| E1 | 클러스터 | node Ready, `k top node` 기록(2026-12-16 3.5Gi/11Gi), 루트 `platform`·`tenants`·`svc-sample` Synced/Healthy |
| E2 | 디스크·Garage | `/srv/db` 9.8G(사용 65M), `/srv/media` 20G, 버킷 `sample-media`만 |
| E3 | jblog | main `1c0b3b9`, 태그 `v0.1.0`·`v0.1.1`·`v0.1.2`·`v0.0.11` 없음, ci.yml deploy가 `deploy-mono.yml@4027e63` |
| E4 | infra-apps | `apps/jblog/*.yaml` = v0.0.10, `app-secret.yaml` 없음 |
| E6 | ArgoCD 앱 syncPolicy | 2026-12-16 live: `platform` `{prune: true, selfHeal: true}`(**Git `root-app.yaml`은 prune false — 기존 불일치, 이번 범위에서 바꾸지 않고 보고** → 2026-12-16 결정 30으로 live를 `{prune: false, selfHeal: true}`로 정렬), `tenants` `{prune: false, selfHeal: true}`, `svc-sample` `{prune: true, selfHeal: true}`. autosync 중지·복원은 §5 "autosync 중지/복원"만 사용 |
| E5 | SealedSecret health (Codex 1차 #2) | **확인 완료(2026-12-16)**: ArgoCD v3.6.4 내장 `resource_customizations/bitnami.com/SealedSecret/health.lua`가 `status.observedGeneration ~= metadata.generation`이면 Progressing, `Synced=False`면 Degraded. 컨트롤러가 `observedGeneration`을 채움(svc-sample 2개 gen 1 = og 1). SealedSecret은 wave -3이라 같은 sync의 Deployment(wave 1·2)는 Healthy 뒤에 적용된다 → custom health 추가 불필요. 실제 동작은 T-J7에서 증거로 확인 |

## 3. 1부 절차

### S1. jblog에 확인 요청 (comms [A-10], 1부와 병행)
2부 세부(T-J1·T-J4·T-J5)를 확정하는 데 필요하다. 1부 실행은 기다리지 않는다. **답변 [jblog-10] 수신(2026-12-16) → §4-1~4-3 반영.**
1. **비공개 환경의 관리자 인증**: OAuth 콜백이 동작하지 않는다. backend는 JWT 서명뿐 아니라 DB `User` 존재·`tokenVersion`·`githubId`(= `ADMIN_GITHUB_ID`)·`sid`(RefreshToken.id, UUID)를 확인한다. 관리자가 할 수 있는 절차를 요청: 합성 관리자 `User`·`RefreshToken` 행 생성(필수 컬럼), `jb_at` 클레임(`sub`·`tv`·`sid`·`exp`)과 만료, 쿠키 이름·속성, CSRF 헤더 이름·값, 시험 후 폐기(행 삭제 또는 `tokenVersion` 증가). 토큰은 파일로만 다루고 출력하지 않는다.
2. 합성 데이터: 글 작성·수정은 **실제 앱 API 경로**로 한다. 초기 데이터가 필요하면 운영 이미지에서 실행 가능한 방법(seed 가능 여부).
3. frontend standalone `server.js`가 `HOSTNAME`으로 바인드하는지(k8s에서는 파드 이름) → 필요하면 frontend env `HOSTNAME=0.0.0.0`(1부 S5에 미리 넣을지 판단 근거).
4. migration: `node_modules/.bin/prisma migrate deploy`(작업 폴더 `/app/backend`), `prisma.config.ts`가 `DATABASE_URL`만 쓰는지, 성공 로그 형식.
5. T-J4: `req.ip`가 기록되는 지점(로그 필드 이름, 요청 ID로 연결 가능한지).
6. T-J5 분기별 재현 방법(쿼터 초과, S3 장애 → DB 미기록, S3 성공 → DB 실패 → 보상 삭제, 보상 삭제 실패·일반 삭제 실패 → 구조화 로그 `key`/`action`)과 고아 객체 정리 방법(J5 확정 내용).

### S2. 비밀값 준비 (관리자 맥, 새 스크립트 `bootstrap/onboard-secrets.sh`)
값은 화면·명령 인자·로그에 나오지 않게 한다. 스크립트는 실행 전에 사용자에게 보여 준다.
- `~/.infra-secrets/jblog.env`(600): `POSTGRES_PASSWORD`·`OWNER_PASSWORD`·`APP_PASSWORD`·`READ_PASSWORD` = `openssl rand -hex 16`(32자), `S3_RW_ACCESS_KEY_ID`·`S3_RW_SECRET_ACCESS_KEY`·`S3_RO_ACCESS_KEY_ID`·`S3_RO_SECRET_ACCESS_KEY`. 파일이 이미 있으면 중단.
- Garage(docs/04 §3-3, `k -n storage exec garage-0 -- /garage …`): `bucket create jblog-media` → `bucket set-quotas jblog-media --max-size 5GiB` → `key create jblog-media-rw`·`jblog-media-ro` → `bucket allow --read --write … --key jblog-media-rw`, `--read … --key jblog-media-ro`. 키 생성 출력은 파이프로 받아 `Key ID`·`Secret key`만 골라 파일에 쓴다(화면 출력 없음). 같은 이름 버킷·키가 있으면 중단.
- `~/.infra-secrets/jblog-app.env`(600, D2): `INTERNAL_API_KEY`·`JWT_ACCESS_SECRET`·`JWT_REFRESH_SECRET`·`REVALIDATE_SECRET` = `openssl rand -hex 32`(64자). `GITHUB_CLIENT_ID`·`GITHUB_CLIENT_SECRET`은 사용자가 클립보드에 복사 → `pbpaste`로 읽고 클립보드를 비움(각각 안내).
- 봉인: 모두 `kubeseal --raw --cert ../infra-apps/sealed-secrets-cert.pem --scope strict --namespace svc-jblog --name <이름>`, 값은 표준입력.

| Secret 이름 | 넣을 곳 | 키 (차트가 참조하는 이름) |
|---|---|---|
| `jblog-db` | `tenants/jblog/sealed-db.yaml` | `POSTGRES_PASSWORD`, `OWNER_PASSWORD`, `APP_PASSWORD`, `READ_PASSWORD` (`postgres.yaml`, `_helpers.tpl` svc.dbEnv) |
| `jblog-s3` | `tenants/jblog/sealed-s3.yaml` | `S3_RW_ACCESS_KEY_ID`, `S3_RW_SECRET_ACCESS_KEY`, `S3_RO_ACCESS_KEY_ID`, `S3_RO_SECRET_ACCESS_KEY` (`backend.yaml`) |
| `jblog-app-env` | infra-apps `app-secret.yaml` `appSecret.encryptedData` | `INTERNAL_API_KEY`, `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `GITHUB_CLIENT_ID`, `GITHUB_CLIENT_SECRET`, `REVALIDATE_SECRET` |
| `jblog-frontend-env` | 같은 파일 `frontendSecret.encryptedData` | `INTERNAL_API_KEY`, `JWT_ACCESS_SECRET`, `REVALIDATE_SECRET` (같은 원본을 이 이름으로 **따로** 봉인) |

- 검사(값 비출력): 파일별 키 개수·이름이 표와 일치, 암호문이 `Ag`로 시작, `gitleaks dir --redact`, 원본 값 노출 검사는 `grep -rqFf <(cut -d= -f2- 원본파일) <대상>` 형태로 **패턴을 파일로 넘기고 결과는 "있음/없음"만** 출력.

### S3. 서버 DB 폴더 (사용자 실행)
`! ssh -t u-server sudo install -d -m 2770 -o 999 -g 999 /srv/db/jblog` → `ssh u-server ls -ld /srv/db/jblog`가 sample과 같은 `drwxrws--- 999`인지 확인. PV `dbStorage: 5Gi`(로컬 PV는 용량을 강제하지 않음, §8 위험).

### S4. infra 커밋 ①: `tenants/jblog/` (mode recovery)
sample을 복사해 다음만 바꾼다.

| 파일 | 내용 |
|---|---|
| `namespace.yaml` | `svc-jblog`, 라벨 sample과 같음 |
| `quota.yaml` | `requests.memory 2Gi`, `limits.memory 3Gi`(docs/06 §8), 나머지 sample과 같음. LimitRange `max 1Gi` |
| `db-pv.yaml` | `db-jblog`, 5Gi, `/srv/db/jblog`, claimRef `svc-jblog/data-jblog-postgres-0` |
| `networkpolicy.yaml` | sample 7개 + docs/06 §3-2: `frontend-to-backend`(egress)·`backend-from-frontend`(ingress), `backend-to-frontend`(egress)·`frontend-from-backend`(ingress), 모두 component selector·TCP 8080 / `backend-internet`(egress `0.0.0.0/0` except `10.0.0.0/8`·`172.16.0.0/12`·`192.168.0.0/16`·`100.64.0.0/10`·`169.254.0.0/16`·`127.0.0.0/8`, TCP 443) |
| `rbac-agent.yaml` | `agent-jblog`, Role 동일 |
| `sealed-db.yaml`·`sealed-s3.yaml` | S2 |
| `appproject.yaml` | `svc-jblog`, 목록 동일 |
| `application.yaml` | `svc-jblog`, valueFiles `$apps/apps/jblog/{frontend,backend,app-secret}.yaml`, valuesObject 아래 |
| `storage.md` | 버킷 `jblog-media` 5GiB, 키 이름 2개, DB PV, 원본 파일 이름 2개 |

```yaml
valuesObject:
  platform:
    service: jblog
    mode: recovery            # S8에서 normal
    host: jblog.jsnspace.com
    dbStorage: 5Gi
    maxUploadMiB: 12          # 앱 한도 10MB + multipart 여유 (NGINX client-max-body-size)
    ingress: { backendPaths: [/api, /uploads] }
    frontend:
      repository: ghcr.io/cheolho37773/jblog-frontend
      ssr: true
      probePath: /healthz
    backend:
      repository: ghcr.io/cheolho37773/jblog-backend
      runtime: node
      probes: { live: /api/health/live, ready: /api/health }
      migration: { enabled: true, command: ["node_modules/.bin/prisma", "migrate", "deploy"] }
```
- 커밋 전: `helm template`(S5 값 파일 초안 + valuesObject) recovery·normal 두 가지 렌더링 확인 — recovery: Deployment 2개 replicas 0, Job·Ingress 없음, StatefulSet 1, log-proxy 1, SealedSecret 2(app-env·frontend-env) / normal: Job(hook, wave 0)·Ingress 경로 3개. tenants 매니페스트: cluster 범위(`namespace.yaml`·`db-pv.yaml`)만 `k apply --dry-run=server`, namespace 안 리소스는 `--dry-run=client`와 `yq` 구문 검사(namespace가 아직 없어 서버 dry-run 불가 — dry-run은 저장하지 않음). 서버 검증은 push 뒤 ArgoCD 적용 결과로 한다.
- push 뒤: `tenants` Synced/Healthy, `svc-jblog` ns·quota·LimitRange·PV(Available)·NetworkPolicy 12개·RBAC·SealedSecret 2개 → Secret 2개(`k -n svc-jblog get secret jblog-db -o json | jq '.data|keys'`, 값은 안 봄). `svc-jblog` Application = ComparisonError(예상).

### S5. infra-apps PR `change/jblog/onboarding`
- `backend.yaml`: `replicas: 1`, `size: s`, env(docs/06 §4): `NODE_ENV=production`, `API_PORT=8080`, `GITHUB_CALLBACK_URL=https://jblog.jsnspace.com/api/auth/github/callback`, `ADMIN_GITHUB_ID=<gh api users/cheolho37773 --jq .id, 공개 숫자>`, `MEDIA_STORAGE=s3`, `PUBLIC_UPLOAD_BASE_URL=/uploads`, `WEB_REVALIDATE_URL=http://jblog-frontend:8080/internal/revalidate`. `image`는 그대로(deploy-bot 소유).
- `frontend.yaml`: `replicas: 1`, `size: m`, env: `API_INTERNAL_URL=http://jblog-backend:8080`, `NEXT_PUBLIC_SITE_URL=https://jblog.jsnspace.com`, (S1-3 답이 왔으면 반영) `HOSTNAME=0.0.0.0`.
- `app-secret.yaml`: S2 결과.
- values-check 통과 → 관리자 merge → `svc-jblog` Synced/Healthy(recovery): `jblog-postgres-0` Running, PVC Bound(`db-jblog`), SealedSecret 4개 Healthy·Secret 4개, Deployment 2개 replicas 0, log-proxy 1, Job·Ingress 없음.
- DB 초기화 확인: `k -n svc-jblog exec jblog-postgres-0 -- psql -U postgres -d jblog -Atc "select rolname from pg_roles where rolname like 'jblog_%' order by 1"` → `jblog_app`, `jblog_owner`, `jblog_read`. DB owner = `jblog_owner`.

### S6. `v0.1.0` 태그 (관리자, `1c0b3b9`)
- 태그 push → 검사 8개 → deploy → 이미지 2개 빌드 → `deploy(jblog): v0.1.0`. Application은 recovery라 앱 파드 없음.
- 확인: infra-apps 두 파일 tag `v0.1.0`, digest = GHCR `v0.1.0` digest, env·size는 S5 그대로(deploy-bot은 `image`만 바꿈).

### S6′. 이월 게이트 T-M4② (`v0.0.11`, **S6 뒤**)
- 실행 직전: 대상 `d5375ae`가 `origin/dev`에 포함, `origin/main`에 미포함(`git merge-base --is-ancestor`) 재확인.
- 통과 = 검사 8개 success(ownership-check는 dev 포함이라 통과) **AND** deploy의 "태그 검사"(main 조상) 단계 failure **AND** 그 뒤 단계(이미지 조회·빌드·토큰·반영) 미실행 **AND** GHCR `v0.0.11` 없음 **AND** infra-apps HEAD 그대로. 버전 비교 단계까지 가서 스킵되면 불합격(최고가 v0.1.0이라 v0.0.11은 낮은 번호 → 조상 검사가 잘못돼도 값은 바뀌지 않음).

### S7. (예비) 1부 중간 점검
- svc-sample Synced/Healthy, 노드 메모리, quota 사용량 기록.

### S8. infra 커밋 ②: `mode: normal` (T-M3)
- 한 줄 변경 push → `tenants`가 Application 갱신 → 자동 sync: migration Job(wave 0) → backend(1) → frontend(2).
- 통과:
  - Job Complete, `_prisma_migrations`에 **6개** 모두 `finished_at` 있음·`rolled_back_at` 없음: `20261121000000_init`, `20261201000000_snake_case_names`, `20261208000000_category_is_active`, `20261209000000_site_menus`, `20261210000000_site_menu_home`, `20261213000000_not_null_constraint_names`(관리자 exec `psql -U postgres`로 조회).
  - backend·frontend Ready, restartCount 0, 파드 이미지 digest = infra-apps digest.
  - Ingress `jblog.jsnspace.com`: `/api`·`/uploads` → backend, `/` → frontend. NGINX 직접(`k -n ingress port-forward svc/nginx-ingress-controller 18080:80`, `curl -H 'Host: jblog.jsnspace.com'`) `/healthz` 200, `/api/health` 200.
  - `k top pod -n svc-jblog`, `k describe quota -n svc-jblog` 기록.
- 실패하면 §5 "S8 실패".

**1부 완료** = S4·S5·S6·S6′·S8 통과 + svc-sample 영향 없음.

## 4. 2부 절차

### 4-0. 공통 준비와 실행 순서
- 근거: [jblog-10](comms/jblog.md)(jblog `1c0b3b9` 파일:줄 인용), 차트, `platform/nginx-ingress/values.yaml`(real-ip `CF-Connecting-IP`, `set-real-ip-from 10.42.0.0/16`), `platform/netpol/platform-ingress.yaml`(`nginx-in`: ingress ns의 `app.kubernetes.io/name=cloudflared` 파드만 80).
- 접근: 관리자 맥 → `k -n ingress port-forward svc/nginx-ingress-controller 18080:80`, `curl -H 'Host: jblog.jsnspace.com' http://127.0.0.1:18080…`(아래 `J`). port-forward는 NetworkPolicy 대상이 아니고 NGINX가 보는 출발지는 `127.0.0.1`(신뢰 범위 밖)이다.
- 비밀 취급: 합성 세션 토큰·쿠키는 `$SCRATCH/p4/`(700, 파일 600)에만 두고 출력하지 않는다. 시험 스크립트는 `umask 077`, `set +x`(xtrace 금지), curl `-v`·`--trace` 금지, AWS CLI `--debug` 금지. curl은 `-D <헤더파일>`(응답 헤더 저장)·`-H @<파일>`(요청 헤더)로 쓴다(값을 명령 인자에 넣지 않음). 보고에는 상태 코드·일치 여부만 남긴다. 끝나면 `rm -P`.
- 실행 ID: `RUN=p4-<YYYYMMDDHHMM>`. 만든 리소스의 ID(합성 사용자 UUID, 미디어 ID·키, `login_audits` 행 ID, 임시 파드 이름, 시험 env 키)를 `$SCRATCH/p4/$RUN.ids`에 즉시 적고, **정리는 이 ID로만** 한다.
- **정리 규칙**: 실패 주입은 주입 전에 원상태를 기록한다. §4-5 표의 "정리 시점"대로 — **분기 직후**(권한·쿼터·트리거 등은 결과가 기대와 같든 다르든 바로 원복), **시험 끝**(임시 파드·시험 env), **2부 끝**(합성 세션·감사 행). 시험을 **오류·중단으로 끝낼 때는 표 전체**를 실행한다. 정리 확인 전에는 다음 시험·S11로 가지 않는다(Application이 Healthy여도). 복구가 막히면 미복구 항목을 기록하고 S11을 금지한다.
- 실행 순서: T-J2(S8 결과 판정) → T-J1 → T-J4 → T-J5 → T-J6 → T-J3 → T-J7 → T-M10 → S10(T-M12·T-M11①) → T-M9① → T-J1 정리 → S11. 각 시험 뒤 svc-jblog Synced/Healthy 확인, 다음 시험 전 이상 있으면 §5.

### 4-1. T-J1 읽기 전용 루트·캐시·revalidate·롤링
**합성 관리자 세션** ([jblog-10] 1번, 권장 방식: DB 행 2개 + 실제 refresh API, JWT를 직접 서명하지 않음)
0. 사전 확인: `SELECT count(*) FROM users WHERE github_id = 351264053` = 0. **0이 아니면 중단**(기존 관리자 행을 덮어쓰거나 재사용하지 않음).
1. 관리자 맥: 원문 `RT=$(openssl rand 32 | base64 | tr '+/' '-_' | tr -d '=')`을 `$SCRATCH/p4/rt`(600)에 저장, `sha256` hex(소문자)를 계산(해시는 원문 없이 쓸 수 없음).
2. `k -n svc-jblog exec -i jblog-postgres-0 -- psql -U postgres -d jblog -v ON_ERROR_STOP=1`에 **표준입력**으로 한 트랜잭션: `INSERT INTO users (id, github_id, github_login) VALUES (gen_random_uuid(), 351264053, 'synthetic-admin-'||<RUN>) RETURNING id`(UUID를 ids 파일에 기록), `INSERT INTO refresh_tokens (id, user_id, token_hash, expires_at) VALUES (gen_random_uuid(), <위 id>, '<hash>', now() + interval '1 day')`. (`id`는 Prisma 쪽 기본값이라 DB 기본값 없음 → `gen_random_uuid()`)
3. `POST /api/auth/refresh` + `Cookie: jb_rt=<원문>` + `X-Requested-With: jblog` → **204**, `Set-Cookie`의 `jb_at`·새 `jb_rt`를 파일로 저장. 이후 갱신은 **항상 새 `jb_rt`**(옛 것을 10초 넘어 재사용하면 탈취 판정 → 전 세션 폐기, [jblog-10] ⚠).
4. 확인: `GET /api/admin/posts`(관리자 목록) 200, CSRF 헤더 없는 `POST /api/admin/posts` → 403 `CSRF_REQUIRED`.
5′. **세션 갱신(공통, 모든 인증 요청 묶음 앞)**: `jb_at` 발급 후 10분이 지났으면(수명 15분, `auth-cookies.ts:11`) 최신 `jb_rt`로 `POST /api/auth/refresh` → 204 → 두 쿠키 파일 교체(발급 시각 기록). 401이 나오면 시험 판정 전에 갱신 후 1회 재시도하고, 그래도 401이면 중단·기록.

**글 흐름** (실제 API, 본문은 JSON 파일로)
5. `POST /api/admin/posts`(`title` "P4 합성 글 alpha-<시각>", `contentMd`, `tags: []`) → 201 → `POST /api/admin/posts/:id/publish {expectedVersion}` → 200.
6. **최초 발행 이벤트 완료 대기**: 5의 발행으로 생긴 `revalidate_events`(아래 식별 규칙, `reason='post_published'`(`admin-posts.service.ts:64,237`)) DONE 확인 후 시작. frontend 파드 UID·restartCount를 기록(이후 단계 판정은 이 값이 그대로일 때만 유효).
   - **이벤트 식별 규칙**: 발행 요청 **전**에 `SELECT coalesce(max(id),0) FROM revalidate_events`(상한 `E0`)를 저장 → 발행 후 `id > E0 AND tags @> ARRAY['post:<slug>']` 행. 수정 발행은 `reason='draft_published'`(`post-drafts.service.ts:29,105`). 30초 안에 그 ID의 `status='DONE'`을 관측하고 **관측 시각**을 기록(`processed_at`은 작업자 실행 시각이라 전송 완료 시각으로 쓰지 않음).
   - **backend 읽기 수 집계**: 시험 시작 시각 `T0`를 정하고 `k -n svc-jblog logs -l app.kubernetes.io/name=jblog,app.kubernetes.io/component=backend --since-time=<T0> -f`를 파일로 **연속 수집**. 각 단계는 단계 시작·끝 시각으로 구간을 나눠, 그 구간에 완료된 `GET /internal/posts/<slug>` 요청(`req.url` 정확히 일치, 응답 완료 줄)만 센다.
7. **캐시 적재 증명(alpha)**: `GET /blog/<slug>` 2회(각각 구간 분리) → 1회차 구간 읽기 ≥1(miss), **2회차 구간 0**(hit) → 둘 다 200·alpha 제목. `GET /api/search?q=alpha` → 200·결과에 글 포함(**T-J2 검색 = `pg_trgm` 경로 성공**).
8. **발행 글 수정 → revalidate(beta)**: `E0` 저장 → `PUT /api/admin/posts/:id/draft` 본문 `{title: "…beta…", contentMd, tags: [], expectedPostVersion: <직전 post.version>}` → 응답 `draft.draftId`·`draft.version` → `POST /api/admin/posts/:id/draft/publish {draftId, expectedVersion: draft.version}` → 200(post.version 기록). 판정: 이벤트 DONE(30초 안) **AND** 그 뒤 `GET /blog/<slug>` 2회 → 1회차 beta·읽기 ≥1(무효화돼 다시 읽음), 2회차 beta·읽기 0.
9. **롤링 중 발행(gamma, 유실 없음 판정)**: infra-apps PR로 frontend env `P4_TJ1_ROLL: <RUN>` 추가 → merge → 새 frontend 파드가 생기면(UID·생성 시각 기록) 곧바로 8과 같은 방법으로 gamma 발행. 판정: gamma 이벤트 DONE(attempts 기록, 실패 후 재시도로 DONE도 허용·기록) **AND** 롤링 완료 후 새 파드(UID·restartCount 고정)에서 `GET /blog/<slug>` 1회 = gamma(이 요청이 새 파드의 **gamma 캐시 적재 단계**: 구간 읽기 ≥1 = miss). 이벤트 관측 시각과 구·신 파드 Ready·종료 시각을 함께 기록. (replicas 1이라 공존은 수 초, 구 파드 캐시는 종료와 함께 사라짐 → 롤링 구간에서는 "유실·오류 없음"만 판정, 캐시 무효화는 10에서 새 파드로 증명)
10. **새 파드 캐시·revalidate(delta)**: 9의 새 파드 UID·restartCount 그대로 → `GET /blog/<slug>` 1회 = gamma·구간 읽기 0(hit) → 8의 방법으로 delta 발행 → DONE → miss(delta)→hit(delta) **AND** 파드 UID·restartCount 그대로.
   - 판정 무효 조건(통과 아님, 원인 기록 후 재시험): 단계 중 frontend 재시작·UID 변경, 예상 밖 이벤트(같은 태그의 다른 ID), 캐시 만료(3600초, `server.ts:22`) 경과, 2회차 hit를 보지 못함.
11. 통과 = 5~10 전부 + `GET /blog` 200 + backend·frontend 로그에 쓰기 오류(`EROFS`, `EACCES`, `read-only file system`) 0 + frontend restart 0.  원복: `P4_TJ1_ROLL` 제거 PR(롤링 1회 더, 정상).
12. **세션 정리**(2부 마지막, S11 전. 중단 시에는 §4-5): 세션 갱신(5′) → 같은 `jb_at`로 `GET /api/admin/posts` 200 → `POST /api/auth/logout?all=true` + 최신 `jb_rt` + CSRF → 204 → **같은 `jb_at`**로 401 **AND** `SELECT count(*) FROM refresh_tokens WHERE user_id=<UUID> AND revoked_at IS NULL` = 0 → `DELETE FROM users WHERE id=<UUID>`(refresh_tokens cascade, login_audits는 남음) → 토큰 파일 `rm -P`. 합성 글은 남긴다(P6 실데이터 전에 DB 재생성 여부를 P5·P6 계획에서 정함).

### 4-2. T-J4 실제 IP
[jblog-10] 5번: `req.ip` = XFF 가장 오른쪽(= NGINX가 붙인 `$remote_addr`), 접근 로그에는 없음. 관측 지점은 **`login_audits.ip_hash` = sha256(req.ip) hex**와 로그인 rate limit(IP당 60초 10회).
- 시험 요청: `GET /api/auth/github/callback?error=x` → 302 `/admin/login?error=failed`, `login_audits`에 `result='ERROR'` 행. 요청마다 고유 `User-Agent: <RUN>-tj4-<경우>-<n>`, 행은 `user_agent`로 찾아 **행 ID를 ids 파일에 기록**.

| 경우 | 출발 | 보내는 헤더 | 기대 `ip_hash` |
|---|---|---|---|
| a | 관리자 맥 port-forward(출발 `127.0.0.1`, 신뢰 밖) | `CF-Connecting-IP: 198.51.100.23`, `X-Forwarded-For: 203.0.113.9` | sha256(`127.0.0.1`) — 신뢰 밖 출발지의 두 헤더 모두 무시 |
| b | ingress ns 임시 파드 `p4-cf`(라벨 `app.kubernetes.io/name=cloudflared`만 복제, 10.42.x = 신뢰 범위, `curlimages/curl` 고정 태그, nonroot·읽기 전용, 시크릿·SA 토큰 없음) → `nginx-ingress-controller:80` | `CF-Connecting-IP: 198.51.100.23` | sha256(`198.51.100.23`) — Cloudflare 경로 재현 |
| c | b와 같음 | `CF-Connecting-IP: 198.51.100.23`, `X-Forwarded-For: 203.0.113.9` (앞부분 위조) | sha256(`198.51.100.23`) |
| d | b와 같음 | `CF-Connecting-IP: 198.51.100.24`로 60초 안에 11회 | 1~10회 302, **11회째 429** `TOO_MANY_REQUESTS` |
| e | d 직후 | `CF-Connecting-IP: 198.51.100.25` 1회 | 302(다른 IP는 제한 안 받음 = 클라이언트별) |

- 통과 = a~e 전부. b가 sha256(파드 IP)로 나오면 실패 → [jblog-10] ⚠대로 사용자 보고(플랫폼·앱 중 결정).
- `p4-cf`는 cloudflared 정책(egress 7844·NGINX 80)을 함께 받는다. 시험 직후 삭제·`k -n ingress get pod -l app.kubernetes.io/name=cloudflared`로 실제 cloudflared만 남았는지 확인. P6에서 Cloudflare 경유로 재확인(docs/06 T-J4).
- 시험 행은 ids 파일의 행 ID로만 `DELETE FROM login_audits WHERE id IN (…)`.

### 4-3. T-J5 업로드·미디어
도구: svc-jblog 임시 파드 `s3check`(라벨 `app.kubernetes.io/component=backend`, `app.kubernetes.io/name=s3check` → `backend-to-storage` 정책으로 Garage 3900 접근, Service에는 안 잡힘), `amazon/aws-cli` 고정 태그, env는 `jblog-s3` Secret에서(`secretKeyRef`, 출력 안 함), endpoint `http://garage.storage.svc.cluster.local:3900`, path-style. 객체 확인은 `s3api head-object`/`list-objects-v2`(키만). Garage 권한·쿼터 변경은 `garage` CLI(관리자 exec).

| # | 분기 | 방법 | 통과 기준 (HTTP · DB `media` 행 · 객체 · 로그) |
|---|---|---|---|
| 1 | 정상 업로드·조회 | 작은 PNG(관리자 생성) `POST /api/admin/media`(`file`, `kind=image`) | 201 `url=/uploads/<키>` · 행 1 · 객체 있음 · `GET /uploads/<키>` 200, `Cache-Control: public, max-age=31536000, immutable` |
| 2 | 파드 교체 후 조회 | backend 파드 삭제 → 새 파드 Ready | `GET /uploads/<키>` 200(같은 바이트 sha256) |
| 3 | 크기 초과 | 11MB 파일(NGINX 한도 12MiB 안) | 413 `MEDIA_TOO_LARGE` · 행 0 · 객체 수 그대로 |
| 4 | 쿼터 초과 | 크기 고정: 시험 PNG `Q`를 정상 쿼터에서 먼저 업로드 → `s3check`로 **저장 객체 크기 `N`**(head-object ContentLength) 기록 → 그 미디어 삭제(행·객체 0 확인) → 다른 업로드가 없는 상태에서 `bucket info`의 현재 사용량 `U`(바이트, 삭제 반영 확인) → `bucket set-quotas jblog-media --max-size <U + floor(N/2)>`(정수 바이트, `bucket info`로 반영 확인, RW 권한 정상 확인) → `Q` 다시 업로드 | 503 `MEDIA_STORAGE_UNAVAILABLE` · 행 0 · 객체 수 그대로 · error `"msg":"Failed to store media file"`+`key`·`errorName`·`httpStatus` · Garage 로그의 쿼터 거부 줄(근거) → **쿼터 5GiB 원복 확인 → 같은 `Q` 업로드 201**(쿼터 외 장애가 아님 확인, 그 미디어는 정리) |
| 5 | S3 장애 → DB 미기록 | `bucket deny --write jblog-media --key jblog-media-rw` → 업로드 | 4와 같은 기준 → `bucket allow --read --write` 원복·`bucket info`로 RW 확인 |
| 6 | S3 성공 → DB 실패 → 보상 삭제 | 관리자(postgres)로 함수 `p4_tj5_fail_fn()`(예외 발생)과 `media`의 BEFORE INSERT 트리거 `p4_tj5_fail` 생성 → 업로드 → **즉시** `DROP TRIGGER p4_tj5_fail ON public.media; DROP FUNCTION p4_tj5_fail_fn();` | 500 `INTERNAL_ERROR` · 행 0 · 객체 수 그대로(보상 삭제) · error `"msg":"Unhandled exception"`, `Orphaned` 경고 없음 → `pg_trigger`(tgrelid=`public.media`, tgname=`p4_tj5_fail`) 0행·`pg_proc`(proname=`p4_tj5_fail_fn`) 0행 → 정상 업로드·삭제 1회 재확인 |
| 7 | 보상 삭제도 실패 | 바깥에서 재현 불가(Garage는 쓰기·삭제 권한을 나누지 않음, [jblog-10] 6번) | **"보류 — 대체 검증 승인 필요"**. 근거: jblog `test/media-s3.int-spec.ts:223`(DeleteObject 403 모의 → warn `Orphaned media file`, `action: compensate`) |
| 8 | 일반 삭제 실패 → 고아 | 1의 미디어를 쓰지 않는 새 업로드 → `bucket deny --write` → `DELETE /api/admin/media/:id` | 204 · 행 삭제 · 객체 남음 · warn `"msg":"Orphaned media file: failed to delete stored file"`, `"action":"delete"`, `key` → 권한 원복 |
| 9 | 고아 정리(J5 수동 절차 리허설) | 8의 `key`: `SELECT 1 FROM media WHERE path='<key>'` 0행 확인 → `s3check`에서 RW 키로 `s3api delete-object` | 객체 없음. 버킷 전체 키 목록과 `media.path` 차집합 = 0(1의 객체만 남음) |
| 10 | 조회 장애 | `bucket deny --read jblog-media --key jblog-media-ro` → `GET /uploads/<1의 키>` | 503 `MEDIA_STORAGE_UNAVAILABLE` · error `"Failed to read media file"` → 원복. 없는 키 `GET /uploads/2026/12/<uuid>.webp` → 404 `MEDIA_NOT_FOUND` |
| 11 | 삭제 | 1의 미디어 `DELETE` | 204 · 행 0 · 객체 없음 |

- 4·5·6·8·10은 결과와 관계없이 원복을 바로 확인하고 다음으로 간다(§4-5). **T-J5 끝 검사**: `garage key info jblog-media-rw`(RW)·`-ro`(R), `bucket info jblog-media` 쿼터 5.0GiB, 트리거·함수 없음, 버킷 키 목록과 `media.path` 차집합 0, `s3check` 삭제.
- `s3check` env: `AWS_ACCESS_KEY_ID`·`AWS_SECRET_ACCESS_KEY` ← Secret `jblog-s3`의 `S3_RW_ACCESS_KEY_ID`·`S3_RW_SECRET_ACCESS_KEY`(`secretKeyRef`), `AWS_DEFAULT_REGION=garage`. 명령은 `aws --endpoint-url http://garage.storage.svc.cluster.local:3900 s3api …`(path-style 설정 파일은 `/tmp`).
- 로그는 `k -n svc-jblog logs -l app.kubernetes.io/component=backend --since=…`(시험 파드 제외, 셀렉터에 `app.kubernetes.io/name=jblog`)로 `msg`·`key`·`action`·`errorName`만 뽑는다.
- 7은 통과로 집계하지 않는다(§6 체크리스트, 사용자 승인 대상).

### 4-5. 정리 절차
정리 시점: **분기** = 그 분기 직후(결과와 무관), **시험** = 그 시험 끝, **2부** = 2부 마지막(S11 전), **중단** = 오류·중단으로 시험을 끝낼 때 표 전체.

| 대상 | 원상태(기준) | 정리 시점 | 정리·확인 |
|---|---|---|---|
| Garage 권한 | `jblog-media-rw` RW, `-ro` R (`tenants/jblog/storage.md`) | 분기(T-J5 5·8·10) | `bucket allow --read --write … --key jblog-media-rw`, `--read … --key jblog-media-ro` → `bucket info`의 키 표 |
| Garage 쿼터 | 5GiB | 분기(T-J5 4) | `bucket set-quotas jblog-media --max-size 5GiB` → `(5.0 GiB)` |
| DB 트리거·함수 | 없음 | 분기(T-J5 6) | DROP → `pg_trigger`·`pg_proc` 0행 |
| 고아 객체 | 버킷 키 = `media.path` | **T-J5 #9까지 유지**(#9가 정리 리허설), 중단 시 즉시 | `s3check`로 ids 파일의 키만 삭제 → 차집합 0 |
| 실행 ID의 미디어 | 없음(T-J5 #11이 마지막 정상 미디어 삭제) | 시험(T-J5 끝), 중단 | ids 파일의 미디어 ID: `DELETE /api/admin/media/:id`(세션이 없으면 `media` 행 삭제 + `s3check`로 객체 삭제) → 행·객체 0 |
| migration command | `["node_modules/.bin/prisma","migrate","deploy"]`(`tenants/jblog/application.yaml`) | 시험(T-M9 원복 ①), 중단 | Git·live `svc-jblog` valuesObject 일치 확인, 다음 hook 성공 |
| 시험 env | 없음 | 시험(T-J1 `P4_TJ1_ROLL`, T-M10 backend 키, T-M9 `P4_TM9_MARKER`), 중단 | infra-apps 값 파일·Application valuesObject에 없음, 롤링 완료 |
| 시험 비밀값 키 | 없음 | 시험(T-J7 원복), 중단 | `P4_ROTATION_TEST`가 `app-secret.yaml`·`jblog-app.env`·Secret에 없음 |
| PostgreSQL·autosync | sts replicas 1 Ready, 세 앱 autosync(E6) | 시험(T-J3), 중단 | `--replicas=1` Ready → §5 "autosync 복원" → syncPolicy가 복원 목표와 같음 |
| 임시 파드·ns | 없음 | 시험(T-J4 `p4-cf`, T-J5 `s3check`, T-J6 출발 파드·`nettest` ns), 중단 | 삭제 → ingress ns에 실제 cloudflared만, svc-jblog에 `app.kubernetes.io/name=jblog` 아닌 파드 없음, `nettest` ns 없음 |
| 합성 세션 | 없음 | **2부**(4-1-12), 중단 | 앱으로 가능하면 4-1-12. 불가하면 DB: `UPDATE users SET token_version=token_version+1 WHERE id=<UUID>; UPDATE refresh_tokens SET revoked_at=now() WHERE user_id=<UUID> AND revoked_at IS NULL;` → `DELETE FROM users WHERE id=<UUID>` → 토큰 파일 `rm -P` |
| 감사 행 | 없음 | 2부, 중단 | ids 파일의 `login_audits` 행만 삭제 |
| 앱 상태 | svc-jblog Synced/Healthy, 파드 정상 | 매 시험 끝 | 아니면 §5 |

### 4-4. 나머지 2부 시험 (판정 기준 확정, v0.6)

공통: 시험 파드는 `busybox:1.37`(nonroot 10001, 읽기 전용 루트, 메모리 32Mi) 1회용, 끝나면 삭제. 연결 판정은 `nc -z -w 5 <IP> <port>`(성공 = TCP 연결, HTTP 401·403·404도 연결 성공). 결과는 표(출발·대상·기대·실측)로 남긴다. **대조군이 실패하면 그 행은 판정 무효**(원인 확인 후 재시험, 통과로 집계 안 함).

### T-J6 NetworkPolicy
출발 파드는 svc-jblog에 **정책 selector와 같은 component 라벨, 다른 `app.kubernetes.io/name`(`nettest`)**으로 만든다 → 정책은 적용되고 Service에는 잡히지 않는다. 대상 대조군: 임시 namespace `nettest`(NetworkPolicy 없음 → 송수신 제한 없음, PSS 라벨 없음)에 리스너 파드 `target`(`busybox:1.37` 컨테이너 2개: `httpd -f -p 443`, `httpd -f -p 8080`, 443 수신을 위해 이 ns에서만 root 허용).

도구 확인(판정 전 필수): ① `target` 두 컨테이너 Running·로그에 오류 없음 ② `nettest` 안 출발 파드에서 `nc -z -w 5 <target> 443`·`8080` 성공(같은 이미지의 `nc -z` 지원 확인을 겸함). `nc`가 옵션 오류를 내면 `wget -T 5 -q -O /dev/null http://<IP>:<port>/`로 바꾸고 "연결 거부·시간 초과" = 실패, "HTTP 응답(404 포함)" = 성공으로 판정. **옵션 오류·리스너 미기동은 네트워크 차단과 구별해 판정 무효.**

| # | 출발 | 대상 | 기대 | 대조군(먼저 성공해야 판정 유효) |
|---|---|---|---|---|
| 1 | component=frontend | `jblog-backend` Service:8080 | 성공 | — |
| 2 | component=backend | `jblog-frontend` Service:8080 | 성공 | — |
| 3 | component=backend | `140.82.112.0/20` 대역의 `api.github.com` IP:443 | 성공 | — |
| 4 | component=frontend | 같은 GitHub IP:443 | **실패** | #3 성공 |
| 5 | component=migration | 같은 GitHub IP:443 | **실패** | #3 성공 |
| 6 | component=log-proxy | 같은 GitHub IP:443 | **실패** | #3 성공 |
| 7 | component=backend | `nettest/target` 파드 IP **:443** (10.42.x, 다른 ns) | **실패** | `nettest` 안 다른 파드 → 같은 IP:443 성공. backend의 유일한 443 허용(`backend-internet`)에서 사설 대역 `except`가 동작함을 증명(except가 빠진 정책이면 성공해 버림) |
| 7b | component=backend | 같은 target:8080 | **실패**(보조) | 같은 대조군 |
| 8 | component=backend | `10.43.0.1:443`, `192.168.64.2:6443` | **실패 기대, 실측 기록** | `nettest` → 두 주소 성공. 같은 노드 주소는 표준 NetworkPolicy가 보장하지 않는 영역이므로, 성공하면 숨기지 않고 **docs/06 차단 전제와 구현 차이**로 기록 → 별도 보완 또는 위험 수용 검수. (참고: 구축 때 API 서버 통신은 두 주소 모두 허용 규칙이 있어야 했음 — CLAUDE.md 함정 — 즉 k3s 정책 구현이 두 주소에 적용됨을 이미 관측) |
| 8b | component=backend | `192.168.x` 중 노드가 아닌 대상:443 | 실패 | 현재 443을 받는 비노드 192.168 대상이 없음 → **미실측, "보류 — 대체 검증 승인 필요"**. 대체안(사용자 승인 대상): 10.42.x:443(#7)으로 `except` 동작 실측 + 정책의 `192.168.0.0/16` except 정적 확인. 승인 전에는 T-J6를 통과로 집계하지 않음 |
| 9 | `nettest` 파드 | `jblog-frontend` 파드 IP:8080 (`/internal/revalidate` 경로 포함, 다른 ns) | **실패** | `nettest` → target 성공(출발 쪽 egress 제한 없음 증명) |
| 10 | component=frontend | `nettest/target`:8080 | **실패** | #7 대조군 |

- 정책 변경 직후가 아니라도 **매 시험은 새 연결**(nc 새 프로세스)로 한다. #4~#6은 DNS가 아닌 IP로 해 DNS 실패와 구분한다(#3과 같은 IP).
- 끝나면 시험 파드·`nettest` ns 삭제 확인.

### T-J3 DB 재시작 중 backend live/ready
- 관측: backend **파드에 직접** port-forward(`k -n svc-jblog port-forward pod/<backend 파드> 18081:8080`) → 1초 간격으로 `/api/health/live`·`/api/health` 상태 코드를 시각과 함께 기록.
- DB 중단: 짧은 재시작으로는 503을 못 볼 수 있으므로 **"autosync 중지"(§5)** → `k -n svc-jblog scale sts jblog-postgres --replicas=0` → 30초 이상 유지 → `--replicas=1` → Ready → "autosync 복원"(§5).
- 통과 = 중단 동안 live 200 연속 **AND** ready 503을 실제로 관측 **AND** 복구 후 ready 200 **AND** backend 파드 UID 동일·restartCount 증가 없음. 503을 못 보면 불합격(재시험).

### T-J2 migration Job 조건 (S8 결과로 판정)
- Job 파드 spec: `runAsUser 10001`, `readOnlyRootFilesystem: true`, 쓰기 볼륨은 `/tmp`만, env의 `PGUSER=jblog_owner`. 네트워크: Job 파드는 component=migration → T-J6 #5로 인터넷 차단 확인.
- DB: `pg_trgm` 확장 존재, backend 파드 env `PGUSER=jblog_app`. 검색 쿼리 성공은 T-J1에서(공개 검색 API 200).

### T-J7 비밀값 변경과 재시작 (공유 키는 건드리지 않음)
1. **frontend만**: `jblog-app.env`에 시험 키 `P4_ROTATION_TEST`(frontend 전용)를 추가 → `jblog-frontend-env`로 봉인해 `frontendSecret`에 추가하는 PR → merge. 통과 = SealedSecret generation 증가 → observedGeneration 일치·Synced True → Secret에 키 존재 → **frontend 파드 UID 변경·backend UID 유지** → 새 파드 env에 키 존재(값은 `sha256sum`을 원본과 비교, 출력은 일치 여부만).
2. **backend만**: 같은 방식으로 `appSecret`에 `P4_ROTATION_TEST` → backend만 재시작.
3. **손상 암호문**: frontendSecret의 `P4_ROTATION_TEST` 암호문을 다른 이름으로 봉인한 값(strict 불일치)으로 바꾸는 PR → 통과 = SealedSecret `Synced=False`(Degraded) → 같은 sync의 frontend Deployment **미적용**(파드 UID·ReplicaSet 그대로) → 기존 Secret 값 유지. 기록: generation·observedGeneration·condition·파드 UID.
4. 원복: 두 시험 키 제거 PR → 두 컴포넌트 재시작·Synced/Healthy. `jblog-app.env`에서도 시험 키 제거(원본과 서버 일치).

### T-M10 env만 바꾼 sync
- backend env에 `LOG_LEVEL` 등 무해한 키 1개 추가 PR → migration Job 로그 "No pending migrations"(S1-4 형식) → backend 롤링·Ready. 원복 PR도 같은 결과.

### S10. 롤백·버전 게이트 (D6)
1. `v0.1.2` 태그(`1c0b3b9`) → `deploy(jblog): v0.1.2` → 파드 v0.1.2(migration "No pending").
2. **T-M11①**(DB 변경 없는 revert): infra-apps에서 `deploy(jblog): v0.1.2` 커밋의 revert PR → merge → 파드 v0.1.0 digest로 롤링, `_prisma_migrations` 변화 없음.
3. **T-M12**: 새 태그 `v0.1.1`(`1c0b3b9`) → 검사 8개 → deploy → 이미지 빌드·push(새 태그) → **"역대 최고 버전(v0.1.2) 이하라서 반영하지 않음" 정상 종료**. 통과 = 그 로그 **AND** infra-apps HEAD가 revert 커밋 그대로 **AND** 두 파일 값 v0.1.0 **AND** 파드 UID 유지. (현재 값 v0.1.0 < v0.1.1이므로 현재 값만 비교하는 구현이었다면 반영됐을 것 → 이력 기반 차단 증명)
4. **재실행**: 같은 `v0.1.1` 실행을 전체 재실행 → 두 이미지 "빌드 생략" → 같은 반영 거부 → HEAD·값·파드 그대로. 06-1 §3 T-M12는 "revert 뒤 낮은 태그 실행"을 새 태그 실행(③)과 그 재실행(④)으로 나눠 기록한다("이미 끝난 낮은 태그 실행의 재실행"과 같은 경로: 이미지 존재 → 빌드 생략 → 버전 비교).

### T-M9① migration 실행 전 실패
- infra 커밋 하나로 Application valuesObject에 두 가지를 같이 넣는다: `platform.backend.migration.command` = `["sh","-c","echo 'P4 T-M9 의도된 실패' >&2; exit 1"]`, `backend.env.P4_TM9_MARKER: "1"`(Helm은 맵을 깊게 병합하므로 infra-apps env에 키 하나가 더해짐 → backend 롤링이 대기 상태가 됨). 커밋 전 `helm template`으로 두 변경이 함께 렌더링되는지 확인.
- 통과 = Job Failed(backoffLimit 1), `k logs job/jblog-migrate`에 시험 문구, sync 실패(Application operationState Failed), **backend·frontend 파드 UID·이미지·env 그대로**(marker 미적용).
- 원복 ①: `command`만 정상으로 되돌리고 marker는 유지 → 새 hook 성공(이전 실패 Job은 BeforeHookCreation으로 교체) → **backend 롤링, 새 파드 env에 marker 존재**(실패 hook이 롤링을 막았다가 풀렸음을 증명).
- 원복 ②: marker 제거 커밋 → backend 롤링 → 최종 Deployment가 시험 전 env와 같음.
- `sh` 존재 여부는 S8 뒤 `k exec`이 아니라 이미지 Dockerfile(베이스 이미지)로 확인. 없으면 `node -e "console.error('…');process.exit(1)"`.

### S11. 에이전트 연결 (T-J8)
- `bash bootstrap/renew-agent-kubeconfig.sh sample jblog` → `agent-jblog`: 자기 ns 조회·log-proxy 로그·`jblog_read` port-forward SELECT 성공, INSERT 거부, `svc-sample` 조회 거부. `jblog_read` 비밀번호 전달은 sample과 같은 방식(docs/01 §16 `~/.pgpass`).
- `agent/DEPLOY-GUIDE.md` 방식 2 반영(docs/06 §3-5), jblog `CLAUDE.md`·`.claude/settings.json` 병합안 → **별도 Codex 검수** 후.

### S12. 마무리
- 문서: docs/06 구축 기록·§6 P4a 부분 완료(P4 미완료), 이 문서 실행 결과, docs/01 §20, docs/README 결정 기록(D1~D6 → 결정 22~27), CLAUDE.md "현재 상태".
- comms: P4a 완료, 다음 실제 릴리스는 `v0.1.3`부터, P4b 요청(§7).

## 5. 중단 규칙과 복구

| 상황 | 조치 |
|---|---|
| S4 후 tenants 앱 OutOfSync·Degraded | 원인 확인. 되돌리려면 tenants 커밋 revert → `tenants`는 prune false라 svc-jblog 리소스·PV **수동 삭제**(docs/06 §10 ②③) |
| S5 후 postgres 기동 실패 | 로그 확인(PV 바인딩·폴더 권한). 앱이 아직 recovery(파드 0)이므로 경로 B ①·② 후 바로 DB 재생성 ⑤부터 가능 |
| S6 deploy 실패 | P3b와 같은 방법으로 원인 → `gh run rerun --failed` |
| S8 migration·기동 실패 | 아래 공통 중단 절차(경로 A, 막히면 B) → `_prisma_migrations`·부분 적용 상태 조회(실패 이력이 있으면 docs/06 §2-3 두 번째 행) → 앱 문제면 jblog 보고·새 버전, 플랫폼 문제면 수정 계획 |
| DB 재생성(합성 데이터 단계만) | 공통 중단 절차 경로 A ①~④ 또는 경로 B ①~⑥ → 이어서 ⑤ `k -n svc-jblog scale sts jblog-postgres --replicas=0` → 파드 삭제·로그의 정상 종료(`database system is shut down`) 확인 ⑥ 사용자: `! ssh -t u-server sudo find /srv/db/jblog -mindepth 1 -delete` ⑦ `--replicas=1` → 초기화 로그·역할 3개 확인(recovery 상태) ⑧ **아래 "autosync 복원"** ⑨ **서비스 복구 완료는 별도 `mode: normal` 커밋으로 S8 통과 기준(migration 6개·Ready)을 다시 만족할 때** |
| 비밀값 문제 | 원본 `.env` 수정 → 재봉인 → 커밋(값 비출력) |
| 시험이 플랫폼 결함을 찾음 | 그 자리에서 고치지 않고 기록 → 수정 계획 → Codex → 사용자 지시 |

**공통 중단 절차** (S8 실패·DB 재생성·2부 중 앱을 멈춰야 할 때)

공통 조건: **앱 파드 0 · migration 실행 없음 · DB 정상 종료를 확인하기 전에는 데이터를 지우지 않는다.**

경로 A — recovery sync가 가능한 경우(DB·SealedSecret 정상):
1. 진행 중 operation 확인: `k -n argocd get app svc-jblog -o jsonpath='{.status.operationState.phase}'`. `Running`이면 최대 15분 대기(migration Job `activeDeadlineSeconds: 600` + 여유). 넘으면 경로 B.
2. **`mode: recovery` 커밋** → 15분 안에 `svc-jblog` sync 완료 → backend·frontend 파드 0 확인. 끝나지 않으면(앞 wave의 PostgreSQL·SealedSecret이 Healthy가 안 돼 wave 1·2 축소에 도달하지 못하는 경우) 경로 B.
3. **autosync 중지**(아래).
4. migration 파드 없음 확인. 실패 Job이 남아 있으면 `k logs`·`describe`를 파일로 보존한 뒤 삭제.

경로 B — recovery sync가 막힌 경우(DB 기동 실패, 복호화 실패 등):
1. **autosync 중지**(아래).
2. 진행 중 operation 종료: 사용자 확인 후 ArgoCD UI(svc-jblog → **Terminate**) → `operationState.phase`가 Running이 아님을 확인.
3. migration Job이 실행 중이면 로그·describe 보존 → `k -n svc-jblog delete job jblog-migrate` → migration 파드 없음 확인.
4. `k -n svc-jblog scale deploy jblog-backend jblog-frontend --replicas=0` → 파드 0 확인.
5. Git도 같은 상태로 맞춤: `tenants/jblog/application.yaml`을 `mode: recovery`로 커밋(부모 autosync가 꺼져 있어 바로 적용되지 않음).
6. **live 자식 Application도 recovery로 맞춤**(autosync는 계속 끈 상태): `k -n argocd patch app svc-jblog --type json -p '[{"op":"replace","path":"/spec/sources/0/helm/valuesObject/platform/mode","value":"recovery"}]'` → `k -n argocd get app svc-jblog -o jsonpath='{.spec.sources[0].helm.valuesObject.platform.mode} {.spec.syncPolicy.automated}'`가 `recovery`이고 automated가 없음(빈 값) 확인.
7. 원인 복구(DB 재생성이면 위 표 "DB 재생성" 행의 ⑤부터) → ArgoCD UI에서 svc-jblog **Sync**(수동) → recovery 상태 Synced/Healthy, migration Job 없음, 앱 0 확인.
8. 아래 "autosync 복원".
9. 서비스 복구는 별도 `mode: normal` 커밋으로 S8 기준을 다시 통과할 때 완료.

**autosync 중지** (경로 A·B, T-J3 공통. ArgoCD UI의 토글은 쓰지 않는다 — v3.6.4 UI는 `automated.enabled: false`를 남겨 부모 sync로 지워지지 않을 수 있음)
1. 중지 전 저장(**결정 30 이후 루트 `platform`의 복원 목표는 항상 Git 값 `{prune: false, selfHeal: true}`** — 저장 값이 prune true면 Git 값으로 복원. 순서는 루트 → tenants → svc-jblog 그대로): `for a in platform tenants svc-jblog; do k -n argocd get app $a -o json | jq -c .spec.syncPolicy > $SCRATCH/syncpolicy-$a.json; done`. **복원 목표**는 저장 값이되, 저장 값에 `enabled: false`가 있거나 `automated`가 없으면(이미 꺼져 있던 앱) E6 값(루트)·Git 정의(부모·자식)를 복원 목표로 쓰고 기록한다.
2. 루트 → 부모 → 자식 순서로 `automated` 객체 제거: `k -n argocd patch app <앱> --type json -p '[{"op":"remove","path":"/spec/syncPolicy/automated"}]'`(`platform` → `tenants` → `svc-jblog`). 각 단계 뒤 `k -n argocd get app <앱> -o jsonpath='{.spec.syncPolicy.automated}'`가 빈 값인지 확인. (루트가 먼저 꺼져야 부모가 되살리지 않음)
3. 이미 UI 등으로 다른 방식으로 꺼진 앱이 있으면, 루트가 꺼진 상태에서 그 앱의 `automated`도 같은 방식으로 제거해 상태를 통일.

**autosync 복원**
- 전제: Git `tenants/jblog/application.yaml`과 live `svc-jblog`의 mode가 같음(위 jsonpath로 확인), **실행 중인 migration Job·파드 없음**(`k -n svc-jblog get job jblog-migrate -o jsonpath='{.status.active}'`가 비어 있고 migration 파드가 Running·Pending 아님. 정상 완료로 남은 Complete Job은 허용 — 차트는 `BeforeHookCreation`으로 다음 hook 때 교체), 의도한 파드 상태.
- 루트만 복원 목표로 복원(아래 명령은 저장 값이 목표일 때): `k -n argocd patch app platform --type merge -p "{\"spec\":{\"syncPolicy\":$(cat $SCRATCH/syncpolicy-platform.json)}}"` → 루트 sync가 `tenants` Application을 Git 정의(`automated: {prune: false, selfHeal: true}`)로 다시 적용 → `tenants` sync가 `svc-jblog`를 Git 정의(`automated: {prune: true, selfHeal: true}`, 같은 mode)로 다시 적용. (자식부터 켜지 않는다: Git과 다른 live spec으로 자동 sync가 돌 수 있음)
- 확인(각 10분 제한): 세 앱의 `.spec.syncPolicy`가 복원 목표와 같고(`enabled` 필드 없음) Synced/Healthy. 10분 안에 복원되지 않으면 자동 진행을 멈추고 원인 확인(수동 patch로 저장 값 복원은 사용자 확인 후).

수동 변경(T-J3, DB 재생성)은 반드시 세 단계 autosync를 끄고, 끝나면 "autosync 복원"으로 되돌린다.

## 6. 완료 체크리스트

**P4a**
- [x] 1부: S4·S5(역할 3개)·S6·S6′(T-M4②)·S8(T-M3, migration 6개)
- [x] 2부: T-J1~J7, T-M10, T-M11①, T-M12, T-M9① ✅ / T-J8 권한·`jblog_read`·가이드 병합·에이전트 연결 ✅(§12-4)
- [x] T-J6 #8b(192.168 비노드) 대체 검증 사용자 승인(결정 29, 2026-12-16) / #8 결과 기록 ✅(두 주소 차단 = 전제와 일치)
- [x] T-J5 #7(보상 삭제 실패) 대체 검증 사용자 승인(결정 28, 2026-12-16)
- [x] T-J5 분기 중 실환경 미재현은 "보류 — 대체 검증 승인 필요"(통과로 집계 안 함), 시험 중 바꾼 Garage 권한·쿼터·정책 원복 확인
- [x] svc-sample Synced/Healthy, 노드 메모리 기록, 시험 리소스(nettest ns, 시험 키, 합성 관리자 토큰) 정리
- [x] 문서·comms ([jblog-13] 수신, [A-14] P4a 완료 공지)

## 7. P4b (P4 완료 조건, P5 착수 전)

> **실행 계획은 [06-3](06-3-p4b-jblog-migration-drills.md)**(2026-12-16, Codex 5차 승인, 결정 31~36). 아래는 P4a 때의 초안이다.

| 시험 | 방법 (jblog 협조) |
|---|---|
| T-M11② 호환 가능한 DB 변경 후 revert | jblog 시험 릴리스 `v0.1.3`: expand-only migration(예: nullable 컬럼 추가, 앱 미사용) → 배포 → revert PR → 이전 backend(v0.1.0 이미지)가 새 DB에서 정상(ready 200, 공개 페이지·검색) |
| T-M9② SQL 실행 중 실패 → failed 이력 → 관리자 `migrate resolve` | jblog 시험 릴리스 `v0.1.4`: SQL 오류 migration → Job 실패·이전 버전 유지 → 관리자 `migrate status` → 일회성 Job(owner)으로 `prisma migrate resolve --rolled-back <이름>` → jblog가 고친 migration으로 `v0.1.5` → 성공 |

- P4b는 **별도 계획서 + Codex 검수 + 사용자 지시**. jblog에 시험 브랜치·릴리스 PR(사용자 merge)이 필요하다(dev → main).
- 대안(사용자 결정 대상, P4b 계획 때): T-M9②를 jblog main에 남기지 않고 관리자 리허설로 대체 — 상위 docs/06 §7 T-M9 기준 변경이므로 그때 승인.

## 8. 위험

| 위험 | 대응 |
|---|---|
| Next standalone `HOSTNAME` 바인드 → port-forward 접속 실패 | S1-3, `HOSTNAME=0.0.0.0` |
| DB loop 명목 용량 초과(PV 합계 15Gi vs 실제 9.8G) | 로컬 PV는 강제 안 함. 실사용 65M. `08-disk-check.sh` 경보 유지, 다음 서비스 전 확장 |
| quota(frontend surge 최대 requests 1552Mi < 2Gi) | S8·T-M10에서 실사용 기록, 롤링 멈추면 quota 조정 계획 |
| 비밀값 노출 | 파일·파이프로만, 출력·인자 금지, gitleaks `--redact`, 값 검사는 "있음/없음"만 |
| 태그 번호 소모 `v0.1.1`·`v0.1.2` | jblog 공지(다음 `v0.1.3`) |
| 노드 메모리(3.5Gi + jblog 평시 limits 1824Mi) | S8에서 기록 |
| 시험 파드 이미지 pull(busybox) | 버전 고정, 시험 후 삭제 |

## 9. Codex 1차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | strict 봉인 namespace·이름 | S2 표: `--namespace svc-jblog --name <이름>`, 키 이름 전부 |
| 2 | 필수 | SealedSecret health 보정 | E5: ArgoCD v3.6.4 내장 health가 observedGeneration 확인, 컨트롤러가 값 채움(실측). T-J7 ③에 손상 암호문 증거 |
| 3 | 필수 | T-M12가 이력 기반 차단을 구별 못 함 | D6·S10: 현재 v0.1.0 < 시험 v0.1.1 < 최고 v0.1.2 |
| 4 | 필수 | T-M4②는 v0.1.0 뒤 | S6′로 이동, dev/main 포함 재확인, 단계별 판정 |
| 5 | 필수 | T-J6 거짓 통과 | 라벨 복제 시험 파드, 제한 없는 `nettest` 대조군, IP 직접, 표 |
| 6 | 필수 | T-J5 분기·대체 승인 | S1-6, §6에서 미재현 = 보류(통과 아님), 원복 확인. 세부는 jblog 답변 반영 버전 |
| 7 | 필수 | 비공개 인증·데이터 | S1-1·2(User·RefreshToken·클레임·CSRF·폐기), 실제 API 경로, 2부 재검수 게이트 |
| 8 | 필수 | T-J3 직접 관측 | 파드 직접 port-forward, scale 0 ≥30초, 503 관측 필수, UID·restart |
| 9 | 필수 | T-M9① 로그 | `sh -c` 진단 문구 후 실패, 파드 UID·이미지·env 유지, 원복 후 새 hook |
| 10 | 필수 | recovery·DB 재생성 절차 | §5: 진행 중 sync 확인, 3단계 autosync, 정상 종료 후 정리 |
| 11 | 필수 | P4a ≠ P4 완료 | §0·§7: P4a 부분 완료, P4b = P4 완료 조건·P5 착수 전, 구체 방법 |
| 12 | 필수 | migration 6개 | S8: 이름 6개, `_prisma_migrations` 상태 |
| 13 | 권장 | 비밀값 검사·공유 키 | S2 `grep -qFf`·`--redact`, T-J7은 비공유 시험 키 |
| 14 | 권장 | kubeconfig·T-J4 관측 | 머리말 `k`, S1-5 |
| 15 | 참고 | log-proxy·SealedSecret 수 | §0 문구 |

## 9-2. Codex 2차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| N1 | 필수·1부 | DB 재생성 선행 조건·복구 완료 기준 | §5 **공통 중단 절차**(operation 확인·제한 시간 → recovery·앱 0 → 3단계 autosync → 실패 hook 보존·정리), DB 재생성 ⑤~⑨, 서비스 복구 = normal 전환 후 S8 기준 재통과 |
| N2 | 필수·1부 | 새 namespace 서버 dry-run 불가 | S4: cluster 범위만 서버 dry-run, 나머지 client·yq, 서버 검증은 push 뒤 |
| N3 | 필수·2부 | 사설 IP 443 미검증 | T-J6 #7: `nettest/target`이 443 수신, 제한 없는 대조군 후 backend 비교. #7b 8080 보조, #8b 192.168 비노드 대상 없음 기록 |
| N4 | 필수·2부 | 노드 주소 차단 단정 | #8: "실패 기대, 실측 기록", 성공 시 구현 차이로 기록·별도 검수 |
| N5 | 필수·2부 | T-M9① 원복 기대 | 원복 ①(command만, marker 유지 → 롤링) ②(marker 제거) |
| N6 | 권장·2부 | T-M12 재실행 | S10-4 같은 실행 재실행, 기록 구분 |

## 9-3. Codex 3차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| N7 | 필수·1부 | recovery sync가 막히면 중단 절차가 순환 | §5 경로 A(정상 recovery, 15분 제한)·경로 B(autosync 중지 → Terminate → Job 삭제 → 수동 축소 → Git 일치 → 복구 → 수동 sync 확인 → autosync), 공통 조건(앱 0·migration 없음·DB 종료 전 삭제 금지) |
| N8 | 필수·2부 | BusyBox `nc -lk` 불가 | `httpd -f -p 443/8080` 리스너, 도구 확인 단계, `nc -z` 미지원 시 `wget`, 도구 오류 = 판정 무효 |
| N9 | 필수·2부 | 192.168 비노드 실측 생략 | #8b "보류 — 대체 검증 승인 필요", 완료 체크리스트에 승인 항목 |

## 9-4. Codex 4차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| N10 | 필수 | 경로 B에서 Git recovery가 live 자식에 반영 안 됨 | B⑥ live `svc-jblog` mode patch·확인(automated 비어 있음), B⑦ 수동 Sync, "autosync 복원"(Git·live mode 일치 확인 → 루트만 켜서 부모가 자식을 Git 정의로 복원), DB 재생성 행·T-J3도 같은 절차 참조 |
| N11 | 권장 | 재검수 버전 표기 | "jblog 답변을 반영한 다음 버전"으로 통일 |

## 9-5. Codex 5차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| N12 | 필수 | autosync 중지 방식 미고정(UI는 `enabled: false` 잔존) | §5 "autosync 중지": 중지 전 syncPolicy 저장, 루트 → 부모 → 자식 순 JSON Patch `remove /spec/syncPolicy/automated`, 필드 부재 확인, UI 토글 금지·잔여 정규화. "autosync 복원": 루트만 저장 값으로 patch → 부모·자식 Git 정의 복원, 세 앱 정책이 저장 값과 같은지·10분 제한. E6에 live 정책 기록(루트 prune true ≠ Git false, 기존 불일치 보고) |
| N13 | 권장 | 이미 꺼진 상태 저장 시 복원 목표 | 중지 ①에 "복원 목표" 구분(저장 값에 `enabled: false`·automated 없음이면 E6·Git 정의), 확인은 복원 목표와 비교 |

## 10. 1부 실행 기록 (2026-12-16, 사용자 지시)

| 단계 | 결과 | 근거 |
|---|---|---|
| E1~E6 | ✅ | node Ready 3.5Gi/11Gi, 앱 전부 Synced/Healthy, Garage `sample-media`만, jblog main `1c0b3b9`·`d5375ae` dev에만 있음, infra-apps v0.0.10, syncPolicy E6과 같음 |
| S1 | 질문 [A-10] 전송(`eb0a54a`), jblog 상태 "진행 중" | 3번(HOSTNAME)은 관리자가 직접 확인: Next 16.4.6 standalone `server.js`가 `process.env.HOSTNAME \|\| '0.0.0.0'`로 바인드 → frontend env `HOSTNAME=0.0.0.0` |
| S2 | ✅ | `bootstrap/onboard-secrets.sh` 새로 작성. `jblog.env` 8키(DB 4, S3 4), Garage `jblog-media` 쿼터 5.0GiB·키 `jblog-media-rw`(RW)·`-ro`(R). `jblog-app.env` 6키(무작위 4, GitHub OAuth 2 — 사용자가 클립보드로 전달, ID 20자·Secret 40자). 봉인 4개(strict, svc-jblog), 평문 검사 "없음" |
| S3 | ✅ | `/srv/db/jblog` `drwxrws--- 999`(사용자 실행) |
| S4 | ✅ `ca10274` | 커밋 전 helm 렌더링(recovery: 앱 replicas 0·Job·Ingress 없음 / normal: Job·Ingress `/api`·`/uploads`·`/`), ns·PV 서버 dry-run, 나머지 client. push 뒤 `tenants` Synced/Healthy, NetworkPolicy 12·quota·LimitRange·RBAC·Secret 2·PV Available. `svc-jblog`는 처음 "project 없음"(AppProject 생성 순서, refresh 후 해소) → ComparisonError(app-secret.yaml 없음, 예상) |
| S5 | ✅ infra-apps PR #8 → `28387c1` | values-check pass, merge 후 svc-jblog Synced/Healthy(recovery): postgres·log-proxy Running, PVC Bound, Deployment 0/0, Job·Ingress 없음, SealedSecret 4개 gen=og=1 Synced, 역할 `jblog_app`·`jblog_owner`·`jblog_read`, DB owner `jblog_owner`. `ADMIN_GITHUB_ID`는 공개 숫자 ID |
| S6 | ✅ run 49669093335 | 검사 8개 통과 → deploy → `a8bd4ad deploy(jblog): v0.1.0`(backend `sha256:d9177aef…`, frontend `sha256:de1bd0fe…`, GHCR digest 일치), env·size 유지(deploy-bot은 image만), recovery라 파드 없음 |
| S6′ T-M4② | ✅ run 49671611507 attempt 2 | attempt 1: jblog `e2e` 시각 회귀(`/dev/markdown` 스크린샷) 실패로 deploy skipped → **판정 무효**(태그 검사 미도달). `--failed` 재실행에서 e2e 통과 → 검사 8개 success → deploy **"태그 검사(형식, main에 포함된 커밋인지)" failure**("main에 머지된 커밋에만 배포 태그를 달 수 있음"), 이후 단계 미실행, GHCR `v0.0.11` 없음, infra-apps HEAD `a8bd4ad` 그대로 |
| S7 | ✅ | svc-sample Synced/Healthy, 노드 3.6Gi, quota 272Mi/2Gi(recovery) |
| S8 T-M3 | ✅ `4091061` | live mode normal → sync Succeeded: Job `jblog-migrate` Complete(41초, "All migrations have been successfully applied."), `_prisma_migrations` 6개 모두 finished·rolled_back 없음, backend·frontend Ready·restart 0·이미지 digest = infra-apps, Ingress `/api`·`/uploads` → backend, `/` → frontend. NGINX 직접(Host 헤더) `/healthz`·`/api/health`·`/api/health/live`·`/` 200. 오류 로그 0, frontend 기동 로그 `Network: http://0.0.0.0:8080`. 사용량: backend 90Mi, frontend 54Mi, postgres 57Mi, quota requests 1040Mi/2Gi·limits 1824Mi/3Gi(§8 계산과 일치), 노드 3.9Gi/11Gi |

**1부 완료(2026-12-16).** 발견: ① Next standalone `HOSTNAME` 바인드 → frontend env `HOSTNAME=0.0.0.0`(docs/01 §20-2 #26) ② 루트 앱 live `prune: true` ≠ Git `false`(#27, 보고만) ③ jblog e2e 시각 회귀가 같은 코드에서 한 번 실패(재실행 통과) → jblog에 공지.

다음: [jblog-10] 답변으로 T-J1·T-J4·T-J5 세부를 확정한 v0.7 → Codex 재검수 → 사용자 지시 → 2부.

## 9-6. Codex 7차 반영표 (2부)

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 발행 글 수정 요청 불완전 | 4-1-8: PUT 본문 `{title, contentMd, tags, expectedPostVersion}`, `draft.draftId`·`draft.version`으로 발행, 다음 수정은 최신 post.version |
| 2 | 필수 | 롤링 시험 거짓 통과 | 4-1-7 backend 읽기 요청 수로 캐시 적재 증명, 8 `revalidate_events` DONE + 다시 읽음, 9 롤링 중은 "유실 없음"만, 10 새 파드(UID 고정)에서 캐시 적재 → 발행 → 무효화 증명. 증명 못 하면 판정 무효 |
| 3 | 필수 | 토큰 만료·로그아웃 검증 | 5′ 세션 갱신(10분), 12 같은 `jb_at`로 200 → logout → 401, 활성 refresh 0 |
| 4 | 필수 | 쿼터 시험 입력 | 4-3 #4: 같은 파일의 실제 저장 크기 N 측정 → 쿼터 U+N/2 → 재업로드 |
| 5 | 필수 | 트리거 확인·함수 정리 | #6: DROP TRIGGER·FUNCTION, `pg_trigger`·`pg_proc` 확인, 정상 업로드 재확인 |
| 6 | 필수 | 실패·중단 경로 원복 | 4-0 정리 우선 규칙, §4-5 정리 절차 표(전 대상), 정리 확인 전 진행 금지 |
| 7 | 권장 | 비밀 비출력 도구 고정 | 4-0: umask 077, xtrace·curl -v/--trace·AWS --debug 금지, `s3check` env 매핑 |
| 8 | 권장 | 정리 대상 ID 한정 | 4-0 실행 ID·ids 파일, 사용자 UUID·감사 행 ID로만 삭제, 기존 관리자 행 있으면 중단 |

## 9-7. Codex 8차 반영표 (2부)

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 이벤트 reason 오류·식별 기준 | 4-1-6 식별 규칙: 발행 전 `max(id)`=E0 → `id>E0`·태그 `post:<slug>`, 수정은 `draft_published`, DONE 관측 시각 별도 기록(`processed_at` 미사용) |
| 2 | 필수 | 로그 집계 구간 이동 | 4-1-6 `--since-time=T0 -f` 연속 수집, 단계별 시각 구간, `GET /internal/posts/<slug>` 완료 줄만. 최초 발행 DONE 후 시작, UID·restartCount 고정, 7·8·10 각각 miss→hit, 무효 조건 명시 |
| 3 | 필수 | 정리 시점 충돌 | 4-0 정리 규칙(분기·시험·2부·중단), 4-5 표에 "정리 시점" 열. 고아 객체는 #9까지, 합성 세션은 2부 끝 |
| 4 | 필수 | 중단 시 복구 누락 | 4-5에 migration command, PostgreSQL·autosync, 시험 env(T-M10 포함), 시험 출발 파드, 실행 ID 미디어 추가. 복구 막히면 S11 금지 |
| 5 | 권장 | 쿼터 계산 정밀도 | #4: 정수 바이트 `U + floor(N/2)`, 다른 업로드 없음·반영 확인, Garage 쿼터 거부 근거, 5GiB 복원 후 같은 Q 업로드 201 |

## 9-8. Codex 9차 반영표 (2부)

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 이미 적재한 gamma에 miss 요구 | 4-1-9의 롤링 후 첫 조회를 새 파드 gamma 적재(miss) 단계로, 10은 gamma hit → delta 발행·DONE → delta miss→hit |
| 2 | 필수 | autosync 복원 전제가 Complete Job과 충돌 | §5 "autosync 복원" 전제: 실행 중인 migration Job·파드 없음(`status.active` 비어 있음), Complete Job 허용 |

## 11. 2부 실행 기록 (2026-12-16, 사용자 지시, RUN `p4-202612161047`)

접근: 관리자 맥 → NGINX port-forward(Host 헤더). 세션 토큰은 scratchpad(700/600)에만, 보고에는 상태 코드·일치 여부만. 순서는 §4-0대로.

### T-J2 통과
- migration 파드: runAsUser 10001, readOnlyRootFilesystem true, 볼륨 /tmp(emptyDir)만, PGUSER=jblog_owner, runAsNonRoot·seccomp RuntimeDefault·drop ALL. backend PGUSER=jblog_app. pg_trgm 1.6. 검색 API 200(T-J1).
### T-J1 통과 (글 id 1, slug p4-alpha-104751)
- 세션: users 1행(58deb484…) + refresh_tokens 1행 → refresh 204, GET /api/admin/posts 200, CSRF 없는 POST 403 CSRF_REQUIRED
- alpha 발행: ev1 post_published DONE 1s. /blog/<slug> miss 읽기1 → hit 읽기0, 둘 다 200·alpha. search?q=alpha 200·포함
- beta(draft_published ev2 DONE 1s): 읽기1(beta) → 0(beta)
- 참고: ev3 schedule_due(10:48:55, 같은 태그) — 예약발행 작업(scheduled-publish.job.ts)이 publishedAt 구간을 훑어 만든 정상 이벤트. 판정 구간 밖(beta 판정 10:48:35 전 종료, gamma 10:50:05 시작)
- gamma: PR #9(P4_TJ1_ROLL) → 새 파드 56b2b 생성 10:50:03, 1초 뒤 발행 10:50:05, ev4 DONE 1s(attempts 0, 구 파드 수신). 새 파드 Ready 10:50:10, 구 파드 Killing 10:50:10. 새 파드 GET gamma 읽기1(miss) → 0(hit)
- delta(ev5 DONE 1s): 읽기1(delta) → 0. 파드 UID 475110ad 유지, rc 0
- /blog 200, EROFS·EACCES·read-only 0(backend·frontend), frontend restart 0
- 원복 PR #10 → 롤링, env에 P4_TJ1_ROLL 없음, Synced/Healthy
### T-J4 통과 (login_audits id 1~14, 2부 끝 삭제)
- a 맥 port-forward + CF 198.51.100.23 + XFF 203.0.113.9 → 302, ip_hash = sha256(127.0.0.1) 일치 (두 헤더 무시)
- b p4-cf(ingress ns, cloudflared 라벨) + CF .23 → 302, ip_hash = sha256(198.51.100.23) 일치
- c b + XFF 203.0.113.9 → sha256(198.51.100.23) 일치
- d CF .24 연속: 10회 302(행 id 4~13) → 11번째부터 429 TOO_MANY_REQUESTS. (스크립트 결함: 읽기 전용 루트에서 `-o /tmp/b` 실패로 회차마다 재요청 2회 → 요청 순서 기준 10회 302·11회째 429로 판정)
- e 직후 CF .25 → 302 (IP별 제한)
- p4-cf 삭제, ingress ns에 실제 cloudflared만
### T-J5 통과 10/11, #7 보류 (s3check: aws-cli 2.32.20 digest 고정, nonroot 10001, 읽기 전용)
- #1 64px PNG → 201 url /uploads/2026/12/1d43….webp, 행 1(3260 B), 객체 1, GET 200 + `public, max-age=31536000, immutable`
- #2 backend 파드 삭제 → 새 파드 Ready → GET 200, sha256 동일
- #3 11,177,548 B → 413 MEDIA_TOO_LARGE, 행 1→1, 객체 1→1
- #4 N=6968(저장 객체), U=3260 → 쿼터 6744 B → 503 MEDIA_STORAGE_UNAVAILABLE, 행·객체 그대로, error "Failed to store media file"(key, errorName AccessDenied, httpStatus 403) + "Unhandled exception"(Media storage is unavailable). Garage 로그 "Bucket size quota is reached, maximum … 6744. The bucket is already 3260 bytes". 5GiB 원복 확인 → 같은 Q 201(정리함)
- #5 rw 키 쓰기 거부 → 503 동일 기준, 행·객체 그대로 → RW 원복 확인
- #6 BEFORE INSERT 트리거 예외 → 500 INTERNAL_ERROR, 행 1→1, 객체 1→1(보상 삭제), "Unhandled exception"(P0001), Orphaned 경고 없음. 즉시 DROP → pg_trigger·pg_proc 0행. 재확인 업로드 201·삭제 204
- #7 보류 — 대체 검증 승인 필요 (jblog test/media-s3.int-spec.ts:223)
- #8 새 업로드 → 쓰기 거부 → DELETE 204, 행 0, 객체 남음, warn "Orphaned media file: failed to delete stored file" action delete key … → RW 원복
- #9 그 key의 media 행 0 확인 → RW 키로 delete-object → 버킷 키 = media.path (차집합 0)
- #10 ro 키 읽기 거부 → GET 503 MEDIA_STORAGE_UNAVAILABLE, error "Failed to read media file" → R 원복 → GET 200. 없는 키 → 404 MEDIA_NOT_FOUND
- #11 DELETE 204, 행 0, 객체 0
- 끝 점검: rw RW, ro R, 쿼터 5.0GiB, p4_ 트리거·함수 0, media 0행·객체 0, s3check 삭제, svc-jblog Synced/Healthy
- 실행 메모: #4 첫 시도에서 응답 JSON 경로(.media.id)를 잘못 읽어 head-object 404·DELETE 400(media id null) → DB에서 id를 찾아 같은 절차 재실행. 부작용 없음
### T-J6 통과 (#8b 보류) — busybox:1.37 digest 고정, nc -z -w 5
- 도구 확인: target(nettest ns, httpd 443·8080) Running, src→443·8080 성공, 닫힌 9999 실패(nc 판정 유효). GitHub IP 140.82.112.5(대조 src 성공)
| # | 출발 | 대상 | 기대 | 실측 |
|---|---|---|---|---|
| 1 | frontend | jblog-backend svc:8080 | 성공 | 성공 |
| 2 | backend | jblog-frontend svc:8080 | 성공 | 성공 |
| 3 | backend | 140.82.112.5:443 | 성공 | 성공 |
| 4 | frontend | 140.82.112.5:443 | 실패 | 실패 |
| 5 | migration | 140.82.112.5:443 | 실패 | 실패 |
| 6 | log-proxy | 140.82.112.5:443 | 실패 | 실패 |
| 7 | backend | nettest/target 10.42.0.87:443 (대조 src 성공) | 실패 | 실패 |
| 7b | backend | target:8080 | 실패 | 실패 |
| 8 | backend | 10.43.0.1:443, 192.168.64.2:6443 (대조 src 둘 다 성공) | 실패 | 실패 (차단 전제와 구현 일치) |
| 8b | backend | 비노드 192.168.x:443 | — | 보류 — 대체 검증 승인 필요 |
| 9 | nettest/src | jblog-frontend 파드 10.42.0.83:8080 (대조 src→target 성공) | 실패 | 실패 |
| 10 | frontend | target:8080 | 실패 | 실패 |
- 정리: nettest-* 파드·nettest ns 삭제, svc-jblog Synced/Healthy
### T-J3 통과
- autosync 중지(platform→tenants→svc-jblog, automated 제거·빈 값 확인). 저장 값: platform {prune:true,selfHeal:true}, tenants {prune:false,selfHeal:true}, svc-jblog {prune:true,selfHeal:true}
- backend 파드 jblog-backend-586c954c57-9vcfn 직접 port-forward, 표본 45개(약 1.3초 간격)
- scale 0 11:00:45 → 파드 삭제 11:00:47 → 35초 유지 → scale 1 11:01:22 → Ready 11:01:28
- live 200 45/45 연속. ready: 200×4 → 503×29(11:00:45~11:01:26) → 200×12
- backend UID 11a41efa… 동일, restartCount 0 유지
- autosync 복원: 루트만 저장 값으로 patch → 부모·자식 Git 정의로 복원, 세 앱 syncPolicy = 저장 값(enabled 필드 없음), Synced/Healthy
### T-J7 통과 (PR #11~#14)
- 1 frontend만(PR #11): jblog-frontend-env g1→2, og 2, Synced True, Secret에 키 있음 → frontend UID 471300a9→c0e15d99, backend 11a41efa 유지. 새 파드 env 해시 = 클러스터 Secret 값 해시(일치)
  - 편차: 계획은 "원본과 비교"였으나 `~/.infra-secrets` 내용 읽기 금지 규칙(자동 거부)으로 클러스터 Secret과 비교. 원본→봉인→Secret 경로는 SealedSecret Synced True로 확인
- 2 backend만(PR #12): jblog-app-env g2, og 2, Synced True → backend UID 11a41efa→7592c722, frontend c0e15d99 유지, env 해시 = Secret(일치)
- 3 손상 암호문(PR #13, jblog-app-env 이름으로 봉인한 값을 frontendSecret에): jblog-frontend-env g3 og3 Synced=False "no key could decrypt secret (P4_ROTATION_TEST)" → 앱 Degraded·sync 재시도(Running, "one or more synchronization tasks completed unsuccessfully") → jblog-frontend Deployment OutOfSync(미적용), 파드 UID c0e15d99·RS 6db97d6b7b 그대로, 기존 Secret 값 해시 동일
- 4 원복(PR #14): 두 키 제거 → 진행 중이던 재시도 operation이 새 리비전으로 성공(Synced/Healthy/Succeeded, 수동 Terminate 불필요) → 두 컴포넌트 재시작, RS 해시가 시험 전과 같은 586c954c57·86c99d5cd5로 복귀, 두 Secret에 키 없음, 4개 SealedSecret Synced True. jblog-app.env에서도 키 제거(키 6개)
### T-M10 통과 (PR #15·#16)
- backend env P4_TM10 추가 → migration 로그 "6 migrations found … No pending migrations to apply." → backend 롤링(UID 변경)·Ready, Synced/Healthy
- 원복 PR #16도 같은 결과("No pending" → backend 롤링, RS 해시 시험 전 `586c954c57`), env에 P4_TM10 없음
### S10
- ① v0.1.2 태그(1c0b3b9) run 49699837156 성공(9잡) → deploy-bot e97ff49 `deploy(jblog): v0.1.2` (backend da333ee1…, frontend 7795c1c3…, 새 빌드) → Synced, migration "No pending", 파드 v0.1.2 digest
- ② T-M11① 통과: revert PR #18(5912c3e) → 파드 v0.1.0 digest(d9177aef…, de1bd0fe…)로 롤링, migration "No pending", _prisma_migrations 6행·max(finished_at) 변화 없음
  - 실행 메모: 첫 revert PR #17은 브랜치 이름 `rollback/jblog/v0.1.2`가 values-check 규칙(change/<svc>/<설명>) 위반으로 실패 → 닫고 `change/jblog/rollback-v0.1.2`(#18)로 재제출. #17은 merge되지 않아 클러스터 변화 없음
- ③ T-M12 통과: v0.1.1 태그 run 49704263069
  - attempt 1: test 잡 실패(frontend `LoadMoreGrid.spec.tsx` "버튼이 남아 있으면 포커스는 버튼에 그대로 둔다" toHaveFocus, 2735 중 1개) → deploy skipped. 같은 커밋이 v0.1.0·v0.1.2에서 통과 → 간헐 실패로 판단, `gh run rerun --failed`(1부 S6 절차). jblog에 새 간헐 실패로 통보 예정
  - attempt 2: 9잡 성공. deploy: v0.1.1 두 이미지 새 빌드·push(backend 71609a8c…, frontend 852b05eb…) → "역대 최고 버전(v0.1.2) 이하라서 반영하지 않음" 정상 종료. infra-apps HEAD 5912c3e 그대로, 두 파일 v0.1.0, 파드 UID 유지
- ④ 재실행(attempt 3, 전체): backend·frontend "같은 커밋으로 이미 빌드됨 → 빌드 생략" → "역대 최고 버전(v0.1.2) 이하라서 반영하지 않음" → HEAD 5912c3e·값 v0.1.0·파드 UID 그대로
### T-M9① 통과 (infra 0ff1355 → f39b4da → a1ed29f)
- helm template 사전 확인: Job command 실패 명령 + backend env 기존 키 유지·P4_TM9_MARKER 추가. backend 이미지 node:24.22.3-alpine(sh 있음)
- 0ff1355: Job jblog-migrate backoffLimit 1, failed 2, BackoffLimitExceeded, 로그 "P4 T-M9 의도된 실패" → sync "waiting for completion of hook" 재시도 5회 → operationState Failed "one or more synchronization tasks completed unsuccessfully (retried 5 times)". backend·frontend 파드 UID·env 그대로(marker 미적용)
- 원복 ① f39b4da(command만 정상화): hook 성공(No pending) → backend 롤링(UID d35fd459→4f775a12), 새 파드 P4_TM9_MARKER=1 → Synced/Healthy/Succeeded
- 원복 ② a1ed29f(marker 제거): application.yaml = 4091061과 동일, backend 롤링, Deployment env = 시험 전

### T-J1 정리·T-J8(S11 일부)
- 4-1-12 세션 정리: refresh 204 → 관리자 목록 200 → `logout?all=true` 204 → 같은 `jb_at` 401, 활성 refresh 0 → users 행 삭제(refresh_tokens cascade) → 토큰 파일 `rm -P`. login_audits 시험 행 14개(id 1~14) 삭제. 합성 글 1개(id 1)는 남김
- §4-5 최종 점검: Garage rw RW·ro R·쿼터 5.0GiB·객체 0, p4_ 트리거·함수 0, media·users·refresh_tokens·login_audits 0, Git·Deployment에 `P4_` 키 없음, Secret 키 수 6·3(원본 6), nettest ns·p4-cf·s3check·nettest-* 없음, 세 앱 syncPolicy = E6, svc-jblog·svc-sample Synced/Healthy, postgres Ready, 노드 3.9Gi/11Gi, quota 1040Mi/2Gi
- `renew-agent-kubeconfig.sh sample jblog` → context agent-sample·agent-jblog(만료 2027-01-15). agent-jblog: 자기 ns 파드 조회·port-forward(`--subresource=portforward` yes) 허용, log-proxy 조회 svc-jblog 결과만(`X-Scope-OrgID: platform` + svc-sample 질의 0건, push·delete 403), postgres port-forward `accepting connections`. 거부: svc-sample 파드, Secret 목록, exec, 파드 삭제, ns 목록
- `jblog_read`(사용자가 `~/.pgpass`에 줄 추가, 값 비출력): agent-jblog port-forward로 `current_user` jblog_read, posts SELECT 성공 / INSERT·CREATE 거부(read-only transaction), `pg_authid` 거부, `pg_sleep(35)` statement timeout 중단. pg_hba: jblog_read는 127.0.0.1·::1(port-forward)만, 파드 대역은 reject
- 남은 것: DEPLOY-GUIDE 방식 2·jblog CLAUDE.md/settings 병합안(별도 Codex 검수)

### 2부 결과 요약
| 시험 | 결과 |
|---|---|
| T-J1·T-J2·T-J3·T-J4·T-J7·T-M10·T-M11①·T-M12(③④)·T-M9① | 통과 |
| T-J5 | 10/11 통과 + #7 대체 검증 승인(결정 28) |
| T-J6 | 11/12 통과 + #8b 대체 검증 승인(결정 29). #8 두 API 주소 모두 차단 = 차단 전제와 구현 일치 |
| T-J8 | 권한·`jblog_read` 통과. 가이드 병합·에이전트 연결은 §12-4에서 통과 |

발견·편차: ① T-J7 env 값 비교를 원본 대신 클러스터 Secret과 함(`~/.infra-secrets` 내용 읽기 금지, docs/01 §20-2 #28) ② jblog frontend 단위 시험 `LoadMoreGrid.spec.tsx` 포커스 검사가 같은 코드에서 1회 실패(재실행 통과) → jblog 통보 ③ infra-apps PR 브랜치는 롤백도 `change/<svc>/…`(첫 revert PR #17 values-check 실패, 클러스터 영향 없음) ④ 비밀값 변경 시 재시작은 차트 checksum 주석(C5)으로 이미 동작 — CLAUDE.md 함정 문구 갱신 ⑤ T-J7 손상 암호문 상태의 재시도 sync는 원복 커밋을 받아 스스로 성공(Terminate 불필요) ⑥ jblog 예약 발행 작업이 발행 직후 `schedule_due` 이벤트를 1회 더 만듦(정상 동작, 판정 구간 밖)

## 12. S11 계획: 가이드 방식 2 반영·jblog 설정 병합 (v0.12)

Codex 1차 **반려**(필수 5: deny 보호 범위 과장·훅/소유권 규칙 누락, 방식 2에 sample CI 복사·writer 단일화 누락, Prisma 일반화, probe·경로·업로드 고정 문구 충돌, gitleaks 순서 / 권장 3: SSR 통신 분리, frontendSecret 키 규칙, 첫 세션 확인 후 완료) → 반영 → 2차 **반려**(새 필수 1: jblog frontend replicas 1 운영 규칙) → 반영 → 3차 **승인** → 사용자 결정(서비스별 값을 가이드 본문에서 빼고 서비스 CLAUDE.md "플랫폼 값" 표로) → 4차 **승인**(권장 2: 템플릿 표 선택지 정리, 표 값과 가이드 차이는 정상 → 반영) → 사용자 지시로 진행.

근거: docs/06 §2-1·§2-2·§2-3·§3-5, 결정 23(앱 비밀값 원본 = 관리자), §11 2부 결과(HOSTNAME #26, C5 재시작, 손상 암호문, 롤백 브랜치 규칙, SQL 실패 복구), jblog `origin/dev` `90fa696`의 `CLAUDE.md`·`.claude/settings.json`·`AGENTS.md`.

### 12-1. 관리자 문서 (infra, 이번 변경)
`agent/DEPLOY-GUIDE.md`(초안은 작업 트리 diff):
| 위치 | 변경 |
|---|---|
| 머리말·§1 | 방식 1/2 정의, 방식 2 = 태그 하나 → 이미지 2개 → 커밋 1개 `deploy(<svc>): vX.Y.Z` |
| §2 | 관리자 요청에 probe·backend 경로 고정값, 관리자 보관 비밀값(jblog), SQL 중 실패 복구 추가 |
| §3-2 | probe 경로 고정값(live/ready 분리), backend 추가 경로(`/uploads`), SSR 통신·`frontendSecret`, **Next standalone `HOSTNAME=0.0.0.0`**(#26) |
| §3-3 | 방식 2 호출부(`deploy-mono.yml@SHA`, `needs`, `with`)도 deploy job → 수정 금지 |
| §3-4·3-5 | 비밀값 대상(appSecret/frontendSecret), backend 인터넷 예외(jblog 443), 업로드 한도 = 서비스별 고정값(최대 95MB, jblog 12MiB) |
| §4 | "방식 2 차이": 함께 배포, 커밋 1개·두 파일 확인, 두 컴포넌트 롤아웃 확인, **태그 하나씩**(취소된 실행은 보고만), 호환성(이전 backend↔새 DB, 이전 frontend↔새 backend, 깨지는 변경은 두 릴리스). 기존 "각자 저장소·각자 태그"는 방식 1로 한정 |
| §5 | SQL 실행 중 실패(failed 이력, `P3009`) → 새 태그로 안 풀림 → 보고·관리자 복구(docs/06 §2-3), Prisma 이력 테이블 |
| §6 | 바꿀 수 있는 키에 `frontendSecret.encryptedData`. **관리자 보관 서비스는 봉인하지 않고 comms 요청**(결정 23). frontend 봉인 `--name <svc>-frontend-env`, 공유 키는 이름별 각각 봉인·한 PR. **"반영 안 됨" 문구를 "바뀐 컴포넌트만 자동 재시작"으로 정정**(C5, T-J7). 손상 암호문 → 기존 유지, 10분 내 재시작 없으면 보고 |
| §7 | 방식 2 롤백 = `deploy(<svc>)` 커밋 revert 하나, 브랜치 `change/<svc>/rollback-vX.Y.Z`(아니면 values-check 실패) |
| §9 | 행 추가: failed 이력 migration, SSR Ready 실패(HOSTNAME), 비밀값 PR 후 재시작 없음, 간헐 테스트 실패(재실행은 사용자 지시) |

`agent/CLAUDE.service.md`: **플랫폼 값 표**(빈 기본값) 추가, 배포 7단계에 방식 2 커밋 제목, 앱 비밀값은 표의 "비밀값 원본" 참조. 가이드 본문의 서비스별 예외(jblog)는 모두 "플랫폼 값" 참조로 바꿈 → 새 서비스는 표만 채우고 가이드는 고치지 않음.
- sample은 표가 없으면 기본값이 적용된다(가이드 머리말). sample 저장소 CLAUDE.md에 표를 넣는 것은 선택(다음 sample 작업 때). `agent/claude-settings.json`: 변경 없음(1_infra 새 최상위 경로 없음).

### 12-2. jblog 설정 병합 (jblog 저장소 — jblog가 자기 절차로 적용, 관리자는 요청·확인만)
현황: jblog `CLAUDE.md` "배포·플랫폼"에 템플릿 금지 규칙·가이드 연결·comms·태그 규칙이 **이미 반영**(J9). `settings.json`은 템플릿 deny를 모두 포함하되 3개가 다르다. jblog는 소유권 훅(`scripts/hooks/check-ownership.py`, 규칙 `scripts/ownership/roles.json`)을 쓰며, 훅은 Write/Edit만 검사하고 Bash 변경은 막지 못한다(훅 주석). 오케스트레이터 범위는 `**`.

**보호 범위의 전제(결정 11)**: 에이전트는 격리 없이 실행되며, deny·훅·CLAUDE.md는 **실수 방지 장치이지 보안 경계가 아니다**. 아래 deny는 "도구(Edit/Write)로 설정 파일을 직접 고치는 실수"만 막는다(Bash로 고치는 것·훅·소유권 규칙 변경은 막지 못함). Claude Code는 설정·permissions·hooks를 실행 중에도 다시 읽으므로 settings 파일 편집은 **즉시** 자기 권한 해제가 될 수 있다 → 그 경로만 deny로 막고, 나머지는 규칙 문구 + 개발자 Merge 검토 + 관리자 확인으로 다룬다.

| 템플릿 deny | jblog 현재 | 이유(jblog 절차) | 추천 |
|---|---|---|---|
| `Edit(./.claude/**)` | 없음 | 소유권 훅용 `.claude/.current-role`을 매 작업 기록, `agents/`·`skills/`를 문서 PR로 수정 | **좁혀서 추가**: `Edit(./.claude/settings.json)`, `Edit(./.claude/settings.local.json)`. `.current-role` 쓰기는 계속 허용. 이후 settings 변경은 개발자가 직접 |
| `Edit(./CLAUDE.md)` | 없음 | 문서 작업 PR로 규칙 갱신(개발자 Merge = G4) | **현행 유지**. 단 CLAUDE.md에 "배포·플랫폼 절 삭제·완화 금지" 규칙 추가(아래 3). 새 세션·하위 세션이 수정본을 읽을 수 있으므로 "다음 세션부터"라는 보장은 두지 않음 |
| `Edit(~/.claude/**)` | `Edit(~/.claude/settings.json)`, `Edit(~/.claude/settings.local.json)` | 사용자 수준 메모리 등 쓰기 허용 | **현행 유지**(사용자 설정 파일은 막혀 있음) |

jblog `CLAUDE.md` "배포·플랫폼" 절에 **플랫폼 값 표**(템플릿 `CLAUDE.service.md`와 같은 항목) 추가 — 가이드는 서비스별 값을 이 표로만 참조한다(v0.12-r: 가이드 본문에서 jblog 예외 제거):

| 항목 | jblog 값 (근거) |
|---|---|
| 배포 방식 | 방식 2 — 태그 하나로 backend·frontend, 커밋 `deploy(jblog): vX.Y.Z` (docs/06 §2-2) |
| 상태 확인 경로 | backend live `/api/health/live`·ready `/api/health`, frontend `/healthz` (`tenants/jblog/application.yaml`) |
| backend로 가는 경로 | `/api`, `/uploads` |
| 업로드 한도 | NGINX 12MiB, 앱 파일 10MB(`MEDIA_TOO_LARGE`) |
| 비밀값 원본 | 관리자(인프라 결정 23) — 봉인하지 않고 comms로 키 이름·용도·대상 컴포넌트만 요청 |
| replicas 고정 | frontend `replicas: 1`(Next 캐시가 파드별, docs/06 §3-1) |
| 인터넷 (backend) | 공인 IP TCP 443 허용(사설 대역 제외) |
| SSR·내부 통신 | SSR, frontend ↔ backend 8080 양방향, frontend 비밀값 `jblog-frontend-env` |
| migration | Prisma `migrate deploy`, 이력 `_prisma_migrations` |

그 밖의 추가 문구(제안):
1. 배포 태그는 하나씩(가이드 §4 "방식 2 차이")
2. **관리자 요청 없이 하지 않는 변경**: "배포·플랫폼" 절·플랫폼 값 표의 삭제·완화, `.claude/settings.json`의 deny·hooks, 소유권 훅 구현(`scripts/hooks/check-ownership.py`)·규칙(`scripts/ownership/roles.json`)을 이 금지 규칙을 우회·약화하는 방향으로 바꾸는 것, `ci.yml`의 deploy job(호출부 SHA·`needs`·입력 포함). 이 파일들이 바뀌는 PR은 개발자에게 명시하고, 플랫폼 관련이면 comms로 관리자에게 알린다
3. 운영 DB 읽기는 `jblog_read`(가이드 §8). 실데이터 반입 후에는 조회 결과를 comms·이슈·로그에 옮기지 않는다
`AGENTS.md`(Codex 검수 지침): 변경 없음. 단 jblog Codex 검수 대상에 위 2의 파일 변경 여부 확인을 넣도록 요청(선택).

### 12-3. 절차
1. 이 계획 + 12-1 diff Codex 검수 → 사용자 지시
2. infra: 변경 검토 → `git add` → **`gitleaks git --staged` 통과** → 커밋(agent/ 2파일 + 이 문서) → push
3. comms [A-13] 요청: 12-2 표·문구(사용자 결정 반영본). jblog가 자기 절차(브랜치 → Codex → 개발자 Merge)로 `dev`에 반영
4. 관리자 확인: jblog `dev`의 settings deny 2개 추가·플랫폼 값 표·CLAUDE.md 문구 1~3, infra-apps `apps/jblog/frontend.yaml` `replicas: 1`, 기존 금지 규칙·deny 삭제 없음(템플릿 deny 대비 `comm` 비교)
5. jblog 에이전트 연결 확인(조회만, 배포 없음, jblog 세션에서 1회): 새 세션에서 `auth whoami`가 `agent-jblog`, `get pods`, 로그 조회 성공, `Edit(./.claude/settings.json)` 시도가 deny로 거부되는지(파일은 바뀌지 않음) → comms 보고. 권한 우회 시험·관리자 자격 증명 접근 시험은 하지 않음
6. 4·5 확인 후 §6 체크리스트 T-J8·문서 완료 → **P4a 완료**

### 12-4. 결과 (2026-12-16, **P4a 완료**)
| 단계 | 결과 |
|---|---|
| 2 | infra `850799f`(agent/ 2파일 + 이 문서, Codex 4차 승인) |
| 3 | comms [A-13] → [jblog-12]: jblog 브랜치 `chore/CHORE-198-agent-link`(head `5be4fb9`, jblog Codex r1 지적 없음, CI 필수 8개 통과) → 개발자 Merge PR #199 → `dev` `1163536` |
| 4 | 관리자 확인 ✅: `dev`의 `CLAUDE.md`·`.claude/settings.json`·`AGENTS.md`가 검수 head와 같음(diff 없음). 플랫폼 값 표 9항목이 [A-13] 값과 같음, 문구 1~3 있음, `AGENTS.md` 검수 9번 "플랫폼 보호 파일". deny는 Merge 전후 비교에서 `Edit(./.claude/settings.json)`·`Edit(./.claude/settings.local.json)` 2개만 추가(allow·hooks 변경 없음). 템플릿 대비 없는 deny는 `Edit(./.claude/**)`·`Edit(./CLAUDE.md)`·`Edit(~/.claude/**)` 3개로 12-2 사용자 결정과 같음. infra-apps `apps/jblog/frontend.yaml` `replicas: 1` |
| 5 | [jblog-13] ✅(새 세션, 조회만): `auth whoami` = `system:serviceaccount:svc-jblog:agent-jblog`, `get pods` 4개 Running·migrate Completed(관리자 조회와 일치), 가이드 §8 로그 조회 1회 성공(내용 미기재), `.claude/settings.json` Edit 시도 deny 거부·파일 불변. 권한 우회 시험 없음 |
| 6 | §6 체크리스트 완료 → **P4a 완료**. P4 전체 완료는 P4b(T-M9②·T-M11②, 별도 계획·Codex 검수) 후. jblog 다음 실제 릴리스 `v0.1.3`부터 |
