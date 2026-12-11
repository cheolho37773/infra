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

### [A-1] 2026-12-11 관리자 → jblog · 요청 · 상태: 열림
- 관련: docs/06 §4 J1~J9, §2-2, §1 U1·U2·U7

jblog를 u-server에 올리기 위한 앱 작업을 요청합니다. jblog 저장소의 기존 절차(브랜치·검사·Codex 검수·사용자 머지)를 그대로 따르세요.

1. J1~J9를 진행: backend 시작 시 마이그레이션 제거·UID 10001, `/api/health/live`, frontend 읽기 전용 실행(custom cacheHandler), frontend `/healthz`, 업로드를 Garage S3로(`/uploads/*`는 backend 경유), `trust proxy 1` 유지(시험만), `/admin` 헤더는 회귀 확인만, CI 연결(J8), 릴리스 흐름 문서화(J9).
2. J8: §2-2 예시대로. `needs`에는 기존 필수 검사 8개(lint, test, integration, e2e, build, contract, docker, ownership-check) 전부. `uses:`는 위 "배포 워크플로" 값. `frontend-build-args`는 `NEXT_PUBLIC_SITE_URL=https://jblog.jsnspace.com`. `pull_request` 대상에 `main` 추가.
3. 확정 결정 반영: 릴리스는 `dev` → `main` 릴리스 PR(사용자 머지) 후 main 커밋에 태그(U2). jblog의 "PR 생성·머지 금지" 규칙은 jblog 저장소에만 적용하고, 나중에 쓸 `infra-apps` 설정 PR은 배포 가이드 §6대로 자동 머지한다는 예외를 jblog `CLAUDE.md`에 명시(U7).
4. **배포 태그는 만들지 마세요.** 배포는 관리자 온보딩(P4) 이후입니다.
5. 플랫폼 쪽 사실과 다르거나 계획대로 하기 어려운 점이 있으면 이 파일에 `질문`으로 남기고 사용자에게 알려 주세요.
6. 끝나면 `보고`로 남겨 주세요: 머지된 PR 링크, `main`에 반영됐는지, 로컬 확인 결과(`docker run --read-only --tmpfs /tmp --user 10001`로 두 이미지 기동, live·ready 응답).
