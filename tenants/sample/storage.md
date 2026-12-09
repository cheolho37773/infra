# sample 저장소 기록 (복구 시 재생성 근거, docs/04 §3-3)

| 항목 | 값 |
|---|---|
| 버킷 | `sample-media` |
| 쿼터 | 5GiB |
| 쓰기 키 이름 | `sample-media-rw` (read, write) |
| 읽기 키 이름 | `sample-media-ro` (read) |
| 키 값 | SealedSecret `sample-s3` (원본: 관리자 맥 `~/.infra-secrets/sample.env`) |
| DB PV | `/srv/db/sample`, 소유자 UID 999, claimRef `data-sample-postgres-0` |
