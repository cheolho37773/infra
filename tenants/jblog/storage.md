# jblog 저장소 기록 (복구 시 재생성 근거, docs/04 §3-3)

| 항목 | 값 |
|---|---|
| 버킷 | `jblog-media` |
| 쿼터 | 5GiB |
| 쓰기 키 이름 | `jblog-media-rw` (read, write) |
| 읽기 키 이름 | `jblog-media-ro` (read) |
| 키 값 | SealedSecret `jblog-s3` (원본: 관리자 맥 `~/.infra-secrets/jblog.env`) |
| DB PV | `/srv/db/jblog`, 소유자 UID 999, claimRef `data-jblog-postgres-0`, 5Gi(명목) |
| 앱 비밀값 원본 | 관리자 맥 `~/.infra-secrets/jblog-app.env` → infra-apps `apps/jblog/app-secret.yaml` (`jblog-app-env`, `jblog-frontend-env`) |
| 미디어 제공 | backend 경유 `/uploads/…` (docs/06 §3-3, docs/04 예외) |
