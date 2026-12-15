# P4 jblog 온보딩 실행 계획 (v0.6, 2026-12-16) — **1부 실행 완료(§10)**, 2부는 jblog 답변([jblog-10]) 반영 후 재검수

근거: docs/06 §2-3·§3-2·§4·§6 P4·§7(T-M·T-J)·§8·§10, [06-1](06-1-p3b-test-procedure.md) §3(P4 게이트)·§8(P3b 결과), docs/01 §9-4·§16, docs/04 §3-3, 차트 `charts/service`(main), `deploy-mono.yml`(jblog 고정 `4027e63`), jblog main `1c0b3b9`.
v0.1 → Codex 1차 **반려**(필수 12, 권장 2, 참고 1) → v0.2 반영(§9) → Codex 2차 **반려**(1차 해결 10·부분 5, 새 필수 5·권장 1. 2단계 승인 구조는 인정, 1부는 N1·N2 보완 필요) → v0.3 반영(§9-2) → Codex 3차 **반려**(N2·4·5·6 해결, N1·3 부분, 새 필수 N7·N8·N9) → v0.4 반영(§9-3) → Codex 4차 **반려**(N8·N9 해결, N7 부분 → 새 필수 N10, 권장 N11) → v0.5 반영(§9-4) → Codex 5차 **반려**(N11 해결, N10 부분 → 새 필수 N12) → v0.6 반영(§9-5) → Codex 6차 **1부 승인**(2부는 T-J1·4·5 세부 확정 후 재검수, 권장 N13 → 반영).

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
| E6 | ArgoCD 앱 syncPolicy | 2026-12-16 live: `platform` `{prune: true, selfHeal: true}`(**Git `root-app.yaml`은 prune false — 기존 불일치, 이번 범위에서 바꾸지 않고 보고**), `tenants` `{prune: false, selfHeal: true}`, `svc-sample` `{prune: true, selfHeal: true}`. autosync 중지·복원은 §5 "autosync 중지/복원"만 사용 |
| E5 | SealedSecret health (Codex 1차 #2) | **확인 완료(2026-12-16)**: ArgoCD v3.6.4 내장 `resource_customizations/bitnami.com/SealedSecret/health.lua`가 `status.observedGeneration ~= metadata.generation`이면 Progressing, `Synced=False`면 Degraded. 컨트롤러가 `observedGeneration`을 채움(svc-sample 2개 gen 1 = og 1). SealedSecret은 wave -3이라 같은 sync의 Deployment(wave 1·2)는 Healthy 뒤에 적용된다 → custom health 추가 불필요. 실제 동작은 T-J7에서 증거로 확인 |

## 3. 1부 절차

### S1. jblog에 확인 요청 (comms [A-10], 1부와 병행)
2부 세부(T-J1·T-J4·T-J5)를 확정하는 데 필요하다. 1부 실행은 기다리지 않는다.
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

## 4. 2부 절차 (판정 기준 확정분. T-J1·T-J4·T-J5는 jblog 답변을 반영한 다음 버전에서 확정)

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
1. 중지 전 저장: `for a in platform tenants svc-jblog; do k -n argocd get app $a -o json | jq -c .spec.syncPolicy > $SCRATCH/syncpolicy-$a.json; done`. **복원 목표**는 저장 값이되, 저장 값에 `enabled: false`가 있거나 `automated`가 없으면(이미 꺼져 있던 앱) E6 값(루트)·Git 정의(부모·자식)를 복원 목표로 쓰고 기록한다.
2. 루트 → 부모 → 자식 순서로 `automated` 객체 제거: `k -n argocd patch app <앱> --type json -p '[{"op":"remove","path":"/spec/syncPolicy/automated"}]'`(`platform` → `tenants` → `svc-jblog`). 각 단계 뒤 `k -n argocd get app <앱> -o jsonpath='{.spec.syncPolicy.automated}'`가 빈 값인지 확인. (루트가 먼저 꺼져야 부모가 되살리지 않음)
3. 이미 UI 등으로 다른 방식으로 꺼진 앱이 있으면, 루트가 꺼진 상태에서 그 앱의 `automated`도 같은 방식으로 제거해 상태를 통일.

**autosync 복원**
- 전제: Git `tenants/jblog/application.yaml`과 live `svc-jblog`의 mode가 같음(위 jsonpath로 확인), migration Job 없음, 의도한 파드 상태.
- 루트만 복원 목표로 복원(아래 명령은 저장 값이 목표일 때): `k -n argocd patch app platform --type merge -p "{\"spec\":{\"syncPolicy\":$(cat $SCRATCH/syncpolicy-platform.json)}}"` → 루트 sync가 `tenants` Application을 Git 정의(`automated: {prune: false, selfHeal: true}`)로 다시 적용 → `tenants` sync가 `svc-jblog`를 Git 정의(`automated: {prune: true, selfHeal: true}`, 같은 mode)로 다시 적용. (자식부터 켜지 않는다: Git과 다른 live spec으로 자동 sync가 돌 수 있음)
- 확인(각 10분 제한): 세 앱의 `.spec.syncPolicy`가 복원 목표와 같고(`enabled` 필드 없음) Synced/Healthy. 10분 안에 복원되지 않으면 자동 진행을 멈추고 원인 확인(수동 patch로 저장 값 복원은 사용자 확인 후).

수동 변경(T-J3, DB 재생성)은 반드시 세 단계 autosync를 끄고, 끝나면 "autosync 복원"으로 되돌린다.

## 6. 완료 체크리스트

**P4a**
- [ ] 1부: S4·S5(역할 3개)·S6·S6′(T-M4②)·S8(T-M3, migration 6개)
- [ ] 2부: T-J1~J7, T-M10, T-M11①, T-M12, T-M9①, T-J8
- [ ] T-J6 #8b(192.168 비노드) 대체 검증 사용자 승인 또는 실측, #8 결과(차단/구현 차이) 기록
- [ ] T-J5 분기 중 실환경 미재현은 "보류 — 대체 검증 승인 필요"(통과로 집계 안 함), 시험 중 바꾼 Garage 권한·쿼터·정책 원복 확인
- [ ] svc-sample Synced/Healthy, 노드 메모리 기록, 시험 리소스(nettest ns, 시험 키, 합성 관리자 토큰) 정리
- [ ] 문서·comms

## 7. P4b (P4 완료 조건, P5 착수 전)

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
