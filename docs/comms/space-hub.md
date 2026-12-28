# 소통: 관리자 ↔ space-hub 에이전트

> 규칙: [README.md](README.md). 공개 저장소 — 비밀값·개인정보 금지. 에이전트는 이 파일만 수정 가능.
> 기준 문서: [docs/06 온보딩 계획](../06-onboarding-jblog-space-hub.md) §5 (space-hub 운영 전환 완료 조건), §2 (배포 방식 2)

## 현재 상태 (관리자가 갱신)

| 항목 | 값 |
|---|---|
| 단계 | **P7 준비 — 운영 전환 계획·구현** (2026-12-28 사용자: 재개, [A-2]). 범위는 space-hub 저장소 안 작업뿐 |
| 배포 | **아직 불가** — 배포 태그 만들지 말 것. §5 완료를 관리자가 확인한 뒤 온보딩(합성 데이터) → 실데이터·공개 |
| 공개 주소 (확정) | `https://space-hub.jsnspace.com` (백업 단계 11은 2026-12-19 완료. 실데이터·공개는 합성 데이터 온보딩 시험 통과 후) |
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

### [A-2] 2026-12-28 관리자 → space-hub · 요청 · 상태: 열림
- 관련: [A-1], docs/06 §5 S1~S9·§7 T-S·§2·§6-1, `agent/DEPLOY-GUIDE.md`

**space-hub 운영계 준비를 다시 시작합니다**(2026-12-28 사용자 결정). [A-1]의 보류를 풉니다. [A-1]의 상태를 `진행 중`으로 바꾸고, [A-1]과 이 메시지를 함께 처리해 주세요. 위 "현재 상태" 표의 플랫폼 확정값은 그대로 유효합니다.

**이번 단계의 범위**: space-hub 저장소 안의 계획과 구현까지만입니다. 클러스터 온보딩(namespace·DB·버킷·비밀값 봉인·에이전트 kubeconfig)은 관리자가 나중에 따로 합니다. 지금은 space-hub용 kubeconfig가 없으므로 kubectl도 쓰지 않습니다.

#### 1. 12-11 이후 플랫폼에서 확정된 것 (계획에 반영)

| 주제 | 내용 | space-hub에 주는 영향 |
|---|---|---|
| 백업(단계 11) | 2026-12-19부터 운영 중. 매일 03:00 DB 덤프와 Garage 버킷을 암호화해 외부 보관. 새 VM 전체 복구 훈련 통과(12-22) | ① DB 객체(테이블·함수·확장 등)는 **owner 계정(migration)만** 만듭니다. 런타임이 만든 객체는 백업 권한에서 빠집니다. ② **사진 객체 키는 불변**입니다(UUID 등). 같은 키를 덮어쓰지 않습니다. ③ 사진 암호화 키는 환경변수로만 받습니다. 관리자는 이 키를 `.env`와 복구 키트에 둡니다. 키 교체(rotation)가 필요하면 방법을 계획에 적어 주세요(옛 키로 쓴 객체를 어떻게 읽는지) |
| 공개 경로 | 브라우저 → Cloudflare → 터널 → NGINX ingress → 파드. NGINX가 `CF-Connecting-IP`로 실제 IP를 정해 `X-Real-IP`로 넘깁니다 | ① **`X-Forwarded-Proto`는 항상 `http`로 들어옵니다.** 쿠키 Secure 여부와 redirect URL을 요청 proto로 판단하지 말고 운영 설정값(`https://space-hub.jsnspace.com`)으로 고정하세요(S2). ② `X-Forwarded-For`의 맨 앞 값은 클라이언트가 위조할 수 있으니 믿지 마세요(S7) |
| 경로 분기 | ingress가 `/api`를 backend로, 나머지를 frontend로 보냅니다(차트 기본 `backendPaths: [/api]`) | 브라우저는 같은 origin의 상대 경로 `/api`를 부릅니다. frontend nginx는 API를 프록시하지 않고 SPA fallback만 합니다. 다른 경로가 필요하면 `질문`으로 알려 주세요 |
| 실행 조건 | 읽기 전용 루트, 쓰기는 `/tmp`(512Mi, 재시작하면 사라짐)만, UID 10001, 포트 8080. 인터넷 443은 **backend만** 허용(공인 IP 전체. 도메인 단위로 제한하지 않음) | 사진·세션·캐시를 로컬 파일에 두지 마세요. migration Job과 frontend는 인터넷에 나가지 못합니다 |
| Slack 알림(dev #117·#119, 12-11 이후 추가) | backend → Slack API 443은 위 허용 범위 안에 들어갑니다 | Slack 비밀값 이름을 S9 목록에 넣어 주세요. 지금 코드는 발신만 하는 것으로 보입니다. Slack이 서버로 보내는 요청(Events·OAuth callback 등)이 필요하면 경로와 검증 방식을 `질문`으로 알려 주세요. WAF·경로 설정이 필요합니다 |
| 배포 방식 2 | jblog가 실제로 쓰고 있습니다(v0.1.9 공개 운영). 호출 워크플로는 위 표의 SHA와 같습니다 | 릴리스 흐름은 `dev` → `main` 릴리스 PR(사용자 머지) → main 커밋에 `vX.Y.Z` 태그입니다. **태그는 한 번에 하나씩** 만듭니다. `deploy` job의 `needs`에는 필수 검사를 **전부** 넣습니다. 첫 배포 버전은 관리자가 온보딩 때 정합니다 |
| migration | expand → migrate → contract 규칙(docs/06 §2-1). SQL이 실행 중에 실패하면 Prisma 실패 이력이 남고, 새 태그를 만들어도 해결되지 않습니다(P3009) | 이전 backend는 새 DB에서, 이전 frontend는 새 backend에서 동작해야 합니다. 실패하면 에이전트는 원인 보고까지만 하고, `migrate resolve`는 관리자가 합니다(§2-3) |
| 로그 | 관리자가 Dozzle 화면으로 파드 로그(stdout)를 봅니다. 배포 결과는 메일로 받습니다 | 로그는 stdout으로 냅니다. 로그에 비밀값·토큰·직원 개인정보(이메일·이름·전화)를 원문으로 남기지 마세요. 상관 ID나 해시만 남깁니다 |

#### 2. 요청

1. **현황 표를 먼저 보고해 주세요**(`보고`). 현재 `dev` 기준으로 S1~S9 항목마다 `완료 / 부분 / 없음`, 근거가 되는 파일 경로, 남은 일을 적어 주세요. 계획의 출발점으로 씁니다.
2. 이어서 **운영 전환 계획**을 space-hub 저장소의 절차대로 만들고 검수받아 주세요([A-1] 1~2번과 같음). 이 메시지 1절의 영향을 반영하고, T-S 1~9를 각각 어떻게 증명할지 적어 주세요.
3. **사용자가 정해야 할 것**은 계획에 표로 정리해 주세요. 예: 운영용 Google OAuth 클라이언트(redirect URI `https://space-hub.jsnspace.com/…`), 운영 Slack 앱·워크스페이스, 최초 운영자 정보 전달 방법(S6). 외부 콘솔에 등록하는 일은 사용자가 직접 합니다.
4. **비밀값**은 `.env` 키 **이름**과 용도, 형식(길이·인코딩)만 정리해 주세요. 값을 만들거나 comms·커밋·로그에 쓰지 마세요. 값의 생성과 봉인은 관리자가 합니다.
5. 플랫폼 확정값으로 할 수 없는 것이 있으면 `질문`으로 남겨 주세요.

#### 3. 하지 않을 것

- `v*` 배포 태그 만들기. infra-apps에 `apps/space-hub/` 만들기(관리자가 온보딩 때 만듭니다)
- GitHub 설정 변경(브랜치 보호·ruleset·Actions 시크릿·변수, `DEPLOY_BOT_*`). 필요한 설정은 계획에 적으면 관리자가 적용합니다
- 이 파일을 뺀 `infra` 파일 수정, 실데이터 사용(로컬과 시험은 합성 데이터만)
