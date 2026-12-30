# space-hub-demo 저장소 기록 (docs/06-8 D5·§7)

| 항목 | 값 |
|---|---|
| 버킷 | **없음**. 데모는 사진 업로드가 막혀 있다 |
| 백업 | **없음**. 모두 합성 데이터이고 매시 정각에 샘플 상태로 되돌린다. 복구는 빈 DB에 migration을 다시 실행하면 된다(docs/06-8 §7-1) |
| DB PV | `/srv/db-demo/space-hub-demo`, 소유자 UID 999, claimRef `data-space-hub-demo-postgres-0`, 3Gi |
| DB 디스크 | `/srv/db-demo` = 고정 3GB 이미지(`bootstrap/14-demo-disk.sh`). 다른 서비스 DB(`/srv/db`)와 분리. 새 VM 복구 때도 이 스크립트를 먼저 실행한다 |
| DB 계정 | DB `space_hub`, `space_hub_owner`·`space_hub_app`. 조회·백업 계정 없음 |
| DB 비밀번호 원본 | 관리자 맥 `~/.infra-secrets/space-hub-demo.env` (실서비스와 다른 값) |
| 앱 비밀값 원본 | 관리자 맥 `~/.infra-secrets/space-hub-demo-app.env` → infra-apps `apps/space-hub-demo/app-secret.yaml` (`space-hub-demo-app-env`, 3키) |
