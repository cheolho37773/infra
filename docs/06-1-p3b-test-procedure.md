# P3b 워크플로 시험 절차서 (v0.4, 2026-12-15) — **실행 완료 (§8)**

근거: docs/06 §2-2·§6·§7(T-M), `.github/workflows/deploy-mono.yml`(jblog 고정 SHA `4027e63`), jblog `ci.yml`(main `1c0b3b9`), docs/01 §20(sample 단계 9 ⑩ 보류 기록).
v0.1 → Codex 1차 **조건부 승인**(필수 7, 권장 2, 참고 1) → v0.2 → Codex 2차 **조건부 승인**(1차 해결 6·부분 4, 새 필수 5·권장 1) → v0.3 → Codex 3차 **조건부 승인**(2차 해결 3·부분 3, 새 필수 3·권장 2) → v0.4 반영(§7-3) → Codex 4차 **승인**(권장 2: setup 실패 즉시 중단, B4' 기대 결과 → 반영).

## 0. 전제와 범위

- 클러스터에 배포하지 않는다. `tenants/jblog` 없음 → Application·namespace `svc-jblog` 없음. infra-apps `apps/jblog/{backend,frontend}.yaml`은 `{}`(c1487ad).
- jblog main 커밋은 `1c0b3b9` 하나(첫 릴리스). 정상 태그는 모두 이 커밋에 단다.
- 시험 태그 대역 `v0.0.1`~`v0.0.10`. 태그 ruleset 때문에 **영구 잔존**(삭제 불가). 첫 실배포 `v0.1.0`이 더 높아 동작 영향 없음.
- jblog ci.yml: 태그 push → 필수 검사 8개 → `deploy`(needs 8개) → deploy-mono. CI concurrency 그룹 `ci-push-<태그>`(태그끼리 취소 안 함). deploy-mono concurrency `deploy-jblog`(실행 1 + 대기 1, 새 대기가 오면 이전 대기 취소).
- ownership-check는 태그 push에서 release 모드: `rev-list --no-merges <태그> ^origin/dev`의 커밋이 있으면 실패.
- **모든 `gh` 명령에 `-R cheolho37773/jblog`**, 모든 kubectl에 `--kubeconfig ~/.kube/u-server.yaml`을 붙인다.

### 0-1. 확인 명령 (관리자 맥 zsh, 단계마다)
```zsh
R=cheolho37773/jblog; k(){ kubectl --kubeconfig ~/.kube/u-server.yaml "$@"; }   # 문자열 변수 대신 함수(zsh는 단어 분리 안 함)
gh run list -R $R --event push -L 6 --json databaseId,headBranch,status,conclusion,attempt
gh run view <id> -R $R --attempt <n> --json jobs --jq '.jobs[]|"\(.name) \(.status) \(.conclusion)"'   # deploy가 skipped/failure/success 구분
gh run view <id> -R $R --attempt <n> --log | grep -E '빌드 생략|반영:|이하라서|::error::'
git -C ../infra-apps fetch -q && git -C ../infra-apps log --format='%h %s' origin/main -- apps/jblog
for c in backend frontend; do docker buildx imagetools inspect ghcr.io/cheolho37773/jblog-$c:<v> \
  --format '{{ index .Image.Config.Labels "org.opencontainers.image.revision" }} {{ .Manifest.Digest }}'; done
k get ns svc-jblog; k -n argocd get application svc-jblog          # 기대: NotFound (인증·통신 오류와 구분)
k -n argocd get application svc-sample -o jsonpath='{.status.sync.status}/{.status.health.status}'   # 시험 전후 Synced/Healthy
```
결과(run id, **attempt별** job 결론·로그 줄, 재실행 종류 `--failed`/전체, infra-apps 커밋, digest)는 단계마다 기록한다.

## 1. 이미 확보한 증거 (재시험 안 함)

| 시험 | 증거 |
|---|---|
| T-M1 ① 태그 없는 push → 배포 없음 | main push run 49201718484 (`1c0b3b9`): 8개 통과, `deploy` skipped ([jblog-9]) |
| T-M1 ② 릴리스 PR(main 대상) 전체 검사 | PR #192 run 49200083645: 8개 통과, `ownership-check mode=release`, `deploy` skipped |
| B1 커밋 X가 release 판정에 걸림 | resolve-shas.sh·pr_ownership_check.py 정적 확인(Codex 1차 참고 10) |

## 2. 순서

태그는 하나씩, 이전 실행이 **완전히 끝난 뒤**. C1·C2만 의도적으로 동시. 각 주입은 다음 단계 전에 원복·확인한다.

| 순서 | 태그 | 대상 | 주입·조작 | 기대 결과 (통과 기준) | 시험 |
|---|---|---|---|---|---|
| A0 | — | — | 사전 점검: `svc-sample` Synced/Healthy, `svc-jblog` NotFound, `ls -l ~/.infra-secrets/deploy-bot.pem && test -r ~/.infra-secrets/deploy-bot.pem`(존재·600·읽기 가능, 내용 출력 안 함) | — | 준비 |
| A1 | v0.0.1 | 1c0b3b9 | 없음 | 8개 통과(ownership `mode=release`), deploy success, 두 이미지 revision=1c0b3b9, infra-apps 커밋 1개 `deploy(jblog): v0.0.1`(두 파일 tag·digest = 이미지 digest), `svc-jblog` NotFound | T-M1(태그 CI), T-M3 플랫폼 부분 |
| A2 | (A1 전체 재실행) | — | `gh run rerun <A1> -R $R` | 8개 재통과 → 두 이미지 "빌드 생략" → Trivy·App 토큰·checkout 성공 → "역대 최고 버전(v0.0.1) 이하" 정상 종료, 새 커밋 없음. 앞 단계 실패 시 판정 보류·원인 기록 | T-M7 ② 둘 다 존재 ③ 이미 반영 |
| A3 | — | — | GHCR 두 패키지 설정 기록(UI: github.com/cheolho37773?tab=packages → 패키지 → **Package settings**): 공개 여부, 연결 저장소, **Inherit access from source repository** 여부, Manage Actions access의 jblog 역할. 원래 값을 적어 둔다 | — | 준비 |
| B1 | v0.0.2 | 1c0b3b9의 자식 빈 커밋 X (로컬 `git commit --allow-empty -m "test(p3b): dev에 없는 커밋 (배포되면 안 됨)"`, **브랜치 push 없이** `git push origin X:refs/tags/v0.0.2`) | dev에 없는 커밋 | ownership-check **failure**, deploy **skipped**(failure 아님), run 결론 failure, 이미지·커밋 없음 | T-M2 |
| B2 | v0.0.3 | 1c0b3b9 | 시크릿을 무관한 새 키로 교체: §2-1 B2 명령 (값은 파이프로만, 종료 코드 확인) | 이미지 2개 push → `create-github-app-token` 단계 **failure**, infra-apps 변경 없음 | T-M8 deploy-bot 키 |
| B2' | (B2 재실행) | — | 원래 키 복구(§2-1 B2' 명령) → **복구 끝난 뒤** `gh run rerun <B2> --failed -R $R` | 두 이미지 빌드 생략, App 토큰 성공, `deploy(jblog): v0.0.3` 반영. **이 성공이 키 복구 완료 증거**(갱신 시각만으로는 부족) | T-M7 ① 값 반영 전 실패 후 재실행 |
| B3 | v0.0.4 | 1c0b3b9 | `jblog-frontend` 패키지: 상속 중이면 상속 해제 → Manage Actions access에서 jblog 역할을 **Read**로(제거 아님: 조회는 되고 쓰기만 거부) | 조회 단계 통과(not found), backend 빌드·push 성공, frontend push **거부 → failure**, infra-apps 변경 없음 | T-M8 GHCR 인증(쓰기), T-M6 **부분 증거**(값 반영 차단) |
| B3' | (B3 재실행) | — | A3 기록대로 원복(Write 또는 상속 재설정) → `gh run rerun <B3> --failed -R $R` | backend "빌드 생략", frontend만 빌드, `deploy(jblog): v0.0.4` | T-M7 ① 하나만 존재 |
| B4 | v0.0.5 | 1c0b3b9 | `jblog-backend` 패키지(private 상태 필요): Manage Actions access에서 jblog **제거**(상속 해제 포함) | **실제 stderr 기록.** 기대: "레지스트리 조회 실패" 분기 → 빌드 전 failure, 이미지·커밋 없음. 만약 stderr가 `…:v0.0.5: not found`로 와서 "이미지 없음"으로 처리되면 빌드 후 push 거부로 실패 → **조회 실패 분기는 "보류 — 대체 검증 승인 필요"**로 기록(L2는 참고 증거) | T-M7 ④ 조회 실패, T-M8 GHCR 인증(읽기) |
| B4' | (B4 재실행) | — | A3 기록대로 원복 → `gh run rerun <B4> --failed -R $R` | B4에서 만들어진 이미지는 "빌드 생략", 없는 것만 빌드(조회 단계에서 막혔다면 둘 다 빌드), `deploy(jblog): v0.0.5` | 복구 |
| L | — | 로컬 | 하니스(§4) **사전 실행 완료: 57/57 통과**, 결함 주입 사본에서 21건 실패(거짓 통과 아님 확인) | §4 표 전부 | T-M8 버전 비교, T-M7 ④·T-M6 보강(범위 §3) |
| C1 | v0.0.6 + v0.0.7 | 1c0b3b9 | `git push origin v0.0.6 v0.0.7` 한 번에 | 최종 값 v0.0.7. **관측 기록**: 두 deploy job의 시작·대기·종료 시각. 겹치지 않았으면 "경합 미재현"(최종 값만 판정) | T-M5 |
| C2 | v0.0.8 + v0.0.9 + v0.0.10 | 1c0b3b9 | 한 번에 push | `deploy-jblog`에서 실행 1 + 대기 겹침, 취소된 job·attempt 기록. 취소된 실행은 **하나씩** `gh run rerun <id> --failed -R $R`, 매번 종료 대기. 최종 값 v0.0.10(`sort -V`: 0.0.10 > 0.0.9). 겹침이 없으면 "대기 취소 미재현" | T-M5b |
| C3 | (B2 전체 재실행) | — | `gh run rerun <B2> -R $R` | 8개 재통과 → 빌드 생략 → 토큰 성공 → "역대 최고 버전(v0.0.10) 이하" 정상 종료, 새 커밋 없음 | T-M4 ① 낮은 버전 |
| D | — | — | ① A3 원래 값 대비 Actions 접근·상속 원복 확인 ② **두 패키지 공개 전환**(비가역: 다시 private 불가. B4 뒤에만) ③ `svc-sample` Synced/Healthy, `svc-jblog` NotFound | — | 정리 |

### 2-1. 주입·복구 명령 (zsh, 값은 화면·인자에 나오지 않음)
```zsh
# B2: 무관한 새 키로 교체
set -o pipefail
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 2>/dev/null | gh secret set DEPLOY_BOT_PRIVATE_KEY -R cheolho37773/jblog; echo "exit=$?"
# B2': 원래 키 복구
gh secret set DEPLOY_BOT_PRIVATE_KEY -R cheolho37773/jblog < ~/.infra-secrets/deploy-bot.pem; echo "exit=$?"
```

### 2-2. 미재현 처리와 P3b 완료 조건
- B3(쓰기 거부)·B4(조회 거부)·C1/C2(경합)가 실환경에서 재현되지 않으면 해당 시험은 **"보류 — 대체 검증 승인 필요"**로 기록한다. 하니스 L2·L4는 분기 로직만 증명하며, 그것만으로 시험 완료로 집계하지 않는다.
- **P3b 완료** = A1·A2·B1·B2·B2'·B3'·B4'·C3 통과 + L 통과 + B3·B4·C1·C2 각각 "통과" 또는 "보류(사용자가 대체 검증 승인)" + **T-M6 대체 검증 사용자 승인**(§3) + D 정리 완료. 승인 여부는 P3b 결과 보고 때 결정 N으로 기록.
- B3'·B4' 복구 재실행이 실패하면 원인 해결 전까지 P3b 미완료.

## 3. P3b에서 하지 않는 것 → **P4 완료 전 필수 게이트**

| 시험 | 이유 | 시점·판정 기준 (담당: 관리자) |
|---|---|---|
| T-M4 ② main에 없는 커밋(검사 통과) | 지금 dev 커밋이 전부 main에 있음 | 다음 jblog dev 머지 뒤, P4 완료 전. dev에만 있는 커밋에 **낮은 번호** `v0.0.11`(잘못 통과해도 운영 값이 바뀌지 않음). 판정: deploy job의 **"태그 검사" 단계 failure**("main에 머지된 커밋에만"), 이미지 build 단계 미실행. 버전 비교 스킵으로 끝나면 **불합격**(조상 검사 결함이 가려진 것) |
| T-M12 revert 형태 | infra-apps revert PR은 values-check(온보딩된 서비스만) 통과 불가 | P4(T-M11과 함께). 판정: ① 높은 버전 `v0.1.N` 배포 → ② 가이드 §7 revert PR로 이전 값 복귀 → ③ 이미 끝난 낮은 태그 실행(예: `v0.1.N-1` 또는 v0.0.x)을 `gh run rerun` → ④ "역대 최고 이하" 정상 종료, 새 커밋 없음 → ⑤ revert한 값·커밋이 그대로, 파드 이미지도 revert 값 |
| T-M6 진짜 frontend 빌드 실패 | main 커밋은 CI docker 잡(같은 Dockerfile)을 통과해야 deploy가 돈다. 차이는 빌드 인자·실행 환경 | **보류 — 대체 검증 승인 필요.** 대체 증거: B3(backend 성공 후 frontend 단계 실패 → 값 반영 없음, 실환경) + L4b(frontend digest 없음 → 반영 블록 거부). 한계: L4b는 반영 블록의 방어만 증명, "frontend 빌드 step 실패 시 이후 step 미실행"은 GitHub Actions 기본 동작(이전 step 실패 시 건너뜀)에 의존 |
| T-M3 Ready, T-M9~11 | 클러스터 필요 | P4 |

## 4. 로컬 하니스 (L, scratchpad, 운영 원격·자격증명 미사용)

- 실행: `docker run --rm -v <scratchpad>/harness:/w:ro ubuntu:24.04 bash /w/run.sh` (GNU 도구, yq v4.54.3 설치, 준비 단계는 `set -e`로 즉시 중단). 원격은 로컬 bare 저장소.
- 판정: 반영 = 새 커밋 정확히 1개·바뀐 경로 두 값 파일·네 필드(tag·digest ×2) / 스킵·실패 = 원격 HEAD SHA 불변. L2는 `GITHUB_OUTPUT` 전체(digest 포함) 비교.
- 추출: `yq '.jobs.deploy.steps[] | select(.id == "exists") | .run'`(조회 블록), 마지막 step의 run(값 반영 블록)을 파일로.
- L1 값 반영 블록: bare 저장소 `origin.git` + 작업 폴더 `infra-apps/`(`apps/jblog/backend.yaml`·`frontend.yaml`). 이력 커밋은 **두 값 파일을 실제로 바꾸며** 제목을 단다(경로 이력만 조회하므로). 입력 `SERVICE=jblog`, `VERSION`, `BACKEND_DIGEST`·`FRONTEND_DIGEST=sha256:<64hex>`. `git push`는 로컬 bare로.

| # | 이력 | VERSION | 기대 |
|---|---|---|---|
| L1-1 | 없음 | v0.0.1 | 커밋 `deploy(jblog): v0.0.1`, exit 0 |
| L1-2 | 최고 v0.0.9 | v0.0.10 / v0.0.9 / v0.0.8 | 반영 / 스킵 / 스킵 (모두 exit 0) |
| L1-3 | `deploy(jblog/backend): v0.2.0` 섞임 | v0.1.5 | 스킵 |
| L1-4 | `deploy(jblogx): v9.0.0`(다른 경로 파일) | v0.0.1 | 반영 |
| L1-5 | 최고 v0.0.1 | v0.0.2, PATH 앞 가짜 `sort`(빈 출력) / (exit 1) | "버전 비교 실패" exit 1 / exit 1, 커밋 없음 |
| L1-6 | — | digest 형식 오류 | exit 1 |
| L1-7 | 값 파일 없음 | v0.0.1 | "관리자 온보딩 필요" exit 1 |
| L2 조회 블록 | 가짜 `docker`(PATH): ① 같은 revision ② 정확한 `…: not found` ③ `unauthorized`/`denied` ④ 기타 오류 ⑤ 다른 revision | — | ① skip=true+digest ② skip=false ③④ "레지스트리 조회 실패" exit 1 ⑤ "다른 커밋" exit 1 |
| L4a | `BACKEND_DIGEST` 비어 있음 | — | "digest 없음" exit 1, 원격 HEAD 그대로 |
| L4b | `FRONTEND_DIGEST` 비어 있음(backend만 성공, T-M6 상황) | — | 같음 |

## 5. 시험 뒤 상태와 정리

- jblog 태그 v0.0.1~v0.0.10 영구 잔존. 커밋 X는 태그 v0.0.2로만 남음(로컬 브랜치 삭제).
- GHCR 이미지: **실제 생성 목록**을 기록(예상: v0.0.2 없음, B4가 조회 단계에서 막혔으면 v0.0.5는 B4'에서 생성). 삭제는 P4에서 `v0.1.0` 확인 뒤 선택.
- GHCR 두 패키지: **공개**(비가역), Actions 접근·상속 A3 원래 값.
- 시크릿: 원래 키(B2' 성공으로 확인).
- infra-apps `apps/jblog/*.yaml` = v0.0.10 tag·digest. **P4 순서 확정**: `v0.1.0` 태그 성공 → 두 값 파일 tag·digest 확인 → 그다음 tenants/jblog(Application) 추가. v0.0.x가 배포되는 일이 없게 한다.
- 문서: docs/06 §6 P3b·P4 행에 범위 변경 반영(**실행 전 커밋**, 승인 요청에 포함). 실행 뒤 docs/06 구축 기록(v0.3.3), docs/01 §20, docs/README 결정 기록. **sample 단계 9 ⑩ 보류는 해소로 기록하지 않는다**(방식 1 워크플로는 별개. "방식 2에서 같은 오류 주입 확인"만 참고로 적음).
- jblog에 comms로 결과만 알린다(jblog 쪽 할 일 없음).

## 6. 위험

| 위험 | 대응 |
|---|---|
| B2 원래 키 복구 실패 | A0에서 원본 파일 확인, 복구 명령 종료 코드 확인, B2' 성공을 복구 증거로. 실패 시 GitHub App 설정에서 새 키 발급·`~/.infra-secrets/deploy-bot.pem` 교체(infra-apps·sample 영향 범위 확인) |
| B3·B4에서 상속 해제가 불가하거나 설정이 다름 | 해당 단계 "보류 — 대체 검증 승인 필요"(L2·L4는 참고 증거). 설정은 A3 기록대로 원복 |
| 패키지가 이미 공개 상태로 만들어짐 | B4는 private 전제 → "보류 — 대체 검증 승인 필요"(공개를 되돌릴 수 없음) |
| 동시 태그 뒤 최종 값이 최고 버전 아님 | 최고 태그 실행을 재실행(같은 커밋·버전이라 안전), 결과 기록 |
| 시험 중 jblog dev 머지 | 태그 대상은 1c0b3b9·X로 고정이라 영향 없음 |

## 7. Codex 1차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | B3은 Read로 낮춤, 태그 선점 대체안 제거 | B3 Read·상속 해제, 대체안 제거(§6) |
| 2 | 필수 | B4 문자열 분기 증명, 조회 블록 하니스 | B4 stderr 기록·미재현 분기, L2 |
| 3 | 필수 | T-M1 범위, T-M6 부분, C3≠T-M12, 이월을 P4 게이트로 | §1 기존 증거, B3 부분 증거, C3=T-M4만, §3 게이트·`v0.0.11` 단계 판정 |
| 4 | 필수 | C1/C2 경합 관측 | 시각·취소 기록, 미재현 처리, 하나씩 재실행 |
| 5 | 필수 | 전체 재실행은 검사 8개 포함 | A2·C3 기대 결과 |
| 6 | 필수 | `-R`, 하니스 재현성 | §0, §4(환경·입력·값 파일 변경·GNU) |
| 7 | 필수 | 정리 목록·공개 비가역·P4 순서 | §5 |
| 8 | 권장 | 키 복구 사전 확인·증거 | A0, B2·B2' |
| 9 | 권장 | 확인 명령 | §0-1 (`svc-jblog`, kubeconfig, sample 전후) |
| 10 | 참고 | sample ⑩ 해소 구분 | §5 문서 |

### 7-2. Codex 2차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | B2 `\|`가 실제 파이프 아님 | 명령을 표 밖 §2-1 코드 블록으로 |
| 2 | 필수 | zsh에서 `$K` 실패, A0 읽기 가능 확인 | `k()` 함수, `test -r` |
| 3 | 필수 | 하니스 초기화·입출력 계약 | `harness/run.sh` 작성·사전 실행 42/42 통과(ubuntu:24.04, yq v4.54.3, bare 원격, L2 환경변수·`GITHUB_OUTPUT`) |
| 4 | 필수 | L4 방향, 미재현 인정 범위 | L4b(frontend digest 없음) 추가, §2-2 미재현 = 보류·승인 필요, P3b 완료 조건 |
| 5 | 필수 | T-M12 P4 판정 기준, 상위 계획 반영 | §3 T-M12 ①~⑤, §5 실행 전 docs/06 §6 갱신 |
| 6 | 권장 | attempt별 로그 | §0-1 `--attempt`, 재실행 종류 기록 |

### 7-3. Codex 3차 반영표

| # | 등급 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 하니스 출력 계약 불완전(네 필드, digest 출력, HEAD 동일성) | `one()`·`same()`·L2 전체 출력 비교. 57/57, 결함 주입 21 실패 |
| 2 | 필수 | 미재현 문구·완료 조건 통일 | B4·§6 문구 "보류 — 대체 검증 승인 필요", 완료 조건에 B3'·B4'·T-M6 승인, L4b 표 |
| 3 | 필수 | 상위 계획 실제 반영 | docs/06 §6 P3b·P4 행 수정(작업 사본, 실행 전 커밋) |
| 4 | 권장 | 최근≠최고 이력, 다른 서비스 제목이 같은 경로 | L1-2d·2e, L1-4 |
| 5 | 권장 | 준비 실패 즉시 중단, 실행 명령 | `set -euo pipefail` 후 해제, §4 실행 명령 |

## 8. 실행 결과 (2026-12-15 15:41~17:02 UTC, 사용자 지시)

절차서 커밋 `402ebd8` 뒤 실행. 태그는 모두 원격에만 생성(`git push origin <SHA>:refs/tags/<v>`, jblog 작업 폴더 미변경).

| 순서 | 태그 / run | 결과 | 증거 |
|---|---|---|---|
| A0 | — | ✅ | svc-sample Synced/Healthy, svc-jblog NotFound, 키 파일 600·읽기 가능 |
| A1 | v0.0.1 / 49566020614 | ✅ | 검사 8개 통과(`mode=release`, base `9a5773b`), deploy success, 이미지 2개 revision `1c0b3b9`, `3cb9ace deploy(jblog): v0.0.1`(digest 일치), svc-jblog NotFound |
| A2 | 49566020614 attempt 2 (전체) | ✅ | 검사 8개 재통과, 두 이미지 "빌드 생략", "역대 최고 버전(v0.0.1) 이하", HEAD `3cb9ace` 그대로 |
| A3 | — | 기록 | 두 패키지 **이미 public**, Inherit access 체크, jblog 역할 admin, 연결 저장소 jblog |
| B1 | v0.0.2 / 49572121902 (커밋 `4a1bdd5`, 태그만) | ✅ | ownership-check failure("origin/dev에 없는 커밋"), deploy **skipped**, 이미지·커밋 없음. 첫 push는 원인 표시 없이 실패 → 같은 명령 재시도로 생성 |
| B2 | v0.0.3 / 49575254059 | ✅ | 이미지 2개 push 후 `create-github-app-token` failure, infra-apps 불변 |
| B2' | 49575254059 attempt 2 (`--failed`) | ✅ | 원래 키 복구(exit 0, 15:38:53Z) → 두 이미지 "빌드 생략", `a8f5e66 deploy(jblog): v0.0.3`. 키 복구 증거 |
| B3 | v0.0.4 / 49579033894 | ✅ | frontend 상속 해제·Read → 조회 통과, backend push(`32b895…`), frontend `denied: permission_denied: write_package` failure, Trivy·토큰·반영 미실행, infra-apps 불변 |
| B3' | 49579033894 attempt 2 (`--failed`) | ✅ | 상속 재체크(admin) → backend "빌드 생략", frontend만 빌드, `e10f8d5 deploy(jblog): v0.0.4` |
| B4 | (v0.0.5 미사용) | **보류 — 대체 검증 승인(결정 20)** | 패키지가 이미 public(상속)이라 private 전제 불가(공개는 되돌릴 수 없음). 참고 증거: 하니스 L2-4(unauthorized·denied·기타 오류 → "레지스트리 조회 실패" exit 1) |
| L | 로컬 | ✅ | 57/57, 결함 주입 사본 21 실패 |
| C1 | v0.0.6 / 49585019755, v0.0.7 / 49585020170 | ✅ (경합 **미재현**) | v0.0.7 deploy 16:19:04~16:21:34 반영 `ed97263`, v0.0.6 검사가 16:24:57에 끝나 deploy 16:24:59~ "이하(v0.0.7)" 스킵. 겹침 없음 → 최종 값만 판정 |
| C2 | v0.0.8 / 49589628516, v0.0.9 / 49589628742, v0.0.10 / 49589629049 | ✅ (경합 **재현**) | v0.0.10 deploy 실행 중(16:39:28~16:42:22) v0.0.8 대기 → v0.0.9 도착으로 v0.0.8 취소("Canceling since a higher priority waiting request for deploy-jblog exists", 16:39:52). v0.0.10 반영 `e1f3b1c`, v0.0.9 "이하" 스킵. v0.0.8 `--failed` 재실행(attempt 2) → "이하(v0.0.10)" 스킵. 최종 v0.0.10 |
| C3 | 49575254059 attempt 3 (전체) | ✅ | 검사 8개 재통과, 두 이미지 "빌드 생략", "역대 최고 버전(v0.0.10) 이하", 새 커밋 없음 |
| D | — | ✅ | 두 패키지 public(원래부터), frontend 상속·admin 원복(사용자 확인), backend 미변경, 시크릿 원래 키(B2'로 확인), svc-sample Synced/Healthy, svc-jblog NotFound |

**시험 판정**: T-M1(태그 CI)·2·4①·5·5b·7(①②③)·8(deploy-bot 키, GHCR 쓰기 인증, 버전 비교는 하니스)·T-M3 플랫폼 부분 **통과**. T-M7④·8(GHCR 읽기 인증) = B4 **보류, 하니스 L2-4를 대체 검증으로 승인(결정 20)**. T-M6 = 부분 증거(B3 + L4b)를 **대체 검증으로 승인(결정 21)**.

**P3b 완료 (2026-12-16)**: §2-2 완료 조건 충족. A1·A2·B1·B2·B2'·B3'·C3·L 통과, B3·C1·C2 통과, B4 보류(결정 20 승인), T-M6 대체 검증(결정 21 승인), D 정리 완료. B4'는 B4 미실행으로 해당 없음. T-M4②·T-M12 → P4 게이트(docs/06 §6).

**남은 상태**
- jblog 태그 v0.0.1~v0.0.10(영구). v0.0.2 → 커밋 `4a1bdd5`(어느 브랜치에도 없음), v0.0.5 → 없음(미사용 번호, 태그 미생성).
- GHCR 이미지: v0.0.1·3·4·6·7·8·9·10 각 2개(v0.0.2·v0.0.5 없음).
- infra-apps `apps/jblog/*.yaml` = v0.0.10 (backend `sha256:e6e611a2…`, frontend `sha256:6e603dda…`). P4는 `v0.1.0` 반영 확인 뒤 tenants 추가.

**실행 중 발견**
- zsh에서 `$S:refs/...`의 `:r`이 수식어로 해석돼 push 실패(원격 변화 없음) → `"${S}:refs/..."`로 씀. macOS bash 3.2는 연관 배열 없음.
- GHCR 패키지는 공개 저장소에서 Actions(GITHUB_TOKEN)로 처음 push하면 저장소 권한을 상속하고 **public으로 생성**됨(docs/06 "GHCR 공개는 첫 push 후" 작업 불필요).
