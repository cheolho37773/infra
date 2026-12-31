# P7c space-hub 데모 서비스 계획 (v0.3, 2026-12-30): **계획 승인**(Codex 3차), **D1~D5 추천안 확정·비공개 구축 지시**(결정 63). **2026-12-31 19:48 외부 공개**(결정 64, `v0.2.0`). 남은 것: 1주 관찰

근거: 결정 62, comms space-hub [space-hub-12]~[space-hub-14]·[A-16], space-hub `docs/features/B9/01_design.md` v0.2(사용자 승인)·`docs/contracts/B9-demo-api.md`(`dev` `26da695`), [06-7](06-7-p7-space-hub-onboarding.md)(온보딩 절차 원본), [05](05-stage6-public-exposure.md), [06-6](06-6-p6-jblog-public.md) P6-3~P6-5.

관리자 명령은 `kubectl --kubeconfig ~/.kube/u-server.yaml`(아래 `k`). (사) = 사용자, (C) = Claude, (s) = space-hub 에이전트.

| 버전 | 내용 |
|---|---|
| v0.1 | 초안 → Codex 1차 **반려**(필수 4, 권장 3) |
| v0.2 | 1차 반영(§9) + 데모 DB 디스크 분리(D5, 사용자 질문에서 나온 보완) → Codex 2차 **반려**(필수 1, 권장 2) |
| v0.3 | 2차 반영(§9-2) → Codex 3차 **승인**(새 지적 없음) |

## 0. 범위

- **하는 것**: 로그인 없는 체험판 `space-hub-demo`를 별도 namespace·DB로 만들고 `https://space-hub-demo.jsnspace.com`으로 공개한다. 데이터는 모두 합성이고 매시 정각에 샘플로 되돌린다.
- **하지 않는 것**: 실서비스 공개(P7b). `svc-space-hub`(`v0.1.0`)는 비공개로 그대로 두고 새로 배포하지 않는다.
- **승인 지점은 두 번**: ① 구축 지시(S1~S8, 비공개 상태까지) ② 공개 지시(S9). ①은 ②를 포함하지 않는다.
- **시작 조건**: P7a 마무리(12-31 03:00 예약 백업에 space-hub 포함 확인).

| 항목 | 값 |
|---|---|
| 서비스 이름·namespace | `space-hub-demo`, `svc-space-hub-demo` |
| DB 서버 | `space-hub-demo-postgres`, PV `/srv/db-demo/space-hub-demo`(D5: 별도 3GB 디스크) |
| DB·역할 이름 | `space_hub`, `space_hub_owner`·`space_hub_app`(실서비스와 같음. migration이 역할 이름을 직접 씀) |
| 이미지 | `space-hub-backend`·`space-hub-frontend`(실서비스와 같은 이미지) |
| 첫 버전 | `v0.2.0` |
| S3·백업·인터넷 | 없음 |

## 1. 확인한 사실

1. 보고와 코드가 일치한다. `demo-migrate`·`demo-reset`은 `APP_PROFILE`이 `demo`가 아니면 DB에 접속하지 않고 3으로 끝난다(`job-runtime.ts` `ownerDatabaseConfig`). 새 migration 없음, `dev` CI 통과.
2. **DB 서버는 서비스마다 별도 컨테이너이고 계정·데이터도 섞이지 않는다. 다만 DB 파일은 모두 같은 디스크 공간 `/srv/db`(9.8GB, 현재 3%)에 있다.** 익명 방문자가 데모 DB를 키워 이 공간이 가득 차면 jblog DB도 쓰기를 못 한다. PV 크기 표시는 실제 한도가 아니다. → **D5: 데모만 별도 디스크를 쓴다.**
   - 초기화가 지우지 않고 늘어날 수 있는 표는 `auth_browser_contexts`(20분 뒤 만료, backend가 1분마다 100행 삭제)와 `auth_throttles`다.
   - `auth_throttles`는 `RETENTION_CLEANUP_ENABLED=true`일 때만 정기 삭제된다(만료 24시간 뒤, 시간당 500행). 기본값은 꺼짐이고, 다른 삭제 경로인 로그인·가입 API는 데모에서 막혀 있다. → **데모는 `true`로 고정한다.**
3. ArgoCD 3.6.4는 마지막 실행이 실패한 CronJob을 Degraded로 본다(`resource_customizations/batch/CronJob/health.lua`). 따라서 초기화가 실패하면 기존 "상태 이상" 메일이 온다.
   - 한 번도 성공한 적이 없으면 Healthy로 표시되어 메일이 오지 않는다 → S7에서 첫 성공을 직접 확인한다.
   - 메일은 같은 리비전에서 한 번만 온다(`oncePer`).
   - 실패 뒤 고친 버전을 배포해도 다음 정각에 성공할 때까지 Degraded라서 배포 완료 메일이 늦어진다.
4. 배포 순서(sync-wave)에서 앞 단계가 Degraded면 뒤 단계가 막힌다 → CronJob은 **마지막 wave**에 둔다.
5. `deploy-mono`의 동시 실행 그룹은 `deploy-<service>`다. 두 서비스가 같은 이미지를 쓰면 그룹이 달라 동시에 빌드해 같은 태그를 덮어쓸 수 있다 → 그룹을 이미지 이름 기준으로 바꾼다.
6. 노드 메모리 예약 4046Mi(35%). 데모가 592Mi를 더해 약 40%가 된다.

## 2. 사용자 결정 (2026-12-30, 결정 63: 모두 추천안)

| # | 결정할 것 | 추천 | 이유 | 다른 선택 |
|---|---|---|---|---|
| D1 | space-hub 에이전트에게 데모 공간 읽기 권한 | **기존 `agent-space-hub` 계정에 데모 공간 읽기를 추가** | 합성 데이터뿐이고 로그를 직접 봐야 고칠 수 있다. 토큰을 새로 발급하지 않는다 | 권한 없음(로그를 관리자가 전달) |
| D2 | 외부 감시(UptimeRobot) | **2개 추가**(`/`, `/api/health/ready`, 5분) | jblog와 같은 방식. 데모가 죽은 것을 방문자보다 먼저 안다 | 추가 안 함 |
| D3 | backend 크기 | **`s`(예약 256Mi, 한도 512Mi)** | 사진 변환이 없다. 실서비스 최대 관측이 143Mi | `m`(512/768Mi) |
| D4 | 방문자 안내 | **앱의 안내 띠로 충분**(실제 개인정보 입력 금지, 매시 초기화) | 가입·이메일 수집이 없다. IP가 든 접속 로그는 jblog와 같은 조건으로 남는다 | 별도 안내 페이지를 만든 뒤 공개 |
| D5 | 데모 DB의 디스크 | **별도 3GB 고정 크기 디스크 `/srv/db-demo`** | 데모가 가득 차도 데모만 멈추고 jblog·실서비스 DB는 영향이 없다. `/`에 204GB가 남아 있다. 사용자가 명령 1개를 실행한다 | 지금처럼 `/srv/db`에 두고 80% 알림에 의존 |

## 3. 바꿀 것

### 3-1. 차트 `charts/service` (기본값이면 기존 서비스 결과가 그대로)

| 값 | 기본 | 동작 |
|---|---|---|
| `platform.db.name` | `""` | 비면 지금처럼 서비스 이름에서 만든다. 값이 있으면 `svc.db`가 그 이름을 쓴다(DB·역할·pg_hba·접속 주소 전부). 형식 `^([a-z][a-z0-9_]{0,40})?$` |
| `platform.backend.jobEnv` | `{}` | migration Job과 CronJob에 넣는 일반 값. 키 형식은 기존 `envKey`(DB·S3 이름 금지). **비밀값 금지** |
| `platform.backend.cron` | `{ enabled: false, schedule: "", command: [] }` | `true`이고 image가 있고 `mode: normal`이면 CronJob `<svc>-cron` 1개 |

CronJob 규격:
- `schedule`은 값에서, `timeZone: Asia/Seoul`, `concurrencyPolicy: Forbid`, `startingDeadlineSeconds: 600`, 성공 1개·실패 2개 보관.
- `backoffLimit: 1`, `activeDeadlineSeconds: 300`(재시도 포함 전체 시간. 앱은 1회 2분 이상을 요구), `restartPolicy: Never`.
- 이미지 = backend와 같은 digest, 접속 = owner, env = DB 값 + `jobEnv`, 보안 설정·`/tmp`·크기 `s`는 migration과 같음.
- `wait-db` initContainer를 둔다(최대 60초, 넘으면 실패). 새 파드의 NetworkPolicy가 적용되기 전 짧은 접속 실패를 흡수한다.
- 라벨 `app.kubernetes.io/component: cron`(migration과 구분), sync-wave `3`, `enableServiceLinks: false`.

`values.schema.json`: 위 3개를 **선택 항목**으로 추가한다. `cron.enabled: true`인데 `schedule`이 빈 문자열이거나 `command`가 빈 배열이면 템플릿이 `fail`로 렌더링을 거부한다(schema의 `required`는 빈 값을 거르지 못한다).

### 3-2. `deploy-mono.yml`

- 입력 `image-name`(선택, 기본 `''`). 비면 `service`를 쓴다. 형식 검사는 `service`와 같다.
- 이미지 주소만 `image-name`으로 만들고, infra-apps 경로·커밋 제목·버전 비교는 계속 `service`를 쓴다.
- 동시 실행 그룹 = `deploy-${{ inputs.image-name || inputs.service }}`.
- jblog와 기존 호출은 `@4027e63`으로 고정돼 있어 영향이 없다.

### 3-3. `tenants/space-hub-demo/` (`tenants/space-hub`와 다른 점)

| 파일 | 내용 |
|---|---|
| `namespace.yaml`·`appproject.yaml`·`rbac-dozzle.yaml` | 이름만 변경 |
| `quota.yaml` | `requests.memory 1536Mi`, `limits.memory 3Gi`(§6 계산) |
| `db-pv.yaml` | `db-space-hub-demo`, 3Gi, `/srv/db-demo/space-hub-demo`(D5) |
| `networkpolicy.yaml` | `default-deny`, `allow-dns`, `web-from-ingress`, `postgres-in`(**backend·migration·cron만, backup 없음**), `db-clients-out`(같은 3개), `log-proxy-to-loki` = **6개**. `backend-to-storage`·`backend-internet` 없음 |
| `rbac-agent.yaml` | Role은 같음. RoleBinding 대상 = `svc-space-hub`의 `agent-space-hub`(D1). 새 ServiceAccount 없음 |
| `sealed-db.yaml` | `POSTGRES_PASSWORD`·`OWNER_PASSWORD`·`APP_PASSWORD`. `sealed-s3.yaml`은 만들지 않음(차트가 `optional: true`) |
| `application.yaml` | 아래 값, `notify.u-server/deploy: "true"` |
| `storage.md` | 버킷·백업이 **없는 이유**(합성 데이터, 매시 초기화)와 복구 방법(§7) |

```yaml
valuesObject:
  platform:
    service: space-hub-demo
    mode: normal
    host: space-hub-demo.jsnspace.com
    dbStorage: 3Gi
    db: { name: space_hub, schema: app, appDefaultGrants: false, readRole: false, backupRole: false }
    maxUploadMiB: 1             # 업로드 기능 없음
    ingress: { backendPaths: [/api] }
    frontend: { repository: ghcr.io/cheolho37773/space-hub-frontend, ssr: false, probePath: / }
    backend:
      repository: ghcr.io/cheolho37773/space-hub-backend
      runtime: node
      probes: { live: /api/health/live, ready: /api/health/ready }
      jobEnv: { APP_PROFILE: demo }
      migration: { enabled: true, command: ["node", "dist/scripts/demo-migrate.js"] }
      cron: { enabled: true, schedule: "0 * * * *", command: ["node", "dist/scripts/demo-reset.js"] }
  backend:
    replicas: 1
    env:
      APP_PROFILE: demo
      APP_ORIGIN: https://space-hub-demo.jsnspace.com
      MFA_KEY_ID: prod-v1
      RETENTION_CLEANUP_ENABLED: "true"
```

### 3-4. 그 밖

- `bootstrap/onboard-secrets.sh admin`에 `--no-s3` 옵션(Garage 단계와 `sealed-s3.yaml` 생략). 지금은 `--no-read` 하나만 받으므로 두 옵션을 함께 받게 고친다.
- `bootstrap/14-demo-disk.sh`(새 파일, root 실행, 여러 번 실행해도 같은 결과): `01-os.sh` 1)과 같은 방식으로 `/var/lib/udisks/db-demo.img` 3G를 `fallocate`로 예약 → `mkfs.ext4 -E nodiscard` → `/srv/db-demo` 마운트(fstab `loop,nofail,noatime,X-fstrim.notrim`) → 실제 할당량이 이미지 크기 이상인지 검사(아니면 실패) → 마운트 확인 뒤 그 안에 `space-hub-demo`(2770, 999:999) 생성. 이미지가 이미 있으면 다시 포맷하지 않는다.
  - k3s 시작 조건에는 **넣지 않는다.** 데모 디스크 문제로 다른 서비스까지 못 뜨면 안 된다. 마운트가 빠지면 하위 폴더가 없어 데모 DB 파드만 시작하지 못한다.
- `bootstrap/08-disk-check.sh`: `/srv/db-demo`가 마운트돼 있으면 80% 감시에 포함한다.
- `platform/dozzle/deployment.yaml` `DOZZLE_NAMESPACE`에 `svc-space-hub-demo` 추가.
- `platform/backup`은 바꾸지 않는다.
- infra-apps `apps/space-hub-demo/{backend,frontend,app-secret}.yaml`: backend `size: s`, env 없음(관리자 값으로 충분), frontend `xs`·1개.

## 4. 순서

공통: push 전마다 모든 앱이 Synced/Healthy이고 진행·실패 중인 작업이 없는지 본다(편차 #29). 03:00 전후는 피한다. 실패하면 멈추고 §7을 따른다.

| 단계 | 담당 | 할 일 | 통과 기준 |
|---|---|---|---|
| S1 | C | 차트 커밋(schema·기본값·템플릿, **값은 아직 안 씀**) | push 전 `helm template` 비교: jblog·sample·space-hub 결과가 이전과 **바이트까지 같음**. push 뒤 세 앱 Synced/Healthy, 파드 재시작 없음 |
| S2 | C | `deploy-mono.yml`에 `image-name` 추가 | `actionlint` 통과. 입력 비움·지정·잘못된 형식 3가지로 입력 검사 부분을 로컬 실행 |
| S3 | C | `--no-s3` 옵션 → 비밀값 생성: DB 3개, 앱 3개(`AUTH_SECRET`·`MFA_ENCRYPTION_KEY`·`MFA_RECOVERY_SECRET`, `app-random43`) → 봉인 | 키 이름만 확인, 평문 노출 검사 "없음", gitleaks 통과 |
| S3-2 | 사 | 복구 키트 갱신(`write` → Drive → `verify`) | 통과 출력 |
| S4 | 사 | (C가 스크립트를 서버 `~/bootstrap/`에 복사한 뒤) `! ssh -t u-server "sudo bash /home/jason/bootstrap/14-demo-disk.sh && sudo bash /home/jason/bootstrap/08-disk-check.sh && sudo systemctl start disk-check.service && systemctl show -p Result disk-check.service"` | `findmnt /srv/db-demo`가 ext4·loop 장치이고 약 3GB, 할당량 검사 통과, 마운트 **전에는** `/srv/db-demo/space-hub-demo`가 없었음(스크립트가 확인·출력), 폴더 `drwxrws--- 999`, 기존 3개 마운트·k3s 변화 없음, 설치된 `disk-check`의 대상에 `/srv/db-demo` 있음, 직접 실행 결과 `Result=success` |
| S5 | C | `tenants/space-hub-demo/`·Dozzle 커밋 → infra-apps PR `change/space-hub-demo/onboarding` → 병합 | **push 전 렌더링 검사 §4-2 통과.** push 뒤 Synced/Healthy, DB 역할 = owner·app 2개, NetworkPolicy 6개 |
| S6 | C→s→사 | comms로 새 워크플로 SHA 안내 → (s) `ci.yml` PR(`service: space-hub-demo`, `image-name: space-hub`, 새 SHA), 배포 대상 검사(`b7-workflow-gate`에 deploy job 1개·`service`·`image-name` 값 확인 추가), 데모 클러스터 시험 스크립트(§5 T3) → `dev` 병합 → 릴리스 PR → **(사) Merge** | 관리자가 `main`의 `ci.yml` deploy job 1개가 `space-hub-demo`만 가리키는지 확인 |
| S7 | C | 사용자 확인 뒤 `v0.2.0` 태그 → 이미지 → infra-apps `deploy(space-hub-demo): v0.2.0` → migration → 앱 → CronJob | 배포 메일, 파드 Ready, digest 일치, migration 로그 `MIGRATED`, 다음 정각 CronJob `RESET`. **`svc-space-hub`는 `v0.1.0` 그대로**(infra-apps·파드 확인) |
| S8 | C | 비공개 시험 §5 T1~T8 | 전부 통과. 못 한 시험은 "미검증"으로 적고 사용자 승인 |
| — | 사 | **공개 지시** | |
| S9 | 사·C | Cloudflare route 추가(§4-1) → 외부 시험 T9 → UptimeRobot(D2) | 실패하면 즉시 route 삭제 |
| S10 | C | 문서(01 §20, 06, README, CLAUDE.md, 05 route 표), comms `공지`, 1주 관찰(§6) | |

### 4-1. route (공개)
Zero Trust → Networks → Tunnels → `u-server` → **Routes** 탭 → Add route → Published application: `space-hub-demo.jsnspace.com` → `http://nginx-ingress-controller.ingress.svc.cluster.local:80`. 추가 보안 규칙은 만들지 않는다(막을 내부 경로 없음). 캐시 규칙 없음과 Bot Fight Mode 꺼짐은 그대로 둔다.

### 4-2. 렌더링 검사 (S5 push 전, infra-apps 초안 값 + 가짜 digest)

| 입력 | 확인 |
|---|---|
| image 없음 | StatefulSet·log-proxy·Secret만. 앱·migration·CronJob·Ingress 없음 |
| image 있음 | DB 이름·역할·초기화 SQL·`pg_hba`가 모두 `space_hub*`, DB 서버는 `space-hub-demo-postgres` |
| 〃 | migration·CronJob: 사용자 `space_hub_owner`, `?schema=app`, `APP_PROFILE=demo`, 명령이 §3-3과 같음 |
| 〃 | CronJob: digest = backend digest, wave 3, 300초, Forbid, 라벨 `cron` |
| 〃 | backend: 사용자 `space_hub_app`, §3-3의 env 4개. 이 env로 앱의 `prodSettings()`를 로컬 실행(가짜 비밀값)해 통과 |
| `cron.enabled: true` + 빈 `schedule` / 빈 `command` | 각각 렌더링 거부 |
| `mode: recovery` | CronJob·migration 없음, 앱 0개 |

## 5. 시험

T1~T8은 비공개 상태에서 한다. 화면 시험은 두 가지를 **따로 판정**한다.
- **API 스크립트**: NGINX port-forward(`28080`)에 `Host`·`Origin`·`X-Real-IP`·쿠키를 직접 넣는다(P7a와 같은 방식). 서버 규칙만 증명한다.
- **실제 브라우저**: 관리자 맥에 임시 HTTPS 프록시를 띄워 port-forward로 넘기고, 브라우저 이름 해석만 바꿔 `https://space-hub-demo.jsnspace.com`으로 연다(space-hub `b9-env.mjs` `startEdge`와 같은 구성). Secure 쿠키와 Origin이 실제와 같다.

 `15432` 포트는 쓰지 않는다.

| # | 시험 | 통과 기준 |
|---|---|---|
| T1 | 구성 | migration 28개 완료, 역할 2개, app 계정에 DDL 권한 없음, Job·CronJob env에 `APP_PROFILE=demo`, backend env에 S3 키 없음 |
| T2 | 초기화 | 예약 실행 2회 연속 `RESET`. 실행 뒤 회원·예약 수가 샘플 수와 같고 게스트 행 0 |
| T3 | 화면 흐름(API 스크립트, 실제 브라우저 각각). space-hub `qa/acceptance/demo-acceptance.mjs`(`dev` `8304998`, 관리자 검토 완료 12-30): `api`·`browser`를 `--base http://127.0.0.1:28080`으로 실행. 종료 코드 3(확인 불가)은 통과로 세지 않음 | 회원·운영자 입장, 예약 생성, 운영자 기능 1개 성공. 차단 API(로그인·가입·Slack·사진 올리기) 403 `DEMO_DISABLED`. 초기화 뒤 이전 세션이 끝남 |
| T4 | 겹침 | 수동 초기화 Job 2개를 동시에 실행 → 하나는 `RESET`, 다른 하나는 `SKIPPED_BUSY` 또는 `RESET`(먼저 끝난 경우), 둘 다 종료 0, 최종 데이터가 샘플과 같음 |
| T5 | 안전장치와 알림 | 데모 DB에 `example.invalid`가 아닌 합성 회원 1행 추가 → 정각 실행이 `NOT_DEMO_DATA`(3), 데이터 그대로 → 앱 Degraded, "상태 이상" 메일 1통 → 그 행 삭제 → 다음 정각 `RESET`, Healthy |
| T6 | 프로필 섞임 | `APP_PROFILE`을 뺀 일회성 Job → `PROFILE_MISMATCH`(3), 데이터 그대로. **대상은 데모 DB만** |
| T7 | 통신 차단(새 연결, 시험 파드는 실제와 같은 `component` 라벨. 대조군 = 실서비스 공간의 `backend` 라벨 파드에서 같은 대상 연결 성공) | backend·cron → 데모 DB 성공 / backend → 인터넷 443·Garage 3900·`space-hub-postgres.svc-space-hub.svc.cluster.local` 5432 **연결 실패**(이름 해석은 성공해야 함. 인증 거부는 차단으로 세지 않음) / cron → 인터넷 실패 / frontend → 데모 DB 실패 |
| T8 | 분리·권한 | 데모 쿠키로 `svc-space-hub` 요청 → 401(또는 비로그인 상태). 에이전트 계정: 데모 공간 파드·로그 읽기 가능, Secret·exec 거부, jblog 공간 거부 |
| T9 | 외부(공개 직후) | `https` 200, `http` 301, 없는 `/api` 경로에 버전·스택 없음, `/api/health/ready` 200, 위조 `X-Real-IP`·`X-Forwarded-For`가 접속 로그의 IP를 바꾸지 못함, 실제 브라우저에서 두 역할 입장, `noindex` 있음, jblog 200 유지 |

T4·T6의 수동 Job은 정각 5분 전후를 피하고 끝나면 지운다. T5의 회원 추가·삭제는 관리자가 데모 DB에서만 하고, 실행 전 접속한 파드 이름이 `space-hub-demo-postgres-0`인지 확인한다.

## 6. 자원과 위험

| 상태 | 예약 | 한도 |
|---|---|---|
| 평시(backend 256/512, frontend 64/128, DB 256/512, log-proxy 16/32) | 592Mi | 1184Mi |
| 최대(새 버전 교체 + migration + CronJob) | 1424Mi | 2848Mi |

| 위험 | 대응 |
|---|---|
| 대량 요청으로 데모 DB 디스크가 가득 참 | **데모만 멈춘다**(D5 별도 디스크). 매시 초기화, 앱의 요청 제한, `RETENTION_CLEANUP_ENABLED=true`, 80% 알림. 1주 동안 크기를 기록하고 2GB를 넘으면 route를 내리고 원인을 찾는다 |
| 대량 요청이 서버 CPU·접속 로그 공간을 함께 씀 | jblog 공개와 같은 기존 위험. Cloudflare·앱 요청 제한, 메모리 한도, 로그 디스크 80% 알림 |
| 익명 운영자가 건물·공간을 지우거나 끄면 다른 방문자의 체험이 막힘 | 최대 1시간 수용. 신고를 받거나 반복되면 수동 초기화 Job, 계속되면 운영자 체험을 닫도록 space-hub에 요청 |
| 초기화가 아예 실행되지 않음(CronJob 중지·삭제) | 실패가 아니라서 메일이 오지 않는다. 1주 관찰 동안 매일 마지막 성공 시각이 2시간 이내인지 확인하고, 이후에는 배포 때마다 확인 |
| `/api` 요청 제한(IP당 10초 100회)을 jblog와 공유 | 수용. 같은 IP에서만 영향 |
| 다른 방문자가 쓴 글이 최대 1시간 보임 | 안내 띠, 매시 초기화. 급하면 수동 초기화 Job |
| 초기화 순간 사용자 입력이 사라짐 | 설계대로 수용(안내 표시) |
| 설정만 바꿔도 초기화됨 | 수용([space-hub-13]) |
| 실서비스에 잘못 배포 | deploy job이 데모만 가리키는지 S6에서 확인. 태그는 관리자가 단다 |

## 7. 되돌리기

| 상황 | 조치 |
|---|---|
| 공개 뒤 문제 | **route 삭제가 먼저** → 원인 조치 → 비공개 확인 → route 복원 |
| 새 버전 문제 | 고친 새 버전 배포를 우선한다. 이전 digest로 돌릴 때 표가 추가된 버전이었다면 이전 초기화 Job이 `UNKNOWN_TABLES`로 거부한다 → 아래 DB 재생성을 함께 한다 |
| DB가 망가짐·서버 복구 | 백업이 없다. §7-1로 다시 만든다. 새 VM 복구 때는 `14-demo-disk.sh`를 먼저 실행한다(06-5에 추가) |
| 초기화만 문제 | `cron.enabled: false` 커밋(예약 중지). 공개 중이면 route도 내린다(안내와 달라지므로) |
| 완전히 없앰 | route 삭제 → Application·tenant 제거(관리자, `tenants`는 자동 삭제가 꺼져 있어 수동) → PV·폴더 정리 |

### 7-1. 데모 DB 다시 만들기

1. 공개 중이면 (사) route 삭제 → 외부에서 닿지 않는지 확인.
2. (C) 커밋 ①: `tenants/space-hub-demo/application.yaml` `mode: recovery` + `syncPolicy: {}` → `tenants` 반영 확인 → `svc-space-hub-demo`를 **prune 포함** 수동 sync.
3. (C) 자동 동기화가 꺼졌고 진행 중인 sync가 없는지, CronJob이 없는지 확인한다. 이어서 namespace의 **Job 전체**를 이름으로 조회해 정리한다.
   - 정상 배포 뒤에도 `space-hub-demo-migrate`는 완료 상태로 남는다(`BeforeHookCreation`). 이름을 지정해 지운다. CronJob이 만든 Job과 수동 Job도 지운다.
   - Job에는 `component` 라벨이 없으므로 라벨로 찾지 않는다. 라벨은 파드에만 있다.
   - Job 0개, `cron`·`migration` 파드 0개(종료 중 포함), backend·frontend 파드 0개를 확인한다. **0이 아니면 진행하지 않는다.**
4. (C) `k -n svc-space-hub-demo scale sts space-hub-demo-postgres --replicas=0` → 파드 종료 확인.
5. (C) 대상 확인: PVC → PV `db-space-hub-demo` → 경로 `/srv/db-demo/space-hub-demo`가 모두 맞는지.
6. (사) `! ssh -t u-server sudo find /srv/db-demo/space-hub-demo -mindepth 1 -delete` → (C) 비었는지 확인.
7. (C) `--replicas=1` → 역할 2개·스키마 `app` 확인.
8. (C) 커밋 ②: `mode: normal` + `automated` 복원 → migration 로그 `MIGRATED`, 샘플 수, CronJob 생성 확인 → 다음 정각 `RESET`.
9. 공개 중이었으면 T9의 기본 항목을 확인하고 (사) route 복원.

중간에 실패하면 `recovery` 상태로 두고 4번부터 다시 한다. 비공개 상태이므로 외부 영향은 없다.

## 8. 완료 기준

- [x] 차트·워크플로 변경이 기존 서비스에 영향 없음(S1·S2)
- [x] `v0.2.0` 데모만 배포, `svc-space-hub` 변화 없음(S7)
- [x] T1~T8 통과(S8)
- [x] 공개 지시와 T9 통과(S9). 화면 시험 B-5도 조치 뒤 통과(§10-2)
- [ ] 1주 관찰: 초기화 실패 0(원인을 모르는 것), 데모 DB 2GB 미만, jblog 영향 없음(S10)

## 9. Codex 검수 반영

### 9-1. 1차 (반려 → v0.2)

| 지적 | 반영 |
|---|---|
| 필수 1 port-forward만으로는 Secure 쿠키·Origin을 실제처럼 시험 못 함 | §5 API 스크립트와 실제 브라우저(HTTPS 프록시)를 나눠 판정 |
| 필수 2 DB 재생성에 CronJob·실행 중 Job 정지 없음 | §7-1 전용 절차 |
| 필수 3 T7이 이름 해석 실패로 통과할 수 있음 | 전체 이름 사용, 이름 해석 성공·대조군 먼저, 같은 라벨 |
| 필수 4 image 포함 렌더링 검사 없음, 빈 값 거부 불명확 | §4-2, 템플릿 `fail` |
| 권장 1 익명 운영자의 훼손 | §6 위험 추가 |
| 권장 2 배포 대상 자동 검사 | S6에 추가 |
| 권장 3 초기화가 실행되지 않는 경우 | §6 관찰 항목 |

### 9-2. 2차 (반려 → v0.3)

| 지적 | 반영 |
|---|---|
| 필수 1 완료된 migration Job이 남아 §7-1이 멈춤 | §7-1 3번: Job을 이름으로 조회·삭제 |
| 권장 2 디스크 분리 확인 기준 | §3-4, S4 통과 기준 |
| 권장 3 디스크 검사가 실제로 실행되지 않음 | S4에서 `disk-check.service` 직접 실행 |

## 10. 실행 기록

| 시각(KST) | 단계 | 결과 |
|---|---|---|
| 2026-12-31 03:59 | 시작 조건 | 03:00 예약 백업 Complete, space-hub 덤프·미디어 포함, `ping/success (prod)` → P7a 완료 |
| 2026-12-31 04:01~04:07 | S1 | `b67f776`. push 전 jblog·sample·space-hub 렌더링 바이트까지 같음. push 뒤 세 앱 새 커밋에서 Synced/Healthy/Succeeded, svc-* 파드 UID·재시작 횟수 변화 없음, jblog 200 |
| 2026-12-31 04:07 | S2 | `ce65ecf`(`ce65ecf3f1536e7e346e8484febb9d646369cf7d`), `actionlint` 통과. 실제 실행은 S7에서 확인 |
| 2026-12-31 04:08 | S3 | 스크립트 `4303a83`. DB 3키·앱 3키 생성, 봉인, 평문 검사 "없음". 복구 키트는 사용자가 갱신(S3-2, dmg 07:48)·확인 완료 보고 |
| 2026-12-31 04:10 | S5 준비 | 테넌트·Dozzle·infra-apps 초안을 로컬에 작성(**S4 전이라 push하지 않음**). §4-2 렌더링 검사 전부 통과, `prodSettings()` 통과(profile `demo`). 디스크 스크립트 2개를 서버 `~/bootstrap/`에 복사(sha256 같음) |
| 2026-12-31 07:47 | S4 (사용자) | `/srv/db-demo` = `/dev/loop9` ext4 2.9G(1%), 폴더 `drwxrws--- 999`, fstab 1줄, `disk-check` 대상에 포함·`Result=success`, 기존 3개 마운트·k3s 정상 |
| 2026-12-31 07:52~08:05 | S5 | `ca6de1f`(테넌트·Dozzle) → infra-apps PR #29(`5b2b2ae`). `values-check`는 테넌트 push 전 1회 실패(온보딩 전이라 정상 거부) 후 통과. `svc-space-hub-demo` Synced/Healthy, DB·log-proxy Running, PVC Bound, SealedSecret 2 True, NetworkPolicy 6, 역할 `space_hub_owner`·`space_hub_app` 2개(app은 USAGE만), `agent-space-hub` 읽기 됨·Secret·exec 불가. 앱·CronJob·Ingress 없음. 노드 메모리 42%, jblog 200 |
| 2026-12-31 08:05 | S6 | [space-hub-17]·[-18]: `ci.yml` PR #146 `dev` 병합, 릴리스 PR #147(`56e3f1a`) 관리자 검토 통과(배포 대상 `space-hub-demo`·`image-name: space-hub`·SHA `ce65ecf`, deploy job 1개, 필수 검사 통과) → 사용자 Merge 08:08(`f69bdcf`, 트리 = 검토한 커밋) |
| 2026-12-31 08:11~08:20 | S7 (사용자 승인) | `main` CI 통과 뒤 태그 `v0.2.0` → 워크플로 성공(`image-name` 입력 첫 실사용) → infra-apps `3b04ab3` `deploy(space-hub-demo): v0.2.0` → 자연 반영. migration `MIGRATED` 28개(39초), backend·frontend Ready·재시작 0, digest 일치, CronJob 생성. **`svc-space-hub`는 `v0.1.0` 파드 그대로.** 예약 592Mi/1536Mi, 노드 44% |
| 2026-12-31 08:20~18:06 | S8 완료 | T1~T8 통과, 아래 §10-1. T5는 사용자 지시로 미뤘다가 16:17 재개. |
| 2026-12-31 19:48~20:00 | S9 (사용자 공개 지시, 결정 64) | 사용자가 route 추가(§4-1). 외부 시험 T9 통과. 추가로 돌린 화면 시험에서 CSP 항목(B-5) 1개 실패 → §10-2. UptimeRobot 2개 추가, 첫 확인 `/` 19:56·`/api/health/ready` 19:57 모두 200 |

### 10-1. S8 비공개 시험

| # | 결과 | 실측 |
|---|---|---|
| T1 | 통과 | migration 28/28, 역할 2개, app 계정 CREATE 없음(app·public·DB)·`_prisma_migrations` 조회 없음, 표 소유자 모두 owner, 두 Job `APP_PROFILE=demo`, backend에 S3 키 0개 |
| T2 | 통과 | 예약 실행 2회 연속 `RESET`(09:00 325행·6초, 10:00 283행·7초 삭제), Synced/Healthy. 10:00 뒤 표별 행 수가 샘플과 같음. 예외는 유지 대상인 `auth_throttles` 18행(모두 만료, 만료 24시간 뒤 정기 삭제, §1 2번) |
| T3 | 통과 | `api` D-1~D-5, `browser` B-1~B-5 모두 통과(종료 코드 0). 09:00 실제 초기화 뒤 이전 세션 종료·재입장 포함 |
| T4 | 통과 | 동시 Job 2개: `RESET`·`SKIPPED_BUSY`, 둘 다 종료 0, 모든 표 행 수 = 배포 직후 |
| T5 | 통과 | 16:22 합성 회원 1행 추가 → 17:00 `NOT_DEMO_DATA`(종료 3, 재시도 1회도 같음), 모든 표 행 수 그대로, 앱 Degraded, "상태 이상" 메일 1회 발송(사용자 수신 확인) → 17:05 행 삭제 → 18:00 `RESET`(275행·7초), 샘플과 같음, Synced/Healthy |
| T6 | 통과 | `PROFILE_MISMATCH`, 종료 3, 데이터 그대로 |
| T7 | 통과 | backend·cron → 데모 DB 연결, 인터넷 443·Garage·실서비스 DB 차단(이름 해석은 모두 성공). migration 인터넷 차단, frontend → 데모 DB 차단. 대조군 실서비스 backend는 인터넷·Garage·자기 DB 연결, 데모 DB는 차단 |
| T8 | 통과 | 데모 운영자 쿠키로 실서비스 `auth/me`·`buildings`·`admin/buildings` 401, 실서비스 `demo/enter` 404. `agent-space-hub`(권한 대리 요청): 파드·로그 읽기 됨, Secret·exec·삭제·jblog 거부 |

S8 시점에는 외부 주소로 접속되지 않았음(route 없음). 첫 화면에 `noindex`·CSP 있음.

### 10-2. S9 외부 시험 (T9, 2026-12-31)

| 항목 | 결과 |
|---|---|
| 접속 | `https` 200, `http` 301 → `https`, `/api/health/ready` 200 |
| 없는 `/api` 경로 | 404 JSON(`NOT_FOUND`, 요청 번호만). 버전·스택 없음 |
| IP 위조 | `X-Real-IP`·`X-Forwarded-For` 위조 → 접속 로그의 접속자 IP는 실제 IP. 위조값은 마지막 참고 칸(XFF)에만 남음. `CF-Connecting-IP` 위조는 Cloudflare가 403 |
| `noindex` | 있음 |
| `api` (Cloudflare 경유) | D-1~D-5 통과. 20:00 실제 초기화(`RESET`, 328행·7초) 포함 |
| `browser` (Chrome이 공개 주소로 직접 접속) | B-1~B-4 통과(두 역할 입장·예약·건물 등록·초기화 뒤 재입장). **B-5 실패: CSP 위반 6건** |
| jblog | `/`·`/api/health` 200, 모든 앱 Synced/Healthy |

**B-5 원인**: Cloudflare Web Analytics(RUM)가 HTML에 `static.cloudflareinsights.com/beacon.min.js`를 자동으로 넣고, 데모의 CSP(`script-src 'self'`)가 막는다(페이지를 새로 열 때마다 1건). 비공개 시험은 Cloudflare를 거치지 않아 나오지 않았다. 앱 기능과 방문자에게 보이는 화면에는 영향이 없고 브라우저 콘솔 오류만 남는다. CSP를 넓히지 않고 Cloudflare 쪽에서 끈다. jblog에도 같은 스크립트가 들어가며, CSP가 없어 실제로 실행된다.

**조치 완료(20:05 확인)**: 사용자가 아래 규칙을 추가했다. 공개 주소 HTML에서 스크립트가 사라졌고 Chrome 재시험에서 CSP 위반 0건, B-5 통과(B-4는 정각이 아니라 건너뜀, 20:00에 이미 통과). jblog에는 그대로 들어간다. 규칙: 도메인 → Rules → Create rule → **Configuration Rule**, Hostname = `space-hub-demo.jsnspace.com`, **Disable Real User Monitoring (RUM)**. 실서비스(P7b) 공개 때도 같은 규칙이 필요하다.
