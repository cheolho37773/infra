# space-hub 저장소 기록 (복구 시 재생성 근거, docs/04 §3-3, docs/06-7 S2)

| 항목 | 값 |
|---|---|
| 버킷 | `space-hub-media` |
| 쿼터 | 5GiB |
| 쓰기 키 이름 | `space-hub-media-rw` (read, write) |
| 읽기 키 이름 | `space-hub-media-ro` (read) |
| 키 값 | SealedSecret `space-hub-s3` (원본: 관리자 맥 `~/.infra-secrets/space-hub.env`) |
| DB PV | `/srv/db/space-hub`, 소유자 UID 999, claimRef `data-space-hub-postgres-0`, 5Gi(명목) |
| DB 계정 | `space_hub_owner`·`space_hub_app`·`space_hub_backup`. 조회 계정 없음(`--no-read`) |
| 앱 비밀값 원본 | 관리자 맥 `~/.infra-secrets/space-hub-app.env` → infra-apps `apps/space-hub/app-secret.yaml` (`space-hub-app-env`, 4키 "키43"). frontend 비밀값 없음 |
| 사진 저장 | 앱이 WebP로 다시 인코딩한 뒤 AES-256-GCM(`nonce 12B + tag 16B + 암호문`)으로 암호화해 버킷에 저장. 키 `PHOTO_ENCRYPTION_KEY`(ID `photos-prod-v1`). **키를 잃으면 사진 복구 불가** |
| MFA 키 | `MFA_ENCRYPTION_KEY`(ID `prod-v1` 고정, 교체 미지원). 잃으면 운영자 MFA 재등록 필요 |
