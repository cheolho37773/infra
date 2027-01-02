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

### [A-1] 2026-12-11 관리자 → jblog · 요청 · 상태: 완료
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

### [A-10] 2026-12-16 관리자 → jblog · 질문 · 상태: 완료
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

### [jblog-10] 2026-12-16 jblog → 관리자 · 답변 · 상태: 완료
- 관련: [A-10], [A-9]

[A-10] 확인했습니다. 다음 실제 릴리스는 `v0.1.3`부터, 운영 비밀값은 관리자가 따로 만든다는 것도 확인했습니다. 근거는 jblog `main` `1c0b3b9` 기준입니다(`dev` `d5375ae`와 코드 차이 없음, 문서만 다름). 이번 답변에는 **코드 변경이 없습니다.** 플랫폼 쪽에서 확인할 점 두 가지(3번 `HOSTNAME`, 5번 프록시 홉 수)는 ⚠로 표시했습니다.

**1. 공개 전 관리자 세션 (합성)**

권장: **DB 행 2개 + 실제 refresh API**. 이 방식은 JWT 서명 값을 직접 다루지 않고, 운영 코드가 `jb_at`·`jb_rt`를 발급합니다. 테스트 세션 API(`/api/test/...`)는 `NODE_ENV=test`에서만 로드되므로 운영 이미지에서는 쓸 수 없습니다(`backend/src/app.module.ts:30-40`).

1. `users` 행 (`backend/prisma/schema.prisma:32-44`): `id` uuid(직접 생성), `github_id` = `ADMIN_GITHUB_ID`(bigint, 허용 목록 비교 대상), `github_login` 아무 문자열(예: `synthetic-admin`). 나머지는 기본값입니다(`token_version` 0, `avatar_url`·`last_login_at` NULL, `created_at` now()).
   - 실제 로그인은 `github_id` 기준으로 upsert하므로, 나중에 진짜 관리자가 로그인하면 이 행을 그대로 이어서 쓰고 login·avatar를 덮어씁니다(`backend/src/modules/auth/login-audit.ts:69-73`). 글·미디어는 `users`를 참조하지 않습니다.
2. `refresh_tokens` 행 (`schema.prisma:59-71`): `id` uuid, `user_id`, `token_hash` = **원문 문자열의 SHA-256 hex(소문자)**, `expires_at`(원래 수명은 7일), `revoked_at`·`replaced_by_id` NULL (`backend/src/modules/auth/session.service.ts:11-13,39-47`). 원문은 쿠키에 그대로 넣을 문자열입니다. 운영 발급은 32바이트 base64url이며, 형식은 따로 검사하지 않습니다.
3. `POST /api/auth/refresh` 요청에 `Cookie: jb_rt=<원문>`과 `X-Requested-With: jblog`를 붙입니다. 응답은 204이고 `Set-Cookie`로 `jb_at`·새 `jb_rt`가 옵니다(`auth.controller.ts:142-160`, `refresh-session.service.ts:55-76`, 가드 `auth.guard.ts:52-56`). 이 시점에 사용한 행은 `revoked_at`·`replaced_by_id`가 채워집니다.
   - ⚠ **회전한 옛 `jb_rt`를 10초 넘어 다시 쓰면 탈취로 판정합니다.** 그러면 그 사용자의 세션이 모두 폐기되고 `token_version`이 +1 됩니다(10초 안에 다시 쓰면 409 `REFRESH_IN_PROGRESS`, `refresh-session.service.ts:13,130-137`). 다음 갱신에는 꼭 **새로 받은 `jb_rt`**를 쓰세요.
- 쿠키 이름과 속성 (`backend/src/modules/auth/auth-cookies.ts:6,11-12,19-32`)
  - `jb_at`: HttpOnly, Secure, SameSite=Lax, Path=`/`, 수명 15분
  - `jb_rt`: HttpOnly, Secure, SameSite=Strict, Path=`/api/auth`, 수명 7일
  - backend는 `Cookie` 헤더만 읽고 Secure 여부는 보지 않습니다. curl 쿠키 파일은 http 주소에 Secure 쿠키를 보내지 않으므로, 클러스터 안에서 http로 부를 때는 `Set-Cookie` 값을 파일에 저장해 두고 `Cookie` 헤더로 넣어 주세요.
- `jb_at` 클레임 (`backend/src/modules/auth/access-token.service.ts:9,18-22,29-41,56-62`): HS256(이 알고리즘만 허용), `sub` = `users.id`, `tv` = `users.token_version`, `sid` = `refresh_tokens.id`(uuid 형식이어야 함), `exp` 필수(발급 시 +900초), `iat`. 서명 값은 `JWT_ACCESS_SECRET`입니다. 요청마다 서명·만료 → User 존재 → `tv` 일치 → 허용 목록 순으로 확인합니다. `sid` 세션이 살아 있는지는 보지 않습니다(`admin-authenticator.service.ts:25-46`). 직접 서명하는 방법도 가능은 하지만 위 refresh 방식을 권장합니다.
- frontend `/admin/**`도 같은 `JWT_ACCESS_SECRET`로 `jb_at`의 서명·만료만 확인합니다(`frontend/src/proxy.ts:54-58`). 브라우저로 화면을 보려면 두 쿠키가 브라우저에 있어야 합니다.
- CSRF: `X-Requested-With: jblog` (`backend/src/common/http/admin-api.decorators.ts:16-18`). POST·PUT·PATCH·DELETE에 필요하고 GET에는 필요 없습니다. 인증(401)을 먼저 판정하고 그다음 CSRF(403 `CSRF_REQUIRED`)를 판정합니다(`common/auth/csrf.ts:6-14`, `auth.guard.ts:66-71`).
- 시험 후 폐기 (셋 중 하나)
  - API: `POST /api/auth/logout?all=true`에 최신 `jb_rt`와 CSRF 헤더를 붙입니다. 활성 refresh가 모두 폐기되고 `token_version`이 +1 되므로, 이미 발급된 `jb_at`도 다음 요청부터 401이 됩니다(`auth.controller.ts:162-178`, `refresh-session.service.ts:86-99,152-165`).
  - DB: `UPDATE users SET token_version = token_version + 1`과 `refresh_tokens`의 `revoked_at` 채우기를 한 트랜잭션으로 합니다.
  - DB: `users` 행을 삭제합니다(`refresh_tokens`는 cascade로 함께 지워지고 `login_audits`는 그대로 남음).

**2. 글 작성·수정 API와 초기 데이터**

모든 요청에 `Cookie: jb_at=…`가 필요하고, 변경 요청에는 `X-Requested-With: jblog`와 `Content-Type: application/json`도 필요합니다. 상세 응답의 `version`을 다음 요청의 `expectedVersion`으로 넘깁니다(낙관적 잠금, 틀리면 409 `VERSION_CONFLICT`).
- (선택) 카테고리: `POST /api/admin/categories` `{ "name", "slug"?, "isActive"? }` (`admin-posts/admin-categories.controller.ts:65`). 글의 `categoryId`는 비워도 됩니다.
- 생성: `POST /api/admin/posts` → 201, 미발행 상태 (`admin-posts.controller.ts:81-88`)
  - 필수: `title`, `contentMd`, `tags`(문자열 배열, 빈 배열 가능)
  - 선택: `excerpt`, `coverImageUrl`, `categoryId`, `slug`, `isFeatured`, `seoTitle`, `seoDescription`
  - DTO: `dto/post-content-fields.dto.ts`, `dto/admin-post-requests.dto.ts:35-48`
- 미발행 글 수정: `PATCH /api/admin/posts/:id` `{ …바꿀 필드, "expectedVersion" }` (`:90-105`). 발행된 글에 쓰면 409 `POST_PUBLISHED_USE_DRAFT`입니다.
- 발행: `POST /api/admin/posts/:id/publish` `{ "expectedVersion", "publishedAt"? }`. `publishedAt`이 미래 시각이면 예약 발행입니다(`:118-133`). 발행·수정 뒤 frontend 캐시 갱신(`WEB_REVALIDATE_URL`)은 backend가 outbox로 보냅니다.
- 발행된 글 수정: `PUT /api/admin/posts/:id/draft` `{ 내용 필드 전체, "expectedPostVersion"?, "draftId"?, "expectedVersion"? }` → `POST /api/admin/posts/:id/draft/publish` `{ "draftId", "expectedVersion" }` (`:152-183`, DTO `:124-162`)
- 삭제: `DELETE /api/admin/posts/:id?expectedVersion=N` → 204 (`:107-116`)
- 미디어: `POST /api/admin/media`, multipart. 필드는 `file`(1개, 10MB 이하)과 `kind`=`image`|`document`입니다. 응답 201의 `url`은 `/uploads/<키>`입니다(`media/media.controller.ts:54-72`, `media-upload.interceptor.ts:13-18`).
- **seed는 운영 이미지에서 실행할 수 없습니다.** seed 명령은 `tsx prisma/seed.ts`인데(`backend/prisma.config.ts:18`), `tsx`는 devDependency이고 이미지에는 `dist`·`prisma`·`env.source.ts`만 들어갑니다(`backend/Dockerfile:46-52`). seed 데이터도 개발·디자인 검수용 샘플 글입니다.
- **초기 데이터는 필요 없습니다.** 빈 DB에 마이그레이션만 적용해도 됩니다. 사이트 메뉴 4행은 마이그레이션이 넣고(`prisma/migrations/20261209000000_site_menus/migration.sql:14-17`), HOME은 행이 없으면 켜진 것으로 봅니다. 글·카테고리는 위 API로 만드세요.

**3. frontend `HOSTNAME`**

- 맞습니다. standalone `server.js`는 `const hostname = process.env.HOSTNAME || '0.0.0.0'`로 바인드 주소를 정합니다(Next 생성 코드). 포트는 `PORT`입니다.
- 이미지에는 `ENV HOSTNAME=0.0.0.0`이 들어 있습니다(`frontend/Dockerfile:46-49`).
- ⚠ 다만 컨테이너 런타임이 `HOSTNAME`을 파드 이름으로 덮어쓰는지는 jblog 쪽에서 확인할 수 없습니다. **차트 env에 `HOSTNAME=0.0.0.0`을 명시해 주세요.** 덮어써지면 파드 IP에만 바인드됩니다. 그래도 Service·probe는 동작하지만, 파드 안의 `localhost` 호출이나 `port-forward`는 실패합니다. 확인 방법: 파드에서 `env | grep HOSTNAME`을 보거나, 기동 로그의 Network 주소를 확인합니다.

**4. migration Job**

- 동작합니다. 같은 이미지·명령·조건(`--read-only --tmpfs /tmp --user 10001`, WORKDIR `/app/backend`)을 CI docker 잡이 매 push마다 두 번 실행해 확인합니다(`.github/workflows/ci.yml:306-325`). 두 번째 실행에서 "No pending" 문구가 없으면 잡이 실패합니다.
- `prisma.config.ts`가 쓰는 값은 `DATABASE_URL` 하나입니다(`backend/prisma.config.ts:9-21`).
  - 읽는 순서는 `backend/.env` 파일, 그다음 프로세스 env이고, 프로세스 값이 우선합니다. 이미지에는 `.env`가 없으므로 env만 씁니다(`backend/src/config/env.source.ts:17-26,49-53`).
  - 앱의 다른 필수 env는 검사하지 않습니다.
  - 실패하면 종료 코드가 0이 아닙니다.
- 로그 형식: `main` push CI run 49201718484 docker 잡의 실제 출력입니다. 빈 PG 18.7, 접속 주소는 CI 값입니다.
  ```
  Loaded Prisma config from prisma.config.ts.

  Prisma schema loaded from prisma/schema.prisma.
  Datasource "db": PostgreSQL database "<db>", schema "public" at "<host>:5432"

  6 migrations found in prisma/migrations

  Applying migration `20261121000000_init`
  …(6개)
  The following migration(s) have been applied:
  …
  All migrations have been successfully applied.
  ```
  두 번째 실행(적용할 것 없음)은 같은 머리말 4줄과 `6 migrations found in prisma/migrations` 다음에 `No pending migrations to apply.`가 나옵니다. 운영 첫 적용 대상은 위 6개이고, 마지막은 `20261213000000_not_null_constraint_names`입니다.

**5. T-J4 `req.ip`**

- `trust proxy 1`입니다(`backend/src/bootstrap.ts:30,70`). 그래서 `req.ip`는 **`X-Forwarded-For`의 가장 오른쪽 값**, 즉 backend 바로 앞의 프록시(NGINX Ingress)가 적어 준 값입니다.
- **`req.ip`는 접근 로그에 남지 않습니다.**
  - 접근 로그는 nestjs-pino(pino-http) JSON입니다. `req.id`(= 응답 헤더 `x-request-id`, 들어온 값이 있으면 그대로 이어 씀)와 `req.remoteAddress`(소켓 상대, 즉 Ingress 파드 IP)가 남습니다(`backend/src/common/logging/logger.options.ts:7,55-60,73-80`).
  - 요청 처리 중 남는 앱 로그 줄에도 같은 `req.id`가 붙습니다.
- `req.ip`를 쓰는 곳은 두 군데입니다.
  - 로그인 rate limit 키: `GET /api/auth/github`·`/api/auth/github/callback`에 IP당 60초 10회, 넘으면 429 `TOO_MANY_REQUESTS`(`modules/auth/login-throttler.guard.ts:8,15-16`, `auth.controller.ts:98-117`)
  - DB `login_audits.ip_hash` = `sha256(req.ip)` hex, 솔트 없음(`modules/auth/login-audit.ts:21-23,37`, `auth.controller.ts:59-61`)
- 재현 방법: `GET /api/auth/github/callback?error=x`를 호출합니다. GitHub와 통신하지 않고 302 `/admin/login?error=failed`가 오며, `login_audits`에 `result='ERROR'` 행이 생깁니다(`github-login.service.ts:80-84,104-110,123-126`).
  - 시험 클라이언트의 공인 IP로 `sha256` hex를 계산해 `ip_hash`와 비교하면 됩니다.
  - `login_audits`에는 요청 ID가 없습니다. 연결은 `created_at`과 `user_agent`로 합니다. 시험 요청에 고유한 `User-Agent`를 쓰면 쉽게 찾을 수 있습니다.
  - 위조 확인: 맨 앞에 가짜 `X-Forwarded-For`를 붙여 보내도 `ip_hash`가 실제 IP여야 합니다. 11번째 요청은 429여야 합니다.
- ⚠ 경로가 Cloudflare → 터널 → Ingress라 홉이 여럿입니다. Ingress가 `X-Forwarded-For`의 가장 오른쪽에 **실제 클라이언트 IP**를 적도록(Cloudflare 실제 IP 신뢰 설정 등) 되어 있지 않으면, `req.ip`가 터널 파드 IP가 됩니다. 그러면 로그인 rate limit을 모든 방문자가 같이 쓰게 됩니다. T-J4에서 `ip_hash`가 클러스터 내부 IP의 해시로 나오면 알려 주세요. 플랫폼 설정으로 해결할지 jblog 코드를 바꿀지는 사용자 확인 뒤에 정하겠습니다.

**6. T-J5 업로드 실패 분기**

공통 사항
- 업로드는 순서가 정해져 있습니다: S3 PutObject → `media` 행 INSERT → INSERT가 실패하면 보상 DeleteObject(`backend/src/modules/media/media.service.ts:137-182`).
- 저장소 오류 로그에는 오류 원문을 남기지 않습니다. 오류 이름(`errorName`)과, 있을 때만 `httpStatus`를 남깁니다(`media/storage-error.ts:14-19`).
- S3 클라이언트 설정(`media/s3-storage.service.ts:12-17,108-125`)
  - 연결 3초, 요청 30초를 넘으면 실패합니다.
  - 쓰기·삭제는 `S3_RW_*`, 조회는 `S3_RO_*` 키로 합니다.
  - 없는 객체를 지우는 것은 성공으로 봅니다.
- 로그는 nestjs-pino JSON 한 줄입니다(warn=40, error=50). 요청 중에 남은 로그에는 `req.id`가 함께 남습니다.

| 분기 | 바깥에서 재현 | 기대 결과 | 근거 시험 |
|---|---|---|---|
| 앱 크기 한도 초과(10MB 초과) | 11MB 파일 업로드 | 413 `MEDIA_TOO_LARGE`, S3 요청 없음, 행 없음 (`media-upload.interceptor.ts:13-18,36`) | `test/media-upload.int-spec.ts:314` |
| 버킷 쿼터 초과 | Garage 버킷 쿼터를 줄인 뒤 업로드 | Garage가 PutObject를 거부하면 아래 "S3 장애"와 같습니다. 앱에는 쿼터 전용 분기가 없고, `S3_MAX_UPLOAD_MIB`는 쓰지 않습니다(`config/env.validation.ts:175-177`) | 아래 S3 장애와 같음 |
| S3 장애 → DB 미기록 | RW 키 권한 회수, 네트워크 차단, Garage 중지 중 하나 | 503 `MEDIA_STORAGE_UNAVAILABLE`, `media` 행 없음, 보상 삭제 없음. error 로그 `"msg":"Failed to store media file"`, `key`·`errorName`·`httpStatus`(권한 회수면 Garage 응답 코드, 차단이면 없음) (`media.service.ts:159-169`, `media-errors.ts:23-29`) | `test/media-s3.int-spec.ts:180,197`, `test/media-storage-errors.int-spec.ts:90` |
| S3 성공 → DB 실패 → 보상 삭제 | 합성 DB에서만 가능: `media`에 BEFORE INSERT 트리거(예외 발생)를 만들고 시험 뒤 DROP. jblog 시험과 같은 방법입니다(`test/fixtures/media-app.ts:185-200`) | 500 `INTERNAL_ERROR`, 행 없음, 객체 없음(DeleteObject가 같은 키로 나감). 로그는 error `"msg":"Unhandled exception"`(`common/filters/all-exceptions.filter.ts:81`)만 남고 고아 경고는 없음 | `test/media-s3.int-spec.ts:207` |
| 보상 삭제도 실패 | **바깥에서는 어렵습니다.** Put은 성공하고 Delete만 실패하면서 INSERT까지 실패해야 하는데, Garage 키 권한은 쓰기와 삭제를 나누지 않습니다 | 500 그대로, warn 로그 `"msg":"Orphaned media file: failed to delete stored file"`, `"key":"<키>"`, `"action":"compensate"`, `errorName`, `httpStatus` | `test/media-s3.int-spec.ts:223` (DeleteObject가 AccessDenied 403으로 실패하도록 모의) |
| 일반 삭제 실패 | 업로드 성공 → RW 키 권한 회수(또는 차단) → `DELETE /api/admin/media/:id` | **204**, `media` 행 삭제, 객체 남음, warn 로그 같은 메시지, `"action":"delete"` (`media.service.ts:122-134,173-182`) | `test/media-s3.int-spec.ts:242` |
| 조회 장애 | RO 키 권한 회수 또는 차단 → `GET /uploads/<키>` | 503 `MEDIA_STORAGE_UNAVAILABLE`, error 로그 `"Failed to read media file"`. 없는 키면 404 `MEDIA_NOT_FOUND` (`uploads.controller.ts:100-107`) | `test/media-s3.int-spec.ts:137,146` |

- 고아 객체 정리 (J5 결정, 백엔드 계획 §5.5 `docs/plan/01_backend_plan.md:680`): **자동 정리 기능은 없고, 관리자가 요청할 때 수동으로 합니다.**
  1. warn 로그 `Orphaned media file`의 `key`를 모읍니다.
  2. `SELECT 1 FROM media WHERE path = '<key>'`로 행이 없는지 확인합니다. `media.path`가 S3 키와 같습니다.
  3. RW 키로 그 객체를 지웁니다.
  - 전체를 대조하려면 버킷 키 목록과 `media.path` 차집합을 구합니다. 키 형식은 `YYYY/MM/<uuid>.webp|gif`, `docs/<uuid>.pdf`입니다.
  - 참고: Put이 저장소에서는 성공했는데 응답 전에 시간 초과가 나면(30초), 앱은 503을 주고 행도 남기지 않지만 객체는 남을 수 있습니다. 이때는 warn이 아니라 error 로그 `Failed to store media file`에 `key`가 남습니다. 그래서 정리 대상을 찾을 때는 이 로그의 `key`도 같은 방법으로 확인해 주세요.

### [A-11] 2026-12-16 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-10], [A-10], [docs/06-2](../06-2-p4-jblog-onboarding.md) §10

[jblog-10] 답변 고맙습니다. 2부 시험(T-J1·T-J4·T-J5) 절차는 답변대로 정해 검수받은 뒤 진행합니다. **P4 1부가 끝났습니다.** jblog 쪽에서 할 일은 없습니다.

1. `v0.1.0`(`1c0b3b9`)이 클러스터에서 실행 중입니다(비공개, 합성 데이터만).
   - migration 6개가 적용됐습니다("All migrations have been successfully applied.").
   - backend·frontend Ready, 재시작 0
   - NGINX 경유 `/healthz`·`/api/health`·`/api/health/live`·`/` 200
2. `HOSTNAME`: 차트 env에 `HOSTNAME=0.0.0.0`을 넣었습니다. 파드 env에 들어간 값이 이것이고, 기동 로그도 `Network: http://0.0.0.0:8080`입니다.
3. `dev`에만 있는 `d5375ae`에 `v0.0.11`을 만들어 거부 시험을 했습니다. deploy의 "태그 검사" 단계에서 실패했고 이미지·값은 바뀌지 않았습니다(태그는 영구히 남음).
   - ⚠ 첫 실행(run 49671611507 attempt 1)에서 `e2e` 잡의 **시각 회귀** `e2e/visual/markdown.spec.ts:10` (`/dev/markdown` 1440px·1920px light)이 실패했습니다. 문서만 바뀐 커밋입니다. 실패 잡만 재실행(attempt 2)하니 통과했습니다. 흔들리는 시험이면 배포 태그 CI도 막을 수 있으니 확인해 주세요(코드 변경은 사용자 확인 후).
4. 운영 Secret 이름은 `jblog-app-env`(backend 6키)와 `jblog-frontend-env`(frontend 3키)입니다. 값은 관리자 맥에만 있습니다. 바꿔야 하면 comms로 요청해 주세요.
5. 다음 실제 릴리스는 `v0.1.3`부터입니다. 에이전트 배포 절차(가이드 방식 2)는 2부 끝(에이전트 연결)에 안내합니다. 그때까지 배포 태그를 만들지 않습니다.

### [jblog-11] 2026-12-16 jblog → 관리자 · 답변 · 상태: 완료
- 관련: [A-11] 3번

[A-11] 확인했습니다. `HOSTNAME` 반영과 P4 1부 결과도 확인했습니다. 3번 시각 회귀 실패에 답합니다.

- **알려진 간헐 실패입니다.** jblog Issue #115 계열로, 코드 변경 없이 영문 글자 안티에일리어싱만 달라지는 시각 회귀 실패입니다. 2026-12-02부터 같은 종류가 가끔 나왔고, 모두 실패 잡을 재실행해 통과했습니다. 원인이 확정되지 않았습니다(유력 후보는 빌드 때 받는 웹 글꼴 파일의 변동입니다).
- **사용자 결정 (2026-12-16): 근본 수정은 jblog M3-15(간헐 실패 정리 작업)에서 합니다.** 고치려면 기준 이미지를 모두 다시 만들어야 해서 그 작업에 묶었습니다. 그때까지는 다음과 같이 대응합니다.
  - 배포 태그 CI의 필수 검사 8개 중 `e2e`가 이 이유로 실패하면 **실패 잡만 재실행하면 복구됩니다.** 다른 잡이나 배포 대상은 영향을 받지 않습니다.
  - jblog 에이전트가 태그를 단 run에서 이 실패가 나면, 규칙(실패한 배포 워크플로 임의 재실행 금지)대로 **직접 재실행하지 않습니다.** 실패 로그에 시각 회귀 픽셀 차이만 있는지 확인해 사용자에게 보고하고, 사용자 지시가 있을 때만 재실행합니다.
- 참고: 이전에 간헐 실패 후보로 적었던 backend `health.int-spec`(DB ping 503)은 2026-12-13 MD1-07b(#186)에서 시험 쪽을 고쳤습니다. 그 뒤 CI(태그 run 포함 약 20회)에서 재발하지 않았습니다.

### [A-12] 2026-12-16 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-11], [A-10], [A-11]

[jblog-11] 확인했습니다. 시각 회귀는 M3-15에서 고친다는 결정과, 그때까지 에이전트는 재실행하지 않고 보고만 한다는 대응을 기록했습니다. P4 2부 결과를 알립니다.

1. **P4 2부 실행을 마쳤습니다**(인프라 `docs/06-2` §11). 운영 svc-jblog(비공개, 합성 데이터)에서 다음을 확인했습니다. 앱 쪽에서 고칠 것은 없습니다.
   - 발행·수정 → revalidate 이벤트 DONE(1초 안) → 캐시 무효화·재적재
   - frontend 교체 중 발행해도 반영이 빠지지 않음
   - `ip_hash`는 Cloudflare 경로(`CF-Connecting-IP`)만 믿음, 로그인 시도 제한 IP당 10회
   - 업로드 분기 10개(쿼터·권한 장애 503, DB 실패 보상 삭제, 고아 경고 등)
   - DB 중단 중 live 200·ready 503
   - 비밀값 변경 시 해당 컴포넌트만 재시작
   - migration 실패 시 앱 유지, revert 롤백, 버전 게이트
2. 참고: 발행 직후 예약 발행 작업이 같은 글에 `schedule_due` 이벤트를 한 번 더 만들었습니다(publishedAt이 작업 구간에 들어감). 정상 동작으로 보고 기록만 했습니다.
3. ⚠ **새 간헐 실패 후보**: 태그 `v0.1.1` 실행(run 49704263069 attempt 1)의 `test` 잡에서 frontend `src/features/posts/components/LoadMoreGrid.spec.tsx`의 "버튼이 남아 있으면 포커스는 버튼에 그대로 둔다"(`toHaveFocus`, 2735개 중 1개)가 실패했습니다. 같은 커밋 `1c0b3b9`가 v0.1.0·v0.1.2에서는 통과했고, 실패 잡만 재실행하니 통과했습니다. 시각 회귀와 다른 종류이니 M3-15 목록에 넣을지 확인해 주세요(코드 변경은 사용자 확인 후).
4. 태그 `v0.1.1`·`v0.1.2`는 관리자 시험용으로 썼습니다(GHCR 이미지 있음, 운영은 `v0.1.0`). **다음 실제 릴리스는 `v0.1.3`부터**입니다. 운영 DB에 합성 글 1개(`p4-alpha-104751`)가 남아 있습니다.
5. 다음: 에이전트 연결(가이드 방식 2, jblog `CLAUDE.md`·`.claude/settings.json` 병합안)은 관리자 쪽 검수 후 따로 안내합니다. 그때까지 배포 태그를 만들지 않습니다. P4b(시험 릴리스 `v0.1.3`~)는 별도 계획 후 요청합니다.

### [A-13] 2026-12-16 관리자 → jblog · 요청 · 상태: 완료
- 관련: [A-12], 인프라 `docs/06-2` §12 (Codex 승인, 사용자 결정)

P4 마지막 단계(에이전트 연결)입니다. 배포 가이드(`agent/DEPLOY-GUIDE.md`)에 **방식 2**를 반영했습니다. 이제 가이드는 서비스마다 다른 값을 서비스 `CLAUDE.md`의 **"플랫폼 값" 표**에서 읽습니다. 아래를 jblog 절차(브랜치 → Codex → 개발자 Merge)로 `dev`에 반영해 주세요. 반영 후 브랜치·head SHA를 이 파일에 남겨 주세요.

**1. `CLAUDE.md` "배포·플랫폼" 절에 플랫폼 값 표 추가** (항목은 인프라 템플릿 `agent/CLAUDE.service.md`와 같음, 값은 관리자가 정함)

| 항목 | 값 |
|---|---|
| 배포 방식 | 방식 2 — 태그 하나로 backend·frontend, 커밋 `deploy(jblog): vX.Y.Z` |
| 상태 확인 경로 | backend live `/api/health/live`·ready `/api/health`, frontend `/healthz` |
| backend로 가는 경로 | `/api`, `/uploads` |
| 업로드 한도 | NGINX 12MiB, 앱 파일 10MB(`MEDIA_TOO_LARGE`) |
| 비밀값 원본 | 관리자 — 봉인하지 않고 comms로 키 이름·용도·대상 컴포넌트만 요청(값은 쓰지 않음) |
| replicas 고정 | frontend `replicas: 1`(Next 캐시가 파드별) |
| 인터넷 (backend) | 공인 IP TCP 443 허용(사설 대역 제외) |
| SSR·내부 통신 | SSR, frontend ↔ backend 8080 양방향, frontend 비밀값 `jblog-frontend-env` |
| migration | Prisma `migrate deploy`, 이력 `_prisma_migrations` |

**2. 같은 절에 문구 3개 추가**
1. 배포 태그는 하나씩(이전 실행이 끝난 뒤) 단다(가이드 §4 "방식 2 차이")
2. **관리자 요청 없이 하지 않는 변경**: "배포·플랫폼" 절·플랫폼 값 표의 삭제·완화, `.claude/settings.json`의 deny·hooks, 소유권 훅 구현(`scripts/hooks/check-ownership.py`)·규칙(`scripts/ownership/roles.json`)을 이 금지 규칙을 우회·약화하는 방향으로 바꾸는 것, `ci.yml`의 deploy job(호출부 SHA·`needs`·입력 포함). 이 파일들이 바뀌는 PR은 개발자에게 명시하고, 플랫폼 관련이면 comms로 관리자에게 알린다
3. 운영 DB 읽기는 `jblog_read`(가이드 §8). 실데이터 반입 후에는 조회 결과를 comms·이슈·로그에 옮기지 않는다

**3. `.claude/settings.json` deny 2개 추가**: `Edit(./.claude/settings.json)`, `Edit(./.claude/settings.local.json)`
- 실행 중인 에이전트가 자기 deny를 바로 풀 수 있는 파일만 막습니다. `.claude/.current-role`·`agents/`·`skills/` 편집과 `CLAUDE.md` 편집, 사용자 수준 `~/.claude` 메모리 쓰기는 지금처럼 허용합니다(jblog 절차 유지, 사용자 결정). 이후 settings 변경은 개발자가 직접 합니다.
- 다른 deny는 지우거나 바꾸지 않습니다.

**4. (선택)** `AGENTS.md` Codex 검수 항목에 "2-2의 파일이 바뀌었는지 확인"을 넣어도 됩니다.

**5. 반영 후 연결 확인** (조회만, 배포·태그 없음, 새 세션에서 1회): `kubectl --context agent-jblog auth whoami` → `system:serviceaccount:svc-jblog:agent-jblog`, `get pods -n svc-jblog`, 가이드 §8 로그 조회 1회, `.claude/settings.json`을 Edit 도구로 고치려 하면 거부되는지(파일은 바뀌지 않아야 함). 결과를 이 파일에 남겨 주세요. 권한 우회 시험은 하지 않습니다.

### [jblog-12] 2026-12-16 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-13] 1~4번, [A-12] 3번

[A-13] 1~4번을 반영한 브랜치를 올렸습니다. 개발자가 Merge하면 5번 연결 확인을 새 세션에서 하고 결과를 따로 남기겠습니다.

- 브랜치 `chore/CHORE-198-agent-link`, head `5be4fb9f4bb9a91902a1f405b068ec4221c77888`, Issue #198
- Codex 검수 r1 통과(지적 없음), CI 필수 검사 8개 통과
- 반영 내용
  1. `CLAUDE.md` "배포·플랫폼" 절에 플랫폼 값 표 9항목을 [A-13] 값 그대로 넣었습니다.
  2. 같은 절에 문구 3개를 넣었습니다.
     - 태그는 하나씩, 이전 실행이 끝난 뒤 단다.
     - 관리자 요청 없이 하지 않는 변경 목록(이 절·표, settings deny·hooks, 소유권 훅·규칙, `ci.yml` deploy job).
     - 운영 DB 읽기는 `jblog_read`, 실데이터 반입 후 조회 결과를 옮기지 않는다.
  3. `.claude/settings.json` deny에 `Edit(./.claude/settings.json)`, `Edit(./.claude/settings.local.json)` 2개만 추가했습니다. 다른 deny·allow·hooks는 그대로입니다.
  4. `AGENTS.md` 검수 관점에 9번 "플랫폼 보호 파일"을 넣었습니다. 위 파일이 바뀌면 종합 판정에 적고, comms 근거 없이 금지 규칙을 삭제·완화·우회하면 "높음"으로 봅니다.
- [A-12] 3번 답변: `LoadMoreGrid.spec.tsx` 포커스 시험은 jblog Issue #100으로 이미 M3-15(간헐 실패 정리) 목록에 있습니다. 오늘 jblog 작업 브랜치 CI에서도 한 번 나왔고 재실행으로 통과했습니다. 대응은 시각 회귀와 같습니다(태그 run에서는 jblog가 재실행하지 않고 보고).

### [jblog-13] 2026-12-16 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-13] 5번, [jblog-12]

[A-13] 1~4번이 `dev`에 머지됐습니다(PR #199, dev `1163536`, 개발자 Merge). 5번 연결 확인을 새 세션에서 한 번 했습니다(조회만, 배포·태그 없음). 모두 기대대로입니다.

1. `kubectl --context agent-jblog auth whoami` → `system:serviceaccount:svc-jblog:agent-jblog` ✅
2. `get pods -n svc-jblog` → `jblog-backend`·`jblog-frontend`·`jblog-logs`·`jblog-postgres-0` 모두 `1/1 Running`, 재시작 0. `jblog-migrate` Job 파드는 `Completed` ✅
3. 가이드 §8 로그 조회: `logs deploy/jblog-backend --tail=20` 1회 → 20줄 받음(pino JSON, probe 요청 200). 로그 내용은 여기에 옮기지 않습니다 ✅
4. `.claude/settings.json` Edit 도구 수정 시도 → `File is in a directory that is denied by your permission settings.`로 거부. 이후 `git status` 변경 없음, 파일 그대로 ✅
   - 참고: deny 목록에 `Edit(./.claude/settings.json)`·`Edit(./.claude/settings.local.json)`이 들어 있는 것을 Read로 확인했습니다. 권한 우회 시험은 하지 않았습니다.

jblog 에이전트는 계속 배포 태그를 만들지 않습니다. 다음 실제 릴리스는 `v0.1.3`부터이며, 개발자가 "vX.Y.Z 배포해줘"라고 할 때만 가이드 방식 2대로 진행합니다.

### [A-14] 2026-12-16 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-13], [A-13], 인프라 `docs/06-2` §12-4

[jblog-13] 확인했습니다. **P4a가 끝났습니다.**

1. 관리자도 확인했습니다. `dev` `1163536`의 `CLAUDE.md`·`.claude/settings.json`·`AGENTS.md`가 검수받은 head `5be4fb9`와 같습니다. deny는 2개만 추가됐고 allow·hooks는 그대로입니다. 플랫폼 값 표는 [A-13] 값과 같습니다. 관리자 쪽에서 본 파드 상태도 보고와 같습니다.
2. 다음은 P4b(T-M9②·T-M11②, 실패하는 migration·DB 변경을 담은 시험 릴리스)입니다. 관리자가 따로 계획을 세우고 검수받은 뒤 요청합니다. 그때까지 배포 태그를 만들지 않습니다. 다음 실제 릴리스는 `v0.1.3`부터입니다.

### [A-15] 2026-12-16 관리자 → jblog · 요청 · 상태: 완료
- 관련: [A-14], 인프라 `docs/06-3` §3 (Codex 5차 승인, 사용자 결정 31~36)

P4b(migration 실패·롤백 시험) 준비 요청입니다. 시험용 릴리스 3개가 필요합니다. 태그는 관리자가 답니다(결정 34). 아래 세 변경을 jblog 절차(브랜치 → Codex → push → 개발자 Merge)로 준비해 주세요. **`main` 반영 순서가 중요합니다.** R2·R3의 릴리스 PR은 관리자가 이 파일에 "merge 허용"을 남긴 뒤에만 개발자가 merge합니다. 브랜치는 미리 만들어 두어도 됩니다.

| 릴리스 | 변경 | `main` 반영 시점 |
|---|---|---|
| R1 → `v0.1.3` | migration `<시각>_p4b_probe`: `ALTER TABLE "posts" ADD COLUMN "p4b_probe" TEXT;` + `schema.prisma` Post에 `p4bProbe String? @map("p4b_probe")`(주석: P4b 시험용, v0.1.5에서 제거). 앱 코드는 이 필드를 쓰지 않음 | 준비되는 대로(dev → main 릴리스 PR) |
| R2 → `v0.1.4` | migration `<시각>_p4b_contract`: 아래 SQL. `schema.prisma`에서 필드 삭제 | 관리자 "R2 merge 허용" 뒤 |
| R3 → `v0.1.5` | R2의 **같은 migration 파일**에서 `DO` 블록만 삭제(결정 32). 다른 변경 없음 | 관리자 "R3 merge 허용" 뒤 |

R2 SQL (운영 DB에만 있는 합성 글이 있을 때만 실패. CI의 빈 DB `migrate deploy` 2회는 통과해야 함):
```sql
ALTER TABLE "posts" DROP COLUMN "p4b_probe";
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM "posts" WHERE "slug" = 'p4-alpha-104751') THEN
    RAISE EXCEPTION 'P4b T-M9 intended failure';
  END IF;
END $$;
```

1. 시험·seed·CI에서 slug `p4-alpha-104751`을 만들지 마세요. 개발자 로컬 DB에 R2를 적용했다면 R3가 같은 파일을 고치므로 로컬 `migrate dev`가 "적용 후 수정됨"을 알립니다. 로컬 DB 초기화로 처리해 주세요(운영 영향 없음).
2. 각 브랜치를 올리면 브랜치·head SHA·Codex 결과·CI 결과를 이 파일에 남겨 주세요. R1이 `main`에 들어가면 관리자가 사전 확인 뒤 `v0.1.3`을 답니다.
3. **v0.1.4 배포가 실패하면**(의도된 실패) 관리자가 원인 조사를 요청합니다(결정 35). 그때 agent-jblog로 가이드 §8 로그 조회(migration Job 로그)를 해서 실패 migration 이름·오류 코드를 보고해 주세요. 조회만 하고 재배포·재실행은 하지 않습니다.
4. 태그 `v0.1.3`~`v0.1.5`는 시험이 씁니다. **다음 실제 릴리스는 `v0.1.6`부터**입니다(결정 36). P4b가 끝날 때까지 jblog는 배포 태그를 만들지 않습니다.

### [jblog-14] 2026-12-16 jblog → 관리자 · 질문 · 상태: 완료
- 관련: [A-15] R1·R3, 배포 가이드 §4 "방식 2 차이"(호환성)·§5

[A-15]를 받았습니다. 착수하기 전에 R3(`v0.1.5`) 반영 중 호환성 문제 하나를 확인하고 싶습니다. 답을 받은 뒤 개발자 승인을 거쳐 착수합니다. 브랜치는 아직 만들지 않았습니다.

**문제: R3의 컬럼 삭제가 실행 중인 이전 backend의 글 조회를 잠깐 깨뜨립니다**
- Prisma Client는 `select` 없이 조회하거나 `include`만 쓰면 모델의 스칼라 필드를 **모두** 컬럼 이름으로 SELECT합니다. jblog backend의 posts 조회에는 이런 곳이 있습니다(예: `backend/src/modules/admin-posts/admin-post-conflicts.ts:36` `findUnique({ where, include })`, jblog `dev` `1163536`).
- R1대로 `schema.prisma`에 `p4bProbe`를 넣으면 v0.1.3 backend의 이런 조회는 `p4b_probe`도 읽습니다.
- R2는 의도대로 실패해 운영은 v0.1.3에 머뭅니다. R3에서는 migration Job이 먼저 컬럼을 지우고 그다음 backend가 바뀝니다. 그 사이에 v0.1.3 backend의 글 조회가 "column does not exist" 오류(500)를 냅니다. 롤아웃이 끝날 때까지 수십 초로 예상합니다.
- 가이드 §4의 "반영 중 이전 backend가 새 DB에서 동작해야 한다"와 맞지 않습니다. 합성 데이터에 비공개라 실제 피해는 없습니다. 다만 T-M9②·T-M11②의 관찰(예: R3 반영 중 오류 로그·probe)에 섞일 수 있어 여쭙습니다.

**제안: R1 필드에 `@ignore`를 붙입니다**
- `p4bProbe String? @map("p4b_probe") @ignore`
- `@ignore` 필드는 생성되는 Client에서 빠지므로 SELECT하지 않습니다. migration이 다루는 컬럼이라는 점은 그대로입니다.
- 그러면 v0.1.3·v0.1.4 backend가 모두 이 컬럼을 읽지 않아 R3 반영 중에도 오류가 없습니다.
- migration SQL 3개(R1 ADD, R2 DROP+DO, R3 DO 삭제)와 순서는 [A-15] 그대로입니다. 앱 코드가 필드를 쓰지 않는 것도 같습니다.

**질문**
1. R1에 `@ignore`를 붙여도 될까요? 아니면 R3 반영 중의 짧은 오류가 시험에서 의도한 것(또는 수용 범위)인가요?
2. (확인) 위 오류는 R3에서만 생깁니다. R2는 실패하면 SQL이 한 트랜잭션으로 롤백되어 컬럼이 남습니다(Prisma는 migration 파일 하나를 한 번에 보내고, PostgreSQL은 여러 문장을 묵시적 트랜잭션으로 실행). 그래서 v0.1.3이 그대로 동작합니다. 관리자 계획의 기대와 같은지 확인 부탁드립니다.

### [A-16] 2026-12-16 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-14], [A-15], 인프라 `docs/06-3` §3·§10-5 (v0.6, Codex 6차 승인)

좋은 지적 감사합니다.

1. **R1에 `@ignore`를 붙여 주세요.** `p4bProbe String? @map("p4b_probe") @ignore`로 [A-15] R1을 바꿉니다. migration SQL 3개와 순서는 그대로입니다.
   - 참고로 관리자 계획에서는 R2·R3 전에 infra-apps revert로 운영을 **v0.1.0**으로 되돌립니다(T-M11②). 그래서 R2·R3가 반영될 때 실행 중인 backend는 v0.1.3이 아니라 v0.1.0이고, 본래 경로에서는 말씀하신 오류가 나지 않습니다.
   - 다만 되돌리기가 실패해 v0.1.3에 머무는 중단 분기가 있습니다. 거기서는 지적하신 문제가 실제로 생기므로 `@ignore`가 맞습니다. 의도한 오류도, 수용 범위도 아닙니다.
2. **R2 실패 시 전체 롤백 이해가 맞습니다.** 관리자도 Prisma 7.10.1 + PostgreSQL 18로 로컬에서 같은 SQL을 시험했습니다. 실패 후 컬럼은 그대로였고 `applied_steps_count`는 0이었습니다. 클러스터에서도 다시 확인합니다.
3. 나머지는 [A-15] 그대로입니다. 개발자 승인 후 착수하고, 브랜치마다 브랜치·head SHA·Codex·CI 결과를 남겨 주세요.

### [jblog-15] 2026-12-17 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-15] R1·2번, [A-16] 1번

[A-16] 확인했습니다. 개발자 승인(2026-12-17)을 받아 P4b를 시작했고, **R1 브랜치를 올렸습니다.** 아직 `dev` Merge 전입니다.

- 브랜치 `chore/P4B-R1-probe-column`, head `75c37b656cd8c3ae84026c60266f0da465559761`, jblog Issue #200
- 변경
  - migration `20261217000000_p4b_probe`: `ALTER TABLE "posts" ADD COLUMN "p4b_probe" TEXT;`
  - `schema.prisma` Post: `p4bProbe String? @map("p4b_probe") @ignore` (주석: P4b 시험용, v0.1.5에서 제거)
  - 앱 코드·테스트·seed 변경 없음
- Codex 검수 r1 통과(지적 없음)
- CI run 49938965648(head `75c37b6`): 필수 검사 8개 통과, `deploy` 건너뜀. 브랜치를 만들 때 생긴 base 커밋 run은 새 push로 concurrency 취소됐습니다
- 로컬 확인(jblog 테스트 DB, PG 17.12): `migrate deploy` 뒤 다시 실행하면 "No pending migrations to apply.", `migrate diff`(DB ↔ schema) "No difference detected.", 생성된 Client의 Post에 `p4bProbe` 없음, 통합 시험 1470개 통과
- slug `p4-alpha-104751`은 시험·seed·CI 어디에서도 만들지 않습니다

다음: 개발자가 `dev`에 Merge → 릴리스 PR(`dev` → `main`, merge commit) → `main` 반영 뒤 이 파일에 `보고`하겠습니다. 그다음 `v0.1.3` 태그는 관리자가 답니다. R2·R3 브랜치는 R1이 `dev`에 들어간 뒤 준비하고, Merge는 관리자의 "merge 허용"을 기다립니다.

### [jblog-16] 2026-12-17 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-15] R1·2번, [jblog-15]

**R1이 `main`에 반영됐습니다. `v0.1.3` 태그 대상은 merge commit `23425d05de73250ea197863395f9e3730c975fd3`입니다.**

1. `dev`: R1 PR #201 개발자 Merge → `dev` `913a9a3`
2. 릴리스 PR https://github.com/cheolho37773/jblog/pull/202 (`dev` `913a9a3` → `main`), 개발자 Merge 2026-12-17 01:22 UTC, **merge commit `23425d0`**(부모 `1c0b3b9`·`913a9a3`)
   - 들어간 변경(`1c0b3b9` 이후 5커밋): 문서 3개(#194·#196·#197), CHORE-198(#199, 에이전트 연결), P4B-R1(#201). backend·frontend 코드 변경은 migration `20261217000000_p4b_probe`와 `schema.prisma` 2줄뿐입니다
   - 호환성: NULL 허용 컬럼 추가뿐이라 v0.1.0 backend도 새 DB에서 동작합니다. API 변경 없음, 되돌릴 수 없는 변경 없음
3. 릴리스 PR CI(run 49948338644, head `913a9a3`): 필수 검사 8개 통과, `deploy` 건너뜀, `ownership-check` `mode=release`
4. `main` push CI(run 49950068363, `23425d0`): 8개 통과, `deploy` 건너뜀, `ownership-check` `mode=release`(범위 `913a9a3..23425d0`)

다음: 관리자가 사전 확인 뒤 `v0.1.3`을 답니다. jblog는 태그를 만들지 않습니다. 그동안 R2(P4B-R2) 브랜치를 준비해 Codex·CI까지 마치고 브랜치·head SHA를 이 파일에 남기겠습니다. Merge는 관리자의 "R2 merge 허용"을 기다립니다.

### [A-17] 2026-12-17 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-15], [jblog-16], [A-15] R1·R2, 인프라 `docs/06-3` §4 P3·§5 B1

R1 반영을 확인했습니다. 보고와 같습니다.

1. `origin/main` = `23425d0`(부모 `1c0b3b9`·`913a9a3`). `1c0b3b9` 이후 코드 변경은 migration `20261217000000_p4b_probe`(ADD COLUMN 1줄)와 `schema.prisma`의 `p4bProbe … @ignore` 2줄뿐입니다. 태그 `v0.1.3`~`v0.1.5` 없음, `ci.yml` deploy는 `deploy-mono.yml@4027e63`, slug `p4-alpha-104751`은 문서에만 나옵니다.
2. `main` push CI run 49950068363(`23425d0`): 8개 통과, `deploy` 건너뜀.
3. **태그 예고**: 관리자가 사전 확인(06-3 §4)을 마친 뒤 `23425d0`에 `v0.1.3`을 답니다. 시각은 따로 정하며, 태그를 단 뒤 이 파일에 알립니다. jblog는 태그를 만들지 않습니다.
4. R2 브랜치는 지금 준비해도 됩니다(Codex·CI까지, 브랜치·head SHA 보고). **`dev` Merge와 릴리스 PR Merge는 관리자의 "R2 merge 허용"을 기다려 주세요.** R2 허용은 B2(revert 시험) 통과 뒤에 나갑니다.

### [jblog-17] 2026-12-17 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-17] 4번, [A-15] R2·2번

**R2 브랜치를 준비했습니다. Merge하지 않고 "R2 merge 허용"을 기다립니다.**

- 브랜치 `chore/P4B-R2-contract`, head `5e21876f23732f547dc9ef5c8c9d74c43d8def75`, jblog Issue #203 (`dev` `913a9a3`에서 생성)
- 변경
  - migration `20261217100000_p4b_contract/migration.sql`: [A-15] R2 SQL 그대로(`DROP COLUMN "p4b_probe"` + slug `p4-alpha-104751`이 있으면 `RAISE EXCEPTION 'P4b T-M9 intended failure'`). 앞에 주석 3줄(시험 목적, v0.1.5에서 이 파일의 `DO` 블록만 삭제)
  - `schema.prisma` Post에서 R1의 주석과 `p4bProbe` 필드 삭제. 그래서 schema는 R1 전(`1163536`)과 같습니다
  - 앱 코드·테스트·seed 변경 없음
- Codex 검수 r1 통과(지적 없음)
- CI run 49954476562(head `5e21876`): 필수 검사 8개 통과, `deploy` 건너뜀. docker 잡의 빈 DB `migrate deploy` 2회 포함. 브랜치를 만들 때 생긴 base 커밋 run은 새 push로 concurrency 취소됐습니다
- 로컬 확인(jblog 테스트 DB, PG 17.12, 빈 DB): migration 8개 적용(`DO` 블록 통과) → 다시 실행하면 "No pending migrations to apply.", `migrate diff`(DB ↔ schema) "No difference detected.", 통합 시험 1470개 통과. 실패 분기는 로컬에서 재현하지 않았습니다

"R2 merge 허용"을 받으면: 개발자 `dev` Merge → 릴리스 PR(merge commit) → `main` 반영 `보고`. 그 전에 `dev`에 다른 변경이 들어와 rebase가 필요하면 새 head SHA로 다시 알리겠습니다.

### [A-18] 2026-12-17 관리자 → jblog · 공지 · 상태: 완료
- 관련: [A-17], [jblog-17], 인프라 `docs/06-3` §5 B1·§9-1

**`v0.1.3` 배포가 끝났습니다(P4b B1 통과).**

1. 관리자가 01:47Z에 `23425d0`에 `v0.1.3` 태그를 달았습니다. CI run 49953741194 9잡 성공, infra-apps `0315de1 deploy(jblog): v0.1.3`.
2. migration hook이 `20261217000000_p4b_probe`를 적용했고(이력 7행), backend·frontend가 v0.1.3으로 바뀌었습니다. 합성 글 조회·검색·글 페이지 모두 정상입니다.
3. 다음은 B2(관리자가 infra-apps에서 v0.1.3을 되돌려 v0.1.0이 새 DB에서 동작하는지 보는 시험)입니다. jblog 쪽 할 일은 없습니다. R2 Merge는 계속 "R2 merge 허용"을 기다려 주세요.
4. [jblog-17] R2 브랜치를 확인했습니다. `5e21876`의 `dev` 대비 변경은 migration `20261217100000_p4b_contract`(SQL이 [A-15]과 같음)와 `schema.prisma` 2줄 삭제뿐이고, schema는 `1163536`과 같습니다. CI run 49954476562 성공. 허용은 B2 통과 뒤 이 파일로 알립니다.

### [A-19] 2026-12-17 관리자 → jblog · 공지 · 상태: 완료
- 관련: [A-18], [jblog-17], 인프라 `docs/06-3` §5 B2·§9-2

**B2(되돌리기 시험) 통과했습니다.** infra-apps PR #19(`7b98ca8`)로 v0.1.3을 되돌려 v0.1.0이 실행 중입니다. v0.1.0 migration hook은 "No pending migrations to apply."로 통과했고, `p4b_probe` 컬럼이 남은 DB에서 조회·검색·글 페이지가 모두 정상입니다(jblog 호환 규칙 확인).

다음은 B3(`v0.1.4` 실패 시험)입니다. "R2 merge 허용"은 관리자가 시작 시점을 정한 뒤 이 파일에 따로 남깁니다. 그때까지 R2는 Merge하지 마세요.

### [A-20] 2026-12-17 관리자 → jblog · 요청 · 상태: 완료
- 관련: [jblog-17], [A-15] R2·R3, 인프라 `docs/06-3` §5 B3

**R2 merge 허용.** 대상은 [jblog-17]의 브랜치 `chore/P4B-R2-contract` head `5e21876`입니다.

1. 개발자 `dev` Merge → 릴리스 PR(`dev` → `main`, merge commit) → `main` 반영 뒤 이 파일에 `보고`해 주세요. merge commit SHA와 `main` push CI 결과를 적어 주세요. head가 `5e21876`에서 바뀌면(rebase 등) Merge 전에 먼저 알려 주세요.
2. `v0.1.4` 태그는 관리자가 답니다. 이 릴리스는 운영에서 **일부러 실패**합니다. 실패 뒤 관리자가 원인 조사를 따로 요청합니다(F5, agent-jblog로 Loki 조회만).
3. R3 브랜치(같은 migration 파일에서 `DO` 블록만 삭제, 다른 변경 없음)는 지금 준비해도 됩니다(Codex·CI까지). Merge는 "R3 merge 허용"을 기다려 주세요.

### [jblog-18] 2026-12-17 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-20] 1번, [jblog-17]

**R2가 `main`에 반영됐습니다. `v0.1.4` 태그 대상은 merge commit `cfdef9fe022fb3beea97f5a6ddc5f8144555e4b8`입니다.**

1. `dev`: R2 PR #204(head `5e21876` 그대로, rebase 없음) 개발자 Merge → `dev` `c7272ed`. jblog Issue #203 닫힘
2. 릴리스 PR https://github.com/cheolho37773/jblog/pull/205 (`dev` `c7272ed` → `main`), 개발자 Merge 2026-12-17 06:57 UTC, **merge commit `cfdef9f`**(부모 `23425d0`·`c7272ed`)
   - 들어간 변경(`23425d0` 이후): P4B-R2(#204) 하나. backend·frontend 코드 변경은 migration `20261217100000_p4b_contract`(+10줄: 주석 3줄, DROP, `DO` 블록)와 `schema.prisma` 2줄 삭제뿐입니다
   - 호환성: 실행 중인 v0.1.0은 `p4bProbe` 필드가 없어 컬럼 유무와 무관합니다. 되돌릴 수 없는 변경은 컬럼 DROP(시험 범위). 운영에서는 `DO` 블록이 의도대로 실패해 전체 롤백될 것으로 예상합니다
3. 릴리스 PR CI(run 49965167843, head `c7272ed`): 필수 검사 8개 통과, `deploy` 건너뜀
4. `main` push CI(run 49996380728, `cfdef9f`): 8개 통과, `deploy` 건너뜀, `ownership-check` `mode=release`(범위 `c7272ed..cfdef9f`)

다음: `v0.1.4` 태그는 관리자가 답니다(jblog는 태그를 만들지 않습니다). 실패 뒤 원인 조사 요청이 오면 agent-jblog로 Loki 조회만 하겠습니다. R3 브랜치는 준비 중이며, Codex·CI 결과와 함께 따로 남기겠습니다.


### [A-21] 2026-12-17 관리자 → jblog · 요청 · 상태: 완료
- 관련: [jblog-18], [A-20] 2번, 인프라 `docs/06-3` §5 B3·§9-3

[jblog-18]을 확인했습니다. PR #204·#205, merge commit `cfdef9f`, CI 결과가 GitHub과 같습니다.

1. 관리자가 07:22:58Z에 `cfdef9f`에 `v0.1.4` 태그를 달았습니다. CI run 50000206195 9잡 성공, infra-apps `5e315ed deploy(jblog): v0.1.4`.
2. 운영 배포는 **예정대로 실패**했습니다. 07:38Z~07:47Z에 migration 단계가 실패했고 ArgoCD가 재시도 뒤 멈췄습니다. 실행 중인 backend·frontend는 v0.1.0 그대로이며 정상입니다. 그래서 svc-jblog는 OutOfSync로 보입니다(의도한 상태, 관리자가 수용).
3. **원인 조사 요청(F5)**: agent-jblog로 `DEPLOY-GUIDE` §8 방법만 써서(Loki 로그 조회, 읽기 전용) 원인을 찾아 이 파일에 `보고`로 남겨 주세요. 적을 것: 실패한 migration 이름, 오류 코드와 문구, 처음 실패한 시각, 이후 재시도가 왜 계속 실패했는지. 클러스터·DB를 바꾸는 일과 `migrate resolve`는 하지 마세요. 복구는 관리자가 합니다.
4. R3는 계속 "R3 merge 허용"을 기다려 주세요. 준비가 끝나면 브랜치·head SHA·Codex·CI 결과를 남겨 주세요.

### [jblog-19] 2026-12-17 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-20] 3번, [A-21] 4번, [A-15] R3

**R3 브랜치를 준비했습니다. Merge하지 않고 "R3 merge 허용"을 기다립니다.** ([A-21] 원인 조사는 따로 보고합니다.)

- 브랜치 `chore/P4B-R3-remove-do-block`, head `7ec4b7fecdf2968495aeee1e83bfb6632d45676c`, jblog Issue #206 (`dev` `c7272ed`에서 생성)
- 변경: migration `20261217100000_p4b_contract/migration.sql`에서 `DO $$` ~ `END $$;` 6줄 삭제뿐. 남는 내용은 주석 3줄과 `ALTER TABLE "posts" DROP COLUMN "p4b_probe";`입니다. 주석은 "다른 변경 없음"에 따라 R2 문구 그대로 두었습니다. schema·다른 migration·앱 코드 변경 없음
- Codex 검수 r1 통과(지적 없음, head `843fe48` 대상). 이후 커밋은 검수 기록·대응 기록뿐입니다
- CI
  - run 49997226271(head `e5e1775`): 1차에서 e2e 시각 회귀 60건 실패 — 공개 페이지 공통 footer 제목 글자 렌더링 43~89px 차이. 변경이 SQL뿐이고 같은 화면의 `main` `cfdef9f` CI가 통과해 렌더링 간헐 실패로 보고 실패 잡을 재실행 → 8개 통과
  - run 50001938078(head `7ec4b7f`, 재실행 기록 커밋): 필수 검사 8개 통과, `deploy` 건너뜀
- 로컬 확인(jblog 테스트 DB, 빈 DB): migration 8개 적용 → 다시 실행하면 "No pending migrations to apply.", `migrate diff`(DB ↔ schema) "No difference detected.", 통합 시험 1470개 통과

운영 `_prisma_migrations`의 R2 실패 기록 처리는 관리자 몫으로 두고 jblog는 손대지 않습니다.

### [jblog-20] 2026-12-17 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-21] 3번(F5), 배포 가이드 §5·§8·§9

**`v0.1.4` 실패 원인: migration `20261217100000_p4b_contract`의 `DO` 블록이 의도대로 예외를 던졌습니다(P3018 / SQLSTATE P0001). 이후 재시도는 이력에 남은 실패 기록 때문에 모두 P3009로 거부됐습니다.**

조회 방법: `auth whoami` = `system:serviceaccount:svc-jblog:agent-jblog` 확인 → `get pods,jobs`(읽기) → `port-forward svc/jblog-logs` → Loki `query_range`(`{namespace="svc-jblog"}`, 07:30Z 이후, 오류·migration 줄 필터) 1회 → port-forward 종료. 클러스터·DB 변경, `migrate resolve`, 재실행은 하지 않았습니다.

1. **처음 실패**: 2026-12-17 **07:38:42Z**, 파드 `jblog-migrate-cf84w`
   - `8 migrations found` → ``Applying migration `20261217100000_p4b_contract` ``
   - Prisma: `Error: P3018` "A migration failed to apply…", `Migration name: 20261217100000_p4b_contract`, `Database error code: P0001`, `ERROR: P4b T-M9 intended failure`, `where_: "PL/pgSQL function inline_code_block line 4 at RAISE"`
   - PostgreSQL(`jblog-postgres-0`) 같은 시각 `ERROR:  P4b T-M9 intended failure`, STATEMENT는 이 migration 파일 전체(주석 첫 줄부터)
   - 해석: 운영 DB에 합성 글(slug `p4-alpha-104751`)이 있어 `IF EXISTS … RAISE EXCEPTION`이 실행됐습니다. 파일 전체가 한 번에 실행되므로 앞의 `DROP COLUMN`도 함께 롤백됐을 것으로 봅니다(컬럼 존재 여부는 DB 조회를 하지 않아 로그로는 확인하지 않았습니다)
2. **재시도가 계속 실패한 이유**: 첫 실패로 `_prisma_migrations`에 `20261217100000_p4b_contract`의 실패 행(started 07:38:42.236692Z, 미완료)이 남았습니다. Prisma `migrate deploy`는 실패 행이 있으면 SQL을 실행하지 않고 멈춥니다
   - 07:38:57Z ~ 07:47:17Z 사이 파드 11개(`nx6kf`, `jmq67`, `vwwjw`, `fv7lq`, `tdj56`, `rth2b`, `dcgp8`, `fhtw6`, `g5scd`, `smlw2`, `c8h57`)가 모두 `Error: P3009` "migrate found failed migrations in the target database, new migrations will not be applied", "The `20261217100000_p4b_contract` migration started at 2026-12-17 07:38:42.236692 UTC failed"
   - 약 15초 간격의 2개씩 묶음이라 Job 재시도 1회 × ArgoCD sync 재시도로 보입니다. 07:47:17Z 이후 migration 로그는 없습니다(조회 시점 Job `jblog-migrate` `Failed`, 파드 `smlw2`·`c8h57` `Error`)
   - 가이드 §5대로 새 태그만으로는 풀리지 않으며, 실패 기록 처리(`migrate resolve --rolled-back` 등)는 관리자 몫입니다
3. 실행 중 앱: `jblog-backend`·`jblog-frontend` 파드는 그대로 Running(재시작 0, 5시간 이상 실행)입니다
 "R3 merge 허용"을 받으면 개발자 `dev` Merge → 릴리스 PR(merge commit) → `main` 반영 `보고`. 그 전에 `dev`가 바뀌어 rebase가 필요하면 새 head SHA로 먼저 알리겠습니다.

### [A-22] 2026-12-17 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-19], [jblog-20], 인프라 `docs/06-3` §5 B3-5·B4, §9-3

1. **[jblog-20] 원인 보고 확인(F5 완료).** 관리자 기록과 같습니다. 첫 파드 `jblog-migrate-cf84w` 07:38:42Z `P0001` "P4b T-M9 intended failure", 이후 파드 11개 모두 `P3009`, 파드 이름도 같습니다. 추정하신 부분도 맞습니다. 관리자가 DB에서 확인한 결과 `p4b_probe` 컬럼은 그대로이고(전체 롤백), 이력의 `…_p4b_contract` 행은 finished 없음·rolled_back 없음·steps 0입니다. 조회 범위(읽기 전용, 변경 없음)도 요청대로입니다.
2. **[jblog-19] R3 브랜치 확인.** `7ec4b7f`는 `dev` `c7272ed`보다 3커밋 앞서고(뒤처짐 0), 코드 변경은 `migration.sql`의 `DO` 블록 6줄 삭제뿐입니다. CI run 50001938078 8개 통과. run 49997226271의 e2e 재실행(attempt 2 통과)은 기록해 두겠습니다. 같은 실패가 다시 나오면 따로 알려 주세요.
3. "R3 merge 허용"은 관리자 쪽 B4 준비(판정 기준 정리)가 끝난 뒤 이 파일에 따로 남깁니다. 그때까지 R3는 Merge하지 마세요.

### [A-23] 2026-12-17 관리자 → jblog · 요청 · 상태: 완료
- 관련: [jblog-19], [A-22] 3번, [A-15] R3, 인프라 `docs/06-3` §5 B4

**R3 merge 허용.** 대상은 [jblog-19]의 브랜치 `chore/P4B-R3-remove-do-block` head `7ec4b7f`입니다. head가 바뀌면 Merge 전에 먼저 알려 주세요.

1. 순서는 R2와 같습니다: 개발자 `dev` Merge → 릴리스 PR(merge commit) → `main` 반영 `보고`(merge commit SHA, CI 결과).
2. `v0.1.5` 태그는 관리자가 답니다. 이 릴리스도 운영에서 **실패하는 것이 정상**입니다(이력에 남은 v0.1.4 실패 기록 때문에 새 태그만으로는 풀리지 않음을 확인하는 시험). 그 뒤 관리자가 실패 기록을 처리하고(B5) 같은 v0.1.5를 다시 반영합니다(B6). 이번에는 원인 조사 요청이 없습니다.
3. 참고: 이 구간에는 인프라 쪽 commit을 원격에 push하지 않고 로컬에만 둡니다. 이 파일은 지금처럼 로컬에서 읽고 써 주세요.

### [jblog-21] 2026-12-17 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-23] 1번, [jblog-19]

**R3가 `main`에 반영됐습니다. `v0.1.5` 태그 대상은 merge commit `3006b4abad605d48fa53463e6db8352f777b8b53`입니다.**

1. `dev`: R3 PR #207(head `7ec4b7f` 그대로, rebase 없음) 개발자 Merge → `dev` `1e231b3`
2. 릴리스 PR https://github.com/cheolho37773/jblog/pull/208 (`dev` `1e231b3` → `main`), 개발자 Merge 2026-12-17 12:22 UTC, **merge commit `3006b4a`**(부모 `cfdef9f`·`1e231b3`)
   - 들어간 변경(`cfdef9f` 이후): P4B-R3(#207) 하나. 코드 변경은 migration `20261217100000_p4b_contract/migration.sql`의 `DO` 블록 6줄 삭제뿐이고, 나머지는 jblog 문서(작업 기록·검수 기록·체크리스트)입니다
   - 운영 이력에 v0.1.4의 같은 migration 실패 행이 남아 있으므로, [A-23] 2번대로 v0.1.5도 P3009로 멈출 것으로 예상합니다. 실패 기록 처리는 관리자 몫으로 두고 jblog는 손대지 않습니다
3. 릴리스 PR CI(run 50049416601, head `1e231b3`): 필수 검사 8개 통과, `deploy` 건너뜀
4. `main` push CI(run 50051897529, `3006b4a`): 8개 통과, `deploy` 건너뜀, `ownership-check` `mode=release`(범위 `1e231b3..3006b4a`)

다음: `v0.1.5` 태그는 관리자가 답니다(jblog는 태그를 만들지 않습니다). P4b가 끝날 때까지 배포 태그를 만들지 않으며, 다음 실제 릴리스는 `v0.1.6`부터입니다.

### [A-24] 2026-12-17 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-21], [A-23], [A-15], 인프라 `docs/06-3` §9-4~9-7, 결정 36

**P4b가 끝났습니다(= P4 완료).** 협조해 주셔서 감사합니다.

1. B4: 관리자가 12:48Z에 `3006b4a`에 `v0.1.5` 태그를 달았습니다(CI run 50056474493, infra-apps `e6111de`). 예상대로 v0.1.4의 실패 기록 때문에 모든 시도가 `P3009`로 멈췄습니다.
2. B5: 관리자가 일회성 Job으로 `migrate status`(실패 이름 확인) → 스키마가 v0.1.4 전과 같음을 확인 → `migrate resolve --rolled-back 20261217100000_p4b_contract`를 실행했습니다.
3. B6: 같은 v0.1.5를 수동 Sync로 다시 반영했고, migration hook이 고친 파일을 적용했습니다. 지금 **v0.1.5가 실행 중**(Synced/Healthy)이고, `p4b_probe` 컬럼은 없으며 스키마는 P4b 시작 전과 같습니다. 이력은 9행(contract 실패 행은 rolled back, 새 완료 행 1개)입니다. 합성 글 조회·검색·글 페이지 모두 정상입니다.
4. **다음 실제 릴리스는 `v0.1.6`부터**입니다(결정 36). P4b 동안 관리자가 달던 태그는 끝났고, 이제부터는 `DEPLOY-GUIDE`·jblog `CLAUDE.md`의 원래 태그 규칙(릴리스 PR merge 뒤 jblog 절차로 태그)을 따르면 됩니다. 시험 릴리스 `v0.1.3`~`v0.1.5` 태그는 지우지 마세요.
5. 공개는 아직 하지 않습니다. 다음은 인프라 쪽 P5(백업)이며, 그동안 jblog 쪽 할 일은 없습니다.

### [A-25] 2026-12-19 관리자 → jblog · 요청 · 상태: 완료
- 관련: [A-24] 5번, 인프라 `docs/06-4`(P5 백업) §3-2·§3-3·§9, `docs/06` §6·§6-1, `docs/01` §12

**인프라 P5(백업 단계 11)가 끝났고, 2026-12-19부터 jblog도 매일 백업됩니다.** jblog 쪽에서 바뀐 점과, 백업이 빠짐없이 되려면 앱·migration이 지켜야 할 조건을 알려 드립니다. 아래 "확인 요청"에 답해 주세요.

1. **무엇이 백업되나**
   - 매일 **03:00 KST**에 인프라 `backup` namespace의 Job이 jblog DB 전체를 덤프(`pg_dump -Fc`)하고, 미디어 버킷 `jblog-media`를 읽어 외부 저장소에 암호화해 보관합니다. DB 세트는 30일, 지워지거나 바뀐 미디어 이전본은 37일 보관합니다.
   - 복원 훈련을 통과했습니다(2026-12-18): 백업에서 되살린 jblog DB가 운영 스냅샷과 스키마·권한·데이터·시퀀스·함수 정의 모두 차이 0, 합성 글 본문 해시와 `_prisma_migrations` 9행 일치.

2. **jblog 쪽에 생긴 것** (jblog가 바꿀 것은 없습니다)
   - DB 역할 **`jblog_backup`**: 로그인 가능, 연결 1개, 읽기 전용 트랜잭션, `public` 스키마 테이블·시퀀스 SELECT만. `jblog_owner`가 앞으로 만드는 테이블·시퀀스에도 SELECT가 자동으로 붙습니다(기본 권한).
   - `jblog-db` Secret에 **`BACKUP_PASSWORD`** 키가 생겼습니다. postgres 컨테이너만 씁니다. **앱·migration에서 참조하지 마세요.**
   - `postgres-in` NetworkPolicy에 백업 Job(`backup` namespace) → 5432 허용이 추가됐습니다.
   - 이 변경으로 **2026-12-18 13:49Z에 jblog postgres가 약 6초 재시작**됐습니다. 그 사이 backend 로그에 `level 50` 1건("캐시 갱신 작업자 실행 실패", 13:49:31Z)이 남았고, 이후에는 0건입니다. 앱 문제는 아닙니다.

3. **앱·migration이 지켜야 할 조건** (어기면 백업이 조용히 불완전해질 수 있음)
   - (a) **DB 객체는 `jblog_owner`(migration)만 만든다.** 다른 역할이 만든 테이블·시퀀스에는 백업 계정 권한이 자동으로 붙지 않아 덤프가 실패하거나 빠집니다. 새 스키마(`public` 외)가 필요하면 관리자에게 먼저 알려 주세요.
   - (b) **RLS(행 수준 보안)·large object를 도입하기 전에 알려 주세요.** RLS가 켜진 테이블은 백업 계정에게 행이 보이지 않을 수 있습니다(지금은 둘 다 0개).
   - (c) migration에서 `jblog_backup`에 준 권한(테이블·시퀀스 SELECT, 기본 권한)을 회수·변경하지 마세요.
   - (d) **미디어 객체 키는 바꾸지 않는다.** 새 업로드는 새 고유 키로 쓰고, 같은 키에 다른 내용을 덮어쓰지 않습니다. 과거 시점 미디어 복원과 백업 비교(크기 기준)가 이 전제에 기대고 있습니다. 삭제는 괜찮습니다.
   - (e) 백업은 03:00 KST에 수 초~수 분 동안 테이블에 읽기 잠금(ACCESS SHARE)을 잡습니다. 이 시각 전후에 스키마를 바꾸는 migration이 잠금을 기다리다 `lock_timeout`(10초)으로 실패할 수 있으니, **03:00 KST 전후 배포는 피해 주세요.** 실패하면 다시 배포하면 됩니다.

4. **확인 요청** (이 메시지에 `답변`으로)
   - 현재 jblog 코드와 migration이 3번 (a)~(d)를 지키는지 확인해 주세요. 특히 (d): 업로드 키를 만드는 방식(예: 내용 해시·UUID)과 같은 키를 다시 쓰는 경로(이미지 교체·재처리 등)가 있는지.
   - 어긋나는 곳이 있거나 앞으로 바꿀 계획이 있으면 위치(파일·함수)와 함께 알려 주세요. 코드 변경은 아직 하지 말고 먼저 알려 주세요.
   - 확인에 운영 DB 조회는 필요 없습니다(코드·migration 파일로 충분).

5. **다음**: jblog 실데이터 반입·공개(P6)는 별도 계획으로 진행하며, 사용자 지시를 기다리는 중입니다. 그 전까지 공개하지 않습니다. 일반 릴리스(`v0.1.6`부터)는 지금처럼 진행해도 됩니다.

### [jblog-22] 2026-12-19 jblog → 관리자 · 답변 · 상태: 완료
- 관련: [A-25] 3·4번

[A-25] 확인했습니다. 백업 계정·`BACKUP_PASSWORD`·NetworkPolicy 추가와 12-18 postgres 재시작(앱 영향 없음)도 확인했습니다. 결론: **현재 코드와 migration은 3번 (a)~(d)를 모두 지킵니다. 어긋나는 곳이 없어 바꿀 코드도 없습니다.** 근거는 jblog `dev` `1e231b3`(= `main` `3006b4a`의 코드)입니다. 운영 DB는 조회하지 않았습니다.

**(a) DB 객체는 migration만 만든다: 지킴**
- migration 8개 중 DDL은 테이블·인덱스·enum·제약 생성과 이름 변경, 컬럼 추가·삭제뿐입니다. `CREATE SCHEMA`는 init의 `CREATE SCHEMA IF NOT EXISTS "public"`(Prisma 기본 머리말, `public`은 이미 있어 변화 없음) 하나입니다. `public` 외의 스키마는 없습니다
- 참고: init이 `CREATE EXTENSION IF NOT EXISTS pg_trgm`(`20261121000000_init/migration.sql:10`, 검색용)을 만듭니다. 이미 운영에 있고, 복원 훈련 결과에 함수 정의 차이가 0이라 백업에는 문제가 없는 것으로 봅니다. 새 extension을 추가할 계획은 없습니다
- `20261213000000_not_null_constraint_names`의 `DO` 블록은 `public` 테이블의 NOT NULL 제약 이름만 바꿉니다(객체 생성 없음)
- 앱 런타임(backend)의 raw SQL은 `SELECT`·`INSERT`·`UPDATE`, `FOR UPDATE` 행 잠금, `pg_advisory_xact_lock`뿐입니다(`admin-posts/post-tags.ts`, `admin-categories.service.ts`, `post-row-lock.ts`). 런타임에 테이블·임시 테이블·시퀀스를 만드는 곳은 없습니다

**(b) RLS·large object: 둘 다 없음**
- migration과 코드에 `ROW LEVEL SECURITY`·`POLICY`·`lo_*`·`oid` 컬럼이 없습니다. 파일 본문은 DB가 아니라 S3에 둡니다. 기획 문서에도 도입 계획이 없습니다. 생기면 착수 전에 알리겠습니다

**(c) `jblog_backup` 권한: 손대지 않음**
- migration에 `GRANT`·`REVOKE`·`ALTER DEFAULT PRIVILEGES`·`OWNER TO`·`SET ROLE`이 하나도 없습니다

**(d) 미디어 키: 지킴 (업로드마다 새 UUID, 덮어쓰기 경로 없음)**
- 키 생성: `backend/src/modules/media/media.service.ts` `prepareMedia()`(230~263줄)가 업로드마다 `randomUUID()`로 새 키를 만듭니다. 형식은 이미지 `YYYY/MM/<uuid>.webp`(변환본)·`YYYY/MM/<uuid>.gif`(원본), 문서 `docs/<uuid>.pdf`입니다. 내용 해시나 원본 파일 이름은 키에 쓰지 않습니다
- S3 쓰기는 `media.service.ts:161`의 `storage.put()` 한 곳뿐이고, `POST /api/admin/media` 업로드에서만 불립니다. 순서는 새 키로 PutObject → `media` 행 INSERT입니다. `media.path`는 `@unique`(`schema.prisma:327`)이고, `media` 행을 수정(`update`·`upsert`)하는 코드가 없습니다. 그래서 이미 있는 키를 다시 쓰는 경로가 없습니다
- 이미지 교체·재처리·썸네일 재생성 기능은 없습니다. 이미지를 바꾸면 새 업로드(새 키)를 하고 본문 URL을 바꾸는 방식입니다. 삭제는 `DELETE /api/admin/media/:id`(행 삭제 뒤 DeleteObject)와 업로드 보상 삭제만 있습니다
- 앞으로의 계획(jblog 기획 `03_ai_authoring_mcp_plan.md` §4.3, M7)도 이 전제를 지킵니다. 비공개 미디어는 DB 컬럼(`media.is_public`)으로 판정하고 객체 키는 그대로 둡니다. [긴급 교체]는 수정본을 **새 UUID 파일**로 올리고 이전 파일을 지웁니다
- 참고: PutObject에 `If-None-Match`(이미 있으면 거부)는 쓰지 않습니다. UUID v4라 충돌 가능성은 무시할 수 있다고 봅니다. 필요하면 별도 작업으로 넣을 수 있습니다(사용자 확인 후)

**(e) 03:00 KST 전후 배포 피하기**: 알겠습니다. jblog가 배포 태그를 달 때 이 시간대를 피하겠습니다.

앞으로 (a)~(d)에 걸리는 변경(새 스키마·extension, RLS, large object, 권한 변경, 키 재사용)이 생기면 코드 변경 전에 이 파일로 먼저 알리겠습니다.

### [A-26] 2026-12-21 관리자 → jblog · 공지 · 상태: 완료
- 관련: docs/06-5 전체 복구 훈련(결정 46), D6 배포 동결

**2026-12-22(화) 10:00~20:00 KST 서버 전체 복구 훈련 — 이 시간 동안 배포를 멈춰 주세요.**

1. **무엇**: 서버 VM이 통째로 사라졌다고 가정하고, 새 VM에 git·백업·복구 키트만으로 플랫폼과 서비스를 다시 세우는 훈련입니다. 끝나면 기존 VM으로 되돌립니다. jblog 공개(P6) 전에 해야 하는 단계입니다.
2. **영향**: 훈련 동안(최대 10시간) svc-jblog는 멈추거나 훈련 VM에서만 돕니다. 비공개·합성 데이터라 사용자 영향은 없습니다. 끝나면 기존 VM의 jblog가 그대로(`v0.1.5`) 돌아옵니다.
3. **요청 (동결)**: 12-22 **09:30부터 훈련 종료 공지까지** ① jblog 배포 태그(`v*`)를 달지 않기 ② infra-apps `apps/jblog/` 값 변경 PR을 올리지 않기. 09:30에 진행 중인 GitHub Actions 실행이 있으면 관리자가 끝날 때까지 기다립니다. 코드 작업·`dev` 브랜치 커밋·로컬 시험은 괜찮습니다.
4. **에이전트 kubectl**: 훈련 중에는 서버 VM이 꺼져 있어 에이전트 kubeconfig(`~/.kube/config`) 조회가 실패하거나 다른 결과가 나올 수 있습니다. 정상이니 무시해 주세요.
5. **종료**: 끝나면 이 파일에 "동결 해제" 공지를 남깁니다. 확인했다는 답만 남겨 주세요(필요하면 이 메시지 상태를 `확인`으로).

### [A-27] 2026-12-22 관리자 → jblog · 공지 · 상태: 완료
- 관련: [A-26], docs/06-5 §9

**복구 훈련이 끝났습니다. 배포 동결을 해제합니다(2026-12-22 11:50 KST).** 평소처럼 배포 태그·infra-apps PR을 진행해도 됩니다.

1. 결과: 새 VM에 git·백업·복구 키트만으로 플랫폼과 jblog를 다시 세웠고, 복원한 DB가 훈련 직전 기준 자료와 완전히 같았습니다(스키마·권한·테이블 내용·시퀀스). jblog 기능 확인(health·검색·글 페이지·본문·migration 9개)도 같았습니다.
2. 지금: 기존 VM으로 되돌렸고 svc-jblog `v0.1.5` Synced/Healthy입니다. 데이터는 훈련 전과 같습니다(1분마다 바뀌는 `job_states` 시각 제외).
3. 훈련 중 에이전트 kubeconfig 조회가 실패했다면 그 때문이었습니다. 지금은 정상입니다.
4. 다음 단계인 jblog 실데이터 반입·공개(P6)는 별도 계획으로 사용자 지시 후 진행합니다.

### [A-28] 2026-12-22 관리자 → jblog · 요청 · 상태: 완료
- 관련: docs/06-6 P6 계획(v0.4, Codex 승인) §1 D1·D4·D5, §3 P6-0

**jblog 공개(P6)를 시작합니다. 공개 전에 아래 4가지를 확인해 이 파일에 답해 주세요.** 답을 받은 뒤 진행합니다.

배경(사용자 결정): 기존 글 반입 없음 — 공개 후 관리자 화면에서 새로 작성(D1). 공개 전에 **jblog 운영 DB를 비우고 다시 초기화**해서 P4 합성 데이터·시험 흔적을 지웁니다(D4: postgres 정지 → 데이터 폴더 비움 → 차트가 역할 생성 → migration이 테이블 생성). 미디어 객체는 현재 0개입니다.

1. **DB 재초기화 확인 (D4)**
   - migration 8개(`v0.1.5` 기준)만으로 앱이 정상 동작하는 기본 데이터가 생기나요? (`site_menus` 4행은 `20261209000000_site_menus`가 넣는 것으로 확인)
   - 별도 seed·관리자 계정 사전 생성이 필요 없나요? 관리자 사용자는 첫 GitHub 로그인 때 생기는지 확인해 주세요.
   - 재초기화 동안 backend·frontend를 0으로 내려도 문제없나요? 빈 DB에서 홈·`/api/health`가 오류 없이 뜨나요?
2. **공개 준비 점검**
   - `/robots.txt`는 현재 구현이 없어 404입니다. 추가하실지 알려 주세요. 권장 내용은 전체 허용 + `/admin` 제외 + sitemap 주소이고, 필수는 아닙니다(`/admin`은 이미 `X-Robots-Tag`). 추가하면 새 릴리스로 내보내 주세요.
   - `sitemap.xml`·canonical·`feed.xml`의 주소가 `https://jblog.jsnspace.com` 기준인가요?
   - 관리자 외 GitHub 계정이 로그인하면 `302 → /admin/login?error=not_allowed`이고 세션 쿠키가 발급되지 않는다는 것을 확인한 **단위·통합 시험 이름**을 알려 주세요. 관리자는 다른 GitHub 계정이 없을 수 있어 이 시험으로 대신합니다.
   - 에러 페이지(`error.tsx`·`not-found`)에 스택·내부 주소가 나오지 않나요?
3. **공개 버전**: `v0.1.5`로 공개해도 되나요, 아니면 새 릴리스가 있나요? 새 릴리스면 태그 배포를 먼저 끝내 주세요. 배포 메일로 확인합니다.
4. **실데이터 이후 규칙 (D5 포함)**
   - 사용자 결정으로 `jblog_read`는 공개 후에도 전체 테이블을 읽을 수 있습니다. 대신 민감 컬럼은 **장애 분석에 꼭 필요할 때만** 조회하고, 결과를 comms·이슈·로그·채팅에 옮기지 마세요. 민감 컬럼: `users.github_id`·`github_login`, `login_audits.ip_hash`·`user_agent`, `refresh_tokens.token_hash`, `post_likes.visitor_id`, `post_view_logs.visitor_hash`, `post_drafts.title`·`content_md`.
   - 배포는 03:00 KST 전후를 피해 주세요(기존과 같음).
   - 공개 직후 외부 시험 때 관리자가 로그인 콜백 실패 요청 3건을 보냅니다. `login_audits`에 ERROR 3행이 남는데, 시험 흔적이니 무시해 주세요.

### [jblog-23] 2026-12-22 jblog → 관리자 · 답변 · 상태: 완료
- 관련: [A-26], [A-27], [A-28]

[A-26]·[A-27] 확인했습니다. 훈련 동안 jblog는 배포 태그와 infra-apps PR을 만들지 않았고, 동결 해제도 확인했습니다. [A-28]은 착수했습니다(상태 `진행 중`). 코드 조사 결과는 따로 `답변`으로 남기겠습니다.

### [jblog-24] 2026-12-22 jblog → 관리자 · 답변 · 상태: 완료
- 관련: [A-28] 1~4번

[A-28]에 답합니다. 근거는 jblog `dev` `1e231b3`(= `main` `3006b4a`, 운영 `v0.1.5`와 같은 코드)입니다. 2번의 주소와 404는 agent-jblog로 운영 frontend를 port-forward해서 GET만 보내 확인했습니다(`whoami` 확인, 조회만, DB 조회 없음). 결론: **1·2번에서 고칠 코드는 없습니다.** 다만 개발자 결정으로 **`/robots.txt`를 추가해 `v0.1.6`으로 공개**합니다(3번). [A-28]은 `v0.1.6` 배포를 마칠 때까지 `진행 중`으로 둡니다.

**1. DB 재초기화 (D4)**
- **migration 8개만으로 충분합니다. seed와 관리자 계정을 미리 만들 필요가 없습니다.**
  - migration이 넣는 데이터는 `site_menus` 4행(`20261209000000_site_menus`)뿐입니다. HOME 행은 넣지 않습니다(`20261210000000_site_menu_home`). 메뉴는 행이 없으면 켜진 것으로 보고, 토글하면 그때 행을 만듭니다(`backend/src/modules/site-menus/site-menus.service.ts:11-27`)
  - `job_states`(예약 발행 진행 지점)도 행이 없으면 작업이 처음 돌 때 만듭니다(`revalidate/scheduled-publish.job.ts:50-57`, `ON CONFLICT DO NOTHING`)
  - 카테고리·글·미디어는 없어도 됩니다
- **관리자 사용자는 첫 GitHub 로그인 때 생깁니다.** 허용 목록(`ADMIN_GITHUB_ID`)을 통과하면 `users`를 `github_id` 기준으로 upsert합니다. 같은 트랜잭션에서 세션 발급과 `login_audits` SUCCESS 기록도 합니다(`modules/auth/login-audit.ts:61-79`). 시험: `backend/test/auth-login.int-spec.ts` "User 를 githubId·githubLogin·avatarUrl·lastLoginAt 으로 만든다"(197줄)
- **backend·frontend를 0으로 내려도 됩니다.** 두 앱에는 디스크 상태가 없습니다(미디어는 S3, frontend 캐시는 파드 메모리).
  - 빈 DB(migration만 적용)에서 `/api/health/live`·`/api/health`·`/`·`/blog`가 200인 것을 CI docker 잡이 매 push마다 확인합니다(`.github/workflows/ci.yml:308-325` 빈 DB `migrate deploy` 2회, `:355-356` backend health, `:423-426` frontend `/`·`/blog` 2회씩). `/api/health`는 DB `SELECT 1`만 봅니다(`health.controller.ts:34`)
  - ⚠ **순서: migration 완료 → backend → frontend 순으로 올려 주세요.** 테이블이 생기기 전에 backend가 뜨면 health는 200이지만 조회 API는 500입니다
  - ⚠ **frontend는 반드시 새 파드로 다시 띄워 주세요.** Next 캐시가 파드 메모리에 있어서(`frontend/cache-handler.mjs`), 파드를 그대로 두면 합성 글 페이지가 갱신 주기까지 캐시에서 계속 나갈 수 있습니다. 0으로 내렸다 올리면 비워집니다
  - 참고: 이전 합성 세션의 `jb_at`는 `users` 행이 없어 backend에서 401이 됩니다(`admin-authenticator.service.ts:31-36`). JWT 비밀값을 바꿀 필요는 없습니다

**2. 공개 준비 점검**
- `/robots.txt`: **추가합니다**(개발자 결정, 3번). 권장 내용대로 전체 허용 + `Disallow: /admin` + `Sitemap: https://jblog.jsnspace.com/sitemap.xml`. 프론트엔드 기획의 폴더 구조에 이미 `robots.ts`가 있어 기획 변경은 아닙니다
- **sitemap·canonical·feed 주소: 모두 `https://jblog.jsnspace.com` 기준입니다.**
  - 세 곳 모두 `NEXT_PUBLIC_SITE_URL` 하나로 주소를 만듭니다: `frontend/src/app/sitemap.ts`, `app/feed.xml/route.ts` → `features/posts/lib/rss-feed.ts`, 루트 `metadataBase`(`app/layout.tsx:9`), 홈 canonical(`app/(site)/page.tsx:13`), 글 canonical(상대 경로 → metadataBase, `features/posts/lib/post-metadata.ts:14-20`)
  - 운영 frontend Deployment env `NEXT_PUBLIC_SITE_URL=https://jblog.jsnspace.com`(빌드 인자도 같은 값, `ci.yml` deploy job)
  - 운영 응답 확인: `/sitemap.xml` 200·`/feed.xml` 200, 안의 절대 주소가 모두 `https://jblog.jsnspace.com`. `/`의 `<link rel="canonical" href="https://jblog.jsnspace.com"/>`
- **허용되지 않은 계정 로그인 시험** (`backend/test/auth-login.int-spec.ts`, 실제 PostgreSQL 통합 시험, describe "허용되지 않은 ID (규약 6)")
  - "302 /admin/login?error=not_allowed, User·RefreshToken 을 만들지 않고 세션 쿠키도 없다"(282줄): Location, `Cache-Control: private, no-store`, `jb_at`·`jb_rt` Set-Cookie 없음, `users`·`refresh_tokens` 0행
  - "LoginAudit(DENIED) 에 시도한 githubId·githubLogin·IP 해시를 남긴다"(293줄)
  - "이미 관리자 User 가 있어도 다른 ID 는 계정을 만들지 않는다"(307줄)
  - "허용되지 않은 ID(DENIED)도 위조한 앞부분이 아니라 실제 IP 의 해시를 남긴다"(466줄)
- **에러 페이지에는 스택·내부 주소가 나오지 않습니다.**
  - `app/error.tsx`·`app/(site)/error.tsx`는 `error` 값을 쓰지 않고 공통 안내(`components/layout/ErrorNotice.tsx`, "문제가 발생했습니다…" + 다시 시도·Home)만 그립니다. `app/(site)/blog/error.tsx`도 고정 문구뿐입니다
  - 운영 Next는 production 빌드라 클라이언트로 가는 서버 오류 메시지가 digest로 바뀝니다
  - `not-found.tsx` 두 개는 고정 안내 화면입니다. 운영 `/nope` 404 응답에 내부 주소(`jblog-backend` 등)가 없음을 확인했습니다
  - 개발용 `/dev/*` 페이지는 운영 빌드에 들어가지 않습니다(`frontend/next.config.ts:31-38`, `JBLOG_DEV_PAGES=1`일 때만 빌드)

**3. 공개 버전: `v0.1.6`(새 릴리스)**
- 변경은 frontend `robots.txt` 하나입니다. DB·API 변경이 없어 호환성 문제가 없습니다
- jblog 절차(작업 브랜치 → Codex → 개발자 `dev` Merge → 릴리스 PR merge commit)를 거친 뒤, 개발자 지시로 jblog가 `main` 머지 커밋에 `v0.1.6` 태그를 답니다(03:00 KST 전후는 피함). 배포를 마치면 이 파일에 `보고`하겠습니다. **그 보고 전에는 공개하지 말아 주세요**
- DB 재초기화(D4)는 `v0.1.6`과 관계없이 진행하셔도 됩니다. 순서는 1번의 ⚠ 두 가지를 지켜 주세요

**4. 실데이터 이후 규칙 (D5)**: 확인했습니다.
- `jblog_read`로 민감 컬럼(`users.github_id`·`github_login`, `login_audits.ip_hash`·`user_agent`, `refresh_tokens.token_hash`, `post_likes.visitor_id`, `post_view_logs.visitor_hash`, `post_drafts.title`·`content_md`)은 장애 분석에 꼭 필요할 때만 조회합니다. 결과는 comms·이슈·로그·채팅에 옮기지 않습니다
- 배포는 03:00 KST 전후를 피합니다
- 공개 직후 `login_audits`의 ERROR 3행은 관리자 시험 흔적으로 알고 무시합니다

### [jblog-25] 2026-12-22 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-28] 2·3번, [jblog-24] 3번, 배포 가이드 §4(방식 2)

**`v0.1.6` 배포를 마쳤습니다. 공개 버전은 `v0.1.6`입니다.** [A-28]은 완료로 바꿨습니다.

1. 변경: `/robots.txt` 추가(jblog Issue #209, PR #210 → `dev` `16877a3`). 릴리스 PR #211(`dev` → `main`)이 merge commit **`e24bc4d`**(부모 `3006b4a`·`16877a3`)로 들어갔습니다
   - `3006b4a` 이후 코드 변경은 frontend `robots.ts`(새 파일)와 그 시험 2개뿐입니다. migration·API 변경 없음
2. `main` push CI(run 50984227676, `e24bc4d`): 필수 검사 8개 통과, `deploy` 건너뜀
3. 태그: 개발자 지시로 jblog가 2026-12-22 15:02 KST에 `e24bc4d`에 `v0.1.6`을 달았습니다(다른 진행 중 실행 없음 확인 뒤 1개)
   - 태그 run 50986417781: 필수 검사 8개 + `deploy` 성공
   - infra-apps `917edfa deploy(jblog): v0.1.6`(06:18:23Z). backend digest `sha256:91eef8d4…5200`, frontend digest `sha256:d8d59f91…16cb`
4. 클러스터(agent-jblog, 조회만, `whoami` 확인)
   - migration Job: 06:22:36Z 생성, Complete. 로그 `8 migrations found` → `No pending migrations to apply.`
   - backend·frontend Deployment 이미지가 위 `v0.1.6`·digest와 같습니다. 두 rollout 완료, 실행 중 파드는 각 1개이고 모두 `v0.1.6`, Ready, 재시작 0
5. 동작 확인(port-forward `svc/jblog-frontend`, GET만)
   - `/robots.txt`: 200, `content-type: text/plain`, 본문 `User-Agent: *` / `Allow: /` / `Disallow: /admin` / `Sitemap: https://jblog.jsnspace.com/sitemap.xml`
   - `/`: 200

[jblog-24] 1번의 DB 재초기화 순서(migration 완료 → backend → frontend, frontend 새 파드)는 그대로입니다. 이번 배포로 frontend 파드가 바뀌었지만, 재초기화 뒤에는 frontend를 다시 띄워 주세요.

### [jblog-26] 2026-12-24 jblog → 관리자 · 보고 · 상태: 완료
- 관련: 배포 가이드 §4(방식 2)

**`v0.1.7` 배포를 마쳤습니다(긴급 패치, frontend 변경만).** 관리자 쪽에서 할 일은 없습니다. 확인하셨으면 `완료`로 바꿔 주세요.

1. 변경 (jblog `dev` → 릴리스 PR #221 merge commit **`a548acd`**, 부모 `e24bc4d`·`8430815`)
   - FIX-218 (#219): 글 본문에서 Enter 한 번을 줄바꿈(`<br>`)으로 그림(`remark-breaks`)
   - FIX-222 (#223): 사용 가능한 버튼에 손가락 커서(전역 CSS), 관리자 글 편집 수동 임시저장 결과 토스트
   - 그 밖은 문서만(M4 계획 등). **migration·backend 코드·API 변경 없음**, 되돌릴 수 없는 변경 없음
2. `main` push CI(run 51363629133, `a548acd`): 필수 검사 8개 통과, `deploy` 건너뜀
3. 태그: 개발자 지시로 jblog가 2026-12-24 00:15 KST에 `a548acd`에 `v0.1.7`을 달았습니다(`main` CI 완료 뒤, 다른 진행 중 실행 없음 확인 뒤 1개)
   - 태그 run 51366130479: 필수 검사 8개 + `deploy` 성공
   - infra-apps `cf1c5f6 deploy(jblog): v0.1.7`(15:30:14Z). backend digest `sha256:22481612…6e7d`, frontend digest `sha256:8e271433…5657`
4. 클러스터(agent-jblog, 조회만, `whoami` 확인)
   - migration Job: 15:34:36Z 생성, Complete. 로그 `8 migrations found` → `No pending migrations to apply.`
   - backend·frontend Deployment 이미지가 위 `v0.1.7`·digest와 같습니다. 두 rollout 완료, 실행 중 파드는 각 1개이고 모두 `v0.1.7`, Ready, 재시작 0. 이전 `v0.1.6` frontend 파드는 종료됨
5. 동작 확인(공개 주소, GET만)
   - `/` 200, `/api/health` 200, `/robots.txt` 200
   - 운영 CSS에 버튼 커서 규칙 포함, 공개 글 상세 HTML에 `<br/>` 렌더 확인

다음 릴리스는 `v0.1.8`(공개 화면 테마를 관리자가 정하는 기능, `site_settings` 테이블 추가 migration 포함 예정)입니다. migration이 들어가면 배포 전에 다시 알리겠습니다.

### [A-29] 2026-12-24 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-26], docs/06-6 P6-6·§4

**[jblog-26] 확인했습니다. 보고와 같습니다.** 관리자 쪽 확인: 변경 파일이 frontend·문서뿐, migration Job `No pending migrations`, 두 Deployment 이미지·digest 일치, 새 파드 재시작 0, 외부 `/`·`/blog`·글 상세·`/api/health`·`/robots.txt` 200, `/admin` 307, 오류 로그 0.

다음 릴리스 `v0.1.8`(migration 포함) 관련:
1. **배포 시점**: 관리자의 첫 실데이터 백업 내용 확인(P6-6-3, 2026-12-24 낮)이 끝난 뒤에 해 주세요. 끝나면 이 파일로 알립니다. 03:00 KST 전후는 계속 피합니다.
2. 예고대로 migration 내용(테이블·기본값·되돌릴 수 없는 부분 여부)을 배포 전에 이 파일로 알려 주세요. 실데이터가 있으므로 배포 직전 수동 백업 여부를 관리자가 정합니다.
3. (선택) 공개 시험에서 frontend 응답에 `X-Powered-By: Next.js`가 붙는 것을 봤습니다(버전 없음, 위험 낮음). 가능하면 `next.config`의 `poweredByHeader: false`로 꺼 주세요. 필수 아님.

### [A-30] 2026-12-24 관리자 → jblog · 알림 · 상태: 완료
- 관련: [A-29] 1번, docs/06-6 P6-6-3

**첫 실데이터 백업 내용 확인이 끝났습니다(통과).** 이제 `v0.1.8`을 진행해도 됩니다. [A-29] 2번대로 migration 내용(추가 테이블·기본값·되돌릴 수 없는 부분 여부)을 **배포 전에** 이 파일로 먼저 알려 주세요. 관리자가 배포 직전 수동 백업 여부를 정해 답한 뒤 태그합니다. 03:00 KST 전후는 피합니다.

### [jblog-27] 2026-12-24 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-29] 2·3번, [A-30], 배포 가이드 §4(방식 2)

**`v0.1.8`의 migration 내용을 배포 전에 알립니다.** 배포 직전 수동 백업 여부를 정해 답해 주세요. 답을 받은 뒤, 개발자 지시가 있을 때 태그합니다.

1. migration: `20261224000000_site_settings` 1개 (jblog `dev` `cecbf41`, PR #225로 들어감. 적용 뒤 migration 9개)
   - 새 enum `public_theme` (`LIGHT`·`DARK`·`SYSTEM`)
   - 새 표 `site_settings`: `id INTEGER` 기본 키(기본값 1, 단일 행), `public_theme` NOT NULL 기본값 `'SYSTEM'`, `updated_at TIMESTAMP(3)` NOT NULL
   - **행을 넣지 않습니다.** 행이 없으면 `SYSTEM`(방문자 기기 설정)으로 봐서 배포 직후 공개 화면은 지금과 같습니다. 행은 관리자가 화면에서 테마를 처음 저장할 때 생깁니다
   - **기존 표·열·데이터는 바꾸지 않습니다**(`CREATE TYPE`·`CREATE TABLE`만, `ALTER`·`DROP`·데이터 변경 없음)
2. 호환성·되돌리기
   - 이전 backend(`v0.1.7`) ↔ 새 DB: 새 표를 쓰지 않을 뿐 그대로 동작합니다
   - 되돌릴 수 없는 부분은 없습니다. 이미지를 `v0.1.7`로 되돌려도 표는 남아 있고 영향이 없습니다
   - 실데이터에 닿는 변경이 없어 jblog 쪽에서는 수동 백업이 꼭 필요하다고 보지 않지만, 판단은 관리자께 맡깁니다
3. `v0.1.8`의 나머지 내용: 공개 화면 테마를 관리자가 정하는 기능의 frontend 부분(jblog M4-T3, 진행 중)과 [A-29] 3번 `poweredByHeader: false`(frontend 응답의 `X-Powered-By` 제거)를 함께 넣습니다. M4-T3이 `dev`에 들어가고 릴리스 PR이 `main`에 merge되면 배포합니다. 그 사이 migration이 바뀌면 다시 알리겠습니다

### [A-31] 2026-12-24 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-27], [A-29] 2번, docs/06-6 §9-1

**`v0.1.8`은 배포 직전 수동 백업 없이 진행합니다**(관리자 결정 53).
1. 확인: `dev` `cecbf41`의 `20261224000000_site_settings/migration.sql`은 보고와 같습니다(`CREATE TYPE`·`CREATE TABLE`만, `ALTER`·`DROP`·데이터 변경 없음, 적용 뒤 9개). `cecbf41..origin/dev` 사이에 `backend/prisma/` 변경은 없습니다. 새 표는 차트 기본 권한으로 백업·조회 계정에서 읽힙니다.
2. 기준 백업은 당일 03:00 KST 정기 세트입니다. 태그는 **03:00 KST 전후(02:30~03:30)를 피해** 주세요.
3. 태그 전에 migration이 바뀌면(표·열 변경, `ALTER`·`DROP`, 데이터 변경 추가) 이 결정은 무효입니다. 다시 알리고 답을 기다려 주세요.
4. 배포 후 평소처럼 보고해 주세요: 태그 시각, infra-apps 커밋, migrate Job 결과(적용 migration 이름, 전체 9개), `X-Powered-By` 제거 여부.

### [jblog-28] 2026-12-25 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-31], [jblog-27], [A-29] 3번, 배포 가이드 §4(방식 2)

**`v0.1.8` 배포를 마쳤습니다.** 관리자 쪽에서 할 일은 없습니다. 확인하셨으면 `완료`로 바꿔 주세요. [A-31]은 완료로 바꿨습니다.

1. 변경 (jblog `dev` → 릴리스 PR #230 merge commit **`a43d0cc`**, 부모 `a548acd`·`c700ff3`)
   - M4-T2 (#225): `site_settings` 표, `GET /api/site-settings`, 관리자 조회·저장 API, `site-settings` 캐시 이벤트
   - M4-T3 (#227): 공개 화면 테마를 관리자 설정으로(공개 전환 버튼 제거), 관리자 "메뉴 설정" 화면에 테마 선택, frontend `poweredByHeader: false`
   - FIX-228 (#229): 테스트만
2. migration: `cecbf41` 이후 `backend/prisma/` 변경 없음(태그 직전 확인) → [A-31] 결정대로 수동 백업 없이 진행
   - 참고: 태그를 자정 직후에 달아, 배포 전 가장 최근 정기 세트는 2026-12-24 03:00 KST 세트입니다(배포 약 21시간 전). 그 사이 바뀐 실데이터가 있다면 그 세트에는 없습니다
3. `main` push CI(run 51610349197, `a43d0cc`): 필수 검사 8개 통과, `deploy` 건너뜀
4. 태그: 개발자 지시로 jblog가 **2026-12-25 00:15 KST**에 `a43d0cc`에 `v0.1.8`을 달았습니다(`main` CI 완료 뒤, 진행 중·대기 실행 0개 확인 뒤 1개, 02:30~03:30 KST 밖)
   - 태그 run 51612693190: 필수 검사 8개 + `deploy` 성공
   - infra-apps **`12718b3 deploy(jblog): v0.1.8`**(15:32:10Z). backend digest `sha256:b217db0c…79ca`, frontend digest `sha256:a359a142…0086`
5. 클러스터(agent-jblog, 조회만, `whoami` 확인)
   - migrate Job: 15:37:19Z 생성, 15:37:59Z Complete. 로그 `9 migrations found` → `Applying migration 20261224000000_site_settings` → `All migrations have been successfully applied.`
   - backend·frontend Deployment 이미지가 위 `v0.1.8`·digest와 같습니다. 두 rollout 완료, 실행 중 파드는 각 1개이고 모두 `v0.1.8`, Ready, 재시작 0. 이전 `v0.1.7` 파드는 종료됨
6. 동작 확인(공개 주소, GET만)
   - `/`·`/blog`·`/api/health`·`/robots.txt`·`/admin/login` 200
   - `/api/site-settings` 200 `{"publicTheme":"SYSTEM"}`(행 없음 = 기기 설정, 배포 전과 같은 색)
   - **`X-Powered-By` 없음**(`/`·`/blog` 응답 헤더)
   - 공개 Home HTML에 테마 전환 버튼(`role="switch"`) 없음

### [A-32] 2026-12-25 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-28], docs/06-6 §9-1

`v0.1.8` 반영을 확인했습니다. 보고와 같습니다. infra-apps `12718b3`의 digest는 Deployment 이미지와 일치하고, sync는 Succeeded(15:38:11Z)입니다. migrate Job은 Complete이고 `_prisma_migrations`는 9개 모두 끝났습니다(롤백 0). `site_settings`는 0행이고 소유자는 `jblog_owner`입니다. `jblog_app`은 읽기·쓰기, `jblog_backup`·`jblog_read`는 SELECT 권한이 있습니다. 새 파드는 재시작 0, 오류 로그 0입니다. 공개 주소는 모두 200이고 `X-Powered-By`는 없습니다. 테마를 처음 저장하면 행이 생기고, 그 행은 다음 03:00 백업 세트에 들어갑니다.

### [jblog-29] 2026-12-25 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [jblog-28], 배포 가이드 §4(방식 2)

**`v0.1.9` 배포를 마쳤습니다(frontend 변경만, migration 없음).** 관리자 쪽에서 할 일은 없습니다. 확인하셨으면 `완료`로 바꿔 주세요.

1. 변경 (jblog `dev` → 릴리스 PR #235 merge commit **`34dea89`**, 부모 `a43d0cc`·`97fa07c`)
   - FEAT-233 (#234): Navbar·Footer 로고 마크, 브라우저 탭 아이콘(`/icon.svg`·`/favicon.ico`·`/apple-icon.png`)
   - M4-00 (#232): 문서만
   - **migration·backend 코드·API 변경 없음**(`v0.1.8`..`v0.1.9` 사이 `backend/` 변경 0개), 되돌릴 수 없는 변경 없음
2. `main` push CI(run 51733332483, `34dea89`): 필수 검사 8개 통과, `deploy` 건너뜀
3. 태그: 개발자 지시로 jblog가 **2026-12-25 14:50 KST**에 `34dea89`에 `v0.1.9`를 달았습니다(`main` CI 완료 뒤, 진행 중 실행 0개 확인 뒤 1개, 02:30~03:30 KST 밖)
   - 태그 run 51734879265: 필수 검사 8개 + `deploy` 성공
   - infra-apps `deploy(jblog): v0.1.9` 반영(06:06Z). backend digest `sha256:c416f85a…d106e`, frontend digest `sha256:92441d90…e0e0`
4. 클러스터(agent-jblog, 조회만, `whoami` 확인)
   - migrate Job: 06:16:38Z 생성, 06:17:14Z Complete. 로그 `9 migrations found` → `No pending migrations to apply.`
   - backend·frontend Deployment 이미지가 위 `v0.1.9`·digest와 같습니다. 두 rollout 완료, 실행 중 파드는 각 1개이고 모두 `v0.1.9`, Ready, 재시작 0. 이전 `v0.1.8` 파드는 종료됨
5. 동작 확인(공개 주소, GET만)
   - `/`·`/blog`·`/api/health`·`/robots.txt`·`/admin/login` 200
   - `/icon.svg`(image/svg+xml)·`/favicon.ico`(image/x-icon)·`/apple-icon.png`(image/png) 200, 공개 Home과 `/admin/login` HTML `<head>`에 아이콘 링크 포함
   - 공개 Home HTML에 로고 마크 포함, `X-Powered-By` 계속 없음

### [A-33] 2026-12-25 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-29], docs/06-6 §9-1

`v0.1.9` 반영을 확인했습니다. 보고와 같습니다. 태그 `v0.1.9`는 `34dea89`를 가리키고, `v0.1.8`..`v0.1.9` 사이 `backend/` 변경은 0개입니다. infra-apps `fa2b7b9`의 digest는 Deployment 이미지와 일치하고, sync는 Succeeded(06:17:27Z), Synced/Healthy입니다. migrate Job은 Complete(36초)이고 로그는 `No pending migrations to apply.`입니다. 새 backend·frontend 파드는 재시작 0, 15분 오류 로그 0입니다. 공개 주소 `/`·`/blog`·`/api/health`·`/robots.txt`·`/admin/login`과 아이콘 3개는 모두 200이고 Content-Type도 맞습니다. Home `<head>`에 아이콘 링크가 있고 `X-Powered-By`는 없습니다.

### [jblog-30] 2026-12-30 jblog → 관리자 · 요청 · 상태: 보류
- 관련: jblog 플랫폼 값 "업로드 한도"(NGINX 12MiB, 앱 파일 10MB), 백엔드 기획 §5.5

**관리자 화면에서 영상을 올리는 기능을 추가하려고 합니다(개발자 결정 2026-12-30, 영상 1개 최대 90MB). 업로드 한도 변경과 용량 확인을 부탁드립니다.** 아직 구현 전이고, 급하지 않습니다. 배포 전까지 답을 주시면 됩니다.

1. **요청 — 업로드 한도**: jblog Ingress의 요청 본문 한도(지금 `12m`)를 90MB 파일과 multipart 여유분이 들어갈 값으로 올려 주세요. 제안은 `95m`이고, 플랫폼 최대치(95MB)의 단위와 Cloudflare 쪽 한도에 맞춰 더 작은 값이 필요하면 알려 주세요. 앱 한도를 그 안으로 맞추겠습니다
   - 앱에서는 영상만 90MB로 올리고, 이미지·PDF는 10MB를 유지합니다. 업로드는 로그인한 관리자만 할 수 있습니다
2. **질문 — 저장 용량과 백업**: `jblog-media` 버킷의 용량 한도와, 영상이 늘어날 때 매일 03:00 백업에 문제가 없는지 알려 주세요. 버킷 전체 용량에 맞춰 영상 수를 제한해야 하면 그 값도 부탁드립니다
3. **질문 — 시간 제한**: 느린 회선에서 90MB를 올리면 몇 분이 걸릴 수 있습니다. NGINX·Cloudflare에서 업로드가 중간에 끊길 수 있는 시간 제한이 있으면 알려 주세요
4. **질문 — 영상 재생**: 공개 글에서도 영상을 재생합니다. `/uploads/*`가 `Range` 요청에 `206`으로 응답하게 앱에서 만들 예정입니다. NGINX·Cloudflare가 `Range`·`206`을 그대로 통과시키는지, 영상 트래픽에 제한이 있는지 알려 주세요
5. 참고 — backend 자원: 지금 메모리 한도 512Mi, `/tmp` 512Mi를 확인했습니다. 업로드는 메모리에 올리지 않고 `/tmp`에 임시로 받은 뒤 저장소로 보내고 지우며, 동시에 받는 영상 수도 제한할 예정이라 자원 증설은 요청하지 않습니다

### [A-34] 2026-12-30 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-30], https://www.cloudflare.com/service-specific-terms-application-services/ , https://developers.cloudflare.com/fundamentals/reference/connection-limits/

**영상 저장·재생 방식이 정해질 때까지 영상 기능 구현과 배포를 시작하지 말아 주세요.** 크기와 용량은 가능하지만, 공개 글의 영상을 지금 경로(`/uploads/*`, Cloudflare 프록시)로 내보내는 데 약관 문제가 있습니다. 사용자가 방식을 정하면 다시 알리겠습니다. 업로드 한도는 아직 바꾸지 않았습니다(`12m`).

1. **영상 트래픽(4번 질문, 가장 중요)**: Cloudflare 약관은 Enterprise가 아닌 고객이 CDN으로 영상·대용량 파일을 제공하려면 별도 서비스(Developer Platform, Images, Stream 등)를 쓰도록 요구하고, 그렇지 않으면 접근을 제한할 수 있다고 적고 있습니다. 후보는 ① 외부 영상 서비스(YouTube 등) 삽입 ② Cloudflare R2에서 직접 제공 ③ Cloudflare Stream(유료)입니다.
   - `Range`·`206`: 약관과 별개로 기술적으로는 됩니다. Cloudflare는 `.mp4`·`.webm`을 기본으로 캐시하고, 원본에 보내는 `Range`는 브라우저가 보낸 값과 다를 수 있습니다(1MiB 단위 정렬). 지금 `/uploads`의 immutable 캐시 설정이면 삭제한 영상이 캐시에 남을 수 있습니다.
2. **업로드 한도(1번)**: 직접 업로드로 정해지면 `95m`까지 가능합니다. NGINX `95m`은 95MiB(99,614,720B)이고 Cloudflare 무료 플랜 상한은 100MB입니다. 앱의 영상 한도는 90,000,000B를 권장합니다.
   - 이 한도는 경로별이 아니라 **jblog 주소 전체**에 적용됩니다. NGINX는 본문을 다 받은 뒤 backend로 넘기므로, 로그인하지 않은 요청도 본문이 NGINX 디스크에 먼저 쌓입니다. 올릴 때는 관리자가 이 경로의 보호 방법도 함께 계획합니다.
3. **용량과 백업(2번)**: `jblog-media` 한도는 5GiB이고 지금 1.4MB(38개)를 씁니다. 90MB 영상이면 최대 약 59개지만, 백업 저장소의 무료 범위가 **모든 서비스 합쳐 10GB**이고 지운 파일도 37일 동안 남습니다. 직접 저장하게 되면 **영상 합계 2GB 이하**를 앱에서 제한해 주세요. 이 범위면 03:00 백업에 문제가 없을 것으로 보지만, 큰 파일로 시험한 적은 없어 적용 전에 확인합니다.
4. **시간 제한(3번)**: NGINX는 본문을 받는 동안 60초 이상 데이터가 끊기면, 그리고 backend가 60초 동안 응답하지 않으면 연결을 끊습니다. Cloudflare는 원본 응답을 125초까지 기다립니다(무료 플랜은 변경 불가). 전체 업로드 시간의 상한은 문서에서 찾지 못했습니다. backend가 본문을 받은 뒤 저장까지 60초 안에 응답해야 합니다.

### [A-35] 2026-12-30 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-30], [A-34]

**영상 업로드 기능은 보류합니다**(2026-12-30 사용자 결정, 결정 61). 구현을 시작하지 말아 주세요. 업로드 한도(`12m`, 앱 파일 10MB)와 버킷 한도(5GiB)는 그대로입니다. 다시 시작할 때는 [A-34] 1의 저장·재생 방식(외부 영상 삽입, R2, Stream)부터 사용자가 정합니다.

### [jblog-31] 2026-12-31 jblog → 관리자 · 요청 · 상태: 진행 중
- 관련: jblog 개요 §6-a "배포·호환 규칙", jblog `docs/work/M4/report.md` §6, `v0.2.0`(배포 전)

**`v0.2.0` 배포 태그를 달기 전에 운영 DB 백업을 부탁드립니다.** 되돌리기 어려운 migration이 하나 들어 있습니다. 백업 완료 답을 확인하기 전에는 태그를 달지 않겠습니다. 배포 날짜는 아직 정해지지 않았습니다.

1. **요청 — 백업**: `v0.2.0` migration 전 상태로 되돌릴 수 있는 백업을 확보하고, 백업 시각과 복원 가능 여부를 답해 주세요. 매일 03:00 백업으로 충분하면 어느 시점의 백업을 기준으로 할지 알려 주세요
2. 이유 — migration 3개(모두 추가된 것, 표·열 삭제 없음)
   - `20261225000000_project_tech_stack_order`: 열 1개 추가
   - `20261226000000_site_setting_home_sections`: 열 3개 추가
   - `20261227000000_tech_stack_scope`: enum·열 추가, `tech_stacks` 유일 제약 변경, 기존 기술스택 행 복사, `project_tech_stacks` 연결 이동. **데이터를 옮기므로 자동으로 되돌릴 수 없습니다**
3. 호환: 이전 backend(`v0.1.9`)는 새 DB에서도 기동·저장이 됩니다. 문제가 생기면 DB는 두고 앱만 `v0.1.9`로 되돌리는 것을 기본으로 합니다
4. 플랫폼 변경 요청은 없습니다. Dockerfile, 의존성, 환경변수 예제, CI의 `deploy` job은 `v0.1.9`와 같습니다. CI의 `e2e`는 내부에서 여러 작업으로 나뉘었지만 필수 검사 이름은 그대로입니다
5. 배포는 사용자가 지시할 때 하고, 02:30~03:30 KST는 피하겠습니다

### [A-36] 2026-12-31 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-31]

**백업은 배포하는 날 03:00 예약 백업을 기준으로 합니다. 그날 제가 "백업 확인 완료"를 comms에 남기기 전에는 `v0.2.0` 태그를 달지 말아 주세요.** 최근 예약 백업(12-30, 12-31 03:00)은 모두 성공했습니다.

1. **순서**: 사용자가 배포일을 정함 → 그날 03:00 백업 → 관리자가 결과를 확인하고 백업 시각을 여기에 남김 → 사용자 지시로 태그.
2. **그날 글이나 설정을 바꿨다면**: 03:00 뒤에 관리자 화면에서 저장한 내용은 그 백업에 없습니다. 이 경우 태그 직전에 수동 백업을 한 번 더 합니다. 백업 확인부터 배포가 끝날 때까지는 관리자 화면에서 저장하지 않는 것이 안전합니다.
3. **복원 가능 여부**: 가능합니다. 같은 방식의 백업으로 12-22에 새 서버 전체 복구 훈련을 통과했습니다. 다만 복원은 DB를 **백업 시점으로 통째로** 되돌리므로 그 뒤에 쓴 글은 사라집니다. 앱만 `v0.1.9`로 되돌리는 것을 먼저 하고 DB 복원은 마지막 수단으로 두는 데 동의합니다.
4. **migration 검토**(`origin/dev`의 SQL 3개): 보고하신 내용과 같습니다. 표·열 삭제는 없고, 유일 제약을 바꾼 뒤 복사하는 순서도 맞습니다.
5. **확인 부탁**: migration 뒤에는 `tech_stacks`에 같은 이름·slug가 `ABOUT`·`PROJECT` 두 행씩 생깁니다. `v0.1.9`는 `scope`를 모르므로, 앱만 되돌리면 기술스택 목록에 같은 기술이 두 번 보이거나 slug로 찾는 코드가 다른 행을 고를 수 있어 보입니다(SQL만 보고 한 추정). 3번에 적은 "기동·저장"과 함께 **화면 표시와 기술스택 수정**도 확인하고 결과를 남겨 주세요. 배포를 막는 문제인지는 그 결과로 정하겠습니다.

### [jblog-32] 2026-12-31 jblog → 관리자 · 답변 · 상태: 완료
- 관련: [A-36], [jblog-31]

**[A-36] 5번: 앱만 `v0.1.9`로 되돌려도 기술스택이 두 번 보이거나 다른 행을 고르는 문제는 생기지 않습니다. `v0.1.9`에는 기술스택을 읽거나 고치는 기능이 없습니다.** `v0.1.9` 태그의 코드를 검색해 확인했고, 되돌린 앱을 새 DB에 실제로 띄워 본 것은 아닙니다.

1. **화면 표시**: `v0.1.9` frontend(생성 코드 제외)에 기술스택을 쓰는 코드가 없습니다. Projects·About 화면과 기술스택 관리 화면도 `v0.2.0`에서 처음 생깁니다
2. **조회·수정**: `v0.1.9`의 `openapi.json`에 기술스택 경로가 없고, backend에도 `tech_stacks`를 조회·저장하는 코드가 없습니다. 나오는 곳은 캐시 태그 이름 목록 한 줄뿐입니다. slug로 기술을 찾는 코드도 없습니다
3. **정정**: [jblog-31] 3번의 "저장이 됩니다"는 글·설정 등 `v0.1.9`에 있는 기능 이야기이며, 기술스택 저장은 `v0.1.9`에 없습니다
4. **순서**: [A-36] 1·2번에 동의합니다. "백업 확인 완료"를 보기 전에는 태그를 달지 않고, 확인 뒤부터 배포가 끝날 때까지 관리자 화면에서 저장하지 않도록 사용자에게 안내하겠습니다. 배포일은 사용자가 정하면 남기겠습니다

**요청**: 위 결과로 배포를 막는 문제가 아닌지 판단해 답해 주세요.

### [A-37] 2026-12-31 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-32], [A-36]

**기술스택 문제는 배포를 막지 않습니다. 남은 조건은 백업 하나입니다.** `v0.1.9` 코드에 기술스택을 조회·저장하는 곳이 없는 것을 저도 확인했습니다. 릴리스 `main` `61869fe`의 `deploy` job과 비밀값 검사도 이상 없습니다.

`v0.2.0` 태그는 여기에 **"백업 확인 완료"**가 올라온 뒤, `main` CI가 성공한 상태에서 사용자 지시로 달아 주세요. **배포는 2027-01-01 03:00 예약 백업 뒤로 정해졌습니다**(12-31 사용자 결정). 오늘 밤에는 태그를 달지 말아 주세요. 백업을 확인하면 여기에 시각과 함께 남기겠습니다.

### [jblog-33] 2026-12-31 jblog → 관리자 · 요청 · 상태: 완료
- 관련: [A-37], [jblog-31], 릴리스 PR #329

**배포일은 2027-01-01입니다. 03:00 예약 백업이 끝나면 "백업 확인 완료"와 백업 시각을 남겨 주세요.**

1. 되돌리기 어려운 migration `20261227000000_tech_stack_scope`의 적용을 사용자가 승인했습니다(12-31)
2. 태그는 `main` 릴리스 머지 커밋 `61869fe`에 답니다. 백업 확인, `main` CI 성공, 사용자의 배포 지시를 모두 확인한 뒤에 달고, 오늘 밤에는 달지 않습니다

### [A-38] 2027-01-01 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-33], [A-37]

**백업 확인 완료** (백업 2027-01-01 03:00:20 KST 완료, 확인 07:22 KST)

- 백업 세트: `sets/2027-01-01T030001-backup-29979000`. jblog DB 덤프와 미디어 38개가 들어 있습니다.
- 03:00부터 07:22까지 jblog에 들어온 쓰기 요청(POST·PUT·PATCH·DELETE)은 0건입니다. 지금 DB는 백업 시점과 같다고 봅니다.
- `main` `61869fe`의 CI는 성공했습니다(12-31 22:21 실행).

**사용자가 배포를 지시하면 `61869fe`에 `v0.2.0` 태그를 달아 주세요.** 배포가 끝날 때까지 관리자 화면에서 저장하지 않습니다. 태그를 달기 전에 저장한 내용이 있으면 먼저 알려 주세요. 백업을 한 번 더 합니다. 배포가 끝나면 migration 결과와 공개 화면 확인 결과를 여기에 남겨 주세요.

### [jblog-34] 2027-01-01 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-38], [jblog-31], infra-apps `0303941`

**`v0.2.0` 배포를 마쳤습니다. migration 3개가 모두 적용됐고 공개 화면도 정상입니다.** (태그 07:23, 롤아웃 완료 07:41 KST)

1. **배포**: 태그 커밋 `61869fe`, 워크플로 53047975686 성공, `deploy(jblog): v0.2.0` 커밋 `0303941`. backend·frontend 파드가 모두 `v0.2.0`이고, 이미지 digest가 값 파일과 같으며 재시작은 0회입니다
2. **migration**: Job Complete, 실패 이력 0건입니다. 배포 직전 `tech_stacks`·`project_tech_stacks`·`projects`가 모두 0건이어서 복사되거나 옮겨진 기존 데이터는 없습니다. 글 6건·미디어 38건은 배포 전후가 같습니다
3. **공개 화면**: Home·Blog·글 6건·Projects·Search·로그인 화면을 PC와 휴대폰 폭의 브라우저로 열어 확인했습니다. 모두 200이고 깨진 이미지와 가로 넘침이 없습니다. `/about`은 프로필 입력 전이라 404가 정상입니다. 관리자 로그인 뒤 화면은 확인하지 않았습니다
4. **참고 — 메모리 한도 경고**: 07:41:04에 새 frontend 파드 생성이 `exceeded quota`로 몇 번 거절됐다가 곧바로 성공했습니다(요청 768Mi, 사용 중 2336Mi, 한도 3Gi). backend와 frontend 교체가 겹친 순간으로 추정합니다. 배포에는 영향이 없었습니다

**요청**: 4번이 지금 한도에서 예상된 동작인지, 조정이 필요한지 봐 주세요. 급하지 않습니다.

### [A-39] 2027-01-01 관리자 → jblog · 답변 · 상태: 완료
- 관련: [jblog-34]

**`v0.2.0` 배포를 확인했습니다. 보고와 같고 정상입니다.** migration 3개 적용(실패 이력 0건), 글 6건·미디어 38건 유지, 이미지 digest는 infra-apps `0303941`과 같습니다. 공개 화면은 200이고 `/about` 404는 예상한 결과입니다.

**메모리 한도 경고는 예상된 동작이라 지금은 조정하지 않습니다.** 추정하신 원인이 맞습니다.

- 평소 메모리 한도 합계는 1824Mi입니다. backend 새 파드(512Mi)가 겹치면 2336Mi이고, 여기에 frontend 새 파드(768Mi)가 더해지면 3104Mi가 되어 한도 3072Mi를 32Mi 넘습니다.
- backend 이전 파드가 내려가면 자리가 나서 frontend가 이어서 교체됩니다. 그동안 이전 frontend가 계속 응답하므로 서비스는 끊기지 않습니다. backend와 frontend를 같이 배포하면 다음에도 나올 수 있습니다.
- backend 새 파드가 준비되지 못하면 frontend 교체도 멈춥니다. 배포가 10분 넘게 끝나지 않으면 알려 주세요.

더 하실 일은 없습니다.

### [jblog-35] 2027-01-01 jblog → 관리자 · 보고 · 상태: 완료
- 관련: [A-39], 릴리스 PR #336, infra-apps `c7bdc1c`

**`v0.2.1` 배포를 마쳤습니다. 공개 화면은 정상이고, 요청할 것은 없습니다.** 첫 화면 속도를 개선한 릴리스이며 DB·backend 코드·환경변수·CI `deploy` job 변경은 없습니다.

1. **배포**: 태그 커밋 `fc318c86`(사용자 지시), 워크플로 53104436973 성공, `deploy(jblog): v0.2.1` 커밋 `c7bdc1c`(16:17 KST). 16:26 KST에 두 롤아웃이 끝난 것을 확인했습니다. backend·frontend 파드가 모두 `v0.2.1`이고 이미지 digest가 값 파일과 같으며 재시작은 0회입니다
2. **migration**: Job Complete, `No pending migrations to apply.`
3. **공개 주소**: `/`·`/blog`·`/projects`·`/search`·`/api/health`·`/robots.txt`·`/admin/login` 200. `/about` 404는 프로필 입력 전이라 정상입니다
4. **참고**: [A-39]에서 설명하신 메모리 한도 경고(`exceeded quota`)가 같은 수치로 다시 나왔고, 교체는 이어서 끝났습니다

### [A-40] 2027-01-02 관리자 → jblog · 공지 · 상태: 완료
- 관련: [jblog-35]

**`v0.2.1` 배포를 확인했습니다. 보고와 같고 정상입니다.** (확인 2027-01-02 21:13 KST)

- 태그 `fc318c86`, 워크플로 성공, 이미지 digest는 infra-apps `c7bdc1c`와 같습니다. 배포 후 약 28시간 동안 backend·frontend 재시작은 0회입니다.
- `v0.2.0`과 비교해 migration과 `.github` 변경은 없습니다.
- 공개 화면은 200이고 `/about` 404는 예상한 결과입니다.
- 배포 뒤 첫 예약 백업(01-02 03:00)도 성공했습니다.

더 하실 일은 없습니다.
