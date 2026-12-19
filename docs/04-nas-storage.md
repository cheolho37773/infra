# 04. NAS (미디어 저장소) 설계 v3.3

> 대상: A안 v3.3 · 상태: 설계 (구축 전)
> **결정**: NAS = 각 서비스가 업로드한 **미디어 파일**(주로 이미지. 영상은 소량)을 저장하는 공간. Garage 1개에서 서비스별 버킷으로 분리

## 0. 변경 이력
| 버전 | 내용 |
|---|---|
| v1 | S3 vs NFS 비교, Garage 선택 |
| v2 | Codex 1차: 업로드 서버 측 검증, Garage 초기화와 영속화, 백업 암호화, 쿼터 |
| v3 | Codex 2차: 쓰기 키와 읽기 전용 키 분리, `media.`의 GET 외 메서드 차단과 캐시 우회, 백업 단일 Job에 통합(이력 37일), 시점 복원, 복구 시 키 import, 이미지 처리 자원 제한, 사용자 용량 트랜잭션 예약 |
| v3.2 | **백업 2단계로 연기**(백업 키, rclone, R2 미적용), `/srv/media`는 추가 디스크 대신 VM 안의 고정 크기 loop 파일시스템(임시 40GiB), 버킷 쿼터 시작값 하향, `media.example.com`은 도메인 확보 후 |
| v3.3 | NAS는 VM 안에서 해결: `/srv/media` **20GiB** loop 파일시스템(소규모 서비스 기준), layout 용량 16G, 버킷 쿼터 시작값 5GiB, 필요하면 온라인 확장 |

## 1. 방식과 도구

| 결정 | 이유 |
|---|---|
| **S3 호환 오브젝트 스토리지** | 미디어에 적합. 앱은 AWS S3 SDK로 개발하므로 나중에 R2나 S3로 옮길 때 endpoint만 변경 |
| **Garage** (단일 노드) | 가볍고, 버킷 쿼터와 키별 권한 지원 |
| SMB/NFS | 범위 밖 |
| MinIO | 커뮤니티판 저장소가 더 이상 유지보수되지 않아 제외 |

> ⚠️ `replication_factor = 1`은 **복제가 없는 구성**입니다. 디스크가 망가지면 복구할 수 없습니다. **현재는 백업도 없습니다(2단계로 연기)** → 지금 저장되는 미디어는 잃어도 되는 샘플 데이터로 한정합니다.

## 2. 구성도

```mermaid
flowchart TB
    subgraph CFE["Cloudflare (media.example.com)"]
        WAF["WAF: GET/HEAD 외 차단<br/>Cache Rule: 캐시 우회<br/>응답 헤더: Cache-Control private, no-store"]
    end
    subgraph K3S["k3s (u-server)"]
        subgraph NSS["ns: storage"]
            G["Garage StatefulSet (1)<br/>S3 :3900 · RPC :3901 · admin :3903"]
            META[("meta /srv/media/garage/meta")]
            DATA[("data /srv/media/garage/data")]
            G --- META
            G --- DATA
        end
        subgraph BK["버킷 (서비스별)"]
            B1["app1-media (쿼터 5GiB)"]
            B2["app2-media (쿼터 5GiB)"]
        end
        G --- B1
        G --- B2

        BE1["svc-app1 / backend<br/>쓰기 키 app1-media-rw (업로드)<br/>읽기 키 app1-media-ro (서명)"]
        NGX["ingress / NGINX"]
    end

    WAF --> NGX -->|"서명된 GET"| G
    BE1 -->|"PUT (내부 endpoint)"| B1
    BE1 -. "app2-media 접근 거부" .-x B2
```

## 3. Garage 배포와 초기화

### 3-1. 설정 (`garage.toml`)
```toml
metadata_dir = "/var/lib/garage/meta"
data_dir     = "/var/lib/garage/data"
db_engine    = "lmdb"
replication_factor = 1

rpc_bind_addr   = "[::]:3901"
rpc_public_addr = "127.0.0.1:3901"
rpc_secret_file = "/etc/garage/secrets/rpc_secret"

[s3_api]
s3_region     = "garage"
api_bind_addr = "[::]:3900"

[admin]
api_bind_addr    = "[::]:3903"
admin_token_file = "/etc/garage/secrets/admin_token"
```
- 이미지 버전 고정, non-root, meta와 data 모두 `/srv/media`(VM 안의 고정 크기 loop 파일시스템, A안 §11)의 정적 local PV (Retain)
- Service는 3900만 노출 (3901, 3903은 Service에 포함하지 않음)

### 3-2. 최초 1회 (관리자)
```bash
garage status
garage layout assign -z dc1 -c 16GiB <node-id>   # /srv/media 20GiB의 80%. "16G"는 GB(14.9GiB)로 해석됨 (2026-12-09 구축 시 확인)
garage layout apply --version 1
# garage key create backup-key        ← 2단계 (백업 도입 시)
```

### 3-3. 서비스 온보딩 (관리자, `tenants/<svc>/`에 기록)
```bash
garage bucket create app1-media
garage bucket set-quotas app1-media --max-size 5GiB    # 쿼터 합계 ≤ layout 용량 16G
garage key create app1-media-rw
garage key create app1-media-ro
garage bucket allow --read --write app1-media --key app1-media-rw
garage bucket allow --read         app1-media --key app1-media-ro
# garage bucket allow --read app1-media --key backup-key   ← 2단계
```
- 키는 `svc-app1`의 관리자 SealedSecret(`app1-s3`)으로만 전달하고, 차트가 `S3_RW_*`, `S3_RO_*` 환경변수로 주입합니다 (에이전트가 바꿀 수 없음).
- 버킷 이름과 쿼터 목록은 `tenants/<svc>/storage.md`에 기록해 복구 때 재생성 근거로 씁니다.

## 4. 앱 연동 규칙

| 항목 | 값 |
|---|---|
| 업로드 (쓰기 키) endpoint | `http://garage.storage.svc.cluster.local:3900` (내부) |
| 다운로드 서명 (읽기 키) endpoint | 관리자 고정값 `platform.mediaPublicEndpoint`. **도메인 확보 전: `http://localhost:3900`** (관리자 맥에서 `kubectl -n storage port-forward svc/garage 3900:3900`) / 도메인 확보 후: `https://media.example.com`. **브라우저가 실제로 접속할 주소·포트로 서명해야** 검증을 통과합니다. 서명 후 URL의 호스트만 바꾸면 SigV4 서명이 깨집니다. |
| region / addressing | `garage` / path-style (`forcePathStyle: true`) |
| 객체 키 | 서버가 생성 `<yyyy>/<mm>/<uuid>.<ext>`, 원본 파일명은 DB에만 저장 |
| 덮어쓰기 | 금지 (불변 객체) |

## 5. 업로드: 1단계, 백엔드 중계

```mermaid
sequenceDiagram
    autonumber
    participant U as 브라우저
    participant CF as Cloudflare
    participant NGX as NGINX Ingress
    participant BE as app1 backend
    participant DB as PostgreSQL
    participant S3 as Garage (app1-media)

    U->>CF: POST app1.example.com/api/media (multipart)
    CF->>NGX: 요청 본문 100MB 이하만 (무료 플랜 상한)
    NGX->>BE: client-max-body-size 95m (multipart 전체 기준, MiB)
    BE->>DB: 사용자 용량 예약 (트랜잭션, 예상 크기만큼 reserved 증가)
    Note over BE: ① 스트림 중 실제 크기 확인, 초과 시 중단<br/>② 매직 바이트로 형식 판별 (허용 목록)<br/>③ 이미지: 픽셀 수·프레임 제한 후 재인코딩 (EXIF 제거)<br/>④ 처리 시간 30초 제한, 동시 처리 2개
    BE->>S3: PUT (쓰기 키, Content-Type은 서버가 지정)
    S3-->>BE: 200 또는 쿼터 초과로 거부
    BE->>DB: media 행 확정 (실제 크기로 예약 정산), 실패 시 예약 해제
    BE-->>U: 201 {id}
```

| 제한 | 값 (시작값) | 구현 |
|---|---|---|
| 요청 크기 | 95MiB (multipart 전체) | NGINX `client-max-body-size` (차트, 관리자 값) + 앱 스트림 카운터 |
| 형식 | jpeg, png, webp, gif, mp4, webm | 매직 바이트 (Node `file-type`, Java Apache Tika) |
| 이미지 픽셀 | 최대 40MP, 프레임 최대 100 | Node `sharp`의 `limitInputPixels`, 애니메이션 프레임 확인 / Java ImageIO로 헤더를 먼저 읽어 확인 |
| 처리 시간 / 동시성 | 30초 / 파드당 2개 | 세마포어, 타임아웃. 초과하면 429 |
| 영상 | 1단계는 **변환 없이 저장** (형식 확인만) | CPU를 아끼기 위함 |
| 사용자 용량 | 예: 1GiB | DB 트랜잭션으로 `reserved + used ≤ quota` 확인 후 예약 (동시 업로드 대비) |
| 서비스 용량 | 버킷 쿼터 5GiB (시작값) | Garage. 쿼터 합계 ≤ layout 용량 16G(`/srv/media` 20GiB의 80%) → **최대 3개 버킷**. 더 필요하면 `/srv/media`를 온라인 확장한 뒤 layout 용량과 쿼터를 올림 |

> **2단계 (필요해지면)**: 100MB 넘는 영상은 Presigned multipart 업로드(파트 95MiB 이하) + CORS(앱 origin만) + 업로드 세션 기록 + 완료 후 재검증 + 미완료 정리로 확장합니다.

## 6. 다운로드: Presigned GET (Codex 2차 #5, #12)

```mermaid
sequenceDiagram
    autonumber
    participant U as 브라우저
    participant BE as app1 backend
    participant CF as Cloudflare
    participant NGX as NGINX
    participant S3 as Garage

    U->>BE: GET /api/posts/42
    BE->>BE: 권한 확인 → 읽기 키로 Presigned GET (외부 endpoint, 10분)
    BE-->>U: imageUrl
    U->>CF: GET media.example.com/app1-media/…?X-Amz-…
    Note over CF: WAF: GET/HEAD 외 차단<br/>Cache Rule: 캐시 우회
    CF->>NGX: 터널
    NGX->>S3: 전달
    Note over S3: Garage가 서명·만료·키 권한 검증
    S3-->>CF: 객체
    Note over CF: 응답 헤더 규칙: Cache-Control private, no-store
    CF-->>U: 이미지
```

| 조치 | 위치 | 목적 |
|---|---|---|
| 서명은 **읽기 전용 키**로 | 앱 | 서명 키가 새도 쓰기 불가 |
| GET/HEAD 외 메서드 차단 | Cloudflare WAF 사용자 정의 규칙 (`http.host eq "media.example.com" and not http.request.method in {"GET" "HEAD"}` → Block) | 쓰기 키를 가진 사람이 직접 서명해도 외부 경로로는 쓰기 불가 |
| 캐시 우회 | Cloudflare Cache Rule (`media.example.com` → Bypass cache) | 만료된 서명 URL이 캐시로 응답되는 것 방지 |
| `Cache-Control: private, no-store` | Cloudflare 응답 헤더 변환 규칙 | 브라우저와 중간 캐시 저장 방지 |
| 수용 시험 | **지금 (단계 7, port-forward)**: ① 유효한 URL 200 ② 같은 URL을 만료 후 재요청하면 거부 (Garage v2.6.0은 **400**으로 응답, 2026-12-09 확인) ③ 다른 버킷 경로로 바꾸면 403 ④ 서명 없는 요청 403. **도메인 확보 후 (단계 6)**: ⑤ PUT은 WAF가 차단 ⑥ 만료 후 재요청이 캐시로 응답되지 않음 | |

- HEAD가 필요하면 HEAD용 서명을 따로 발급합니다 (서명에 메서드가 포함됨).
- `<img>`, `<video>` 태그는 CORS가 필요 없습니다. `fetch`나 canvas로 다룰 때만 추가합니다.
- 다운로드는 **집 인터넷 업로드 대역폭**을 씁니다.

## 7. 삭제와 백업 (백업 ✅ 2026-12-19 적용)

> 미디어 백업은 **적용됨**(P5 [06-4](06-4-p5-backup.md), A안 결정 7 해소): 매일 03:00 백업 Job이 Garage 읽기 전용 키 `backup-ro`로 버킷을 읽어 R2에 올린다. 실제 구현은 아래 명령에 **`--size-only`**를 더한다(crypt는 해시 비교 불가, 객체 키 불변 전제. 06-4 §3-2 편차 b). 시점 복원은 2026-12-18 훈련 통과(06-4 §9-12). 정리 CronJob(삭제·고아)은 실제 미디어를 쓰는 서비스부터.


| 항목 | 정책 |
|---|---|
| 삭제 | 앱은 soft delete (`deleted_at`). 차트의 정리 CronJob이 **7일 지난 객체**를 실제로 삭제 |
| 고아 객체 | DB에 없는 객체를 주 1회 기록 → 7일 후 삭제 |
| 백업 | **A안 §12의 단일 순차 Job** 안에서 DB 덤프 **다음에** 실행: `rclone sync garage:<bucket> r2crypt:media/current/<bucket> --backup-dir r2crypt:media/history/<오늘>/<bucket>` |
| 보존 | `media/history/` **37일** (DB 세트 30일 + 삭제 유예 7일) → 30일 이내 어느 DB 세트로 복원해도 그 시점의 파일을 찾을 수 있음 |
| 암호화 | rclone crypt, `filename_encryption = off` (객체 키가 UUID라 노출 영향이 작음, 수명 주기 규칙의 prefix 유지) |

### 시점 복원 (A안 §12-2와 같음)
```bash
# D = 복원할 DB 세트 날짜
rclone copy r2crypt:media/current/app1-media garage-restore:app1-media
for d in $(rclone lsf r2crypt:media/history/ --dirs-only | sed 's#/##' | awk -v D="$D" '$1 >= D'); do
  rclone copy "r2crypt:media/history/$d/app1-media" garage-restore:app1-media --ignore-existing
done
```
- 복원용 쓰기 키는 복구 작업 중에만 발급하고 끝나면 삭제합니다(훈련 때 `p5-drill-rw` 생성·삭제).
- 새 버킷을 만들면 `backup-ro`에 읽기 권한을 주고 `platform/backup/config.yaml`의 `BUCKETS`에 추가한다(docs/06 §6-1).

### 복구 시 Garage 재구성 (A안 §12-4)
1. layout 초기화 (§3-2)
2. `tenants/<svc>/storage.md`의 목록대로 버킷과 쿼터 재생성
3. SealedSecret이 복호화한 Secret의 기존 키 값으로 가져오기(앱 설정 변경 없이 그대로 사용) → 권한 다시 부여. **`garage key import <id> <secret>`은 비밀을 명령 인자로 받으므로 쓰지 않고**, `garage json-api ImportKey -`에 stdin JSON(`accessKeyId`·`secretAccessKey`·`name`)으로 넘긴다(2026-12-19 확인, docs/06-5 §3-1)
4. 미디어 복원 → 샘플 객체 접근 확인

## 8. 보안 요약

| 항목 | 조치 |
|---|---|
| 키 | 서비스별 쓰기 키(내부 업로드)와 읽기 키(서명) 분리. 모두 관리자 SealedSecret. (백업 키는 2단계) |
| 네트워크 | `storage`에 들어올 수 있는 것: `svc-*` backend, `ingress` NGINX (3900만). `backup`은 2단계 |
| 외부 | `media.example.com`: GET/HEAD만, 캐시 우회, 서명 필수 |
| 용량 | 버킷 쿼터 + 사용자 예약 + `/srv/media` 디스크 분리 + 80% 알림 |
| 처리 자원 | 픽셀·프레임·시간·동시성 제한, ephemeral-storage 제한 |

## 9. 자원
| 구성 요소 | 메모리 |
|---|---|
| Garage | 128Mi / 512Mi |
| 백업 Job | 2단계 (현재 0) |
| 이미지 처리 (backend 안) | 동시 2개 × 40MP 기준으로 backend 크기를 `m` 이상 권장 |
| 디스크 | `/srv/media` loop 파일시스템 **20GiB** (VM 안, A안 §11), 버킷 쿼터 합계 ≤ 16GiB |
