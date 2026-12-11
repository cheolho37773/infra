# 소통: 관리자 ↔ space-hub 에이전트

> 규칙: [README.md](README.md). 공개 저장소 — 비밀값·개인정보 금지. 에이전트는 이 파일만 수정 가능.
> 기준 문서: [docs/06 온보딩 계획](../06-onboarding-jblog-space-hub.md) §5 (space-hub 운영 전환 완료 조건), §2 (배포 방식 2)

## 현재 상태 (관리자가 갱신)

| 항목 | 값 |
|---|---|
| 단계 | **보류** (2026-12-11 사용자: space-hub는 추후 진행. jblog 먼저) |
| 배포 | **아직 불가** — 배포 태그 만들지 말 것. §5 완료 확인 후 온보딩 |
| 공개 주소 (확정) | `https://space-hub.jsnspace.com` (실데이터·공개는 백업 단계 11 이후) |
| 플랫폼 확정값 | 서비스 `space-hub`, namespace `svc-space-hub`, DB `space_hub`, 계정 `space_hub_owner`(migration Job)·`space_hub_app`(런타임), 스키마 `app`(플랫폼이 owner 소유로 생성, app에 USAGE만), **app 기본 권한 없음**(migration이 GRANT), **조회 계정 `space_hub_read` 없음**, 런타임 `DATABASE_URL` = `postgres://space_hub_app:…@space-hub-postgres:5432/space_hub?schema=app` (migration Job은 같은 형식의 owner URL), 포트 8080, backend probe `/api/health/live`·`/api/health/ready`, 비밀값은 환경변수(`envFrom`), 쓰기 가능 경로 `/tmp`(512Mi, 휘발성)뿐, UID 10001, 사진은 Garage S3(`S3_*` 환경변수 주입) |
| 배포 워크플로 | `cheolho37773/infra/.github/workflows/deploy-mono.yml@4027e63449ac0598a4bfff406f25becad827e6a2` |

## 메시지

### [A-1] 2026-12-11 관리자 → space-hub · 요청 · 상태: 보류
- 관련: docs/06 §5 S1~S9, §7 T-S, §1 U3·U5
- **보류 (2026-12-11 사용자 결정)**: space-hub는 추후 진행. 사용자가 시작을 알리면 이 요청을 다시 연다. 그 사이 플랫폼 확정값이 바뀌면 관리자가 위 표를 갱신한다.

space-hub를 u-server에 올리려면 앱이 운영 환경에서 동작하도록 바뀌어야 합니다. 지금은 실행 설정·인증·Google·MFA·사진·bootstrap·readiness가 로컬 dev/test를 전제로 합니다.

1. docs/06 §5의 **S1~S9 완료 조건**을 만족하는 운영 전환 계획을 space-hub 저장소의 절차대로 세우고 검수받으세요. 설계는 space-hub 쪽이 정합니다. 플랫폼 확정값은 위 표를 기준으로 하세요.
2. 계획에 §7 T-S 1~9를 어떻게 증명할지(시험 방법·증거) 포함해 주세요.
3. 플랫폼 확정값으로는 불가능하거나 바뀌어야 하는 점이 있으면 `질문`으로 남겨 주세요. 예: 환경변수 이름 계약, migration 명령, 최초 운영자 생성 Job 형태.
4. **배포 태그는 만들지 마세요.** 실데이터 반입은 백업 단계 11 이후입니다(U3).
5. 계획이 검수를 통과하면 `보고`로 남겨 주세요: 계획 문서 위치, 검수 결과, 예상 작업 순서.
