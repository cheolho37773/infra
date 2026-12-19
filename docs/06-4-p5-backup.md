# P5 백업 (단계 11) 구축 계획 (v0.6, 2026-12-18) — Codex 1차 반려 → v0.2(§8) → 2차 반려 → v0.3(§8-2) → 3차 반려 → v0.4(§8-3) → 4차 반려 → v0.5(§8-4) → **Codex 5차 승인**(권장 3 반영), 사용자 결정 G1~G8 추천안 확정(결정 38~45). 보류(2026-12-17) → **재개(2026-12-18)**, Q0 통과(§9-4). **v0.6: 키트 USB → 암호화 이미지 + Google Drive(§8-5), Codex 6·7차 반려 → **8차 승인** · **구축 완료(2026-12-19): 활성화, 매일 03:00 KST(§9-15)****

근거: docs/01 §12(백업 2단계 설계, 결정 7)·§13(감시)·§17 단계 11·§9-4(복구 키트), docs/04 §7(미디어 백업·시점 복원), docs/06 §6 P5("백업 단계 11, 별도 계획 + Codex 검수, 복원 훈련 포함"), 결정 18·25, [06-3](06-3-p4b-jblog-migration-drills.md)(P4 완료).

관리자 명령은 모두 `kubectl --kubeconfig ~/.kube/u-server.yaml`(아래 `k`)로 실행한다.

## 0. 목적과 범위

docs/01 §12에 보관만 해 둔 백업 설계를 실제로 적용하고, **복원할 수 있음을 훈련으로 증명**한다. jblog를 실데이터로 공개하기 전 조건이다(docs/06 U3, 결정 7 해소).

| 포함 | 제외(다른 단계) |
|---|---|
| 매일 1회 단일 순차 백업 Job(DB 덤프 → 미디어 → 기록 → 완료 표식), 오프사이트 저장(암호화), 보존 규칙 | jblog 실데이터·공개(P6 이후) |
| 서비스별 덤프 전용 DB 계정, Garage 읽기 전용 백업 키 | 새 VM 전체 복구 모드 훈련(§2 G6, 추천: 보류) |
| 백업 시작·성공·실패 감시(healthchecks 일정형 체크) | Sealed Secrets 키 갱신 주기 운영 |
| 복원 훈련(`restore-test` namespace: DB 전체·미디어 과거 시점, 관리자 맥에서 키트만으로 복호화) | 미디어 정리 CronJob(미디어를 실제로 쓰는 서비스부터, §20-3) |
| 복구 키트 암호화 이미지 + Google Drive(설계상 2단계 도입 시 필수, §12-3. v0.6에서 USB 대체, 3-8) | 기존 초기화 SQL의 `psql -v` 비밀번호 전달 방식 개선(새 계정만 새 방식, §3-3. 기존 3개는 §20-3에 기록) |

완료 기준: ① 예약 실행 1회 이상 성공(COMPLETE + 성공 ping) ② 복원 훈련 통과(DB 스키마·권한·데이터 일치, 미디어 과거 시점 복원, 맥에서 키트만으로 복호화) ③ 실패 주입(덤프·업로드·강제 종료·동시 실행·무신호)에서 COMPLETE 없음 + 해당 신호/알림(§4 Q8) ④ 키트 확인(Drive에서 내려받은 이미지 `verify`) ⑤ 문서 갱신.

## 1. 현재 상태 (2026-12-17 확인)

- 서비스 2개: `svc-jblog`(v0.1.5, 합성 글 1개, 비공개), `svc-sample`(재검증용). 둘 다 PostgreSQL 18.7, Garage 버킷 `jblog-media`·`sample-media`.
- jblog DB: 스키마 `public`만, 객체 소유자 `jblog_owner`만, large object 0, RLS 테이블 0, 확장 `plpgsql`·`pg_trgm`(pg_stat_statements 없음, `shared_preload_libraries` 비어 있음). 서버 `log_min_error_statement = error`(실패한 문장이 서버 로그에 남음), `log_statement = none`, `log_min_duration_statement = -1`. sample은 Q0에서 같은 항목 확인.
- DB 계정은 owner·app·read 3개(차트 `postgres.yaml` 초기화 SQL, 비밀번호는 `psql -v`로 전달). read는 `CONNECTION LIMIT 2`·`statement_timeout 30s`·시퀀스 권한 없음 → 덤프용 부적합. `pg_read_all_data`는 금지(CLAUDE.md 함정).
- postgres StatefulSet은 `checksum/pg-hba` 주석만 있다 → **접속 규칙이 바뀌면 재시작**, Secret 값만 바뀌면 재시작되지 않음. 비밀번호 env는 `<svc>-db` Secret 키를 `secretKeyRef`로 읽어 **키가 없으면 파드가 뜨지 않는다**.
- 플랫폼 앱은 평문 매니페스트 디렉터리(예: `platform/apps/ops.yaml` → `platform/ops`, Helm·Kustomize 아님). 루트 앱 `platform`은 `prune: false`(결정 30) → Application 파일을 지워도 앱이 자동 삭제되지 않는다.
- Garage 인그레스 `storage/garage-s3-in`: nginx-ingress, `tenant=true` ns의 `app.kubernetes.io/component: backend`만 3900 허용.
- `backup` namespace·R2·rclone crypt·Garage 백업 키·healthchecks 백업 체크·`platform/backup` 없음.
- 관리자 맥: `rclone` 없음, `pg_restore`는 libpq 경로. `~/.infra-secrets/`에 `sealed-secrets-key.yaml`(이름만 확인). 외장 USB 없음.
- 호스트 맥 잠자기 보류(결정 12) → 03:00에 VM이 멈춰 있을 수 있다.

## 2. 사용자 결정 (추천안과 이유)

| # | 결정 | 선택지 | 추천 | 이유 |
|---|---|---|---|---|
| G1 | 오프사이트 저장 위치 | **A. Cloudflare R2**(설계 원안) / B. 관리자 맥 외장 디스크 / C. 다른 클라우드(S3·B2) | **A** | VM과 다른 장소. 이미 Cloudflare 계정·도메인 있음. 10GB·월 100만 쓰기 무료(현재 데이터 수 MB). **R2 사용 신청 때 결제 수단 등록 필요**(무료 범위 안이면 청구 0). B는 맥 분실·고장 때 같이 사라짐 |
| G2 | DB 덤프 계정 | **A. 서비스별 `<db>_backup`**(테이블·시퀀스 SELECT, 읽기 전용, 연결 1) / B. owner 재사용 / C. `pg_read_all_data` | **A** | B는 스키마 변경 권한까지 가짐. C는 금지. A는 비밀번호가 서비스당 1개 늘어남(봉인 2곳) |
| G3 | 복구 키트 암호화 USB | **A. 이번 P5에서 준비** / B. 나중에 | **A** | 설계 §12-3: crypt 비밀번호가 맥에만 있으면 맥+서버 동시 손실 때 백업이 무용. **v0.6 변경(2026-12-18): USB 없음 → 암호화 이미지 + Google Drive**(3-8, §8-5) |
| G4 | 실행 시각과 잠자기 | **A. 매일 03:00 KST, 놓친 실행은 기한 23시간 안에 깨어나면 1회 실행**(`startingDeadlineSeconds: 82800`) / B. 낮 시간 고정 | **A** | 03:00~다음날 02:00 사이에 깨면 놓친 실행이 바로 돈다. **02:00~03:00에 깨면 기한 초과로 건너뛰고 03:00 예약 실행을 기다린다**(최대 1시간 공백). 하루 넘게 잠들었으면 최근 1회만 판단. RPO = 약 24시간 + 잠든 시간. 기한 동작은 Q8-7 시험 |
| G5 | 백업 감시 | **A. healthchecks 일정형(Cron) 체크 `0 3 * * *` Asia/Seoul, Grace 20시간, 시작 ping 사용** / B. 기간형 Period 26시간(설계값) | **A** | 일정형은 **매 03:00 실행마다** 23:00(KST)까지 성공 ping을 기대 → 그날 파드가 아예 안 떠도(무신호) 그날 밤 알림, 다음 날 성공에 가려지지 않음. 실패는 `/fail`로 즉시, 시작 후 20시간 안에 끝나지 않으면 알림. 대가: 03:00~23:00 내내 맥이 잠들어 있던 날은 오탐(수용, 맥이 낮에 켜지는 날이 대부분). B는 이전 성공부터 시간을 재므로 하루 누락이 다음 성공에 가려짐. **시험(Q6~Q8)은 별도 시험용 체크**(짧은 Grace)로 하고 운영 체크는 Q9까지 정지 |
| G6 | 새 VM 전체 복구 훈련 | A. 이번에 / **B. 보류** | **B** | 새 VM·k3s 재설치가 필요해 범위가 큼. 데이터 경로(덤프·미디어·키)는 이번 훈련으로 증명. 첫 실사용자 공개 전 별도 계획 |
| G7 | R2 버킷 잠금 | A. `sets/` 7일 잠금 / **B. 보류** | **B** | 버킷 전용 토큰이라 피해 범위가 작고, 잠금과 수명 주기·재시도 상호작용 확인이 필요. 실사용자 데이터 생기면 재검토 |
| G8 | 관리자 맥 `rclone` 설치 | **A. `brew install rclone`**(새 설치) / B. 안 함 | **A** | 클러스터 없이 맥에서 백업을 열 수 있어야 키트가 의미 있음(Q7-5). 업그레이드가 아닌 새 설치라 사용자 승인으로 진행 |

## 3. 설계

### 3-1. 구성 요소

| 위치 | 내용 |
|---|---|
| `platform/apps/backup.yaml` | ArgoCD 앱 `backup`(namespace `backup`, PSS restricted, autosync prune·selfHeal, ops와 같은 형식) |
| `platform/backup/` | **평문 매니페스트**(ops와 같음): `cronjob.yaml`(**`spec.suspend`를 이 파일에서 직접 관리**), `config.yaml`(ConfigMap: 서비스 목록·버킷 목록·스크립트), `sealed-backup.yaml`, `networkpolicy.yaml`, `quota.yaml`(ResourceQuota·LimitRange) |
| `charts/service` | `platform.db.backupRole`(schema 기본 false) → 초기화 SQL에 `<db>_backup`, postgres env `BACKUP_PASSWORD`, pg_hba 줄 |
| `tenants/<svc>/` | `sealed-db.yaml`에 `BACKUP_PASSWORD`, `application.yaml` valuesObject `backupRole: true`, `networkpolicy.yaml`에 backup → postgres 5432 |
| `platform/storage/garage.yaml` | `garage-s3-in`에 backup peer 추가 |
| `bootstrap/09-backup-secrets.sh` | 비밀값 생성·수집·봉인(값 비출력) |
| `bootstrap/10-recovery-kit.sh` | 키트 이미지 작성(`write`)·Drive 사본 검증(`verify`)(사용자 실행) |

docs/01 §12-1·§12-4의 "`platform/backup/values.yaml`의 `suspended`"는 "**`platform/backup/cronjob.yaml`의 `spec.suspend`**"로 고친다(복구 모드 커밋도 이 필드).

### 3-2. 백업 Job (매일 03:00 KST)

파드 구성(순서대로):
1. init `tools`(rclone 이미지, digest 고정): **실행 ID 생성**(`/work/run-id` = SET 문자열, `/work/rid` = UUID(`/proc/sys/kernel/random/uuid`)) → **`/start?rid=<UUID>` ping**(busybox `wget`, 요청 본문에 SET) → rclone 정적 바이너리를 `/tools`로 복사. 이후 모든 ping은 같은 `rid`(healthchecks 실행 ID는 UUID 형식). 시작 신호를 덤프 앞에서 보내므로 이후 어느 단계가 멈추거나 죽어도 "시작 후 미완료"가 남는다.
2. init `dump`(`postgres:18.7`, digest 고정): `/work/run-id` 읽기 → 서비스마다 `pg_dump -Fc`(env `DUMP_SNAPSHOT_<SVC>`가 있으면 `--snapshot=<값>`, 훈련 전용 Q7-2) → `/work/db/<svc>.dump`, `pg_restore -l` 확인, sha256. **실패해도 exit 0**으로 끝내고 결과를 `/work/dump-status`(`ok` 또는 `fail <svc> <단계>`)에 기록(실패 신호를 main이 보내기 위해). 덤프 단계 자체가 시간 초과로 멈추면 Job `activeDeadlineSeconds`가 끊는다.
3. main `upload`(rclone 이미지: busybox `wget`로 ping): 아래 순서. `trap`으로 SIGTERM·오류 시 **자기가 잡은 잠금만 해제**(잠금 내용 = 자기 실행 ID일 때) 후 `/fail` ping.
```
1. dump-status가 fail이면 /fail(서비스·단계) 후 exit 1 (잠금을 잡기 전, 업로드 없음)
2. 잠금: r2crypt:locks/backup.lock 있고 3시간 이내면 /fail("concurrent") 후 exit 1. 없으면 실행 ID로 생성 → 2초 뒤 다시 읽어 내용이 자기 ID인지 확인(아니면 /fail("concurrent"), 해제하지 않고 exit 1)
3. 세트 경로 sets/<SET>/ 이 이미 있으면 /fail("set exists") 후 exit 1 (덮어쓰기 금지)
4. sets/<SET>/db/*.dump + *.sha256 업로드 (rclone copy, --immutable)
5. 잠금 내용 재확인(자기 ID) → 버킷마다 rclone sync garage:<b> r2crypt:media/current/<b> --backup-dir r2crypt:media/history/<D>/<b>
6. backup-set.json (SET, 실행 ID, 서비스별 덤프 크기·sha256·TOC 항목 수, 버킷별 객체 수·크기, pg_stat_database 쓰기 카운터, 소요 시간, 이미지 digest) 업로드
7. 잠금 내용 재확인 → COMPLETE 업로드 (--immutable) → 잠금 해제 → 성공 ping
```
- **`backup-set.json` 형식(생산자 = 백업 Job, 소비자 = `10-recovery-kit.sh verify`)**: 최소 필드는 아래와 같고 Job은 이 구조를 반드시 만든다. `services`의 키 집합 = `sets/<SET>/db/*.dump` 이름 집합(정확히 일치), `sha256`은 덤프 파일 전체의 소문자 hex. 추가 필드는 자유.
  ```json
  {"set": "<SET>", "run_id": "<UUID>",
   "services": {"<svc>": {"sha256": "<64 hex>", "size": 0, "toc_entries": 0}},
   "buckets": {"<bucket>": {"objects": 0, "bytes": 0}}, "...": "..."}
  ```
  소비자 쪽 시험은 `10-recovery-kit.sh selftest` ⑧(정상·필드 누락·덤프 누락·해시 불일치·손상 덤프). Job 구현(Q5) 때 생산자 쪽을 같은 형식으로 시험한다.
- **실행 ID·SET**: `<SET>` = KST `YYYY-MM-DDTHHMMSS` + `-` + Job 이름(downward API `metadata.labels['batch.kubernetes.io/job-name']`). 예약 실행은 `backup-<스케줄 시각>`, 수동은 `backup-manual-…`이라 같은 초에도 겹치지 않는다. **tools init이 만들고** dump·main은 `/work/run-id`·`/work/rid`를 읽기만 한다(같은 파드 emptyDir). `<D>` = SET의 날짜 부분.
- **구현 편차(Q5, Codex 승인)**: (a) tools init은 rclone을 `/tools`로 복사하지 않는다(main이 rclone 이미지). (b) 미디어 sync는 `--size-only`(crypt는 해시 비교 불가, 저장소마다 수정 시각 정밀도가 달라 시각 비교면 변경 없는 재실행에도 전 파일이 history로 이동 — 로컬 시험에서 확인. 객체 키 불변 전제로 크기 비교, 내용은 수동 실행 때 `cryptcheck`). (c) 잠금·세트 조회는 rclone 종료 코드 0(결과)·3(없음)만 결과로 쓰고 그 밖은 조회 실패로 `/fail`, 잠금 시각을 못 읽으면 동시 실행으로 처리. (d) SIGTERM 때 진행 중 rclone을 kill·wait로 회수한 뒤 잠금 해제. (e) ping은 busybox `wget`이라 **ping URL이 컨테이너 안 프로세스 인자에 보인다**(heartbeat와 같음, 수용). "URL을 명령 인자로 넘기지 않음"은 관리자 맥에서 수동 Job을 만들 때의 규칙이다.
- **ping 대상 선택**: Secret에 운영 URL `HC_BACKUP_URL`과 시험 URL `HC_DRILL_URL`을 둘 다 두고, env `HC_MODE=drill`(비밀 아님)이면 시험 URL을 쓴다. 수동 시험 Job은 `HC_MODE=drill`로 만든다(URL을 명령 인자로 넘기지 않음).
- **시험용 후크**(env, 비밀 아님, 예약 실행에는 없음): `TEST_DUMP_SLEEP`(초, dump init이 덤프 전 대기 — Q8-4), `TEST_LOCK_HOLD`(초, main이 잠금 획득·확인 직후 대기 — Q8-6).
- **중복 실행 방어(강제 절차)**: R2 잠금은 원자적이지 않으므로 **감지용**으로만 쓴다(재확인 3회로 겹침을 대부분 감지해 `/fail`). 겹침 자체는 절차로 막는다.
  - 예약 실행끼리: CronJob `concurrencyPolicy: Forbid`.
  - **수동 실행은 CronJob이 정지(`spec.suspend: true`, git)된 상태에서만** 한다: Q6~Q8은 설치 때부터 정지 상태. 활성화(Q9) 뒤 수동 실행이 필요하면 ① 정지 커밋 → Synced·`suspend: true` 확인 ② `k -n backup get jobs`에 Active 0 ③ 수동 Job ④ 끝난 뒤 해제 커밋(해제 시점에 기한 안의 놓친 예약이 있으면 곧바로 1회 실행됨 → 수동 Job이 끝난 뒤이므로 순차). 수동 Job 이름은 `backup-manual-<날짜>-<n>`.
  - 잠금이 남는 경우(SIGKILL·노드 정지): 3시간 뒤 자동 무시, 그 전에는 관리자가 Active 0 확인 후 삭제.
- **COMPLETE가 없는 세트는 복구에 쓰지 않는다**(설계 유지). 덮어쓰기 금지로 COMPLETE가 다른 실행의 불완전한 파일과 섞일 수 없다.
- CronJob: `schedule: "0 3 * * *"`, `timeZone: Asia/Seoul`, `concurrencyPolicy: Forbid`, `startingDeadlineSeconds: 82800`(G4), `suspend`(파일에서 직접), Job `backoffLimit: 0`(재시도는 다음 실행 또는 수동 절차, 재시도가 잠금·SET과 겹치지 않게), `activeDeadlineSeconds: 7200`, `terminationGracePeriodSeconds: 30`, 기록 3/3개.
- 파드 보안: `runAsNonRoot`, `readOnlyRootFilesystem`, capabilities drop ALL, seccomp RuntimeDefault, `automountServiceAccountToken: false`, `/work`·`/tools`·`/tmp` emptyDir(`/work` sizeLimit 2Gi). 리소스 요청·제한은 Q0 측정 후 확정(ResourceQuota 안).
- rclone 설정은 파일 없이 env(`RCLONE_CONFIG_<REMOTE>_*`). 원격 3개: `garage`(s3, Other, `http://garage.storage.svc:3900`), `r2`(s3, Cloudflare), `r2crypt`(crypt → `r2:u-server-backup`, `filename_encryption = off`, `directory_name_encryption = false`). Secret에는 **원문** crypt 비밀번호·salt를 두고 컨테이너 안에서 `printf %s "$CRYPT_PASSWORD" | rclone obscure -`로 변환(원문이 명령 인자에 나오지 않음). 원문은 키트에 그대로 보관.
- **미디어 시점 복원 전제**: 객체 키는 불변(UUID 키, 덮어쓰기·재사용 없음, docs/01 §12-2·docs/04). 같은 날 같은 키가 두 번 바뀌면 `--backup-dir`이 이력을 덮어쓰므로 이 전제가 깨지는 서비스는 온보딩 때 따로 설계한다(docs/06 온보딩 체크리스트에 추가).
- 정합성: `pg_dump`는 자체 스냅샷. 같은 서비스의 DB↔미디어 시점 차이는 §12-2(history 합집합)로 보완.

### 3-3. 덤프 전용 DB 계정 `<db>_backup` (G2-A)
```sql
-- 슈퍼유저 세션에서만 실행. 비밀번호가 든 문장이 로그·활동 조회에 남지 않게 먼저 설정
SET track_activities = off;              -- pg_stat_activity에 이 세션의 쿼리 문자열이 보이지 않음
SET log_min_error_statement = panic;     -- 실패 문장이 서버 로그에 남지 않음
SET log_statement = 'none';
SET log_min_duration_statement = -1;
\getenv backup_pw BACKUP_PASSWORD
CREATE ROLE <db>_backup LOGIN PASSWORD :'backup_pw' CONNECTION LIMIT 1;
ALTER ROLE <db>_backup SET default_transaction_read_only = on;
ALTER ROLE <db>_backup SET statement_timeout = '30min';
ALTER ROLE <db>_backup SET idle_in_transaction_session_timeout = '10min';
GRANT CONNECT ON DATABASE <db> TO <db>_backup;
-- 스키마마다(public + platform.db.schema)
GRANT USAGE ON SCHEMA <s> TO <db>_backup;
GRANT SELECT ON ALL TABLES IN SCHEMA <s> TO <db>_backup;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA <s> TO <db>_backup;
ALTER DEFAULT PRIVILEGES FOR ROLE <db>_owner IN SCHEMA <s> GRANT SELECT ON TABLES TO <db>_backup;
ALTER DEFAULT PRIVILEGES FOR ROLE <db>_owner IN SCHEMA <s> GRANT SELECT ON SEQUENCES TO <db>_backup;
```
- **비밀번호 전달**: psql `\getenv`(PostgreSQL 15+)로 **프로세스 env에서 읽는다** → 명령 인자·SQL 파일·화면에 값이 없다. `\getenv` 값은 클라이언트에서 SQL에 치환되므로 서버 쪽 노출 경로(활동 조회·서버 로그)는 위 세션 SET 4줄로 막는다(pg_stat_statements 없음, Q0에서 서비스마다 재확인). 같은 블록을 **새 DB 초기화·기존 DB 적용·비밀번호 교체** 세 경우에 모두 쓴다. 새 DB는 초기화 스크립트가 컨테이너 env로, 기존 DB(Q4)는 `k exec -i <svc>-postgres-0 -c postgres -- psql -U postgres -d <db> -v ON_ERROR_STOP=1 -f -`에 위 SQL을 stdin으로(파드 env에 Q3에서 추가된 `BACKUP_PASSWORD` 사용). psql 오류 출력은 `ERROR:` 줄만 표시하도록 `\set VERBOSITY terse` 추가, 오류 시 출력에서 `PASSWORD`가 포함된 줄을 걸러 낸 뒤 확인.
- **비노출 검증(Q4-0)**: `restore-test` 임시 postgres(운영과 같은 이미지·설정)에서, 수집 세션은 **슈퍼유저**로 0.1초 간격 `pg_stat_activity.query` 수집. ① **대조 시험**: 다른 세션에서 `SELECT pg_sleep(2), '<대조 문자열>'` 실행 → 수집 결과에 대조 문자열 1건 이상(관측이 실제로 됨을 확인) ② 합성 비밀번호(무작위, 기록 안 함)로 위 블록을 정상 1회·일부러 실패 1회(같은 역할 두 번 생성), 각 블록 안에 `SELECT pg_sleep(2)`를 비밀번호 문장 직후에 넣어 관측 기회를 늘림 → 수집 결과·서버 로그·psql 출력에서 합성 값 **0건**(`grep -c`로 개수만).
- pg_hba: `host <db> <db>_backup 10.42.0.0/16 scram-sha-256`(출발 namespace 제한은 NetworkPolicy가 담당).
- 함수 `EXECUTE`·시퀀스 `USAGE`·쓰기 권한은 주지 않는다. 기본 권한은 `<db>_owner`가 만드는 객체에만 적용된다 → **전제: 서비스 객체는 owner만 만든다**(Q0에서 서비스마다 확인, 온보딩 체크리스트에 추가).
- 비밀번호 교체 절차: 새 값 생성 → 두 SealedSecret 재봉인(`svc-<svc>/<svc>-db`, `backup/backup-secrets`) → 같은 커밋 push → postgres 파드 재시작(env 갱신, Secret 체크섬 없음) → 위 방식으로 `ALTER ROLE ... PASSWORD :'backup_pw'` → 수동 백업 1회로 확인.

### 3-4. Garage 읽기 전용 백업 키
- `garage key create backup-ro` → 버킷마다 `garage bucket allow --read --key backup-ro <bucket>`. 키 값은 스크립트가 파일로만 받는다(`~/.infra-secrets/backup.env`). 권한 표에서 쓰기·소유 없음 확인.
- 새 서비스 온보딩 체크리스트: backup-ro 읽기 권한 + `platform/backup/config.yaml` 서비스·버킷 목록 + `backupRole` + netpol(Q9에서 docs/06에 추가).

### 3-5. R2 (G1-A)
- 버킷 `u-server-backup`. 수명 주기: `sets/` 30일 삭제, `media/history/` 37일 삭제(§12-1). `media/current/`·`locks/`는 규칙 없음.
- API 토큰: **Object Read & Write, 이 버킷만**. 계정 전체 권한 토큰 금지.
- 대시보드(사용자): Cloudflare 대시보드 → **R2 Object Storage** → Create bucket / 버킷 → Settings → **Object lifecycle rules** / R2 화면의 **Manage API tokens**(메뉴 이름은 Q1에서 실제 화면 기준으로 안내).

### 3-6. NetworkPolicy (모든 peer는 namespaceSelector와 podSelector를 **같은 항목 안에서 AND**)
| 정책 | 내용 |
|---|---|
| `backup` 기본 | ingress 전부 차단, egress 아래만 |
| backup egress | kube-dns 53 / `{ns: tenant=true, pod: app.kubernetes.io/component=postgres}` 5432 / `{ns: kubernetes.io/metadata.name=storage, pod: app=garage}` 3900 / ipBlock `0.0.0.0/0` except 10.0.0.0/8·172.16.0.0/12·192.168.0.0/16·100.64.0.0/10·169.254.0.0/16 포트 443 |
| `svc-<svc>` postgres ingress(기존 정책에 peer 추가) | `{ns: kubernetes.io/metadata.name=backup, pod: app.kubernetes.io/component=backup}` 5432 |
| `storage/garage-s3-in`(peer 추가) | `{ns: kubernetes.io/metadata.name=backup, pod: app.kubernetes.io/component=backup}` 3900 |
| `restore-test`(Q7, 임시) | 같은 ns 5432, DNS, 인터넷 443(위 ipBlock), Garage 없음. 훈련 뒤 ns 삭제 |
- 백업 파드 라벨: `app.kubernetes.io/name: backup`, `app.kubernetes.io/component: backup`.
- 시험은 새 연결로(conntrack 함정).

### 3-7. 비밀값
- `~/.infra-secrets/backup.env`(600): `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `CRYPT_PASSWORD`, `CRYPT_SALT`, `HC_BACKUP_URL`, `HC_DRILL_URL`, `GARAGE_BACKUP_KEY_ID`, `GARAGE_BACKUP_SECRET`, `<SVC>_BACKUP_PASSWORD`. 서비스 쪽 값은 `~/.infra-secrets/<svc>.env`의 `BACKUP_PASSWORD`에 같은 값(스크립트가 한 번 생성해 두 파일에 씀).
- `bootstrap/09-backup-secrets.sh`(사용자 실행): crypt·DB 비밀번호는 `openssl rand`, R2 키·healthchecks URL 2개(운영·시험)는 **클립보드 → 스크립트 → 파일**(06-cloudflared-token.sh 방식, 단계마다 안내), Garage 키는 `k exec`의 출력을 바로 파일로. 값은 화면·인자·로그에 나오지 않음. 이미 있는 키는 덮어쓰지 않음(재실행 안전). 끝나면 키 이름 목록만 출력.
- 봉인: `kubeseal --cert ../infra-apps/sealed-secrets-cert.pem --scope strict`(값은 파일→stdin). 커밋 전 gitleaks.
- Claude는 `~/.infra-secrets` 파일 내용을 읽거나 해시하지 않는다(CLAUDE.md). 확인은 클러스터 Secret 키 이름·SealedSecret Synced·실제 접속 성공으로 한다.

### 3-8. 복구 키트: 암호화 디스크 이미지 + Google Drive (G3, v0.6 변경)
USB가 없어 **AES-256 암호화 디스크 이미지(`.dmg`)를 Google Drive에 보관**한다(2026-12-18 사용자 결정, §8-5). 목적은 같다: crypt 비밀번호를 포함한 비밀값 사본을 **관리자 맥도 서버도 아닌 곳**에 둔다. 이 절과 Q1-3·Q7-5·Q9-2·§6의 "맥"은 모두 **관리자 맥**(MacBook Air, `~/.infra-secrets` 원본이 있고 스크립트를 실행하는 곳)이다. 서버(u-server)는 **별도 호스트 맥**(서버 전용, 결정 13) 위의 VM이다. 두 맥은 다른 기계이지만 같은 장소에 있으면 화재·도난 한 사건으로 함께 잃을 수 있으므로, 종이 사본은 두 맥이 있는 장소 밖에 둔다. (2026-12-18 정정: 처음 v0.6 문구는 두 맥을 같은 기계로 잘못 적었다. 설계 결론은 같음)

**(1) 열쇠 두 개는 맥 없이 쓸 수 있어야 한다** (Codex 6차 필수 1)
- **이미지 비밀번호**: 독립적으로 무작위 선택한 단어 6개 이상(또는 무작위 문자열 20자 이상). 다른 곳(특히 Google 계정)과 재사용 금지. **맥 키체인·Google 계정·Drive에 저장 금지.** 사용자가 외우고, 종이 사본을 **두 맥이 있는 장소 밖**에 둔다(같은 집이면 화재·도난 때 함께 잃음).
- **Google 계정 접근**: 맥 없이 로그인할 수 있어야 한다. Q1에서 사용자가 확인: ① Google 비밀번호를 기억하거나 맥 밖에 사본이 있다 ② 2단계 인증 수단이 맥이 아닌 것(휴대폰 등)이다 ③ **백업 코드**(Google 계정 → 보안 → 2단계 인증 → 백업 코드)를 종이로 출력해 이미지 비밀번호 종이와 같은 곳(맥 밖)에 둔다. 이 값들을 키트 이미지 안에만 두면 순환 의존이므로 금지.
- Q9-2에서 종이 사본만으로 실제로 열리는지 확인(이미지 비밀번호를 종이에서 읽어 `verify` 실행).

**(2) 이미지와 마운트** (Codex 6차 필수 2·5)
- 이미지 위치: 맥 로컬 `~/u-server-kit.dmg`(Google Drive 동기화 폴더 밖). 생성 `hdiutil create -size 64m -fs APFS -encryption AES-256 -volname u-server-kit ~/u-server-kit.dmg`.
- **비밀번호는 `hdiutil`이 터미널에서 직접 묻는다**(비표시 입력). 스크립트는 비밀번호를 인자·환경변수·파일·로그로 받지 않고 `set -x`를 쓰지 않는다(`hdiutil` 매뉴얼: 인자는 프로세스 목록 노출). Finder로 열 때 "키체인에 암호 기억"은 끈다. Q1에서 **합성 이미지**(버릴 비밀번호, 내용 없음)로 `!` 실행 시 비표시 입력이 되는지 먼저 확인한다.
- 마운트: 전용 경로 `~/.u-server-kit-mnt`(700, 동기화 폴더 밖) 아래에 실행마다 새 디렉터리, `hdiutil attach -nobrowse -noautoopen -mountpoint <그 디렉터리>`(verify는 `-readonly` 추가). 이미지 안 루트에 `.metadata_never_index`를 두어 Spotlight 색인을 막는다(`write`가 처음 만들 때 생성).
- Time Machine: Q1에서 사용자가 `tmutil destinationinfo`로 설정 여부를, `tmutil isexcluded ~/.infra-secrets`로 원본 제외 여부를 확인(결과만 보고). 설정돼 있고 원본이 제외되지 않았다면 맥 평문 원본이 이미 백업되고 있는 것이므로 별도 과제로 기록. 키트는 스크립트가 복사 **전에** 이미지 안 `u-server-kit/` 폴더에 `tmutil addexclusion`을 걸고 `tmutil isexcluded`로 확인, 실패하면 복사하지 않고 중단. (구현 중 확인: 볼륨 최상위(마운트 지점)에는 `addexclusion`이 Invalid argument — 볼륨 단위 제외는 root `-v`가 필요. 폴더 제외 표시는 이미지 안에 저장된다)
- macOS 27에서 `hdiutil attach`는 `diskutil image attach`로 바꾸라는 deprecated 경고를 낸다(동작은 함, 2026-12-18). 동작하지 않게 되면 스크립트를 바꾼다.
- **잠금과 실행 ID**: `~/.u-server-kit-mnt/lock`을 `mkdir`로 잡는다(이미 있으면 "다른 실행 중 또는 이전 실행 비정상 종료 — 확인 후 수동 삭제"로 중단). 실행 ID = `<YYYYMMDD-HHMMSS>-<PID>`(staging·확정 폴더·마운트 디렉터리 이름에 사용, 충돌 시 중단).
- **정리(trap EXIT·INT·TERM)** (Codex 7차 필수 4):
  - 작업 결과 `RC`와 정리 결과를 따로 기록한다. 신호·오류로 들어오면 원래 실패 상태를 보존(정리가 성공해도 성공으로 바뀌지 않음).
  - 재진입 방지 플래그(정리는 한 번만).
  - **이번 실행이 attach한 장치만** detach: attach 출력에서 장치(`/dev/diskN`)를 기록해 두고 그 장치만 `hdiutil detach` → 실패하면 `-force` 1회 → 그래도 실패하면 "**detach 실패: 장치 /dev/diskN, 수동 정리 `hdiutil detach -force /dev/diskN`, 업로드 금지**"를 출력하고 내려받은 이미지는 **지우지 않는다**.
  - 잠금 해제는 detach 성공 뒤에만.
  - **"통과"·"Drive에 올리세요"는 `RC = 0` 그리고 detach 성공일 때만** 출력. 그 외에는 실패 사유와 비 0 종료.
- **Drive 업로드는 닫힌 암호문 파일만**: `write`가 detach 성공을 출력한 뒤에만 사용자가 `~/u-server-kit.dmg`를 Drive에 올린다(웹 업로드, 또는 Drive 데스크톱 앱 폴더로 **복사**). 마운트 디렉터리·평문 임시 폴더는 동기화 폴더에 두지 않는다. 업로드가 끝나기 전에는 로컬 이미지를 다시 열거나 수정하지 않는다. Drive에서 같은 이름 파일은 새 버전으로 교체.

**(3) `bootstrap/10-recovery-kit.sh`** (**사용자가 `!`로 실행**, 출력은 숫자·파일 이름·판정만. Claude는 이미지·마운트한 키트·Drive 파일의 내용을 읽거나 해시하지 않는다)
- `write` (원자적 작성, Codex 6차 권장·7차 필수 3)
  1. 잠금 → 이미지가 없으면 생성 → 열기(전용 마운트, Time Machine 제외 확인).
  2. **복사 전에 원본 목록 확정**: `~/.infra-secrets/`의 파일(상대 경로 `infra-secrets/<이름>`)과 `~/IdeaProjects/toy_project/<서비스 저장소>/.env` 중 있는 것(`services/<저장소>/.env`, 경로 보존). 목록이 0개면 실패. 이 목록이 `MANIFEST.txt`(파일 이름·상대 경로만, 값·해시 없음)다.
  3. `u-server-kit/.staging-<실행 ID>/`에 목록대로 복사 + `RECOVERY.md`(비밀 없음) + `MANIFEST.txt`.
  4. 검사: staging의 파일 목록(`RECOVERY.md`·`MANIFEST.txt` 제외) = MANIFEST **정확히 일치**(누락 0, 남는 파일 0), 각 파일 원본과 `cmp -s` 일치(`cmp` 종료 코드 1·2 모두 실패). 하나라도 실패하면 staging 삭제 후 실패.
  5. 확정: `mv .staging-<ID> <ID>` → `LATEST.tmp`에 `<ID>` 한 줄을 쓰고 `sync` → `mv -f LATEST.tmp LATEST`(같은 볼륨 안 rename = 원자적) → **rename 성공 뒤에만** 확정 폴더가 3개 이상이면 LATEST가 아닌 오래된 것부터 지워 2개만 남김. 남은 `.staging-*`(이전 중단분)도 이때 삭제.
  6. detach(정리 규칙). `RC = 0`·detach 성공이면 "목록 N개 / 일치 N / 불일치 0, 확정 <ID>, Drive에 올리세요" 출력.
- `verify [--disaster] <Drive에서 내려받은 이미지>` (Codex 6차 필수 3·4, 7차 필수 1·2)
  - 기본 모드(**제작 검증**, 맥 원본이 있을 때): 아래 전부. `--disaster` 모드(**재난 복구 검증**, 원본 없음): 2·5를 건너뛰고 "비교 생략"으로 출력. 재난 때는 이 모드로 키트만 연다.
  1. 업로드 완료 뒤 **Drive에서 별도 경로(`~/Downloads` 등)로 새로 내려받은** 파일을 인자로 받는다. 잠금.
  2. (기본 모드) 내려받은 이미지 = 로컬 `~/u-server-kit.dmg`(`cmp -s`). 불일치·오류면 실패.
  3. 내려받은 이미지를 `-readonly`로 열기(사용자 비밀번호 입력).
  4. **키트만으로 판정**: `LATEST`가 비어 있지 않고 가리키는 폴더가 있음 → 그 폴더의 파일 목록(`RECOVERY.md`·`MANIFEST.txt` 제외) = `MANIFEST.txt` **정확히 일치**, 목록 0개면 실패, 필수 파일(`infra-secrets/backup.env`, `infra-secrets/sealed-secrets-key.yaml`, `RECOVERY.md`) 포함.
  5. (기본 모드) 현재 원본 목록을 write 2와 같은 규칙으로 **다시 수집**해 `MANIFEST.txt`와 정확히 일치하는지(원본에 새 파일이 생겼으면 실패) + 각 파일 원본과 `cmp -s`(종료 코드 1·2 모두 불일치) → 하나라도 다르면 실패(키트가 낡음 → `write` 다시).
  6. **맥 단독 복호화**(Q7-5): 키트의 `backup.env`만으로 rclone 원격을 환경변수(`RCLONE_CONFIG_*`)로 구성(설정 파일 없음, 값 비출력) → `r2crypt:sets/` 최신 세트의 `COMPLETE` 확인 → `jblog.dump`를 **디스크에 쓰지 않고 두 번 읽는다**(덤프는 수 MB라 비용 작음):
     - 1회차 해시: `rclone cat … | shasum -a 256` → `PIPESTATUS` 두 값 모두 0이어야 함(끝까지 읽은 해시) → 값 = 같은 세트 `backup-set.json`의 sha256.
     - 2회차 형식: `rclone cat … | pg_restore -l > /dev/null` → `pg_restore` 종료 코드 0이어야 함. `pg_restore -l`은 TOC만 읽고 끝날 수 있으므로 이때 `rclone`의 종료 코드는 0 또는 SIGPIPE(141)만 허용(그 외는 실패).
     - `tee`·프로세스 치환으로 한 스트림을 나누지 않는다(조기 종료·종료 상태 누락 방지).
     - 평문 덤프 임시 파일이 생기지 않으므로 `rm -P`가 필요 없다(`rm -P`는 APFS·SSD에서 안전 삭제를 보장하지 않으므로 쓰지 않는다).
  7. 정리(정리 규칙): detach 성공 **그리고** `RC = 0`일 때만 내려받은 이미지 `rm`(암호문이라 일반 삭제). 실패면 이미지를 남겨 재시험.
  8. 출력: 모드, 이미지 일치(또는 비교 생략), 키트 파일 N개(누락 0·남는 파일 0), 원본 비교 일치 N / 불일치 0(또는 비교 생략), 최신 세트 이름, COMPLETE 있음, 해시 일치, `pg_restore -l` 성공, detach 성공 → `RC = 0`일 때만 "통과".
- **스크립트 자체 시험**(Q1-3 뒤, 실제 비밀 없이, Codex 7차 권장 3): 합성 원본 폴더(`KIT_SRC_DIR` 등 시험용 경로 덮어쓰기, 가짜 파일)와 합성 이미지로 — ① 정상 write → verify(R2 단계는 `--no-r2` 시험 옵션으로 건너뜀) ② 원본 1개 삭제·추가 후 verify 실패 ③ staging 중 중단(INT) → LATEST 이전 값 유지·다음 write에서 staging 정리 ④ 마운트 안에서 파일을 연 채 detach 실패 → "통과" 미출력·이미지 보존·장치 안내 ⑤ `--disaster` 모드 비교 생략 ⑥ 잠금 중복 실행 거부 ⑦ 내려받기 중단(잘린 이미지) → 비교·열기 실패. 합성 이미지는 시험 뒤 삭제. 큰 덤프의 TOC 조기 종료(141 허용)는 Q7-5 실제 덤프로 확인.
- 갱신 규칙: `~/.infra-secrets` 또는 서비스 `.env` 값이 바뀌면 `write` → Drive 업로드 → `verify`(CLAUDE.md "비밀값"에 추가).
- Drive **버전 기록**에는 예전 이미지(예전 crypt 비밀번호·Sealed Secrets 개인 키 포함)가 남는다. 같은 이미지 비밀번호로 열리므로 "예전 값은 무효"로 위험을 닫지 않는다 → 값 교체 때 Drive의 "버전 관리"에서 예전 버전을 지우는 것을 갱신 절차에 포함(사용자), 유출 대응은 §6.
- USB가 생기면 같은 이미지를 USB에도 복사해 사본을 늘릴 수 있다(선택, 계획 변경 없음).
- Sealed Secrets 키: 키트의 키가 **현재 활성 키**인지는 클러스터 `sealed-secrets` 키 Secret의 인증서 지문과 `infra-apps/sealed-secrets-cert.pem`(공개) 지문이 같은지, 그리고 키트 파일이 그 Secret을 내보낸 것인지(내보낸 날짜 이후 키 갱신 없음: `keyrenewperiod: 0`, 키 Secret 개수 1개)로 확인. 불일치면 사용자 실행으로 다시 내보내기.

## 4. 절차

각 단계 뒤 기록: 커밋, ArgoCD 앱 상태, 파드·Job 상태, 판정 근거. 중단 기준은 §5. 서비스가 실패 상태일 때는 1_infra push를 미룬다(편차 #29).

### Q0. 사전 확인 (읽기만)
1. 앱 전부 Synced/Healthy, `k top node`, 서비스 DB 크기, 버킷 객체 수·크기(Garage CLI는 `-c` 설정 경로로).
2. 서비스마다: 스키마 목록, 객체 소유자, large object·RLS 여부, 확장·`shared_preload_libraries`(pg_stat_statements 없음), 로그 설정(3-3 전제).
3. rclone 이미지 최신 안정판·digest(정적 바이너리 위치·busybox wget 확인), `postgres:18.7` digest. 두 이미지가 restricted·readOnlyRootFilesystem·비 root로 실행되는지.
4. healthchecks 핑 URL 형식(`/start`, `/fail`) 확인.
5. 키트 Sealed Secrets 키 확인 방법(3-8)에 필요한 클러스터 정보(키 Secret 개수·인증서 지문).

### Q1. 사용자 준비 (G 결정 후)
1. R2 사용 신청 → 버킷 `u-server-backup` → 수명 주기 규칙 2개 → 버킷 전용 토큰.
2. healthchecks.io 체크 2개:
   - 운영 `u-server backup`(G5 값): 만든 직후 **Pause**, 설정 "When a paused check receives a ping" = **Ignore the ping, stay in the paused state**(Q9까지 어떤 ping에도 재개되지 않음).
   - 시험 `u-server backup drill`: 일정형 `0 * * * *` Asia/Seoul, Grace 10분(Q6~Q8용, Q9에서 삭제).
3. 키트 준비(G3, 3-8 (1)·(2), 사용자 확인 후 '네/아니요'만 보고): 이미지 비밀번호 정하기·종이 사본을 맥 밖에 보관, Google 계정을 맥 없이 로그인 가능(비밀번호·맥이 아닌 2단계 수단)·백업 코드 종이 출력해 같은 곳에 보관, `tmutil destinationinfo`로 Time Machine 설정 여부, **합성 이미지로 `hdiutil` 비밀번호 비표시 입력 확인**(버릴 비밀번호, 확인 후 삭제). 실제 이미지 생성은 Q7-5 `write`에서. `brew install rclone`(G8).

### Q2. 비밀값 생성·봉인
1. `bootstrap/09-backup-secrets.sh`(사용자 실행) → 키 이름만 확인(`HC_BACKUP_URL`·`HC_DRILL_URL` 둘 다 포함).
2. Garage `backup-ro` 생성·읽기 권한 → 권한 표 확인.
3. SealedSecret: `backup/backup-secrets`, `svc-jblog/jblog-db`·`svc-sample/sample-db`에 `BACKUP_PASSWORD` 추가(기존 키 유지).
4. 커밋 ①: 서비스 SealedSecret 2개만(backup ns는 아직 없음) → Synced·Secret 키 목록에 `BACKUP_PASSWORD` 확인(파드 영향 없음).

### Q3. 차트 변경 (함정: schema와 값을 한 커밋에 바꾸지 않음)
1. 커밋 ②: `values.schema.json`에 `backupRole`(기본 false) + 템플릿(초기화 SQL·env·pg_hba는 `backupRole`일 때만). 기존 두 서비스 렌더 결과 **차이 0**(`helm template` diff) 확인 후 push → 두 서비스 Synced 유지.
2. 커밋 ③: `tenants/jblog`·`tenants/sample` valuesObject `backupRole: true` + networkpolicy(backup → 5432). pg_hba 체크섬 변경으로 **postgres 재시작**(각 수십 초, 공개 서비스 없음) → Ready·파드 env에 `BACKUP_PASSWORD` 존재(값 비출력: `printenv BACKUP_PASSWORD | wc -c`) → jblog 기능 확인 F(06-3 스크립트), sample health.

### Q4. 기존 DB에 계정 만들기
0. 비노출 검증(3-3)을 먼저 통과(`restore-test` ns를 이 단계에서 만들고 Q7까지 유지, Q5-4·Q7도 사용).
1. 서비스마다 3-3 SQL을 stdin으로 실행.
2. 확인: `pg_roles`(rolsuper·createrole·createdb·replication·bypassrls false, 연결 제한 1), `role_table_grants`·시퀀스 권한이 SELECT만, `pg_default_acl` 2줄.
3. 접속 확인은 Q5 네트워크 시험에서(backup ns → postgres).
4. **운영 역할 기준표 기록**: 서비스 역할 4개(owner·app·read·backup)의 `rolcanlogin`·`rolconnlimit`·`pg_db_role_setting`·DB `datacl`·`pg_default_acl`을 표로 남긴다. Q7 복원은 객체 소유자·ACL·데이터를 검증하고, 역할 자체의 설정은 새 클러스터에서 차트 초기화가 만든다 → 전체 복구 훈련(G6)에서 이 표와 비교(§20-3).

### Q5. 백업 앱 설치 (정지 상태)
1. 커밋 ④: `platform/apps/backup.yaml` + `platform/backup/`(`spec.suspend: true`) + `garage-s3-in` peer + `backup/backup-secrets`.
2. 확인: 앱 Synced/Healthy, CronJob `suspend: true`, Job 0개, SealedSecret Synced, `backup-secrets`의 **키 이름 목록**이 3-7 목록과 같음(값 비출력).
3. 네트워크 시험(backup ns 임시 파드, backup 라벨, 새 연결): 허용 — jblog·sample postgres 5432, garage 3900, R2 443, healthchecks 443. 차단 — jblog backend 8080, garage 3903, API 서버 `10.43.0.1:443`·`192.168.64.2:6443`, 호스트 맥 `192.168.64.1`, 라벨 없는 같은 ns 파드에서 postgres 5432.
4. **덤프 동등성**(임시 파드, `restore-test`의 임시 postgres 18.7 사용): **같은 스냅샷**으로 — 서버 파드 안 `postgres` 세션이 `BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT pg_export_snapshot();`을 열어 둔 채 `postgres`와 `<db>_backup` 각각 `pg_dump -Fc --snapshot=<id>` → 역할을 미리 만든 빈 DB 2개에 복원 → ① `pg_dump --schema-only`(소유자·권한 포함) 정규화 diff 0 ② 테이블별 행 수·`md5(string_agg(t::text, '' order by t::text))` 동일 ③ 시퀀스 `last_value`·`is_called` 동일 ④ 함수·트리거 정의(`pg_get_functiondef`·`pg_get_triggerdef`) 동일.
   - **시퀀스 유효 조건**: 시퀀스는 스냅샷과 무관하게 즉시 바뀌므로, 스냅샷을 열기 **직전**과 두 덤프가 **끝난 직후** 시퀀스 값 목록을 각각 기록해 **같을 때만** ③을 유효로 본다(`pg_sequence`에서 모든 시퀀스 `seqincrement > 0`·`seqcycle = false` 확인, 시험 중 `setval`·`ALTER SEQUENCE … RESTART`·`TRUNCATE … RESTART IDENTITY` 금지. 캐시된 `nextval`은 저장된 `last_value`를 바꾸지 않을 수 있으므로 이 조건은 **시퀀스 저장 상태의 동등성 판정에만** 쓰고 "쓰기 없음"의 증명으로 쓰지 않는다). 다르면 그 사이 쓰기가 있었던 것이므로 다시 한다. 시퀀스가 0개인 서비스는 0개로 기록하고 ③ 제외. 이 시험 동안 해당 서비스 migration·infra-apps 변경 금지(공개 서비스가 없어 앱 쓰기는 사실상 없음).

### Q6. 수동 실행
1. `k -n backup get jobs`에 Active 0 확인 → CronJob에서 Job 매니페스트를 뽑아(`--dry-run=client -o yaml`) 이름 `backup-manual-1`, env `HC_MODE=drill`만 바꿔 생성(ArgoCD 비추적, 끝나면 삭제). Q6~Q8의 모든 수동 Job은 이 방식.
2. 통과: Job Complete, **시험 체크에만** 같은 rid의 시작·성공 기록(운영 체크 로그에 새 ping 없음 — 정지·무시 설정이라도 수신 기록이 남는지 사용자 대시보드로 확인), R2에 `sets/<SET>/db/{jblog,sample}.dump`·`.sha256`·`backup-set.json`·`COMPLETE`, `locks/backup.lock` 없음, 버킷마다 `rclone cryptcheck garage:<b> r2crypt:media/current/<b>` 차이 0.
3. 암호화 확인: `r2:`(복호화 없음)로 받은 덤프가 `PGDMP`로 시작하지 않음, 객체 경로는 평문(`sets/…`, `media/…`).
4. `backup-manual-2` → 새 SET, 변경이 없으면 `media/history`에 새 객체 없음.

### Q7. 복원 훈련
1. `restore-test` namespace(임시, PSS restricted, 3-6 정책) + 임시 postgres 18.7(emptyDir) + 복원 파드(rclone + postgres 클라이언트).
2. **DB 전체 복원(운영 복구와 같은 방식, 기준 자료는 덤프와 같은 스냅샷)**:
   - 훈련 세트 만들기: 서비스마다 서버 파드 안 관리자 세션이 `BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT pg_export_snapshot();`을 열어 둔 채, 그 스냅샷으로 **기준 자료**(`pg_dump --schema-only` 소유자·권한 포함 정규화본, 테이블별 행 수·내용 해시, 시퀀스 `last_value`·`is_called`)를 만든다 → 같은 스냅샷 id를 `DUMP_SNAPSHOT_<SVC>`로 준 수동 백업 Job 실행(덤프가 기준 자료와 같은 시점) → Job Complete 뒤 관리자 세션 종료. 비슈퍼유저(`<db>_backup`)가 슈퍼유저가 내보낸 스냅샷을 가져올 수 없으면(Q4-0 환경에서 먼저 확인) 그 시험 동안만 `<db>_backup` 연결 제한을 2로 올려 backup 세션에서 내보낸다. 이 내보내기 세션은 첫 줄에서 `SET idle_in_transaction_session_timeout = 0; SET statement_timeout = 0;`(이 세션만)으로 역할 기본 시간 제한에 끊기지 않게 한다. **성공·실패와 무관하게** 끝나면 세션 종료 → `ALTER ROLE <db>_backup CONNECTION LIMIT 1` → `pg_roles`로 1 확인(기록). 슈퍼유저 내보내기 세션도 같은 SET을 쓴다.
   - 복원: 대상 DB에 서비스 역할 4개(owner·app·read·backup, NOLOGIN)를 먼저 만들고 DB 소유자를 owner로 → 그 세트(COMPLETE 확인, backup-set.json sha256 확인) → `pg_restore --exit-on-error --single-transaction -d <db>`(소유자·권한 포함).
   - 시퀀스는 Q5-4와 같은 유효 조건(스냅샷 직전·훈련 덤프 완료 직후 시퀀스 목록이 같음, 아니면 다시).
   - 판정: 복원본에서 같은 방법으로 만든 자료가 기준 자료와 **전부 같음**(스키마 diff 0, 모든 테이블 행 수·내용 해시, 시퀀스) + jblog `md5(content_md)` = 06-3 P5 ③ 기준값, `_prisma_migrations` 9행. 운영 DB의 현재 상태와는 비교하지 않는다(시점이 다름).
   - 운영 복구 절차 메모(§12-4 갱신): 새 클러스터에서는 차트 초기화가 역할을 만든 상태에서 같은 명령으로 복원한다. 데이터만 확인할 때는 `--no-owner --no-acl`.
3. **미디어 과거 시점 복원**(버킷 내용과 무관하게 항상 실시): 임시 쓰기 키로 `sample-media`에 합성 객체 `p5-drill/<uuid>.txt`(내용 sha256 기록) 업로드 → 수동 백업 S1(COMPLETE) → 합성 객체 삭제 → 수동 백업 S2 → 확인: S2 기준 `media/current`에 없음, `media/history/<D>/sample-media/p5-drill/…`에 있음 → **§12-2 규칙으로 S1 시점 복원**: 복원 파드의 로컬 디렉터리에 `media/current/sample-media` + D(S1 날짜) 이후 `media/history/*/sample-media`를 `--ignore-existing`으로 합침 → 합성 객체 존재·sha256 일치. 기존 객체도 버킷마다 `cryptcheck` 차이 0.
4. 정리: 임시 쓰기 키 삭제, 합성 객체 이력은 수명 주기에 맡김(기록).
5. **복구 키트 최초 작성·검증 + 맥 단독 복호화**(3-8 (3), 사용자 `!` 실행, 출력의 숫자·판정만 확인): `write` → detach 성공 확인 → 사용자가 이미지를 Google Drive에 업로드 → 업로드 완료 뒤 Drive에서 별도 경로로 새로 내려받기 → `verify <내려받은 파일>` 통과(이미지 일치, 키트만으로 파일 목록 확인, 원본 비교 불일치 0, 클러스터 없이 키트의 `backup.env`만으로 최신 세트 `COMPLETE`·`jblog.dump` `pg_restore -l` 성공·해시 = `backup-set.json`, 평문 덤프 파일 없음, detach 성공).
6. `restore-test`는 Q8-7에서도 쓰므로 **Q8 정리 단계에서 삭제**한다.

### Q8. 실패 주입 (CronJob 정지 상태, 모두 `HC_MODE=drill`, 각 경로를 따로 확인)
시험 체크(일정형 매시 정각, Grace 10분)는 정상 실행 뒤 다음 정각+10분까지 신호가 없으면 down + 메일. 각 항목 사이에 정상 수동 실행으로 체크를 up으로 되돌린다.
1. **덤프 실패**: 서비스 목록에 없는 서비스를 넣은 Job → `/start` → dump-status fail → main `/fail` → Job Failed. 판정: 시험 체크 down(실패) 즉시 + 메일, R2에 그 SET 없음, 잠금 없음(잡기 전 종료).
2. **업로드 실패**: R2 엔드포인트를 잘못된 값으로 덮어쓴 Job(엔드포인트는 비밀 아님) → 잠금 생성 단계 실패 → `/fail`. 판정: 실패 알림, COMPLETE 없음, 잠금 없음.
3. **강제 종료(SIGTERM)**: 정상 Job을 미디어 sync 중 `k delete pod` → trap이 자기 잠금 해제 + `/fail`. 판정: 실패 알림, COMPLETE 없음, 잠금 없음.
4. **시작 후 무신호(SIGKILL)**: `TEST_DUMP_SLEEP=300` Job → 시작 ping 확인 → dump init 대기 중 `k delete pod --grace-period=0 --force` → 판정: 시험 체크에 그 rid의 시작만 있고 완료 없음 → 시작 후 Grace(10분)가 지나면 down + 메일, COMPLETE 없음, 잠금 없음(잡기 전).
5. **시작 전 무신호(미기동)**: 정상 실행으로 up 확인 → 존재하지 않는 이미지 태그의 Job(ImagePullBackOff, ping 없음) → 다음 정각+10분에 down + 메일 → Job 삭제. 운영 체크(03:00·Grace 20시간)는 같은 원리로 그날 23:00에 알림.
6. **동시 실행 감지**: 첫 Job을 `TEST_LOCK_HOLD=300`으로 시작 → 로그에서 잠금 획득·확인을 본 뒤(덤프 연결은 이미 끝난 상태) 두 번째 Job 시작 → 늦은 쪽이 잠금 확인·재확인에서 `/fail("concurrent")`, 앞선 쪽 Complete. 판정: COMPLETE 1개, 늦은 쪽 세트 없음. (둘 다 통과하면 감지 실패 → 절차 의존을 문서에 명시하고 Codex 재검토)
7. **CronJob 기한 동작**(G4, 비밀 없는 시험): `restore-test` ns에 busybox CronJob 2개(`*/5 * * * *`, 기한 600초 / 60초)를 `suspend: true`로 만들고 예약 시각을 1회 넘긴 뒤 2분 지나 해제 → 600초는 즉시 1회 실행, 60초는 실행 없음 → 삭제. 기한 초과 시 운영 절차 = 수동 실행 절차(3-2).
8. 정리: 실패 Job 삭제, 불완전 세트 수동 삭제(복구 대상 아님 기록), 마지막 정상 실행으로 시험 체크 up, `restore-test` namespace 삭제 → 남은 파드·PVC·CronJob 0.

### Q9. 활성화와 마무리
1. 운영 체크 확인·재개(사용자): 일정 `0 3 * * *`, 시간대 Asia/Seoul, Grace 20시간, 알림 수신처(메일) 연결, 대시보드 "Send test notification"으로 테스트 메일 수신 → paused-ping 설정을 기본(**Unpause**)으로 바꾸고 Resume → 시험 체크 삭제. 커밋 ⑤: `spec.suspend: false`. 03:00~다음날 02:00 사이에 활성화하면 그날 놓친 실행이 바로 1회 돈다(02:00~03:00이면 03:00 예약 실행). 예약 실행 Complete + 시작·성공 ping 확인, 다음 날 03:00 실행도 확인.
2. 복구 키트 최종본 `write` → Drive 업로드 → `verify`(3-8, Q7-5 뒤 바뀐 값이 있으면 반영). 이번 `verify`는 **종이 사본의 이미지 비밀번호로** 연다(종이 사본 실효 확인). Drive 예전 버전 정리(사용자). 사용자 확인: 종이 사본(이미지 비밀번호·Google 백업 코드)이 맥과 다른 장소에 있음.
3. 문서: docs/01 §12 "적용됨"(결정 7 해소, §12-0, §12-1 suspend 위치·SET·ping, §12-2 SET 날짜, §12-4 복원 명령·역할 선생성), §13 백업 감시(G5), §17 단계 11, §20(편차), docs/04 §7, docs/06 P5 완료·온보딩 체크리스트(backupRole·netpol·backup-ro·목록·객체 키 불변·owner만 객체 생성), docs/README 결정(G1~G8 → 결정 38~45), CLAUDE.md(현재 상태, 비밀값: 키트 갱신, 함정: 백업 수동 실행 규칙), §20-3(분기 복원 훈련, 기존 초기화 SQL `-v` 개선, 전체 복구 훈련 G6).
4. 새 최상위 폴더 없음(`platform/backup`) → 에이전트 deny 목록 변경 없음(확인).

## 5. 중단 규칙과 되돌리기

| 상황 | 조치 |
|---|---|
| Q3 postgres 재시작 후 Ready 안 됨 | 커밋 ③ revert → 이전 pg_hba로 재시작 → 기능 확인. 원인 조사 후 재계획 |
| Q4·Q5-4 권한·동등성 실패 | 권한 보완 계획(Codex) 전까지 Q6 이후 진행 안 함 |
| Q5 네트워크 시험 기대와 다름 | `suspend: true` 유지, 정책 수정 후 재시험 |
| Q6·Q7·Q8 기대와 다름 | `suspend: true` 유지(예약 실행 없음). COMPLETE 없는 세트는 복구 대상 아님 |
| 운영 중 실패 알림 | Job 로그(Loki `namespace=backup`)·healthchecks 기록 확인 → 원인 해결 후 수동 실행. 3일 연속 실패면 조사 계획 |

**전체 되돌리기**(루트 `prune: false`라 파일 삭제만으로는 안 지워짐, 수동 변경 전 autosync 중지 규칙):
1. 커밋: `cronjob.yaml` `spec.suspend: true` → Synced·`suspend: true` 확인 → `k -n backup get jobs`에 Active 0(있으면 끝날 때까지 대기, 급하면 Job 삭제 후 잠금 정리).
2. 06-2 §5 "autosync 중지" 방식(JSON patch, syncPolicy 저장)으로 루트 `platform` → 자식 `backup` 순서로 중지.
3. 커밋: `platform/apps/backup.yaml` 삭제 + push(루트는 중지 상태라 반영 없음).
4. `k -n argocd delete application backup`(finalizer 없으면 리소스가 남음) → `k delete ns backup` → `k get ns backup` NotFound, `k get cronjob,job -A | grep backup` 0, cluster 범위 리소스 없음 확인.
5. 루트 `platform`만 "autosync 복원"(저장한 값, 결정 30의 Git 값과 같음) → 루트 Synced/Healthy, `backup` Application이 다시 생기지 않음 확인.
6. 서비스 쪽: `backupRole`은 남겨도 무해. 비활성화는 `ALTER ROLE <db>_backup NOLOGIN`, Garage `backup-ro` 키 삭제, R2 토큰 폐기·healthchecks 체크 삭제(사용자).

## 6. 위험과 수용

| 위험 | 대응 |
|---|---|
| crypt 비밀번호 분실 → 백업 무용 | 키트 2곳(맥 `~/.infra-secrets` + Google Drive 암호화 이미지), Q7-5로 **Drive에서 내려받은** 키트 단독 복호화 증명 |
| 키트 이미지 비밀번호 분실 → 키트 무용 | 사용자 기억 + 종이 사본(맥과 다른 장소). 맥·Google에 저장 금지. Q9-2에서 종이 사본으로 실제 열기 |
| 맥 손실 후 Google 로그인 불가 → 키트 접근 불가 | 맥이 아닌 2단계 수단 + 백업 코드 종이(맥 밖). Q1-3 확인 |
| Drive 사본 삭제·변조·접근 불능(계정 정지 등) | 삭제·접근 불능: 맥에 원본·로컬 이미지가 남아 있는 동안은 다시 올리면 됨(맥과 동시 손실일 때만 문제, 확률 낮음 수용). USB 생기면 사본 추가. **변조: 잔여 위험(수용)** — 원본이 있을 때는 `verify` 기본 모드의 이미지·파일 비교로 드러나지만, 원본이 없는 재난 때(`--disaster`)는 R2 복호화 성공이 `backup.env`만 증명할 뿐 `sealed-secrets-key.yaml`·서비스 `.env`·`RECOVERY.md`의 무결성은 보장하지 않는다(MANIFEST는 이름만). 비밀번호 없이 의미 있는 변조는 어렵지만 탐지 보장은 없음 |
| Drive 이미지 유출(Google 계정 탈취) — **암호문만** | AES-256 + 무작위 긴 비밀번호로 오프라인 대입 방어, Google 2단계 인증. 이미지 비밀번호가 함께 유출된 증거가 없으면 이미지 비밀번호 교체(새 이미지 `write`)·Drive 예전 버전 삭제 |
| 이미지 **복호화 가능 유출**(이미지 비밀번호도 노출 의심) | 키트의 모든 값이 노출된 것으로 본다: Sealed Secrets 키 갱신·전체 재봉인, R2·Garage·DB·healthchecks·deploy-bot 등 전부 교체. crypt 비밀번호는 바꾸면 기존 백업을 못 여므로 새 crypt 설정·새 R2 경로로 새 백업 시작 후 예전 세트는 보존 기간 뒤 삭제. 별도 계획 + Codex |
| R2 토큰 유출 | 버킷 전용. 유출 시 폐기·재발급·재봉인. 내용은 crypt로 암호화 |
| 맥 잠자기로 며칠 백업 없음 | G4(깨어나면 실행), G5(그날 23:00 알림). RPO = 약 24시간 + 잠든 시간(수용). 03:00~23:00 내내 잠든 날 오탐(수용) |
| 무신호 실패(파드 미기동·SIGKILL·노드 정지) | 일정형 체크가 그날 23:00에 알림, 시작 후 미완료는 Grace 20시간(같은 원리를 시험 체크로 Q8-4·5에서 확인) |
| 잠금 비원자성 | 겹침은 절차로 막음(수동 실행은 CronJob 정지 상태에서만, Active 0), 잠금은 감지용(Q8-6). SET 고유·덮어쓰기 금지 |
| 덤프 계정 권한 누락 | Q5-4 동등성(스키마·권한·행·시퀀스·정의), owner만 객체 생성 전제 |
| 객체 키가 바뀌는 서비스 | 미디어 시점 복원이 깨짐 → 온보딩 때 확인 |
| 비밀값 노출 경로 | `\getenv` + 세션 SET 4줄(활동 조회·로그), Q4-0 합성 값 검증, stdin 봉인, 클립보드 스크립트, 키트는 사용자 실행 |
| R2 무료 범위 초과 | `backup-set.json` 크기 기록, 5GB 넘으면 보고 |

## 7. Codex 검수 요청 항목
1. 4차 필수 3개·권장 3개 반영(§8-4)이 충분한지.
2. 시퀀스 유효 조건(전후 값 같음)으로 동등성 판정이 성립하는지.
3. (6~8차, v0.6) 복구 키트를 USB 대신 암호화 이미지 + Google Drive로 바꾼 것(3-8, §8-5)이 §12-3 목적(맥+서버 동시 손실 대비)을 채우는지, 비밀값 규칙(Claude 비노출, 키체인 저장 금지)과 맞는지, 검증(`verify`·Q7-5)이 충분한지.

## 8. Codex 1차 반영표

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 역할 없는 DB에 `--no-owner`만으로 복원하면 GRANT에서 전체 롤백 | Q7-2: 역할 선생성 + 소유자·권한 포함 복원(운영 복구와 같은 방식), 데이터만 볼 때 `--no-owner --no-acl`. §12-4 갱신 예정 |
| 2 | 필수 | 미디어 과거 시점 복원 미검증, 빈 버킷일 때만 합성 객체 | Q7-3: 항상 합성 객체 → S1 → 삭제 → S2 → S1 시점 복원·해시 비교 |
| 3 | 필수 | init 실패는 ping 없음 → 다음 성공에 가려짐, Q8 알림 미확인 | 덤프 init은 결과 파일만 쓰고 main이 `/fail`. trap(SIGTERM)·시작 ping·Grace 20시간(G5). Q8 세 경로 각각 판정 |
| 4 | 필수 | 20시간 기한이면 23시 이후 복귀 시 건너뜀 | 82800초(23시간), G4 설명·RPO 정정, Q9에서 놓친 실행 동작 확인 |
| 5 | 필수 | 분 단위 SET 충돌, Forbid는 수동 Job을 막지 않음 | SET = 초 단위 시각 + Job 이름, run-id 파일 공유, 세트 존재 시 실패(덮어쓰기 금지)·`--immutable`, R2 잠금 + 수동 실행 규칙, `backoffLimit: 0` |
| 6 | 필수 | 루트 prune false라 파일 삭제로 앱이 안 지워짐 | §5 전체 되돌리기 3단계(suspend → Active 0 → 파일 삭제 + 수동 Application·ns 삭제) |
| 7 | 필수 | psql 변수 전달 방식 미정, 기존 `-v` 복제 위험, `rclone obscure` 인자 | `\getenv`(env에서 읽음), 실패 문장 로그 억제 SET, VERBOSITY terse, `rclone obscure -` stdin. 기존 `-v`는 §20-3 |
| 8 | 필수 | 평문 매니페스트에 values 연결 불가 | `cronjob.yaml`의 `spec.suspend` 직접 관리, docs/01 §12 문구 수정 예정 |
| 권장 | — | 덤프 완전성 검증 보강 | Q0-2 소유자·스키마·LO·RLS, Q5-4 시퀀스·함수·트리거·권한 비교 |
| 권장 | — | 미디어 불변 키 전제 | 3-2 전제 명시, 온보딩 체크리스트 |
| 권장 | — | NetworkPolicy 셀렉터 정확히 | 3-6 같은 항목 AND, 실제 라벨 키, 기존 정책에 좁은 peer 추가 |
| 권장 | — | 키트 해시 비교 규칙 충돌, postgres Secret 체크섬 없음 | 키트는 사용자 실행 `cmp -s`(숫자만 출력), 3-3 비밀번호 교체 절차(재시작 + ALTER ROLE + 봉인 2곳) |

### 8-2. Codex 2차 반영표

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 비원자적 잠금으로 공유 미디어 경로 보호 불가, 충돌 시험 없음 | 겹침은 **절차로 금지**(수동 실행은 CronJob 정지 상태 + Active 0에서만, 활성화 뒤에도 정지 커밋 → 수동 → 해제), 잠금은 감지용(생성 후·sync 전·COMPLETE 전 재확인), Q8-4 동시 실행 감지 시험 |
| 2 | 필수 | 시작 신호가 덤프 뒤라 init·미기동 실패가 다음 성공에 가려짐 | `/start`를 첫 init(`tools`)로 이동, G5를 **일정형(Cron) 체크**로 변경(그날 성공이 없으면 그날 밤 알림), Q8-5 무신호 시험(ImagePullBackOff) |
| 3 | 필수 | `pg_stat_activity` 노출 | 세션 `track_activities = off`·`log_min_duration_statement = -1` 추가, 세 경우(새 DB·기존·교체) 같은 블록, Q4-0 합성 비밀번호 비노출 검증(활동 조회 수집·로그·출력 0건) |
| 4 | 필수 | 되돌리기에 autosync 제어 없음 | §5 6단계: suspend → 루트·자식 autosync 중지 → 파일 삭제 → Application·ns 수동 삭제·확인 → 루트 autosync 복원 → 재생성 안 됨 확인 |
| 권장 | — | 23시간 기한 설명·시험 | G4에 02:00~03:00 공백 명시, Q8-6 busybox CronJob 기한 이내·초과 시험, Q9 활성화 시각별 동작 |
| 권장 | — | 동등성 기준 시점 | Q5-4 `pg_export_snapshot` 공유 스냅샷, Q7 운영 비교는 `pg_stat_database` 쓰기 카운터가 같을 때만 |
| 권장 | — | 역할 설정 검증 범위 | Q4-4 운영 역할 기준표(LOGIN·연결 제한·역할 설정·datacl·default acl), Q7은 소유자·ACL·데이터만, 역할 설정은 G6 전체 복구에서 |
| 권장 | — | 실패 시 잠금 해제 | 덤프 실패는 잠금 전 종료, trap은 내용이 자기 ID일 때만 해제, Q8-1~3 잠금 없음 판정 |

### 8-3. Codex 3차 반영표

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | Q7 쓰기 카운터 비교는 덤프 시점 동등성을 보장 못함 | 카운터 조건 삭제. 관리자 세션이 내보낸 스냅샷으로 기준 자료 생성 + 같은 스냅샷으로 훈련 덤프(`DUMP_SNAPSHOT_<SVC>`), 복원본 = 기준 자료 전부 일치. 비슈퍼유저 스냅샷 가져오기 불가 시 대체 경로 |
| 2 | 필수 | Pause가 첫 ping에 풀림, 무신호 시험 기준 상태 불명확 | 운영 체크는 Pause + "Ignore the ping"으로 Q9까지 정지, Q6~Q8은 **시험용 체크**(매시 정각, Grace 10분, `HC_MODE=drill`), 각 시험 사이 정상 실행으로 up 복귀, Q9에서 운영 체크 재개·시험 체크 삭제 |
| 3 | 필수 | 시작 ping 시점에 실행 ID 없음, rid는 UUID | tools init이 SET·UUID 생성 후 `/start?rid=<UUID>`, 이후 같은 rid, SET은 본문 |
| 권장 | — | 시작 후 무신호 시험 | Q8-4 `TEST_DUMP_SLEEP` + 강제 삭제(SIGKILL) → 시작 후 Grace 경과 알림 |
| 권장 | — | 비노출 검증의 관측 대조 | Q4-0 슈퍼유저 수집 + 대조 문자열 관측 확인 + 비밀번호 문장 뒤 `pg_sleep` |
| 권장 | — | 역할 개수 | Q4-4 "서비스 역할 4개(owner·app·read·backup)" |

### 8-4. Codex 4차 반영표

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 공유 스냅샷이 시퀀스 값을 고정하지 않음 | Q5-4·Q7-2: 스냅샷 직전·덤프 완료 직후 시퀀스 목록이 같을 때만 유효(증가 전용, setval 작업 없음 확인), 다르면 재시험, 0개면 제외·기록, 시험 중 migration·값 변경 금지 |
| 2 | 필수 | `HC_DRILL_URL` 수집·보관 경로 없음 | 3-7 목록·스크립트 수집 대상, Q2 확인, Q5 Secret 키 목록 확인, Q6 시험 체크에만 ping |
| 3 | 필수 | 키트 작성이 Q7-5보다 늦음, `restore-test` 삭제 후 재사용 | Q7-5 앞에 키트 최초 작성·검증, Q9-2는 최종본. `restore-test` 삭제를 Q8-8로 이동 |
| 권장 | — | 대체 스냅샷 세션 유지·복구 | 내보내기 세션만 시간 제한 0, 성공·실패 무관 연결 제한 1 복구·확인 |
| 권장 | — | 운영 체크 설정·알림 경로 | Q9-1 일정·시간대·Grace·수신처 확인 + 테스트 알림 |
| 권장 | — | 시험 번호 참조 | 위험표 Q8-6 |
- Codex 5차 **승인**(필수 없음). 권장 3(시퀀스 단조성 확인·판정 범위, 동시 실행 시험을 잠금 유지 후크로 재현, G4 시험 번호) 반영.

### 8-5. v0.6 변경: 복구 키트 USB → 암호화 이미지 + Google Drive (2026-12-18)

| 항목 | v0.5 | v0.6 |
|---|---|---|
| 이유 | — | 사용자에게 USB가 없음. 사용자 선택: Google Drive(A안: 이미지+클라우드 / B: 비밀번호 관리자 / C: 키트만 연기 중 A) |
| 보관 | 암호화 USB(APFS 암호화) | 로컬 `~/u-server-kit.dmg`(AES-256) + Google Drive 사본 |
| 열쇠 | USB 비밀번호(키체인 저장 안 함) | 이미지 비밀번호: 사용자 기억 + 종이 사본(맥과 다른 장소), 키체인·Google·Drive 저장 금지 |
| 검증 | USB에 쓴 직후 원본 비교 | `write` 직후 원본 비교 + **Drive에서 새로 내려받은 이미지** 바이트 비교·내용 비교(`verify`) + 그 이미지로 맥 단독 복호화(Q7-5) |
| 새 위험 | — | 제3자 클라우드 보관(Google 계정 탈취 → 오프라인 대입), 이미지 비밀번호 분실(§6) |
| 바뀐 곳 | — | §0, G3, 3-1, 3-8, Q1-3, Q7-5, Q9-2, §6 |
| 승인 후 갱신(Q9-3에 포함) | — | docs/00 §(비밀값 표 "복구 키트" 행·체크리스트 "선택: 암호화 USB"), docs/01 결정 18 문구·결정 40(과거 기록 보존, "v0.6 변경" 덧붙임)·§9-4 손실 표("USB 없음/있음" → "키트 사본 없음/있음(Drive 이미지 또는 USB)")·§12-0·§12-3·§17·§18 USB 문구, docs/README 결정(v0.6 변경 추가, 과거 이력 보존), CLAUDE.md 비밀값(**마운트한 키트·Drive 이미지도 내용 읽기·해시 금지, 사용자 실행 비교만**, 키트 갱신 절차) |

#### Codex 6차(v0.6) 반려 → 반영

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | Google 계정 접근 복구 경로 없음(맥 손실 시) | 3-8 (1): 맥 아닌 2단계 수단·백업 코드 종이(맥 밖), 키트 안에만 두기 금지. Q1-3 확인, §6 행 추가 |
| 2 | 필수 | 마운트 중 평문 보호·실패 시 정리 | 3-8 (2): 전용 마운트 경로(700), `.metadata_never_index`, Time Machine 확인·제외, trap detach·force 재시도·실패 시 "업로드 금지" |
| 3 | 필수 | verify가 이미지를 지운 뒤 Q7-5가 다시 엶, 필수 파일·0개 판정 없음 | verify 한 흐름(다운로드 → 이미지 비교 → 읽기 전용 열기 → 키트만으로 MANIFEST·필수 파일 → 원본 비교 → 맥 단독 복호화 → detach → 삭제), `cmp` 오류도 실패 |
| 4 | 필수 | `rm -P`는 안전 삭제 보장 아님 | 평문 덤프를 디스크에 쓰지 않음(`rclone cat` → 파이프 `pg_restore -l`·해시), 암호문 이미지는 일반 `rm`, `rm -P` 삭제 |
| 5 | 필수 | 업로드 대상을 닫힌 암호문으로 고정 | detach 성공 뒤에만 업로드, 마운트·평문 폴더 동기화 금지, 업로드 중 수정 금지, 별도 경로로 내려받기 |
| 6 | 필수 | 문서 갱신 지점 누락 | 위 "승인 후 갱신" 행(docs/00, docs/01 결정 18·§9-4·§12-0·§17·§18, README, CLAUDE.md 키트 읽기 금지) |
| 권장 | — | 비밀번호 입력 사전 검증 | Q1-3 합성 이미지로 비표시 입력 확인, 인자·환경변수·로그·`set -x` 금지 |
| 권장 | — | 비밀번호 강도 | 독립 무작위 단어 6개+ 또는 무작위 20자+, 재사용 금지, Q9-2 종이 사본으로 실제 열기 |
| 권장 | — | 유출 구분·Drive 위험 | §6: 암호문만 유출 / 복호화 가능 유출 / 삭제·변조·접근 불능 구분, Drive 예전 버전 삭제를 갱신 절차에 포함 |
| 권장 | — | 원자적 작성 | staging → 비교 → `mv` 확정 → `LATEST` → 최근 2개 보존 |

#### Codex 7차(v0.6) 반려 → 반영

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 동시 파이프(`tee`)의 전체 소비·종료 상태 | verify 6: 두 번 읽기(해시는 `PIPESTATUS` 모두 0, 형식은 `pg_restore` 0 + `rclone` 0/141만), `tee` 금지 |
| 2 | 필수 | 원본 없으면 verify가 먼저 실패 | 기본(제작) / `--disaster`(재난) 모드 분리, 비교 생략 출력 |
| 3 | 필수 | MANIFEST 완전성, LATEST 원자성 | 복사 전 원본 목록 확정(경로 보존) → 복사본 = 목록 정확히 일치, `LATEST.tmp` + `sync` + rename, rename 뒤에만 과거 세대 삭제 |
| 4 | 필수 | trap이 detach 성공과 작업 성공을 섞음 | RC·정리 결과 분리, 재진입 방지, 자기 장치만 detach, "통과"는 RC 0 + detach 성공일 때만, detach 실패 시 이미지 보존·장치·수동 정리 안내 |
| 5 | 필수 | §6 변조 탐지 과대 주장 | 원본 없는 재난 때 키트 전체 무결성 탐지 보장 없음 → 잔여 위험(수용)으로 명시 |
| 권장 | — | Time Machine 단정 | 설정 여부·원본 제외 여부 구분, 마운트 제외를 복사 전 `isexcluded`로 확인 |
| 권장 | — | 동시 실행·이름 충돌 | `mkdir` 잠금, 실행 ID = 시각 + PID |
| 권장 | — | 실패 경로 합성 시험 | 3-8 "스크립트 자체 시험" ①~⑦ |
- Codex 8차 **승인**(필수 없음). 권장 1(verify 기본 모드에서 원본 목록 재수집·MANIFEST 일치) 반영.
- 참고: 맥 `pg_restore`는 libpq 19.0(`/opt/homebrew/opt/libpq/bin`) → 18.7 덤프 읽기 가능.

## 9. 진행 기록

### 9-1. 보류 (2026-12-17)
- 사용자가 G1~G8 추천안을 확정(결정 38~45)하고 구축을 지시했으나, Q0 진행 중 R2 용량·요금을 확인한 뒤 **"백업 계획은 차후에 진행"**으로 보류. 클러스터·GitHub·Cloudflare 변경 없음(읽기만 실행).
- 재개할 때: Q0 전체를 다시 실행(아래 값은 참고용, 시점이 지나면 달라짐) → Q1(사용자 준비)부터.

### 9-2. Q0 일부 결과 (읽기만, 2026-12-17 14:16Z)
- 앱 13개 Synced/Healthy, `k top node` 339m(8%)·3603Mi(31%).
- DB: jblog 9310kB·테이블 23·시퀀스 8, sample 7934kB·테이블 2·시퀀스 2. 둘 다 스키마 `public`만, 테이블 소유자 owner만, large object 0, RLS 0, `shared_preload_libraries` 비어 있음(pg_stat_statements 없음), 로그 `error/none/-1`. 모든 시퀀스 `seqincrement > 0`·`seqcycle = false`.
- jblog `public`의 `postgres` 소유 함수 31개는 모두 확장(pg_trgm) 소속(`pg_depend` deptype e), 확장 소유자 `plpgsql`=postgres·`pg_trgm`=jblog_owner, 사용자 트리거 0 → pg_dump는 `CREATE EXTENSION`으로 처리(3-3 전제 "owner만 객체 생성"과 충돌 없음, 재개 시 Q5-4에서 확인).
- Garage(`dxflrs/garage:v2.6.0`, CLI는 `/garage -c /etc/garage/garage.toml`): 버킷 `jblog-media`·`sample-media` 모두 객체 0·크기 0, 쿼터 각 5GiB. 키 4개(`*-media-rw`·`*-media-ro`), 백업 키 없음.
- 남은 Q0 항목: 이미지 digest·실행 확인(rclone·postgres), healthchecks URL 형식, Sealed Secrets 키 확인 방법, 비슈퍼유저 스냅샷 가져오기 가능 여부(Q4-0 환경).

### 9-3. R2 용량·요금 확인 (공식 요금 페이지 2026-12-15 갱신본)
- 무료(매달): Standard 저장 **10GB-월**, Class A 100만 회, Class B 1,000만 회, 내려받기·삭제 무료. Infrequent Access는 무료 범위 없음(최소 30일 보관 요금) → **Standard 사용**.
- 초과 요금: Standard 저장 GB-월당 0.0185달러(2027-01-01 이후 새 가입은 처음부터, 기존 계정은 2027-03-15부터. 그 전 기존 계정 0.015달러), Class A 100만 회당 4.50달러, Class B 0.36달러. GB-월 = 일별 최대 사용량의 30일 평균, 단위 올림.
- 예상 사용량: 수명 주기 규칙으로 오래된 것이 지워져 저장량은 "덤프 크기 × 30일 + 미디어 전체 + 37일 내 삭제 미디어"에서 멈춤. 현재 약 0.06GB-월. 10GB를 넘는 주된 원인은 미디어(쿼터 합 10GiB). 운영 중 5GB 초과 시 보고(보존 기간·쿼터 조정 또는 요금 수용).


### 9-4. 재개 (2026-12-18, 사용자 지시) · Q0 전체 재실행 (읽기만, 12:10Z~)
- 앱 13개 Synced/Healthy, Running·Succeeded가 아닌 파드 0, `k top node` 387m(9%)·2933Mi(25%).
- DB: §9-2와 같음(jblog 9310kB·테이블 23·시퀀스 8·`_prisma_migrations` 9행, sample 7934kB·테이블 2·시퀀스 2). 스키마 `public`만, 테이블 소유자 owner만, large object 0, RLS 0, 사용자 트리거 0, `shared_preload_libraries` 비어 있음, 로그 `error/none/-1`, 시퀀스 모두 증가·비순환. 확장 jblog `plpgsql=postgres,pg_trgm=jblog_owner`, sample `plpgsql=postgres`. 역할은 서비스마다 owner·app·read 3개(backup 없음).
- Garage: 버킷 2개 객체 0·크기 0·쿼터 5GiB, 키 4개(`*-media-rw`·`*-media-ro`), 백업 키 없음.
- 이미지(서버 x86_64 → amd64):
  - `rclone/rclone:1.76.1`(GitHub 최신 안정판 v1.76.1, 2026-12-09) 인덱스 digest `sha256:62dae32d3bf7a5d665b6bdb184ae8a154f94a4ef3481de0172d9f25768166134`(amd64 `sha256:4210019c…7203417`). Alpine 3.25, 바이너리 `/usr/local/bin/rclone` 정적(ldd: not a dynamic program), `wget` = `/usr/bin/wget` → busybox 1.38, 이미지 USER 없음(→ 매니페스트에서 `runAsUser` 지정). 맥 docker에서 `--read-only --user 65532 --cap-drop ALL`로 `rclone version`·hc-ping.com HTTPS 접속 확인, 설정 경로는 `HOME`(예: `/tmp`) 기준.
  - `postgres:18.7` = 클러스터 실행 중 digest `sha256:64c8b0d31e4ab6ea665e8426ea406a94bf52de3c05b3a4a8bf713704eefa9328`. `--read-only --user 999 --cap-drop ALL`로 `pg_dump`·`pg_restore` 18.7 실행 확인.
- healthchecks(공식 문서 2026-12-18): `https://hc-ping.com/<uuid>`, `/start`, `/fail`, `/<0-255>`, `?rid=<UUID 정규형>`(start·success 짝), HEAD/GET/POST(본문 100kB), 체크당 분당 5회 이하. 일시정지 체크 설정 "Pinging a Paused Check" → **"Ignore the ping, stay in the paused state"**. Cron 체크 = Cron Expression·Server's Time Zone·Grace Time. 계획(§2 G5, Q1-2)과 일치.
- Sealed Secrets: 키 Secret 1개(`kube-system/sealed-secrets-keyqwsfk`, 2026-12-09, active), 인증서 SHA256 지문 `23:4E:9B:07:…:E8:ED:0B` = `infra-apps/sealed-secrets-cert.pem`(만료 2036-12-06), 컨트롤러 `--key-renew-period 0`. → 3-8 확인 방법 그대로 사용 가능.
- 남은 Q0 항목: 비슈퍼유저 스냅샷 가져오기는 계획대로 Q4-0 환경에서 확인.
- 판정: **Q0 통과**, 계획 변경 없음. 다음 Q1(사용자 준비).

### 9-5. Q1 사용자 준비 (2026-12-18)
- R2: 구독 추가(무료 범위, 결제 0), 버킷 `u-server-backup`(Automatic 위치 = Asia Pacific, Standard), 수명 주기 `expire-sets-30d`(`sets/`)·`expire-media-history-37d`(`media/history/`) + 기본 `Default Multipart Abort Rule`. API 토큰은 Q2 스크립트 실행 때 발급.
- healthchecks: `u-server backup`(Cron `0 3 * * *`, Grace 20시간, Pause)·`u-server backup drill`(Cron `0 * * * *`, Grace 10분) 생성. **처음 만든 두 체크의 핑 URL이 채팅 캡처에 노출 → 지우고 다시 만들기로 함**(재생성 확인 대기). 같은 캡처에 기존 `u-server heartbeat` URL도 노출됨 → 사용자 결정: 지금은 교체하지 않음(별도 과제).
- 키트(3-8 (1)·(2)): 사용자 확인 — Google 계정을 맥 없이 로그인 가능·2단계 수단·백업 코드 확인. Time Machine `No destinations configured`(설정 없음), `~/.infra-secrets`는 `[Included]` → Time Machine을 켜게 되면 제외 여부 재결정(§20-3 후보).
- 관리자 맥 `rclone v1.76.1`(brew, `/opt/homebrew/bin/rclone`) 설치(결정 45). 맥 `pg_restore` libpq 19.0.
- 정정: 관리자 맥(MacBook Air)과 서버 호스트 맥은 다른 기계(3-8 첫 문단).

### 9-6. Q1 완료 · Q2 스크립트 준비 (2026-12-18)
- Q1 마무리(사용자): 두 백업 체크 다시 만듦(노출된 URL 폐기), 키트 이미지 비밀번호 결정·종이 보관.
- `bootstrap/09-backup-secrets.sh`(init·clip·garage·check·seal·names)와 `bootstrap/10-recovery-kit.sh`(write·verify·selftest·prompt-test) 작성. Codex 스크립트 검수 1차 반려(필수 7: 봉인 실패 전파, Garage 키 재개, 키 ID 출력, `bash -x` 노출, 필수 덤프, `backup-set.json` 계약, attach 후 장치 식별 실패) → 2차 반려(필수 1: 기존 이미지 암호화 확인) → **3차 승인**.
- 10 selftest **18개 통과**(합성 자료, 관리자 맥 macOS 27): ①정상 ②원본 추가·삭제·값 변경 감지 ③staging 중단 후 LATEST 유지·정리 ④detach 실패 시 통과 미출력·이미지 보존·잠금 유지 ⑤`--disaster` ⑥잠금 ⑦잘린 이미지 ⑧R2 경로(로컬 폴더, 같은 crypt 설정, docker postgres 18.7 실제 덤프): 정상·COMPLETE 없는 최신 세트 건너뜀·필수 덤프 없음·목록 불일치·해시 불일치·손상 덤프 ⑨비암호화 이미지 거부 ⑩`--no-r2` 일반 실행 거부. `bash -x`로 실행해도 추적은 `set +x` 한 줄.
- 09는 가짜 폴더로 init(재개 양방향)·clip(형식·중복·같은 URL 거부, 클립보드 비움)·names 확인. garage·check·seal은 사용자 실행 때 처음 돈다.
- 구현 중 확인: `tmutil addexclusion`은 볼륨 최상위에 쓸 수 없음 → 이미지 안 폴더에 표시(3-8 반영). `hdiutil attach` deprecated 경고(동작함). `hdiutil isencrypted`는 알고리즘을 표시하지 않음 → 생성 시 AES-256 지정으로 보장.
- 다음: 사용자 `prompt-test`(Q1-3 비밀번호 비표시 입력 확인) → Q2(R2 API 토큰 발급 → 09 init·clip·garage·check·seal).

### 9-7. Q2 완료 (2026-12-18)
- Q1-3 `prompt-test`(사용자): 비밀번호 비표시, 팝업 없이 터미널에서 입력 → 통과.
- 09 실행(사용자, 별도 터미널, 22:21~): `init` → `clip` 5개(R2 Account API token `u-server-backup`: Object Read & Write, 버킷 `u-server-backup`만) → `garage`(키 `backup-ro`, `jblog-media`·`sample-media` R만, 버킷 생성 불가) → `check` → `seal`. `~/.infra-secrets/backup.env`(600) 키 11개, `jblog.env`·`sample.env`에 `BACKUP_PASSWORD`.
- `check` 첫 실행에서 "예상 밖 권한" 오판 → 원인: 맥 `awk -v` 값의 줄바꿈 오류(빈 출력을 실패로 판정). 실제 권한은 정상. 수정 `e0b9a0f` 후 `check 통과`·`seal 완료`.
- 커밋 ① `bc9e6b0`: `tenants/{jblog,sample}/sealed-db.yaml`에 `BACKUP_PASSWORD` 한 줄씩(기존 키·암호문 그대로). `tenants` Synced/Healthy, SealedSecret Synced=True, Secret 키 목록에 `BACKUP_PASSWORD`(키 5개), svc-jblog·svc-sample 파드 시작 시각·재시작 수 변화 없음.
- `platform/backup/sealed-backup.yaml`(키 11개)은 작성만 하고 커밋하지 않음 → Q5 커밋 ④.
- 다음: Q3 차트 변경(커밋 ② schema·템플릿 기본 false, 렌더 차이 0 → 커밋 ③ `backupRole: true` + netpol, postgres 재시작).

### 9-8. Q3 완료 (2026-12-18)
- 커밋 ② `b07c7be`(차트): schema `platform.db.backupRole`(boolean, 필수 아님) + `values.yaml` 기본 false + 템플릿(초기화 SQL 3-3 블록 `\getenv`·세션 SET 4줄·`\set VERBOSITY terse`, env `BACKUP_PASSWORD`, pg_hba `host <db> <db>_backup 10.42.0.0/16 scram-sha-256`). 두 서비스 실제 값(infra-apps 값 파일 + valuesObject)으로 `helm template` **렌더 차이 0** → push 후 svc-jblog·svc-sample `b07c7be` Synced/Healthy, 파드 변화 없음.
- push 전 docker 확인(postgres 18.7, 렌더된 `10-roles.sh`, 합성 비밀번호, `log_statement=all`): 초기화 오류 0, `jblog_backup` LOGIN·연결 1·특수 권한 없음, 역할 설정 3개, 기본 권한 2줄, TCP scram 접속 성공(`default_transaction_read_only=on`), 로그에 합성 비밀번호 0건.
- 커밋 ③ `2323b2b`(13:49:16Z): `tenants/{jblog,sample}` valuesObject `db.backupRole: true`, `postgres-in`에 `{ns backup, pod component=backup}` 5432 규칙(같은 항목 AND). 렌더 차이는 pg_hba 1줄·체크섬·env·SQL 17줄뿐.
  - postgres 재시작: jblog 13:49:27Z 시작 → Ready 13:49:33Z, sample 13:49:24Z → 13:49:33Z. migration hook 재실행 "No pending migrations"(jblog)·"No migrations to run"(sample).
  - 확인: 3개 앱 Synced/Healthy/Succeeded, 파드 env `BACKUP_PASSWORD` 있음(길이만), pg_hba 줄·`pg_hba_file_rules` 로드 1, `postgres-in` 규칙 2개, backend·frontend 재시작 없음.
  - 기능 확인 F(스크립트 재작성: 파드 직접 port-forward·포트 사용 확인·kubectl 직접 종료, 검색어는 현재 제목 단어 `delta`): 변경 전후 결과 동일(health 200, 검색 포함, frontend healthz·글 페이지 200·제목, md5 `8f0bf908…`, `_prisma_migrations` 9). jblog backend `level 50` 1건 = 13:49:31Z postgres 재시작 중 캐시 갱신 작업자 DB 오류(일시, Ready 뒤 0). sample backend Ready, 재시작 수 그대로.
- 다음: Q4 기존 DB에 `<db>_backup` 계정 생성(먼저 Q4-0 비노출 검증, `restore-test` ns 생성).

### 9-9. Q4 완료 (2026-12-18)
- Q4-0 환경: `restore-test` namespace(PSS restricted, default-deny + 같은 ns 5432 + DNS + 인터넷 443, git 비관리 — Q8-8에서 삭제) 13:51Z 생성. 임시 postgres 18.7(운영 digest, 비 root 999, 읽기 전용 루트, 로그 설정 기본값 error/none/-1). 시험 DB는 jblog 축소판(owner 역할·DB·serial 테이블 1).
- 실행 SQL = **커밋 ③ 렌더의 초기화 ConfigMap에서 뽑은 백업 블록 17줄 그대로**(jblog·sample 각각). 시험과 운영이 같은 SQL.
- **Q4-0 비노출 검증 통과**: 슈퍼유저 수집기 `pg_stat_activity` 0.1초 간격 45초(82줄). 대조 문자열(`SELECT pg_sleep(2), '<대조>'`) 관측 20건 → 관측 유효. 합성 비밀번호로 ①정상 생성 ②실패(중복 생성, 계속) ③실패(ON_ERROR_STOP, rc 3) ④비밀번호 교체(`ALTER ROLE … PASSWORD`), 각 비밀번호 문장 직후 `pg_sleep(2)` → 합성 값 **수집 0 / 서버 로그 0 / psql 출력 0**. 실패 시 서버 로그에는 `ERROR: role … already exists`만, STATEMENT 줄 없음.
- **비슈퍼유저 스냅샷 가져오기: 가능** — 슈퍼유저가 `pg_export_snapshot()`으로 내보낸 스냅샷으로 `jblog_backup`의 `pg_dump --snapshot -Fc` 성공(TABLE DATA 1). → Q7-2 대체 경로(연결 제한 2) 불필요. 쓰기 시도는 read-only로 거부.
- **운영 적용** 13:53Z: `k exec -i <svc>-postgres-0 -- psql -U postgres -d <db> -v ON_ERROR_STOP=1 -f -` + 블록 stdin(비밀번호는 파드 env `BACKUP_PASSWORD`를 `\getenv`). 두 서비스 rc 0, 출력 14줄(SET 4·CREATE ROLE 1·ALTER ROLE 3·GRANT 4·ALTER DEFAULT PRIVILEGES 2), PASSWORD 포함 줄 0, ERROR 0. 이후 postgres 로그 ERROR·STATEMENT·backup 줄 0.
- Q4-2 확인(두 서비스 같음): 특수 권한 false, 연결 제한 1, LOGIN, 테이블 권한 SELECT만(jblog 23/23, sample 2/2), 시퀀스 SELECT 전부(jblog 8, sample 2)·USAGE 0·UPDATE 0, `pg_default_acl` 2줄.
- **Q4-4 운영 역할 기준표**(G6 전체 복구 훈련에서 비교):

| 서비스 | 역할 | LOGIN | 연결 제한 | 역할 설정 |
|---|---|---|---|---|
| jblog·sample 공통 | `<db>_owner` | t | 5 | lock_timeout=10s, statement_timeout=5min |
| | `<db>_app` | t | 20 | - |
| | `<db>_read` | t | 2 | default_transaction_read_only=on, statement_timeout=30s, idle_in_transaction_session_timeout=60s |
| | `<db>_backup` | t | 1 | default_transaction_read_only=on, statement_timeout=30min, idle_in_transaction_session_timeout=10min |

  - datacl: `<db>_owner=CTc`, `<db>_app=c`, `<db>_read=c`, `<db>_backup=c` (모두 grantor `<db>_owner`, PUBLIC 없음)
  - default ACL(owner): 함수(전체) `owner=X, app=X` / public 시퀀스 `app=rU, backup=r` / public 테이블 `app=arwd, read=r, backup=r`
- 정리: 시험 파드·Secret·합성 값 삭제, `restore-test` ns와 NetworkPolicy 3개는 유지(Q5-4·Q7·Q8). 접속 확인은 Q5 네트워크 시험에서.
- 다음: Q5 백업 앱 설치(정지 상태) — `platform/backup/` 매니페스트(CronJob suspend·스크립트·NetworkPolicy·quota) 작성 + Codex 검수, `garage-s3-in` peer, 커밋 ④.

### 9-10. Q5 완료 (2026-12-18)
- 작성: `platform/apps/backup.yaml`(ops와 같은 형식, PSS restricted), `platform/backup/`{`config.yaml`(SERVICES·BUCKETS·common/tools/dump/upload.sh), `cronjob.yaml`(suspend true, 03:00 Asia/Seoul, Forbid, 기한 82800, backoffLimit 0, deadline 7200, 컨테이너별 Secret 키만, ephemeral-storage 명시), `networkpolicy.yaml`, `quota.yaml`, `sealed-backup.yaml`}, `storage/garage-s3-in`에 backup peer. 구현 편차 (a)~(e)는 §3-2.
- push 전 로컬 docker 시험(운영 이미지 digest, user 65532, 읽기 전용 루트, cap drop ALL, DB = postgres 18.7 + Q4와 같은 백업 계정 SQL, Garage·R2 = rclone local + 같은 crypt 설정): A 정상(덤프 2·sha256·backup-set.json·COMPLETE, 잠금 해제, cryptcheck 0, 객체 `.bin`·머리말 `RCLONE`, backup-set.json이 키트 검증 규칙 통과) / B1 변경 없는 재실행 history 0(처음엔 전 파일 이동 → `--size-only`로 수정) / B2 삭제 1개만 history / C 덤프 실패 rc 1·세트·잠금 없음 / D 남의 새 잠금 → concurrent rc 1·잠금 유지 / E 잠금 유지 중 SIGTERM → 잠금 해제·/fail 경로·rc 143 / F 3시간 넘은 잠금 무시 / H `HC_MODE=drill`에서 /start·성공 ping이 시험 URL로만, 같은 rid, 본문 SET / I1·I2 잠금·세트 조회만 실패(시험용 rclone 래퍼) → 조회 오류 감지·rc 1·세트 없음·잠금 없음 / J 30MB 전송 중 SIGTERM → rclone 회수 후 잠금 해제, partial 정리, COMPLETE 없음, 종료 뒤 R2 변화 없음.
- Codex 검수: 1차 반려(필수 2: 조회 실패를 '없음'으로 처리, SIGTERM 때 자식 회수 전 잠금 해제 / 권장: ephemeral-storage, ping argv, 편차 문서화) → **2차 승인**.
- 커밋 ④ `d5b1a97`(14:09Z): platform·backup·storage Synced/Healthy(storage는 갱신 주기로 몇 분 뒤 반영 → 수동 refresh). ns `backup` PSS restricted, CronJob `suspend: true`·`0 3 * * *` Asia/Seoul, Job 0·파드 0, SealedSecret Synced, Secret 키 11개 = 3-7 목록, `garage-s3-in` from 3개.
- **Q5-3 네트워크(새 연결, busybox nc) 16/16 통과**: 백업 라벨 파드 → jblog·sample postgres 5432, Garage 3900, hc-ping.com·r2.cloudflarestorage.com 443 열림 / jblog backend 8080(서비스·파드 IP), Garage 3903·3901(파드 IP), API 서버 10.43.0.1:443·192.168.64.2:6443, 호스트 맥 192.168.64.1:22, 인터넷 80 막힘 / 라벨 없는 같은 ns 파드 → postgres 5432·Garage 3900·인터넷 443 막힘. 백업 ns에서 백업 계정 네트워크 인증 성공(두 서비스).
- **Q5-4 덤프 동등성 통과**(두 서비스): 운영 postgres 세션이 내보낸 같은 스냅샷으로 postgres 덤프(A)와 `<db>_backup` 덤프(B, backup ns 파드) → `restore-test` 임시 postgres에 역할 선생성(NOLOGIN) 후 각각 `pg_restore --exit-on-error --single-transaction` → ① 스키마(소유자·권한, `\restrict` 등 정규화) diff 0(jblog 832줄·GRANT 88·OWNER 36) ② 테이블별 행 수·`md5(string_agg(t::text))` diff 0(jblog 23, sample 2) ③ 시퀀스 diff 0, 스냅샷 직전 = 덤프 직후(유효), 복원값 = 운영 스냅샷 값 ④ 함수(jblog pg_trgm 31)·트리거(0) 정의 diff 0. 덤프 크기도 A = B. 운영에 스냅샷 세션 잔여 0.
- 정리: 시험 파드·임시 postgres·Secret 삭제, 로컬 덤프·시험 자료 삭제. `restore-test` ns·NetworkPolicy 유지.
- 다음: Q6 수동 실행(`HC_MODE=drill`, 시험 체크에만 ping, R2 실제 업로드, cryptcheck, 암호화 확인, 두 번째 실행에서 history 없음).

### 9-11. Q6 완료 (2026-12-18)
- 수동 Job은 `k -n backup create job <이름> --from=cronjob/backup --dry-run=client -o yaml`에서 tools·upload의 `HC_MODE`만 `drill`로 바꿔 생성(Active 0 확인 후, CronJob suspend 상태). Job은 CronJob ownerReference·`cronjob.kubernetes.io/instantiate: manual`.
- `backup-manual-20261218-1`(14:15:25Z → Complete 14:15:45Z): SET `2026-12-18T231526-backup-manual-20261218-1`, jblog 덤프 62,919 B·TOC 179, sample 8,328 B·TOC 23, 업로드 10초, 시작·성공 ping drill.
  - R2: `sets/<SET>/db/{jblog,sample}.dump`·`.sha256`·`backup-set.json`·`COMPLETE`(객체 `.bin`, 경로 평문), `locks/` 없음.
  - 암호화: `r2:`(복호화 없음) 덤프 앞 바이트 `RCLONE\0\0`, `r2crypt:` 복호화 `PGDMP`.
  - 복호화 덤프 sha256 다시 계산 = `.sha256` = backup-set.json. backup-set.json 형식 §3-2와 일치(`hc_mode: drill`, 버킷 count·bytes, 이미지 digest, seconds).
  - `cryptcheck garage:<b> r2crypt:media/current/<b>` 두 버킷 0 differences(현재 객체 0).
- `backup-manual-20261218-2`(14:16Z): Complete, 새 SET, 두 세트 모두 COMPLETE, `media/history` 0, 잠금 0.
- healthchecks(사용자 대시보드 확인): `u-server backup drill`에 시작·성공 **두 쌍**, 운영 `u-server backup`은 Paused·Last Ping **Never**.
- 정리: 수동 Job 2개·조회 파드 삭제, CronJob suspend 유지. 조회는 backup ns 임시 파드(rclone 이미지, upload와 같은 env·라벨)에 upload.sh의 원격 설정 부분을 stdin으로 넣어 실행.
- 다음: Q7 복원 훈련(DB 전체 복원·미디어 과거 시점·키트 작성/Drive/맥 단독 복호화).

### 9-12. Q7-2·7-3·7-4 완료 (2026-12-18)
- 방식: 백업 비밀값을 다른 namespace로 복사하지 않음. R2 읽기는 backup ns 조회 파드(upload와 같은 env·라벨), 복원 대상은 `restore-test` 임시 postgres 18.7, 둘 사이는 관리자 맥 파이프(디스크에 쓰지 않음).
- **7-2 DB 전체 복원 통과**: 운영 postgres 세션이 서비스마다 스냅샷 내보내기(jblog `00000018-00000011-1`, sample `00000008-0000000F-1`) → 같은 스냅샷으로 기준 자료(스키마 소유자·권한 포함 정규화본, 테이블별 행 수·`md5(string_agg(t::text))`, 함수·트리거 정의, jblog 본문 md5·`_prisma_migrations`) → `DUMP_SNAPSHOT_JBLOG/SAMPLE`을 넣은 수동 Job `backup-manual-20261218-3`(SET `2026-12-18T232428-…-3`, dump 로그 "스냅샷 지정") → 시퀀스 직전 = 직후(유효) → 스냅샷 세션 종료. 복원: 역할 4개 NOLOGIN 선생성 + DB 소유자 owner → `r2crypt` 스트림 sha256 = backup-set.json → `pg_restore --exit-on-error --single-transaction`(소유자·권한 포함) rc 0. 비교: 두 서비스 ① 스키마 diff 0(jblog 980줄) ② 테이블 diff 0(jblog 23·행 21, sample 2·행 4) ③ 시퀀스 diff 0 ④ 정의 diff 0, jblog `md5(content_md)` `8f0bf908…` = 06-3 기준, `_prisma_migrations` 9.
  - 도구 결함: 맥 bash 3.2에 연관 배열이 없어 첫 실행이 jblog 스냅샷 세션을 연 뒤 멈춤 → 운영에 남은 `pg_sleep` 세션 1개를 `pg_terminate_backend`로 종료 후 파일 방식으로 고쳐 재실행. 이후 잔여 세션 0 확인.
- **7-3 미디어 과거 시점 복원 통과**: 임시 Garage 키 `p5-drill-rw`(sample-media RW, 값은 600 파일→stdin) → 합성 객체 `p5-drill/e0d7b81c-….txt`(2,768 B, sha256 `e8af86e9…`) 업로드 → S1 `backup-manual-20261218-s1`(sample-media count 1) → 삭제 → S2 `…-s2`(count 0) → R2 `media/current/sample-media` 비어 있음, `media/history/2026-12-18/sample-media/p5-drill/…`에 있음 → §12-2 규칙(current + S1 날짜 이후 history를 `--ignore-existing`으로 합침) → 합성 객체 있음, sha256 일치. 두 버킷 cryptcheck 0 differences.
- **7-4 정리**: 임시 키 삭제(키 목록 = 기존 4 + backup-ro), 수동 Job 3개·조회 파드·임시 postgres·Secret 삭제, 기준 자료 파일 삭제. 합성 객체 이력은 수명 주기(37일)에 맡김.
- 다음: 7-5 복구 키트(사용자 `write` → Google Drive 업로드 → 내려받기 → `verify`).

### 9-13. Q7-5 키트 작성·Drive·맥 단독 복호화 통과 = Q7 완료 (2026-12-18)
- 사용자 실행: `10-recovery-kit.sh write`(23:29, 새 이미지 `~/u-server-kit.dmg` 67,231,232 B, AES-256, 600) → Google Drive 웹 업로드 → Drive에서 `~/Downloads/u-server-kit.dmg`로 내려받기 → `verify`.
- 첫 `verify`는 "이미지 열기 실패". Claude 확인(파일 정보만): 내려받은 파일 = 로컬 원본(cmp 같음), 둘 다 `encrypted: YES`, 마운트·잠금 잔여 없음(실패 정리 정상) → 입력 비밀번호 불일치로 판단. 사용자가 입력 상태를 확인하고 다시 실행해 **통과**. 통과 흔적: 내려받은 사본 삭제됨(RC 0일 때만), 잠금·마운트 없음.
  - 교훈(CLAUDE.md·RECOVERY 후보): 터미널 한/영 입력 상태·Caps Lock은 비표시 입력에서 알아채기 어렵다. 종이 사본으로 실제 열기 확인(Q9-2)이 필요한 이유.
- verify 범위(스크립트 3-8 (3)): 제작 검증 모드 — Drive 사본 = 로컬 이미지, 키트 파일 목록 = MANIFEST(누락·남는 파일 0, 필수 파일), 현재 원본 목록·내용 = 키트, **키트의 `backup.env`만으로** R2 최신 COMPLETE 세트(`…-s2`) 덤프 목록 = backup-set.json services·필수 `jblog.dump`·해시 일치·`pg_restore -l` 성공(평문 덤프 파일 없음).
- **Q7 완료**: 7-2 DB 전체 복원, 7-3 미디어 과거 시점, 7-4 정리, 7-5 키트·맥 단독 복호화. `restore-test`는 Q8-7에서 쓰므로 유지(Q8-8에서 삭제).
- 다음: Q8 실패 주입(덤프·업로드 실패, SIGTERM, 시작 후 무신호 SIGKILL, 미기동, 동시 실행, CronJob 기한) — 시험 체크 down·메일 확인에 사용자 참여.

### 9-14. Q8 실패 주입 = 완료 (2026-12-18 23:38 ~ 12-19 08:52)
- 수동 Job 도구: CronJob에서 뽑아 `HC_MODE=drill` + 시험별 수정(yq), Active 0·suspend true 확인 후 생성. 각 시험 사이 정상 실행(`backup-fi-ok-N`)으로 시험 체크 up 복귀. R2 상태는 backup ns 조회 파드로 확인.

| # | 시험 | 방법 | 결과 | 알림(사용자 확인) |
|---|---|---|---|---|
| 1 | 덤프 실패 | dump `SERVICES="jblog nosuch"` | `password-missing` → main `/fail` → Job Failed(23:38:52), 세트·잠금 없음 | down 메일 ✅ |
| 2 | 업로드 실패 | upload `R2_ACCOUNT_ID` 잘못된 값(비밀 아님) | 잠금 조회 단계 `lock check error` → `/fail`, 세트·잠금 없음. 재시도로 실패까지 **약 6분**(2시간 기한 안, 수용) | down 메일 ✅ |
| 3 | SIGTERM | `TEST_LOCK_HOLD=300` 중 `k delete pod`(23:46:07) | 신호 받음 → 진행 중 작업 종료 → 잠금 해제 → `/fail`, 세트 없음·잠금 0 (미디어가 비어 있어 sync 대신 잠금 유지 구간에서 시험. 전송 중 SIGTERM은 로컬 J로 확인) | down 메일 ✅ |
| 4 | 시작 후 무신호(SIGKILL) | `TEST_DUMP_SLEEP=300`, 시작 ping 뒤 `--grace-period=0 --force`(23:46:49) | 시작만 있고 완료 없음, 세트·잠금 없음 | 시작 + Grace 10분 뒤 down 메일 ✅ |
| 6 | 동시 실행 | 6a `TEST_LOCK_HOLD=90` 중 6b 시작(시험 4 대기를 방해하지 않게 둘 다 `HC_MODE=off`) | 6b `concurrent (잠금 7초 전)` Failed, 6a Complete, COMPLETE 세트 1개(6a)·6b 세트 없음·잠금 0 | (신호 끔) |
| 7 | CronJob 기한 | restore-test에 `*/5` CronJob 2개(기한 600·60초) 정지 상태로 00:00 넘김 → 00:02 해제 | 600초: 00:00 놓친 실행 즉시 1회 Complete, 60초: 실행 없음 → 다시 정지·삭제 | — |
| 5 | 미기동 | tools 이미지 존재하지 않는 태그(00:02:59, 직전 정상 실행 00:02:40으로 up) | ImagePullBackOff, ping 없음, 2시간 뒤 `DeadlineExceeded`로 Job Failed | 01:00 정각 + 10분 = 01:10 무렵 down 메일 ✅ |

- 시험 도구 결함(기록): yq에서 `"off"`가 YAML 불 값으로 바뀌어 시험 6 첫 시도의 Job 생성이 거부됨(실행 없음) → 문자열 고정 후 재실행. 시험 7 대기 명령의 zsh 비교식 오류(대기 자체는 정상).
- **Q8-8 정리**(12-19 08:50~): 시험 Job 전부 삭제(시험 1~3 Job 기록은 CronJob 기록 한도 3/3이 먼저 정리 — 수동 Job이 CronJob ownerReference를 가지므로), R2 세트 점검 결과 **불완전 세트 0개**(모든 실패가 업로드 전), 완료 세트 11개는 모두 시험용(합성·운영 합성 데이터, 수명 주기 30일에 맡김), 잠금 0. 정상 실행 `backup-fi-ok-5`(08:51)로 시험 체크 up → 08:51 무렵 up 메일 ✅. `restore-test` namespace 삭제(남은 파드·PVC·CronJob 0). 클러스터 CronJob = `backup/backup`(suspend) + `ops/heartbeat`.
- **Q8 완료**: 실패 경로 7종 모두 COMPLETE 없음 + 해당 신호·알림 확인(완료 기준 ③).

### 9-15. Q9 활성화 = P5 완료 (2026-12-19)
- **9-1 운영 체크(사용자)**: `u-server backup` Cron `0 3 * * *`·Asia/Seoul·Grace 20시간·Email 연결 확인, Integrations Email **Test!** 메일 수신, Filtering Rules "Pinging a Paused Check" 기본값(신호가 오면 재개)으로 복원, 시험 체크 `u-server backup drill` 삭제. Resume 버튼 대신 첫 실행의 시작 ping이 재개(Ping Now는 가짜 성공 기록이 남아 쓰지 않음).
- **커밋 ⑤ `4ad85f4`**(09:00:04 KST): `cronjob.yaml` `suspend: false`. 반영 09:00:10 → CronJob이 설치(12-18 14:09Z) 뒤 놓친 **12-19 03:00 KST(18:00Z) 실행을 즉시 1회** 생성(G4 동작, 기한 23시간 안) → `backup-29960280` SET `2026-12-19T090009-backup-29960280` Complete 09:00:27(9초), 시작·성공 ping **prod**. 사용자 확인: 운영 체크 Paused → **up**, 시작·성공 기록.
- **9-2 키트**: 비밀값 원본은 키트 작성(12-18 23:29) 뒤 변경 없음(마지막 22:39) → 재작성 없이 Drive에서 다시 내려받아 **종이 비밀번호로 `verify` 통과**(첫 시도 실패·재시도 성공 — 비표시 입력 주의, 파일은 로컬과 같음 확인). 통과 흔적: 내려받은 사본 삭제, 잠금·마운트 없음. 이번 verify는 운영 세트를 열어 확인.
- **9-3 문서**: docs/01 v4.1(§12 적용됨·12-0~12-4 구현 반영, §9-4 복구 시나리오·키트, §13 백업 감시, §17·§20-1 단계 11 ✅, 편차 #30~#34, §20-3 P5 후속), docs/00 복구 키트 행·체크리스트, docs/04 §7 적용됨·`--size-only`·backup-ro 연결, docs/06 P5 완료·§6-1 새 서비스 백업 연결 체크리스트·v0.4.5, docs/README 결정 기록, CLAUDE.md(현재 상태, 비밀값: 키트 갱신·09 스크립트, 함정: 백업 수동 실행 규칙·yq 불 값·bash 3.2).
- **9-4**: 새 최상위 폴더 없음(`platform/backup`, `bootstrap/09·10` 모두 기존 폴더) → 에이전트 deny 목록 변경 없음.
- **완료 기준**: ① 예약 실행 성공(놓친 03:00 예약분이 활성화 즉시 실행·Complete·성공 ping) — **정시 03:00 예약 실행은 2026-12-20 확인 예정** ② 복원 훈련 통과(§9-12·9-13) ③ 실패 주입 7종(§9-14) ④ 키트(종이 비밀번호 verify) ⑤ 문서 갱신 → **P5 완료**.
- 다음: 2026-12-20 03:00 KST 예약 실행 확인(Job Complete, 운영 체크 기록) → 기록. 이후 docs/06 P6(jblog 실데이터·공개)은 사용자 지시 대기.
- **jblog 조건 확인**(comms [A-25] → [jblog-22], 2026-12-19): jblog `dev` `1e231b3` 기준 (a) 객체는 migration(owner)만 생성, `public`만 (b) RLS·large object 없음 (c) migration에 GRANT·REVOKE·기본 권한·OWNER 없음 (d) 미디어 키는 업로드마다 `randomUUID()`, 쓰기 경로 1곳·덮어쓰기·재처리 없음(향후 긴급 교체도 새 UUID) (e) 03:00 KST 전후 배포 회피 → **백업 전제(§3-2·§3-3) 충족**. 제안된 PutObject `If-None-Match`는 UUID v4라 불필요로 보고 보류.
- 2026-12-20 **첫 예약 실행 확인**: CronJob 정시 03:00:00 KST → Job `backup-29961720` Complete(19초), SET `2026-12-20T030001-backup-29961720`, 덤프 jblog 62,921 B(TOC 179)·sample 8,328 B(TOC 23), DB 업로드 2개, 미디어 두 버킷 0개, 잠금 획득·해제, ping start·success(prod). `lastSuccessfulTime` 18:00:19Z.
