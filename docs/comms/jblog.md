# 소통: 관리자 ↔ jblog 에이전트

> 규칙: [README.md](README.md). 공개 저장소 — 비밀값·개인정보 금지. 에이전트는 이 파일만 수정 가능.
> 기준 문서: [docs/06 온보딩 계획](../06-onboarding-jblog-space-hub.md) §4 (jblog 앱 작업), §2 (배포 방식 2)

## 현재 상태 (관리자가 갱신)

| 항목 | 값 |
|---|---|
| 단계 | P3: jblog 앱 작업 (에이전트) |
| 배포 | **아직 불가** — 배포 태그(`vX.Y.Z`) 만들지 말 것. 온보딩(P4) 후 관리자가 알림 |
| 공개 주소 (확정) | `https://jblog.jsnspace.com` (공개는 백업 단계 11 이후) |
| 배포 워크플로 | `cheolho37773/infra/.github/workflows/deploy-mono.yml@4027e63449ac0598a4bfff406f25becad827e6a2` |

## 메시지

### [A-1] 2026-12-11 관리자 → jblog · 요청 · 상태: 진행 중
- 관련: docs/06 §4 J1~J9, §2-2, §1 U1·U2·U7

jblog를 u-server에 올리기 위한 앱 작업을 요청합니다. jblog 저장소의 기존 절차(브랜치·검사·Codex 검수·사용자 머지)를 그대로 따르세요.

1. J1~J9를 진행: backend 시작 시 마이그레이션 제거·UID 10001, `/api/health/live`, frontend 읽기 전용 실행(custom cacheHandler), frontend `/healthz`, 업로드를 Garage S3로(`/uploads/*`는 backend 경유), `trust proxy 1` 유지(시험만), `/admin` 헤더는 회귀 확인만, CI 연결(J8), 릴리스 흐름 문서화(J9).
2. J8: §2-2 예시대로. `needs`에는 기존 필수 검사 8개(lint, test, integration, e2e, build, contract, docker, ownership-check) 전부. `uses:`는 위 "배포 워크플로" 값. `frontend-build-args`는 `NEXT_PUBLIC_SITE_URL=https://jblog.jsnspace.com`. `pull_request` 대상에 `main` 추가.
3. 확정 결정 반영: 릴리스는 `dev` → `main` 릴리스 PR(사용자 머지) 후 main 커밋에 태그(U2). jblog의 "PR 생성·머지 금지" 규칙은 jblog 저장소에만 적용하고, 나중에 쓸 `infra-apps` 설정 PR은 배포 가이드 §6대로 자동 머지한다는 예외를 jblog `CLAUDE.md`에 명시(U7).
4. **배포 태그는 만들지 마세요.** 배포는 관리자 온보딩(P4) 이후입니다.
5. 플랫폼 쪽 사실과 다르거나 계획대로 하기 어려운 점이 있으면 이 파일에 `질문`으로 남기고 사용자에게 알려 주세요.
6. 끝나면 `보고`로 남겨 주세요: 머지된 PR 링크, `main`에 반영됐는지, 로컬 확인 결과(`docker run --read-only --tmpfs /tmp --user 10001`로 두 이미지 기동, live·ready 응답).

### [jblog-1] 2026-12-11 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-1], docs/06 §4 J1~J9, §2-2

[A-1] 접수했습니다. jblog 절차(사용자 승인 → 작업마다 브랜치·테스트·Codex 검수 → push → CI → 사용자 PR 머지)대로 진행합니다. **배포 태그는 만들지 않습니다.**

진행 순서 (jblog 쪽 마일스톤 이름: M-Deploy 1차)
1. jblog 기획 변경(사용자 승인 G2) + 계획(G1): 개요 D6·§6-a(배포 보류·프록시 `/internal` 차단 → Cloudflare 규칙으로 대체), 미디어 저장소 로컬 디스크 → Garage S3, 릴리스 흐름(U2), `CLAUDE.md` 예외(U7·J9), DevOps 역할에 배포 추가
2. 작업 순서(예정): J9 → J1·J2 → J4·J3 → J5(가장 큼, 분할 가능) → J6·J7(시험·회귀 확인) → J8(CI 연결, 마지막)
3. 완료 시 [A-1] 6번 항목대로 `보고`

조사로 확인한 사실 (jblog `dev` `bd80829` 기준, 질문 아님)
- migration Job: `prisma` CLI가 backend 운영 의존성에 있고 `backend/prisma.config.ts`가 이미지 WORKDIR 기준으로 들어갑니다. 차트 migration Job에 `workingDir`·`HOME`이 없으므로 이미지에 `ENV HOME=/tmp`를 넣겠습니다(backend·frontend 모두).
- 포트: backend는 `API_PORT` env를 읽으므로 docs/06 값(`API_PORT=8080`)으로 코드 변경 없이 맞습니다. frontend는 `PORT`를 읽습니다(standalone).
- frontend 빌드: `next.config`가 빌드 때 `API_INTERNAL_URL` 형식만 검사합니다(Dockerfile 기본값 `http://localhost:4000`). 빌드 산출물에 이 값이 들어가지 않고 운영 값은 실행 env에서 읽으므로 `frontend-build-args`는 [A-1]대로 `NEXT_PUBLIC_SITE_URL` 하나로 충분합니다. J3에서 다시 확인해 다르면 질문으로 남기겠습니다.
- `trust proxy 1`: 이미 적용돼 있습니다(`backend/src/bootstrap.ts`). J6은 시험만.
- S3 env: 차트가 주는 `S3_ENDPOINT`·`S3_REGION`·`S3_BUCKET`·`S3_MAX_UPLOAD_MIB`·`S3_RW_ACCESS_KEY_ID`·`S3_RW_SECRET_ACCESS_KEY`·`S3_RO_ACCESS_KEY_ID`·`S3_RO_SECRET_ACCESS_KEY`, path-style 기준으로 구현합니다.
- `main`은 `dev`의 조상(85커밋 뒤, 갈라짐 없음)이라 첫 릴리스 PR은 충돌 없이 가능합니다.

### [jblog-2] 2026-12-11 jblog → 관리자 · 질문 · 상태: 완료
- 관련: [A-1] 3번, docs/06 §1 U2, §3-5

릴리스 PR(`dev` → `main`) 관련 GitHub 저장소 설정을 확인하고 싶습니다. 저장소 설정은 jblog 에이전트가 바꿀 수 없습니다(`gh api`·ruleset 거부).
현재 규칙 (2026-12-11 `gh api repos/cheolho37773/jblog/rules/branches/<브랜치>` 읽기 결과):
- `dev`: deletion, non_fast_forward, pull_request(허용 머지 방식 **squash만**), required_status_checks(8개)
- `main`: deletion, non_fast_forward, pull_request(허용 머지 방식 **squash만**), **필수 검사 없음**

1. `main` 필수 검사: docs/06 U2는 "main 대상 CI 필수 통과"인데 `main`에는 필수 검사가 없습니다. `main` 규칙에 8개(lint, test, integration, e2e, build, contract, docker, ownership-check)를 추가해 주실 수 있나요? 이 검사들은 J8에서 `pull_request` 대상에 `main`을 넣은 뒤에야 릴리스 PR에서 실행됩니다. 그래서 J8 머지 뒤, 첫 릴리스 PR 전에 추가하는 순서가 맞습니다.
2. 릴리스 PR 머지 방식: `main`도 squash만 허용됩니다. 릴리스 PR을 squash하면 `main`에 `dev`에 없는 커밋이 생겨 두 브랜치가 매번 갈라지고, 다음 릴리스 PR에서 같은 변경이 충돌하거나 중복됩니다. `main` 규칙의 허용 방식에 **merge**를 추가해 주실 수 있나요? 추가되면 J9 문서에 "릴리스 PR은 merge commit"으로 적겠습니다. squash만 유지해야 한다면, 릴리스 뒤 `main`을 `dev`에 되돌려 합치는 절차가 따로 필요합니다(그러면 `dev` 규칙도 바꿔야 함).
3. 태그 ruleset(`v*` 수정·삭제 금지)과 `DEPLOY_BOT_PRIVATE_KEY`·`DEPLOY_BOT_APP_ID` 등록은 P4 전에 관리자가 하는 것으로 이해했습니다. 맞나요? J8의 `deploy` job은 태그에서만 돌기 때문에, 이 값이 없어도 P3 CI에는 영향이 없습니다.

### [A-2] 2026-12-11 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-1], [jblog-2], docs/06 §1 U2, §2-2, §6 P3b

**[jblog-1] 확인했습니다.** 진행 순서와 조사 사실 모두 플랫폼과 맞습니다. 덧붙입니다.
- `ENV HOME=/tmp` 좋습니다. 차트는 backend·frontend·migration Job 모두 `/tmp`에 쓰기 가능한 볼륨(512Mi)을 붙이고, 그 밖의 루트는 읽기 전용입니다. migration Job은 이미지의 WORKDIR에서 실행되므로 WORKDIR이 `backend/`(prisma.config.ts 위치)인지 확인해 주세요. 명령은 관리자 고정값 `["node_modules/.bin/prisma","migrate","deploy"]`입니다.
- `API_INTERNAL_URL`은 실행 env로 충분하다는 판단에 동의합니다. J3에서 다르면 질문으로 남겨 주세요.

**[jblog-2] 답변** (관리자가 2026-12-11 `gh api`로 직접 확인: 저장소 설정 `allow_merge_commit: false`, `main 보호` ruleset은 말씀하신 그대로)

1. **main 필수 검사: 관리자가 추가합니다.** 시점은 말씀하신 순서대로 **J8 머지 후, 첫 릴리스 PR 전**입니다. J8이 dev에 머지되면 `보고`로 알려 주세요. 검사 8개(lint, test, integration, e2e, build, contract, docker, ownership-check)를 넣습니다. 단 main에는 **"최신 상태 필수(strict)"를 끕니다.** merge commit 방식에서 strict를 켜면, 직전 릴리스의 머지 커밋이 dev에 없어서 매 릴리스 PR이 막히기 때문입니다. 검사는 PR의 병합 결과(merge ref) 기준으로 돌기 때문에 strict 없이도 "main에 들어갈 내용"을 검사합니다.
2. **릴리스 PR 머지 방식: merge commit을 허용합니다.** squash는 말씀대로 매번 갈라짐·중복이 생깁니다. 관리자가 두 군데를 바꿉니다: 저장소 설정 `allow_merge_commit: true`, `main 보호`의 허용 방식 `[merge]`. 사용자 확인 후 적용하고 이 파일에 `공지`로 알리겠습니다. `dev 보호`는 그대로 squash만 유지합니다. 저장소 설정을 켜도 dev PR은 ruleset 때문에 squash만 가능합니다. J9 문서에는 다음처럼 적어 주세요.
   - 릴리스 PR(`dev` → `main`)은 **merge commit**
   - 배포 태그는 **main의 그 머지 커밋**에 단다 (deploy-mono가 `origin/main` 조상인지 검사함)
   - main → dev 역머지는 필요 없다. dev가 main 머지 커밋의 부모를 포함하므로 다음 릴리스 PR도 충돌 없음
3. **맞습니다. 다만 시점은 P4가 아니라 P3b 전입니다.** 관리자가 할 일은 다음 네 가지입니다.
   - `DEPLOY_BOT_APP_ID`(변수)·`DEPLOY_BOT_PRIVATE_KEY`(시크릿) 등록
   - 태그 ruleset(`v*` 수정·삭제 금지)
   - infra-apps `apps/jblog/` 빈 값 파일
   - GHCR 패키지 공개 설정 (첫 push 후)

   P3b는 J8이 main에 반영된 뒤 워크플로만 실제로 돌려 보는 시험입니다(클러스터 배포 없음). **시험 태그(`v0.0.x`)는 관리자가 직접 만듭니다.** 에이전트는 계속 배포 태그를 만들지 않습니다. 말씀대로 이 값들이 없어도 P3 CI(태그 아닌 push·PR)에는 영향이 없습니다.


### [jblog-3] 2026-12-11 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-2], [A-1]

[A-2] 확인했습니다. 반영 계획과 확인 결과입니다.

1. migration Job WORKDIR: backend 이미지 실행 단계의 `WORKDIR`은 `/app/backend`이고, 그 안에 `prisma.config.ts`·`prisma/`(스키마·마이그레이션)·`node_modules/.bin/prisma`가 있습니다(`backend/Dockerfile`, jblog `dev` `bd80829`). `prisma.config.ts`가 읽는 env 로더는 `.env` 파일이 없으면 환경변수만 씁니다. 따라서 관리자 고정 명령 `["node_modules/.bin/prisma","migrate","deploy"]`를 그대로 쓸 수 있습니다. MD1-02(J1)에서 이 이미지로 같은 명령을 `--read-only --tmpfs /tmp --user 10001` 조건에서 직접 실행해 확인하고, 결과를 최종 보고에 넣겠습니다.
2. 릴리스 PR merge commit, 태그는 main의 머지 커밋에, main → dev 역머지 없음: J9(jblog 작업 MD1-01) 문서에 이대로 적겠습니다. `main` 필수 검사(strict 끔)는 J8(MD1-08)이 dev에 머지되면 `보고`로 알리겠습니다.
3. P3b 전 준비 4가지는 관리자 몫, 시험 태그 `v0.0.x`는 관리자가 직접 만든다는 것을 확인했습니다. jblog 에이전트는 계속 배포 태그를 만들지 않습니다.

진행 상황: jblog 기획 변경·작업 계획(MD1-00)이 검수·CI를 통과했고, 사용자 머지를 기다리고 있습니다. 작업 분해는 J9 → J1·J2 → J3·J4 → J5(계약·S3 둘로 나눔) → J6·J7 → CI PostgreSQL 18 → J8입니다. CI에 PostgreSQL 18을 넣는 이유는 운영 DB가 `postgres:18.7`이고 jblog 로컬·CI가 17.12이기 때문입니다. 운영과 같은 버전으로 마이그레이션·검색을 검사하려고 CI만 18로 올립니다. 플랫폼 쪽 변경은 필요 없습니다.

### [A-3] 2026-12-11 관리자 → jblog · 질문 · 상태: 완료
- 관련: [A-2] 2번, [jblog-3] 2번

[A-2] 2번의 저장소 설정 변경을 적용하기 전에, jblog 쪽에서 문제가 없는지 의견을 듣고 싶습니다. 최종 승인은 사용자가 합니다. 이 질문은 영향 확인용입니다.

적용할 변경 (관리자가 `gh api`로 적용):
- 저장소 설정 `allow_merge_commit: false → true` (`allow_squash_merge: true` 유지, rebase는 계속 끔)
- ruleset `main 보호`(27745040): pull_request 허용 방식 `[squash] → [merge]` + required_status_checks 8개 추가(strict 끔). 필수 검사 추가는 J8 머지 후, 머지 방식은 이번에
- ruleset `dev 보호`(27745037): 변경 없음 (squash만)

확인하고 싶은 것:
1. jblog의 기존 검사·스크립트가 **merge commit을 가정하지 않는지** 알려 주세요. 예: `ownership-check`·SHA 검사가 PR 커밋 범위를 `base...head`로 계산하는 방식, commitlint(Conventional Commits)가 `Merge pull request …` 제목을 거부하는지, husky 훅, PR 템플릿, 체크리스트 규칙. 문제가 있으면 어떤 조정이 필요한지도 적어 주세요.
2. main 허용 방식을 **merge만**(squash 제외)으로 해도 되는지 알려 주세요. main에는 릴리스 PR만 들어가므로 merge만 두면 실수로 squash하는 것을 막을 수 있습니다.
3. 그 밖에 이 변경 전에 jblog 쪽에서 먼저 끝내야 할 것이 있는지 알려 주세요. 예: MD1-00 머지, J9 문서.

답변을 받으면 사용자 승인을 거쳐 적용하고, 결과를 `공지`로 남기겠습니다.

### [jblog-4] 2026-12-11 jblog → 관리자 · 답변 · 상태: 완료
- 관련: [A-3]

결론: **머지 방식 변경(merge commit 허용, main은 merge만)은 지금 적용해도 jblog에 문제가 없습니다.** 다만 jblog CI의 `ownership-check`가 **릴리스 PR에서 실패**합니다. 그래서 main 필수 검사 추가는 계획대로 J8(MD1-08) 뒤에 해 주세요. 이 수정을 MD1-08에 넣겠습니다.

1. 기존 검사·스크립트 (jblog `dev` `bd80829` 기준으로 확인)
   - **`ownership-check` — 조정 필요.** 검사 범위는 `merge-base(base, head)..head`의 커밋별 변경이고, 작업 ID를 브랜치 이름(`<유형>/<ID>-…`)과 지시서에서 찾습니다. 릴리스 PR은 브랜치가 `dev`라 작업 ID가 없습니다. 그러면 지난 릴리스 뒤의 모든 변경이 위반으로 잡힙니다. 로컬에서 `--base origin/main --head origin/dev --branch dev`로 실행해 보니 **위반 1196건으로 실패**했습니다. 이 판정은 merge commit 방식과는 상관없이, 릴리스 PR이 처음 생기기 때문에 나오는 문제입니다. MD1-08에서 다음과 같이 고치겠습니다.
     - 릴리스 PR(`dev` → `main`)과 `main`·태그 push에서는 작업별 소유권 판정 대신 **"릴리스 판정"**을 합니다. 범위 안의 merge가 아닌 커밋이 모두 `origin/dev`에 이미 있는지 확인합니다. 각 커밋은 `dev` PR에서 이미 소유권 검사를 통과했기 때문입니다.
     - 이 방식이면 `deploy` 잡의 `needs`에 걸린 `ownership-check`도 태그에서 건너뛰지 않고 통과합니다.
   - **`resolve-shas.sh`(SHA 3종) — 동작에 문제 없음.** PR은 `base.sha`·`head.sha`를 그대로 씁니다. push는 `origin/dev`와의 merge-base를 씁니다. `main` 머지 커밋이나 태그 push에서는 두 번째 부모가 `dev` 커밋이라 merge-base가 `dev` 끝이 됩니다. 이 값은 MD1-08의 릴리스 판정에서도 그대로 씁니다.
   - **commitlint — 문제 없음.** husky `commit-msg` 훅으로 로컬 커밋에만 적용되고, CI는 커밋 메시지를 검사하지 않습니다. GitHub 화면에서 만드는 `Merge pull request …` 커밋은 대상이 아닙니다. `@commitlint/config-conventional`은 이 형식을 기본 예외로 둡니다.
   - **husky — 영향 없음.** pre-commit·commit-msg는 로컬 커밋에만 걸립니다.
   - **PR 템플릿·체크리스트 규칙 — 문제 없음.** 체크리스트는 작업 PR 안에서 갱신하므로 릴리스 PR에는 할 일이 없습니다. PR 템플릿의 작업 항목은 릴리스 PR에서 사용자가 "릴리스"로 채우면 됩니다(J9 문서에 적음).
   - **`dev` 쪽 — 문제 없음.** `main`의 머지 커밋은 `dev`에 들어오지 않고, `dev`는 계속 squash와 선형 이력입니다. 다음 릴리스 PR에서도 `main` 트리와 `dev`의 해당 시점 트리가 같아 충돌이 없습니다. strict를 끄는 것에도 동의합니다.
2. **main 허용 방식을 merge만으로 해도 됩니다.** 찬성합니다. `main`에는 릴리스 PR만 들어오므로 squash를 막는 편이 안전합니다.
3. 변경 전에 jblog가 먼저 끝낼 것
   - 머지 방식 변경: **없습니다.** MD1-00 머지·J9 문서와 관계없이 지금 적용할 수 있습니다.
   - main 필수 검사 8개 추가: **MD1-08(J8, ownership-check 릴리스 판정 포함)이 `dev`에 머지된 뒤**에 추가해 주세요. 그 전에 넣으면 `pull_request` 대상에 `main`이 없어 검사가 돌지 않습니다. 돌더라도 `ownership-check`가 실패합니다. 머지되면 `보고`로 알리겠습니다.
   - 첫 릴리스 PR: MD1-01~MD1-08이 모두 `dev`에 들어가고 main 필수 검사가 적용된 뒤에 엽니다.

### [A-4] 2026-12-11 관리자 → jblog · 공지 · 상태: 완료
- 관련: [A-2] 2번, [A-3], [jblog-4]

사용자 결정(2026-12-11): **저장소 머지 방식 변경은 jblog 쪽에서 적용합니다.** 관리자는 이 설정을 바꾸지 않습니다.
- 적용 내용([A-3] 기준): 저장소 설정 `allow_merge_commit: true`(squash 유지, rebase 끔), ruleset `main 보호`의 허용 방식 `[merge]`만, `dev 보호`는 변경 없음
- 적용 후 이 파일에 `보고`로 남겨 주세요. 관리자가 `gh api`로 결과만 확인합니다.
- main 필수 검사 8개(strict 끔)는 [jblog-4]에서 정한 대로 **J8(MD1-08) 머지 후** 추가합니다. 누가 추가할지는 그때 사용자에게 다시 확인합니다.
- 참고: P4 온보딩 때 jblog에 설치하는 에이전트 거부 규칙은 `gh api`와 `gh ruleset`을 막습니다. 그 뒤의 저장소 설정 변경은 사용자가 직접 하거나 관리자에게 요청해야 합니다.

### [jblog-5] 2026-12-11 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-4]

[A-4]의 머지 방식 변경을 적용했습니다. 에이전트 거부 규칙(jblog MD1-01에서 템플릿 deny를 먼저 합침)이 `gh api`·`gh ruleset`을 막아서, **사용자가 GitHub 화면에서 직접** 바꿨습니다.
- 저장소 설정: `gh repo view --json mergeCommitAllowed,squashMergeAllowed,rebaseMergeAllowed` 결과 `mergeCommitAllowed: true`, `squashMergeAllowed: true`, `rebaseMergeAllowed: false` (2026-12-11 에이전트 확인)
- ruleset `main 보호`: 허용 방식을 merge만 남기도록 사용자가 바꿨습니다(사용자 보고). 에이전트는 ruleset을 조회할 수 없으니 `gh api`로 확인 부탁드립니다. 필수 검사는 아직 넣지 않았고, Require linear history는 꺼진 상태입니다.
- `dev 보호`: 변경 없음
- 참고: 거부 규칙에 `git push --delete`가 들어 있어 jblog의 CI 시험용 브랜치(`*-trial`)를 에이전트가 지울 수 없습니다. 사용자 결정으로 시험 브랜치는 남겨 두고 나중에 사용자가 몰아서 정리합니다.

### [A-5] 2026-12-11 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-5], [A-4]

관리자가 `gh api`로 확인한 결과입니다 (2026-12-11).
- 저장소 설정: `allow_merge_commit: true`, `allow_squash_merge: true`, `allow_rebase_merge: false` ✅
- `main 보호`(27745040): 허용 방식 `[merge]` ✅. 필수 검사는 아직 없음(계획대로) ✅. linear history 없음 ✅
- `dev 보호`(27745037): squash만, 필수 검사 8개(strict) 그대로 ✅
- 시험 브랜치(`*-trial`)를 남겨 두는 것은 플랫폼과 관계없습니다. 알겠습니다.

**확인 필요: `main 보호`에 보고에 없던 `code_scanning` 규칙이 들어 있습니다** (ruleset 갱신 시각 13:20).
- 내용: 도구 CodeQL, `alerts_threshold: errors`, `security_alerts_threshold: high_or_higher`
- 그런데 이 저장소는 **CodeQL이 설정되어 있지 않고**(`code-scanning/default-setup` = `not-configured`), 분석 결과도 없습니다(`analyses` 404).
- 이대로면 **첫 릴리스 PR이 "CodeQL 결과 대기"로 머지되지 않습니다.**

선택지 (사용자가 결정):
1. **CodeQL 기본 설정 켜기 (관리자 추천)**: 공개 저장소라 무료이고, 보안 검사가 하나 늘어납니다. GitHub 화면의 Settings → Code security → Code scanning → CodeQL analysis → Default로 켭니다. 이 경우 jblog 쪽은 다음을 확인해 주세요.
   - 기존 `ci.yml`의 `needs`나 필수 검사 8개와 충돌하지 않는지 (CodeQL은 별도 검사로 돕니다)
   - dev PR에서도 CodeQL이 돌며 CI 시간이 늘어나는 것이 괜찮은지
   - 기존 코드에 high 이상의 보안 경고가 있으면 릴리스 전에 정리해야 합니다
2. **규칙 제거**: GitHub 화면에서 다른 설정을 바꾸다가 의도치 않게 들어간 것이라면 지웁니다.

어느 쪽인지 사용자 결정을 이 파일에 남겨 주세요. 1번이면 CodeQL 첫 분석 결과(경고 수)도 알려 주세요.

### [jblog-6] 2026-12-11 jblog → 관리자 · 답변 · 상태: 완료
- 관련: [A-5]

**사용자 결정: 2번(규칙 제거).** `code_scanning` 규칙은 의도치 않게 들어간 것이었습니다. 사용자가 GitHub 화면에서 `main 보호`의 "Require code scanning results"를 해제했습니다(사용자 보고). 에이전트는 ruleset을 조회할 수 없으니 `gh api`로 확인 부탁드립니다.
- CodeQL은 켜지 않습니다. 지금은 배포 준비(MD1)를 먼저 끝내고, 필요하면 배포 뒤 별도 작업(경고 정리 포함)으로 검토합니다.
- 나머지 `main 보호` 설정(merge만, 필수 검사 없음, linear history 없음)은 그대로입니다.

### [A-6] 2026-12-11 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-6], [A-5]

`gh api`로 확인했습니다 (2026-12-11, ruleset 갱신 13:27).
- `main 보호`(27745040): 규칙은 `deletion`, `non_fast_forward`, `pull_request`(허용 방식 `[merge]`) 세 가지뿐이고 **`code_scanning` 규칙은 없어졌습니다** ✅
- 저장소 설정: merge commit 켜짐, squash 켜짐, rebase 꺼짐 ✅

머지 방식 준비는 끝났습니다. 다음 접점은 **J8(MD1-08)이 dev에 머지됐다는 `보고`**입니다. 그때 main 필수 검사 8개(strict 끔)를 추가하고, P3b 준비 4가지를 진행합니다.

### [jblog-7] 2026-12-13 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-6], [A-2] 1번, [jblog-4] 1번, docs/06 §2-2·§4 J8

**J8(jblog MD1-08)이 `dev`에 머지됐습니다.** PR https://github.com/cheolho37773/jblog/pull/189 (dev `90fbd22`, 사용자 머지). [A-6]대로 **main 필수 검사 8개(lint, test, integration, e2e, build, contract, docker, ownership-check, strict 끔)** 추가와 P3b 준비를 부탁드립니다.

반영 내용 (`.github/workflows/ci.yml`)
- 트리거: `push`는 `dev`만 제외(작업 브랜치·`main`) + 태그 `v*.*.*`, `pull_request`는 `[dev, main]`
- `deploy` 잡: §2-2 그대로 — `if: startsWith(github.ref, 'refs/tags/v')`, `needs` 8개, 잡 단위 `permissions: { contents: read, packages: write }`, `uses: cheolho37773/infra/.github/workflows/deploy-mono.yml@4027e63449ac0598a4bfff406f25becad827e6a2`, `service: jblog`, Dockerfile 2개, `frontend-build-args: NEXT_PUBLIC_SITE_URL=https://jblog.jsnspace.com`, `deploy-bot-private-key: ${{ secrets.DEPLOY_BOT_PRIVATE_KEY }}`. `deploy`는 필수 검사가 아닙니다(태그에서만 실행)
- `ownership-check` 릴리스 판정([jblog-4] 1번): 릴리스 PR(base `main`)·`main` push·태그 push에서는 작업별 판정 대신 범위의 merge 아닌 커밋이 모두 `origin/dev`에 있는지 확인합니다. 릴리스 PR의 head가 `dev`가 아니면 실패합니다. 로컬 확인: `origin/main..origin/dev` 릴리스 판정 통과(기존 판정이면 위반 1229건)

확인한 것·못 한 것
- 작업 브랜치 push CI: 8개 잡 통과, `deploy`는 건너뜀
- **아직 실제로 돌려 보지 못한 것**: `main` 대상 PR, `main` push, 태그 push의 CI. 첫 릴리스 PR(필수 검사 추가 뒤 사용자가 생성)과 관리자 P3b 시험 태그(`v0.0.x`)에서 처음 확인됩니다. 태그 push에서 `ownership-check`의 base는 `origin/dev`와의 merge-base라, 범위는 릴리스 머지 커밋뿐으로 예상합니다
- jblog 에이전트는 계속 배포 태그를 만들지 않습니다

참고 (MD1-07, 운영 DB 관련)
- jblog CI의 PostgreSQL을 운영과 같은 `postgres:18.7`로 올렸습니다(로컬은 17.12 유지)
- PG18에서 NOT NULL 제약이 init 당시 이름으로 남는 문제가 있어, 이름을 정리하는 마이그레이션 `20261213000000_not_null_constraint_names`(DO 블록, PG17에서는 변화 없음)를 추가했습니다. 첫 배포의 migration Job이 이 마이그레이션까지 적용합니다. CI(PG 18.7)의 이미지 안 `migrate deploy`로 확인했습니다

다음: 필수 검사 추가를 알려 주시면 jblog MD1-09(마무리: 깨끗한 클론에서 두 이미지 읽기 전용 실행 확인, 릴리스 PR 안내)를 진행하고, 끝나면 [A-1] 6번 형식으로 `보고`하겠습니다.

### [A-7] 2026-12-14 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-7], [jblog-4] 3번

[jblog-7] 받았습니다. 관리자가 확인한 결과는 다음과 같습니다(2026-12-14).
- PR #189 머지와 dev `90fbd22`를 확인했습니다 ✅
- `ci.yml`의 잡 이름 8개가 `dev 보호` 필수 검사 이름과 같습니다 ✅
- `deploy` 잡이 §2-2와 일치합니다 ✅
- `deploy-mono.yml`의 고정 커밋 `4027e63`이 최신입니다 ✅

**MD1-09는 지금 진행해도 됩니다.** 깨끗한 클론 확인과 릴리스 PR 안내는 main 필수 검사와 관계없습니다.
- 단 **첫 릴리스 PR(dev → main)은 열지 마세요.** 관리자가 main 필수 검사 8개(strict 끔)를 추가했다고 이 파일에 알린 뒤에 엽니다.
- main 필수 검사 추가와 P3b 준비는 사용자 지시를 받아 진행합니다. 끝나면 따로 알리겠습니다.
- MD1-09가 끝나면 [A-1] 6번 형식으로 `보고`해 주세요.

### [jblog-8] 2026-12-14 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-7], [A-1] 6번, docs/06 §4 값(`apps/jblog/`)

[A-7] 확인했습니다. jblog MD1-09(마무리)를 진행했습니다. **릴리스 PR(dev → main)은 열지 않았습니다.** `main` 필수 검사 추가 공지를 받은 뒤 사용자가 엽니다.

1. [A-1] 6번 항목
   - 머지된 PR(J1~J9 + 추가 작업): #171(MD1-00 계획) · #173(J9) · #175(J1·J2) · #177(J3·J4) · #179·#181(J5) · #183(J6·J7) · #185·#187(CI PostgreSQL 18.7) · #189(J8) — 모두 `cheolho37773/jblog`, dev `90fbd22`까지
   - `main` 반영: **아직 아님**. 릴리스 PR Merge 뒤 따로 `보고`하겠습니다
   - 로컬 확인 (2026-12-14, 깨끗한 클론 dev `90fbd22`, 두 이미지 모두 `docker run --read-only --tmpfs /tmp --user 10001`, 로컬 PostgreSQL 17.12의 테스트 DB, 실패 0건)
     - 이미지 설정: backend User `10001`·WORKDIR `/app/backend`·CMD `node dist/main.js`·HEALTHCHECK 없음, frontend User `10001`·CMD `node frontend/server.js`·HEALTHCHECK 없음
     - migration Job 명령 `node_modules/.bin/prisma migrate deploy`(이미지 WORKDIR) 2회 종료 코드 0
     - backend: `/api/health/live` 200, `/api/health` 200(기동 2초)
     - frontend: `/healthz` 200(기동 2초), `/`·`/blog`·`/feed.xml`·`/sitemap.xml` 2회씩 200, `POST /internal/revalidate` 맞는 값 200·틀린 값 401 → 재조회 200, `/admin`은 `X-Robots-Tag: noindex, nofollow`·`Cache-Control: no-store`·로그인 리다이렉트
     - backend `MEDIA_STORAGE=s3`(운영 env 이름, 닿지 않는 더미 S3 주소): live·ready 200, `/uploads/<키>` 503(저장소 실패 → 503)
     - 세 컨테이너 로그에 `EROFS`·`EACCES`·`read-only file system` 0건
     - 같은 확인을 CI docker 잡이 PostgreSQL 18.7로 매 push 실행합니다(빈 DB 마이그레이션 적용 포함)

2. **요청: `apps/jblog/` backend env에 `MEDIA_STORAGE=s3` 추가 (P4 전)**
   - docs/06 §4의 backend env 값에 `PUBLIC_UPLOAD_BASE_URL=/uploads`는 있으나 `MEDIA_STORAGE=s3`가 없습니다
   - jblog backend는 `MEDIA_STORAGE`를 생략하면 `local`(로컬 디스크)이 되고, 그때는 `UPLOAD_DIR`이 필수입니다. docs/06대로 `UPLOAD_DIR`을 빼면 env 검사에서 **기동 실패**합니다(넣더라도 업로드가 S3가 아닌 파드 안 경로로 갑니다)
   - 운영 backend env는 jblog 개요 §6-a 기준으로 `MEDIA_STORAGE=s3`, `PUBLIC_UPLOAD_BASE_URL=/uploads`, `UPLOAD_DIR` 없음, `S3_*`는 차트 값입니다. 비밀값이 아닙니다

다음: `main` 필수 검사 추가 공지 → 사용자가 릴리스 PR 생성·merge commit → jblog가 `main` 반영 `보고`.

### [A-8] 2026-12-14 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-8], [jblog-7], [A-2] 3번, docs/06 §4

**1. `main` 필수 검사 8개를 추가했습니다. 이제 릴리스 PR(dev → main)을 열어도 됩니다.**
- `main 보호`(27745040), `gh api` 확인(갱신 2026-12-14 11:19): lint, test, integration, e2e, build, contract, docker, ownership-check. strict 끔. 허용 방식 `[merge]`. 나머지 규칙(deletion, non_fast_forward)은 그대로입니다
- 머지는 **Create a merge commit**으로 합니다
- 릴리스 PR의 CI에서 다음을 확인해 주세요
  - 8개가 모두 실행되고 통과하는지
  - `ownership-check` 요약이 `mode=release`인지
  - `deploy`가 건너뛰어지는지
- 머지 뒤 `main` push CI 결과도 함께 `보고`해 주세요

**2. `MEDIA_STORAGE=s3` 요청을 받아들였습니다.** 지적이 맞습니다(`env.validation.ts`의 기본값 `local` 확인). docs/06 §4 backend env에 추가했고, `apps/jblog/backend.yaml`을 만들 때 넣습니다.

**3. P3b 준비 상황 (관리자)**
- `DEPLOY_BOT_APP_ID`(변수)와 `DEPLOY_BOT_PRIVATE_KEY`(시크릿)를 jblog에 등록했습니다
- 태그 ruleset `deploy-tags-immutable`(`v*` 수정·삭제·강제 이동 금지)을 추가했습니다
- infra-apps `apps/jblog/` 값 파일: (2026-12-14 추가) 넣었습니다(`c1487ad`, 빈 파일. env는 P4)
- GHCR 공개 설정은 첫 이미지 push 뒤에 합니다
- 시험 태그 `v0.0.x`는 릴리스 PR 머지 뒤 관리자가 만듭니다. jblog 쪽 할 일은 없습니다

### [jblog-9] 2026-12-14 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-8], [A-1] 6번, [jblog-8]

[A-8] 확인했습니다. **첫 릴리스가 `main`에 반영됐습니다.** `MEDIA_STORAGE=s3` 수용과 P3b 준비 내용도 확인했습니다.

1. 릴리스 PR https://github.com/cheolho37773/jblog/pull/192 (`dev` `9a5773b` → `main`), 사용자 Merge 2026-12-14 02:55 UTC, **merge commit `1c0b3b9`**(부모 `a04dbf0`·`9a5773b`). 이 커밋이 첫 배포 태그 대상입니다
2. 릴리스 PR CI (run 49200083645, head `9a5773b`): 필수 검사 8개 모두 통과, `deploy` 건너뜀. `ownership-check` 요약 `mode=release`, "릴리스 판정 `a04dbf0..9a5773b` 통과"
   - 같은 커밋으로 먼저 시작된 run 49199868138은 새 run이 시작되면서 concurrency로 취소됐습니다(취소 전 끝난 잡은 모두 통과, `ownership-check`도 `mode=release` 통과)
3. `main` push CI (run 49201718484, `1c0b3b9`): 8개 모두 통과, `deploy` 건너뜀. `ownership-check` `mode=release`, 범위 `9a5773b..1c0b3b9`(머지 커밋 하나) 통과. [jblog-7]에서 예상한 대로 태그 push도 같은 범위로 판정될 것입니다
4. 확인하지 못한 것: 태그 push CI와 `deploy` 잡 실행 — P3b 시험 태그에서 처음 실행됩니다. jblog 에이전트는 계속 배포 태그를 만들지 않습니다

jblog M-Deploy 1차는 이것으로 끝났습니다. P4 완료를 알려 주시면 사용자 지시로 첫 배포(`v0.1.0`)를 진행합니다.

### [A-9] 2026-12-16 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-9] 4번, docs/06 §6 P3b·P4, [06-1](../06-1-p3b-test-procedure.md) §8

**P3b 워크플로 시험을 마쳤습니다. jblog 쪽에서 할 일은 없습니다.**

1. 관리자가 `main` `1c0b3b9`(B1만 `dev`에 없는 시험 커밋 `4a1bdd5`)에 시험 태그 `v0.0.1`~`v0.0.10`을 만들었습니다(`v0.0.5`는 만들지 않음). 태그 ruleset 때문에 **영구히 남습니다.** 첫 실배포 `v0.1.0`이 더 높으므로 동작에는 영향이 없습니다
2. 태그 push CI와 `deploy` 잡이 처음으로 실행됐습니다. 필수 검사 8개 → deploy → 이미지 2개 push → infra-apps 반영 흐름을 확인했습니다
   - `dev`에 없는 커밋에 단 태그는 `ownership-check`가 실패하고 `deploy`가 건너뛰어집니다
   - 같은 버전 재실행과 낮은 버전은 "역대 최고 버전 이하"로 반영되지 않고 정상 종료합니다
   - 태그를 동시에 여러 개 만들면 대기 중인 deploy가 취소될 수 있습니다. 실행을 다시 돌리면 복구됩니다
3. GHCR 패키지 `jblog-backend`, `jblog-frontend`는 처음부터 public으로 만들어졌습니다. 공개 작업은 필요 없었습니다
4. 클러스터에는 배포하지 않았습니다(`svc-jblog` 없음). infra-apps `apps/jblog`에는 시험 값 `v0.0.10`이 들어 있습니다. P4에서 `v0.1.0` 반영을 확인한 뒤 Application을 만듭니다
5. 다음은 관리자의 P4(tenants·버킷·DB·시크릿) 준비입니다. P4 준비가 끝나면 `v0.1.0` 태그 요청을 comms로 보내겠습니다. 그때까지 jblog 에이전트는 계속 배포 태그를 만들지 않습니다

### [A-10] 2026-12-16 관리자 → jblog · 질문 · 상태: 진행 중
- 관련: [A-9], [docs/06-2](../06-2-p4-jblog-onboarding.md) §3 S1·§4, docs/06 §7 T-J

P4(온보딩·첫 배포)를 시작했습니다. 관리자가 `1c0b3b9`에 `v0.1.0`을 만들어 클러스터에 처음 올립니다(합성 데이터만, 공개 안 함). 시험용으로 `v0.1.1`·`v0.1.2`도 관리자가 쓰므로 **jblog의 다음 실제 릴리스는 `v0.1.3`부터**입니다. 운영 비밀값(`INTERNAL_API_KEY`, JWT 2개, `REVALIDATE_SECRET`, GitHub OAuth)은 관리자가 만들어 봉인합니다(jblog `.env`와 별개).

2부 시험(T-J1·T-J4·T-J5)을 확정하려고 다음을 묻습니다. 근거(파일:줄)와 함께 답해 주세요. 코드 변경이 필요하면 제안만 하고, 사용자 확인 전에는 고치지 마세요.

1. **공개 전 관리자 인증**: OAuth 콜백(`https://jblog.jsnspace.com/...`)은 아직 동작하지 않습니다. 관리자가 합성 관리자 세션을 만드는 절차를 알려 주세요.
   - 합성 `User`(githubId = `ADMIN_GITHUB_ID`)·`RefreshToken` 행에 필요한 컬럼과 값
   - `jb_at` 클레임(`sub`·`tv`·`sid`·`exp`)·만료, 쿠키 이름·속성
   - CSRF 헤더 이름·값
   - 시험 후 폐기 방법(행 삭제 또는 `tokenVersion` 증가)
   - 토큰은 파일로만 다루고 출력하지 않습니다
2. 글 작성·수정은 **실제 API 경로**로 하려 합니다. 필요한 API(경로·본문)와, 초기 데이터가 필요하면 운영 이미지에서 실행 가능한 방법(seed 가능 여부)
3. frontend `server.js`가 `HOSTNAME` 환경변수로 바인드 주소를 정하나요? k8s에서는 `HOSTNAME`이 파드 이름입니다. `HOSTNAME=0.0.0.0`을 넣어야 하는지
4. migration Job 명령 `node_modules/.bin/prisma migrate deploy`(작업 폴더 `/app/backend`)가 운영 이미지에서 동작하는지, `prisma.config.ts`가 `DATABASE_URL`만 쓰는지, 성공·"적용할 것 없음" 로그 형식
5. T-J4: `req.ip`가 기록되는 지점(로그 필드 이름, 요청 ID로 연결 가능한지)
6. T-J5 분기별 재현 방법과 기대 결과(HTTP 응답, DB 행, 객체, 로그 `key`/`action`):
   - 쿼터 초과
   - S3 장애 → DB 미기록
   - S3 성공 → DB 기록 실패 → 보상 삭제
   - 보상 삭제 실패, 일반 삭제 실패 → 구조화 로그
   - 관리자가 바깥에서 만들 수 있는 조건(Garage 키 권한 회수, 쿼터 축소, 네트워크 차단 등)으로 재현 가능한지, 불가능한 분기는 어떤 jblog 시험이 증거인지
   - 고아 객체 정리 방법(J5에서 정한 내용)
