# 07. 로그 화면(Dozzle)과 배포 결과 메일 계획 (v0.4, 2026-12-19) — Codex 1차 반려 → v0.2 → 2차 반려(필수 1) → v0.3(§10-2) → **3차 승인** → **적용 완료**(N0~N4, §9). v0.4: 구축 결과 반영(발신 주소 표시 이름 없음, 실패 메일 약 5분 지연). **v0.5(2026-12-25): 메일 본문 HTML 카드 양식(결정 54, §4-2·§9)**

근거: docs/01 §8(RBAC)·§10(NetworkPolicy)·§13(감시)·§13-1(로그)·§18(공개 저장소), docs/00 §1(개인정보), CLAUDE.md "비밀값", [06-5](06-5-full-recovery-drill.md)(전체 복구 훈련). 사용자 요청(2026-12-19): ① 서비스 로그를 바로바로 보고 싶다(Dozzle) ② 서비스가 배포되면 결과를 내 이메일로 받고 싶다. 사용자 결정: **추천안대로**(§2).

관리자 명령은 `kubectl --kubeconfig ~/.kube/u-server.yaml`(아래 `k`).

## 0. 목적과 범위

| 포함 | 제외 |
|---|---|
| **A. Dozzle**: 관리자 전용 실시간 로그 화면. 서비스 namespace(`svc-jblog`, `svc-sample`)만, **권한도 그 namespace로만**, 읽기 전용, port-forward로만 접속 | 외부 공개(Cloudflare Access), 에이전트 사용, 컨테이너 셸·재시작 |
| **B. 배포 결과 메일**: ArgoCD Notifications. **배포 = 서비스 backend·frontend Deployment가 실제로 바뀐 반영**(§4-1). 성공·반영 실패·상태 이상. 받는 주소 `deploy@jsnspace.com` 별칭 | GitHub Actions 단계 알림(워크플로 실패는 GitHub가 이미 메일), 다른 채널 |

**완료 기준**
- A ① 두 서비스 파드 로그가 실시간으로 보임 ② Dozzle SA가 다른 namespace의 파드·로그·지표를 **API로 직접** 조회하면 거부(403). **예외 2개(N0 확정)**: `nodes` list(클러스터 범위), `default` namespace `pods` list(로그 아님 — 단 list는 파드 spec 전체를 돌려주므로 `default`에 워크로드를 두지 않는 운영 조건 전제) ③ 셸·재시작·Secret 조회 권한 없음 ④ Dozzle 파드의 인터넷 통신 차단(양성 대조군 포함) ⑤ 클러스터 안 다른 파드에서 Dozzle 화면 접속 불가 ⑥ 관리자 브라우저에서도 외부 요청 없음(개발자 도구 Network 탭).
- B ⑦ 시험 메일 수신 ⑧ §4-1 기대 통수 표의 모든 경우가 기대대로(성공·실패·Degraded 실제 수신, **Healthy 상태에서** 무관한 커밋·재동기화·컨트롤러 재시작 0통, Degraded 지속 중 재알림은 표대로) ⑨ 메일 본문은 허용 목록 필드만(§4-2) ⑩ 공개 저장소에 개인 메일 주소·비밀값 없음(`git grep` 0건 + gitleaks) ⑪ 복구 키트 갱신(`write` → Drive → 종이 비밀번호 `verify`).

## 1. 현재 상태 (2026-12-19 확인)

- 로그: kubelet 로그 회전 10Mi × 3개/컨테이너(§17 단계 2), Loki 14일(§13-1). 관리자는 Loki port-forward·`kubectl logs`, 에이전트는 log-proxy.
- ArgoCD: `bootstrap/04-argocd.sh`가 **helm으로 직접 설치**(차트 argo-cd 10.20.6, v3.6.4, release `argocd`, revision 3), `--wait` 뒤 루트 앱 생성. ArgoCD 앱으로 관리되지 않음. `notifications.enabled: false`. 차트 키 `notifications.{enabled, secret.create, notifiers, templates, triggers, subscriptions, argocdUrl, resources}`.
- 서비스 Application은 소스 2개(infra 전체 + infra-apps), 둘 다 `main`. `syncPolicy`는 `automated {prune, selfHeal}`만(retry 없음). `status.summary.images`는 **비어 있음**(이미지 기반 판정 불가).
- 반영 작업 결과 `status.operationState.syncResult.resources[].message`에 리소스별 `<kind>/<name> configured|unchanged|created`가 남음(예: 2026-12-18 Q3 커밋 ③ — jblog ConfigMap `configured`, backend·frontend Deployment `unchanged`).
- argocd namespace: 들어오는 통신만 같은 namespace로 제한, 나가는 통신 열림(편차 #19) → SMTP 가능.
- Dozzle: `v11.6.3`(2026-12-14), `amir20/dozzle:v11.6.3@sha256:c72706ef053551396484a067536a9784a1815e80f061c7e57aecdb366932a712`(amd64·arm64), USER 없음, `--read-only --user 65532 --cap-drop ALL` 실행 확인. 기본값: 사용 통계 켜짐, 새 버전 확인 `automatic`, 인증 `none`, 셸·액션 `false`. `dozzle healthcheck` 명령은 `http://localhost:<port>/healthcheck`로 접속(`localhost`가 `::1`로 먼저 해석됨 — 바인드 주소와 맞춰야 함).

## 2. 사용자 결정 (2026-12-19 추천안 확정 → 결정 47·48)

| # | 결정 | 확정 |
|---|---|---|
| E1 | Dozzle 접속 | 관리자 맥 port-forward만(`--address 127.0.0.1`) → **2026-12-26 결정 56으로 변경**: tailnet 주소(`:8443`) + Dozzle 로그인, port-forward는 예비([08](08-admin-ui-remote-access.md)) |
| E2 | Dozzle 범위 | 서비스 namespace만, **권한도 namespace 한정**(안 되면 중단·재설계), 셸·재시작 끔 |
| E3 | 배포 알림 | ArgoCD Notifications |
| E4 | 받는 주소 | `deploy@jsnspace.com` 별칭(Cloudflare Email Routing → 개인 주소, 개인 주소는 git에 없음) |
| E5 | 보내는 서버 | 메일 발송 서비스(Resend) + jsnspace.com 발신 인증, 발송 전용 키, TLS 검증 유지 |

## 3. 설계 — A. Dozzle

| 위치 | 내용 |
|---|---|
| `platform/apps/dozzle.yaml` | ArgoCD 앱 `dozzle`(namespace `dozzle`, PSS restricted, 라벨 `notify.u-server/platform: "true"`) |
| `platform/dozzle/deployment.yaml` | Deployment 1개, digest 고정, 비 root 65532·읽기 전용 루트·cap drop ALL·seccomp, SA `dozzle`(토큰 자동 마운트), requests 20m/64Mi·limits 256Mi, ephemeral-storage 명시 |
| env | `DOZZLE_MODE=k8s`, `DOZZLE_NAMESPACE=svc-jblog,svc-sample`, `DOZZLE_ADDR`(루프백만 — N0에서 `127.0.0.1:8080`과 `[::1]:8080` 중 port-forward·healthcheck가 둘 다 되는 값 확정), `DOZZLE_NO_ANALYTICS=true`, `DOZZLE_RELEASE_CHECK_MODE=manual`, `DOZZLE_IMAGE_CHECK_MODE=off`, `DOZZLE_ENABLE_ACTIONS=false`, `DOZZLE_ENABLE_SHELL=false`, `DOZZLE_ENABLE_MCP=false`, `DOZZLE_DISABLE_AVATARS=true`, `DOZZLE_DISABLE_SETUP_WIZARD=true`, `DOZZLE_AUTH_PROVIDER=none` |
| probe | readiness·liveness 모두 exec `dozzle healthcheck`(루프백 주소, 주기·실패 횟수 명시). N0에서 동작 확인, 안 되면 계획 재검수 |
| RBAC (N0 확정, 2026-12-19) | 아래에 **최소 예외 2개 추가**: ① `ClusterRole dozzle-nodes` — `nodes` **list만**(Dozzle은 시작 때 클러스터 범위 nodes 목록이 없으면 종료. get·watch는 빼도 동작 확인. 노드 1대의 주소·라벨 등 메타데이터, `nodes/proxy`·`nodes/stats` 없음) ② `Role dozzle-ping`(namespace `default`) — `pods` **list만**(연결 확인용, 없으면 healthcheck 500. 로그 권한 없음. list는 파드 spec·status 전체를 돌려주므로 **서비스 밖 pods 조회의 유일한 예외**이고 `default`에 워크로드를 두지 않는 운영 조건 전제) |
| RBAC | SA `dozzle`. **서비스 namespace마다 Role + RoleBinding**(`tenants/<svc>/rbac-dozzle.yaml`): `pods`·`pods/log` get/list/watch, apps `deployments`·`replicasets`·`statefulsets` get/list/watch, batch `jobs`·`cronjobs` get/list/watch, `metrics.k8s.io` `pods` get/list(namespace 한정). 클러스터 범위는 위 `nodes` list 하나뿐. `pods/exec`·`delete`·`patch`·`secrets`·`nodes/proxy`·`nodes/stats`는 주지 않음 |
| NetworkPolicy | `dozzle` ns default-deny(ingress·egress) + egress DNS + API 서버 `10.43.0.1:443`·`192.168.64.2:6443`. 인터넷 없음 |
| 도구 | `bootstrap/logs-ui.sh [--kubeconfig <파일>]`: 기본 관리자 kubeconfig, 06-5 훈련 때는 훈련 kubeconfig(대상 확인 게이트: server 주소·노드 이름). `port-forward --address 127.0.0.1`, 포트 사용 중이면 중단, 종료 시 정리 |
| 새 서비스 | docs/06 §6-1에 `rbac-dozzle.yaml`·`DOZZLE_NAMESPACE` 추가 |

로그 범위: Dozzle은 Kubernetes 로그 API로 받을 수 있는 현재(·직전) 컨테이너 로그와 실시간 출력만 본다. 그 이전과 검색은 Loki.

## 4. 설계 — B. 배포 결과 메일

### 4-1. 배포 정의와 트리거 (기대 통수 계약)

**"서비스 배포" = 서비스 앱의 반영 작업이 성공했고, 그 작업에서 `<svc>-backend` 또는 `<svc>-frontend` Deployment가 `configured`·`created`된 경우.** 이미지 태그 변경·env 변경·롤백이 여기에 들고, 문서 push·다른 서비스 변경·같은 리비전 재동기화는 들지 않는다(Deployment `unchanged`).

| 트리거 | 조건(expr, N0에서 차트 렌더·`argocd admin notifications trigger run`으로 확인) | 중복 억제 `oncePer` |
|---|---|---|
| `on-svc-deployed` | `operationState.phase == 'Succeeded'` AND `sync.status == 'Synced'` AND `health.status == 'Healthy'` AND **`join(syncResult.revisions) == join(sync.revisions)`**(완료 작업의 리비전 = 현재 비교 리비전, 이전 작업의 Succeeded로 오판 방지) AND `any(syncResult.resources, kind == 'Deployment' AND name in [<svc>-backend, <svc>-frontend] AND message가 ' configured'/' created'로 끝남)`. **`<svc>` = `trimPrefix(spec.destination.namespace, 'svc-')`**(정확한 이름 비교) | `operationState.startedAt`(작업당 1회) |
| `on-sync-failed` | `operationState.phase in ['Error', 'Failed']` | `operationState.startedAt`(작업당 1회. **정정(N3)**: ArgoCD 3.6은 retry 설정이 없어도 apply 실패를 5회 재시도한 뒤 `Failed` → 메일 약 5분 지연. 재시도는 같은 작업이라 1통) |
| `on-health-degraded` | `health.status == 'Degraded'` | 현재 리비전 조합(같은 리비전에서 Degraded↔Healthy 진동은 1회만, 새 리비전에서 다시 Degraded면 새로 1회) |

| 경우 | 기대 메일 |
|---|---|
| 서비스 새 버전(태그) 반영 성공 | 성공 1통 |
| env만 바꾼 반영(infra-apps PR) | 성공 1통 |
| 롤백 PR | 성공 1통 |
| infra 문서 push(서비스 렌더 변화 없음) | 0통 |
| 다른 서비스의 infra-apps 변경 | 0통(이 서비스 Deployment `unchanged`) |
| 같은 리비전 수동 재동기화 | 0통 |
| 차트 변경으로 서비스 Deployment가 바뀜(관리자) | 성공 1통(의도된 반영이므로 수용) |
| migration hook 실패(P3009 등) | 실패 1통 |
| 반영 성공 뒤 파드 비정상(Degraded) | Degraded 1통 |
| **이미 Degraded인 동안** 공유 저장소에 무관한 커밋(리비전 조합이 바뀜) | 상태 이상 재알림 1통/커밋 — "아직 고장 상태" 재알림으로 **수용**(무관한 커밋 0통 계약은 Healthy 상태에 한정) |
| 성공 작업 직후, Healthy가 되기 전에 무관한 커밋으로 다음 작업이 시작됨 | 성공 메일을 놓칠 수 있음(다음 작업이 `unchanged`로 결과를 덮어씀) → **수용**. 배포 중에는 infra push를 피하고(운영 규칙), 놓친 경우는 ArgoCD 상태로 확인. N3에서 실제 동작 기록 |
| 알림 컨트롤러 재시작 | 0통(이력은 Application annotation `notified.notifications.argoproj.io`에 저장 — tenants 앱 selfHeal이 이 annotation을 지우지 않는지 N0·N3에서 확인, 지우면 `ignoreDifferences` 추가) |
| **알림 최초 활성화** | 활성화 시점에 조건을 만족하는 마지막 작업에 대해 앱당 최대 1통 가능(수용, 시험 때 기록) |
| 메일 발송 일시 실패 | 그 알림은 재전송되지 않을 수 있음(로그에 오류) → 수용, 관리자는 ArgoCD·Dozzle로 확인 |

플랫폼 앱(라벨 `notify.u-server/platform: "true"`를 `platform/apps/*.yaml`에 추가): `on-sync-failed`·`on-health-degraded`만. 서비스 앱(라벨 `notify.u-server/deploy: "true"`, `tenants/<svc>/application.yaml`): 세 트리거 모두. 전역 `subscriptions`의 `selector`로 두 라벨을 구분(selector는 Application `metadata.labels`에 적용). 발송량: 하루 수 통 수준, 발송 서비스 무료 한도(구축 시점 확인) 안.

### 4-2. 메일 내용 (허용 목록)

제목 `[u-server] <앱 이름> 배포 완료|반영 실패|상태 이상`. 본문은 **앱 이름, 결과 종류, 완료 작업의 리비전 앞 7자리(소스별, 단일 소스 앱도 오류 없게), 바뀐 Deployment 이름, 작업 시작·종료 시각**만. `operationState.message`·리소스 메시지 원문·로그·값은 넣지 않는다. 상세는 "관리자 맥에서 `k -n argocd get app <앱>` / Dozzle로 확인" 안내 문구.

**v0.5 HTML 카드(결정 54, 2026-12-25 적용).** `service.email`에 `html: true`, 세 템플릿 모두 HTML(색 띠 초록·빨강·노랑). 제목 `[u-server] ✅|❌|⚠️ <서비스> 배포 완료|반영 실패|상태 이상 · MM-DD HH:MM`(KST). 허용 목록에 더한 것:
- namespace 이름, 리소스 kind/이름(반영 실패 = status≠Synced 또는 hook Failed/Error, 상태 이상 = health Degraded/Missing), 훅 Job 이름·hookType·hookPhase
- 시각 KST·걸린 시간(상태 이상은 알림 시각)
- 리비전별 저장소 이름과 앞 7자리. **커밋 링크는 공개 저장소 `cheolho37773/infra`·`infra-apps` 정확 일치만**, 그 외는 링크 없이
- "서비스 열기" 버튼: `status.summary.externalURLs[0]`이 `^https?://[a-z0-9-]+[.]jsnspace[.]com/?$`일 때만 호스트를 뽑아 `https://<host>/`
- 서비스 로고: 템플릿 안 고정 표(`dict "svc-jblog" "https://jblog.jsnspace.com/apple-icon.png"`). Gmail은 SVG·data: 이미지를 막아 공개 PNG 주소를 불러옴(메일을 열 때 jblog로 요청이 감, 서비스가 내려가면 로고 자리만 빔)
- 동적 텍스트는 `html` 이스케이프, SHA는 `urlquery`. 텍스트 대체본 없음(수용)

버전 태그는 넣을 수 없음(`status.summary.images` 비어 있음) → infra-apps 커밋 링크 제목(`deploy(<svc>): vX.Y.Z`)으로 확인. **템플릿을 고칠 때 규칙**: 필드가 없어도 렌더 오류가 나지 않게 부모부터 `with`로 확인하고 목록은 `list`로 초기화한다(렌더 오류 = 메일 누락). 고친 뒤 ① `helm template`으로 바뀌는 것이 `argocd-notifications-cm`뿐인지 ② `quay.io/argoproj/argocd:v3.6.4` 이미지의 `argocd admin notifications template notify <템플릿> <앱> --config-map <렌더한 cm> --secret :empty`로 운영 앱(다중·단일·외부 helm 소스) 렌더 오류 0 ③ 적용 뒤 시험 발송(§9 2026-12-25 명령)으로 확인한다. 새 서비스에 로고를 넣으려면 그 서비스의 공개 PNG 주소를 표에 더한다.

### 4-3. 구성 위치와 비밀값

| 위치 | 내용 |
|---|---|
| `platform/argocd/values.yaml` | `notifications.enabled: true`, `secret.create: false`, `argocdUrl: ""`, 자원 requests 20m/64Mi·limits 128Mi, `notifiers`(`service.email.resend`: `smtp.resend.com:465`, `username: resend`, `password: $smtp-password`, `from: deploy-bot@jsnspace.com`(한글 표시 이름은 gomail 오류, N3), TLS 검증 유지), `templates`·`triggers`(§4-1·4-2), `subscriptions`(받는 주소 `deploy@jsnspace.com` — 별칭이라 공개 가능) |
| `platform/apps/argocd-notify.yaml` + `platform/argocd-notify/sealed-notifications.yaml` | SealedSecret `argocd/argocd-notifications-secret`(키 `smtp-password`). helm 밖 ArgoCD 앱으로 전달 |
| `~/.infra-secrets/argocd-notify.env` | `SMTP_PASSWORD` — 클립보드 → 스크립트 → 파일(09 방식) → strict 봉인. 끝나면 **복구 키트 갱신** |

### 4-4. 설치 순서와 새 VM(06-5)

- 정상 설치(N3): ① SealedSecret 앱 먼저 → Secret 생성 확인 ② 그다음 `helm upgrade`(notifications 켬).
- 새 VM 재구성(`04-argocd.sh`가 helm `--wait` 뒤 루트 앱 생성): 컨트롤러가 Secret 없이 먼저 뜨는 구간이 생김. N0에서 `helm template`·합성 설치로 ① Secret 없이도 Deployment가 Ready가 되는지(helm `--wait` 통과) ② Secret이 나중에 생기면 재시작 없이 반영되는지 확인. 게이트: SealedSecret CRD Established → sealed-secrets 컨트롤러 Ready → `argocd-notify` 앱 Synced·Secret 존재 → notifications 컨트롤러 Ready·로그 오류 없음. 안 되면 `04-argocd.sh`를 "처음엔 notifications 끔 → 게이트 뒤 `helm upgrade`"로 고친다.
- **06-5 훈련 중에는 알림을 끈다**(`helm … --set notifications.enabled=false`): 새 클러스터는 알림 이력이 없어 기존 상태로 메일이 다시 갈 수 있고, 훈련 중 반영 실패가 실제 알림처럼 보이기 때문. 06-5 R10에서 Secret 복호화만 확인하고, 되돌린 기존 VM에서는 알림이 그대로 동작하는지 확인.

## 5. 절차

### N0. 사전 확인 (읽기·로컬 시험만)
1. Dozzle(로컬 kind 등 시험 클러스터 또는 운영 클러스터의 임시 namespace — 후자는 Codex 재확인 후): namespace 한정 Role만으로 동작하는지, `nodes` 필요 여부, 루프백 바인드 주소(`127.0.0.1`/`[::1]`)에서 port-forward·`dozzle healthcheck` 동작, 브라우저 외부 요청 여부.
2. ArgoCD 차트 10.20.6 `helm template`: notifications Deployment·cm 렌더, `secret.create: false`일 때 Secret 참조 방식, 트리거 expr 문법(`any`, 문자열 함수), 전역 subscriptions selector, 다중·단일 소스 템플릿. 가능하면 `argocd admin notifications trigger run`으로 현재 Application 상태에 조건 평가.
3. Resend SMTP 값·무료 한도, Cloudflare Email Routing이 기존 DNS(터널 CNAME 등)와 충돌 없는지.
4. 결과로 §3·§4 값을 확정, 바뀌면 Codex 재검수.

### N1. Dozzle 적용
1. 커밋: `platform/apps/dozzle.yaml`, `platform/dozzle/*`, `tenants/{jblog,sample}/rbac-dozzle.yaml`. 렌더·서버 dry-run.
2. 확인: Synced/Healthy, probe 정상, `bootstrap/logs-ui.sh` 접속 → 두 서비스 파드·실시간 로그(backend 요청 1회로 새 줄).
3. 권한 시험: `k auth can-i --as=system:serviceaccount:dozzle:dozzle` — 서비스 ns pods/log yes, `backup`·`argocd`·`kube-system` pods·pods/log·metrics no, `pods/exec`·`delete pods`·`get secrets`(모든 ns) no. 서비스 ns 밖 목록을 UI가 보여 주지 않음.
4. 네트워크 시험(새 연결): Dozzle 파드 → 인터넷 443 막힘(같은 시각 다른 허용 파드의 443 성공을 양성 대조군으로, DNS 해석 성공과 TCP 차단을 구분), 다른 ns 시험 파드(egress 허용된 대조 대상에 먼저 성공) → Dozzle 파드 IP:8080 실패.
5. 브라우저 Network 탭: 외부 도메인 요청 0.

### N2. 배포 메일 — 외부 준비 (사용자)
1. Cloudflare Email Routing 켜기 → 개인 주소 목적지 등록·인증 → `deploy@jsnspace.com` 규칙.
2. Resend 가입 → 도메인 jsnspace.com → 안내 DNS 레코드를 Cloudflare DNS에 → 인증 → 도메인 한정 발송 전용 API 키.
3. `bootstrap/notify-secret.sh clip SMTP_PASSWORD` → `seal`(09 방식, 새 도구는 Codex 검수·합성 시험).

### N3. 배포 메일 — 적용과 시험
1. 커밋 ①: `platform/apps/argocd-notify.yaml` + SealedSecret → Secret 생성(키 이름만 확인).
2. 실행 직전 `helm -n argocd history argocd`로 현재 revision 기록 → 커밋 ②: values(notifications) + 서비스·플랫폼 Application 라벨 → (관리자) `KUBECONFIG=~/.kube/u-server.yaml helm upgrade argocd argo/argo-cd --version 10.20.6 -n argocd -f platform/argocd/values.yaml --wait` → 컨트롤러 Ready, 로그 오류 없음. 최초 활성화 메일 수 기록.
3. 전송 경로: 컨트롤러 파드 안 `argocd admin notifications template notify <템플릿> svc-sample --recipient <N0에서 확인한 표기>` → 수신.
4. **트리거 시험**(§4-1 표): ① sample 이미지 롤백 PR(`change/sample/…` 브랜치, 기존 이미지 v0.5.0 ↔ v0.6.0) → 성공 1통, 되돌리기 → 1통 ② infra 문서 push → 0통 ③ 같은 리비전 수동 sync → 0통 ④ 알림 컨트롤러 재시작 → 0통 ④-2 배포 직후(Healthy 전) infra 문서 push → 성공 메일 수신 여부 기록(놓쳐도 수용 범위) ④-3 Degraded 유지 중 infra 문서 push → 재알림 1통 ⑤ 반영 실패: 라벨을 단 임시 Application(격리된 시험 ns, `CreateNamespace` 없이 없는 ns에 리소스 → apply 실패로 작업 `Failed`) → 실패 1통, 비교 오류(없는 경로)는 별도로 0통 확인 ⑥ Degraded: 임시 앱에 `progressDeadlineSeconds` 짧은 Deployment + 없는 이미지 → Degraded 1통 ⑦ 플랫폼 앱(단일 소스)도 템플릿 오류 없이 렌더(⑤를 플랫폼 라벨로) ⑧ 메일 본문이 허용 목록 필드만인지 사용자 확인. 임시 앱·ns 삭제.
5. `git grep -n '<개인 메일 도메인 일부>'` 0건(사용자가 검색어 제공, Claude는 개인 주소를 알지 못함), gitleaks.
6. 복구 키트 갱신: 사용자 `write` → Drive → 종이 비밀번호 `verify`.

### N4. 마무리
문서: docs/01 §8(dozzle SA)·§10(dozzle NetworkPolicy)·§13·§13-1(Dozzle·배포 알림)·§20(편차)·§20-3(argocd egress 제한 시 SMTP 465 허용), docs/06 §6-1(rbac-dozzle·라벨·`DOZZLE_NAMESPACE`), 06-5(훈련 중 알림 끔, Dozzle 도구 `--kubeconfig`), docs/README 결정 47·48, CLAUDE.md(사용법 한 줄, 키트 갱신 대상에 argocd-notify.env). 새 최상위 폴더 없음 → 에이전트 deny 목록 변경 없음.

## 6. 중단 규칙과 되돌리기

| 상황 | 조치 |
|---|---|
| Dozzle이 namespace 한정 권한으로 동작 안 함 | **구축 중단** → 설계 재검토·Codex 재검수(ClusterRole로 넓히지 않음) |
| Dozzle 문제 | 앱 제거: 06-4 §5 방식(autosync 중지 → `platform/apps/dozzle.yaml` 삭제 커밋 → 앱·ns 수동 삭제 → 루트 복원), `tenants/*/rbac-dozzle.yaml` 삭제 |
| 알림 폭주·오작동 | `helm upgrade … --set notifications.enabled=false` 즉시 → 원인 수정 → 재시험 |
| helm upgrade 실패 | N3-2에서 기록한 revision으로 `helm rollback` → ArgoCD 앱 전부 Synced 확인 |

## 7. 위험과 수용

| 위험 | 대응 |
|---|---|
| 로그에 실사용자 개인정보(P6 이후) | 관리자 port-forward만, 권한 namespace 한정, 외부 통신 차단, Dozzle은 로그를 저장하지 않음 |
| Dozzle 취약점 | 루프백 바인드 + ingress 차단 + 읽기 전용 namespace 권한, digest 고정·정기 갱신 |
| 메일이 외부 서비스(Resend·Cloudflare)를 거침 | 허용 목록 필드만(§4-2) |
| 발송 키 유출 | 도메인 한정 발송 전용, 폐기·재봉인 |
| 알림 누락(발송 실패 무재전송, 맥 잠자기) | 수용. ArgoCD 상태·Dozzle이 기준 |
| argocd egress 제한(§20-3) 때 메일 끊김 | 그 계획에 SMTP 465 허용 포함(§20-3에 기록) |

## 8. Codex 검수 요청 항목
1. 1차 필수 7·권장 반영(§10)의 충분성.
2. §4-1 배포 정의(Deployment `configured`)와 기대 통수 계약이 다중 소스·공유 main에서 성립하는지.
3. N0에서 확인할 것들이 빠짐없는지(특히 Dozzle namespace 한정 동작, notifications Secret 부재 구간).

## 9. 진행 기록
- 2026-12-19 **구축 지시 → N0**(로컬 시험 클러스터: 맥 docker k3s v1.37.3 = 운영 버전, metrics-server 포함): Dozzle v11.6.3 ① namespace 한정 Role만으로는 시작 실패(`nodes is forbidden … at the cluster scope`, fatal) → `nodes` ClusterRole, **list만으로 충분**(get·watch 제거 후 Ready·목록 정상) ② 연결 확인이 `default` ns 파드 목록을 조회(없으면 healthcheck 500) → `default` pods list Role ③ Ready·재시작 0, `port-forward --address 127.0.0.1` → 파드 `127.0.0.1:8080` HTTP 200, healthcheck는 `DOZZLE_ADDR`를 따라 `127.0.0.1` 사용(루프백 `127.0.0.1:8080` 확정), 보이는 컨테이너 = `svc-jblog`·`svc-sample`만(대조 `backup` 안 보임) ④ SA 권한: 서비스 ns pods·log yes / backup·kube-system pods, default 로그, secrets, exec, delete, patch, nodes proxy·stats no / default pods list·nodes list yes. 실시간 로그 화면은 운영 적용 후 브라우저 확인(N1-2). ArgoCD 차트 10.20.6: notifications 컨트롤러는 Secret을 마운트하지 않고 `--secret-name`으로 API 조회(Secret 없어도 기동), 차트 NetworkPolicy 없음. 트리거: 운영 Application(다중·단일 소스)에 문법 오류 없이 평가(현재 모두 false = 최근 배포 없음), 시험 클러스터에 운영 svc-jblog 상태를 고친 8가지 경우 → 배포됨만 deployed true, 그대로·log-proxy만·다른 `*-backend`(`cache-backend`)·리비전 불일치·Progressing은 false, Failed만 sync-failed, Degraded만 degraded. 알림 서비스 이름 `service.email`(수신자 `email:deploy@jsnspace.com`), Resend SMTP `smtp.resend.com:465`·사용자 `resend`·비밀번호 = API 키. 도구 `bootstrap/logs-ui.sh`·`notify-secret.sh` 가짜 값 시험 통과(에이전트 kubeconfig 거부, 형식·중복 거부, 클립보드 비움, 봉인 결과 평문 없음, `bash -x` 1줄). Codex 구현 1차 반려(필수 3: default pods list 설명·예외 명시, nodes get/watch 근거, 배포 판정 이름 범위) → 반영.
- 2026-12-19: 사용자 요청·검토(가능) → 추천안 확정(결정 47·48) → v0.1 → Codex 1차 반려(필수 7) → v0.2 → 2차 반려(필수 1) → v0.3 → 3차 승인. 확인: `status.summary.images` 비어 있음(이미지 기반 판정 불가) → `syncResult.resources` Deployment `configured`로 배포 판정, `dozzle healthcheck`는 `localhost` 사용(루프백 주소 N0 확정).
- 2026-12-25 **메일 양식 개선(결정 54)**: 사용자 요청("배포 완료 메일이 성의 없다") → HTML 카드 초안 → Codex 1차 반려(필수 4: 필드 누락 시 렌더 오류, 트리거가 보장하지 않는 문구, 링크·URL 경계와 이스케이프, 실제 수신·되돌리기 게이트) → 다시 작성, 로컬 docker k3s(v1.37.3)에 Application CRD + 가짜 앱 10개(syncResult 없음, operation={}, 리비전이 소스보다 짧음, resources·message·health 없음, 비공개 저장소, 이상한 URL)로 렌더 오류 0(CRD가 `operation`·`sync.status`·`syncResult.revision`을 필수로 강제해 그보다 빈 상태는 만들 수 없음) → 2차 반려(필수 1: 되돌리기 명령 kubeconfig 명시) → 3차 승인 → 사용자 요청으로 jblog 로고 추가 → 4차 승인 → 사용자 지시. 적용: 직전 helm rev 6(서버 매니페스트 = git HEAD 렌더 확인) → 커밋 `e2b1cf4` → `helm upgrade … -f platform/argocd/values.yaml --wait` = **rev 7**, 바뀐 것은 cm뿐(파드 재시작 0), 앱 전부 Synced/Healthy, 알림 컨트롤러 warning·error 0. 시험 발송(트리거·알림 이력과 무관): `k -n argocd exec deploy/argocd-notifications-controller -- argocd admin notifications template notify <svc-deployed|sync-failed|health-degraded> svc-jblog --recipient email:deploy@jsnspace.com` 3통 + `sync-failed backup` 1통, 모두 rc 0. 되돌리기: `KUBECONFIG=~/.kube/u-server.yaml helm rollback argocd 6 -n argocd --wait`(html 설정과 세 본문이 함께 복원). **사용자 수신 확인 통과**(4통, 제목·카드·로고·링크). 남은 확인: 다음 실제 배포의 자동 메일.

## 10-2. Codex 2차 반영표 (반려 → v0.3)

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | Degraded `oncePer`(리비전 조합)가 공유 main 무관한 커밋 0통 계약과 충돌 | 재알림으로 명시 수용, 기대 통수 표 행 추가, 완료 기준 ⑧을 Healthy 상태로 한정, N3-4 ④-3 시험 |
| 권장 | — | 성공 직후 Healthy 전 무관한 커밋으로 성공 메일 누락 가능 | 수용 행 추가(배포 중 infra push 피하기), N3-4 ④-2 시험·기록 |

## 10. Codex 1차 반영표 (반려 → v0.2)

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | 실패 시 ClusterRole 대체안은 namespace 경계 위반, metrics ClusterRole도 넓음 | 권한은 서비스 ns Role만(metrics 포함), ClusterRole 없음, 안 되면 중단·재검수, API 직접 거부 시험(N1-3) |
| 2 | 필수 | 성공 조건·`oncePer` 미확정, 이전 Succeeded 오판, 공유 main의 무관한 커밋 | 배포 = backend·frontend Deployment `configured`(§4-1), 작업 리비전 = 현재 리비전 조건, `oncePer` 작업 시작 시각, 기대 통수 표 |
| 3 | 필수 | 플랫폼 구독 selector 미정, 실패·Degraded 억제 기준 | 플랫폼·서비스 라벨 분리, 트리거별 `oncePer`, 최초 활성화·발송 실패 정책 |
| 4 | 필수 | 작업 메시지를 외부 메일로, 이미지 태그 출처 불명 | 허용 목록 필드만(§4-2), 메시지·로그 제외, 이미지 태그 대신 바뀐 Deployment 이름 |
| 5 | 필수 | 새 VM에서 Secret 부재 구간·CRD 순서 | §4-4 게이트·N0 합성 확인, 안 되면 04 수정, 06-5 훈련 중 알림 끔 |
| 6 | 필수 | 없는 경로는 Sync 실패가 아님, 중복·복구 시험 부족 | N3-4 ①~⑧(apply 실패 주입·비교 오류 구분·무관한 커밋·재동기화·재시작·Degraded·단일 소스) |
| 7 | 필수 | 키트 갱신·06-5 충돌·도구 kubeconfig | 완료 기준 ⑪·N3-6, §4-4 훈련 중 알림 끔, `logs-ui.sh --kubeconfig` + 대상 게이트 |
| 권장 | — | port-forward `--address`, 양성 대조군, 브라우저 외부 요청, probe, 로그 범위 문구, helm revision 기록, TLS | §3 도구·N1-4·N1-5·probe 확정·§3 로그 범위·N3-2·§4-3 |
- 2026-12-19 **N1 완료(Dozzle)**: 커밋 `5636623`(10:26) → `dozzle` 앱 Synced/Healthy, 파드 Ready·재시작 0, 서비스 ns `dozzle-read` Role·RoleBinding, 플랫폼 앱 11+2개 `notify.u-server/platform`·서비스 앱 2개 `notify.u-server/deploy` 라벨(루트 앱 `platform`은 git 밖 `kubectl apply` 관리라 라벨 없음 → 루트 앱 자체 실패는 알림 대상 밖, 수용). 운영 `default` ns 워크로드 0(예외 ② 전제). 권한(운영 `auth can-i`): 서비스 ns 로그 yes / backup·argocd·kube-system pods, default 로그, secrets, exec, delete, patch, nodes get·watch·proxy no / nodes list·default pods list yes. Dozzle 로그: kubelet `10250` 통계 직접 조회가 NetworkPolicy에 막혀 경고 1건(권한·통신 모두 없음, 의도대로). 네트워크 8/8: Dozzle 라벨 파드 → API 서버 두 경로 열림(양성 대조), 인터넷 443(도메인·IP)·kubelet 10250·서비스 postgres 막힘, DNS 해석은 됨 / backup 파드 → postgres 열림(양성 대조), Dozzle 파드 IP:8080 막힘. 사용자 확인: `bootstrap/logs-ui.sh`로 화면·로그 확인, 브라우저 Network 탭 외부 요청 없음.
- 2026-12-19 **N2·N3 ①②③**: 사용자 Cloudflare Email Routing(`deploy@` → 개인 주소)·Resend 가입·도메인 인증·Sending access 키(jsnspace.com 한정) → `notify-secret.sh clip`·`seal`. 커밋 `deb595a` → `argocd-notify` 앱 Synced/Healthy, Secret 키 `smtp-password` 1개. helm revision 3 기록 → 배포값 = 파일(주석 차이만) 확인, `helm template` 비교 = 기존 리소스 변경 0·알림 리소스만 추가 → 커밋 `2886b0f` → `helm upgrade`(rev 4), 컨트롤러 Ready·오류 0, 최초 활성화 메일 **0통**. 시험 발송 실패: `from`의 한글 표시 이름(`u-server 배포 <…>`)을 gomail이 통째로 인코딩해 `invalid address` → **표시 이름 없이 `deploy-bot@jsnspace.com`**(커밋 `da8fd47`, rev 5) → 수신(받은편지함, 본문·한글 정상, 사용자 확인). argocd ns는 Ingress만 제한·쿼터 없음 → SMTP 465 나감.
- 2026-12-19 **N3-4 ① 이미지 롤백 PR**: infra-apps #20(v0.5.0 → v0.6.0) — 반영 직후 **수동 refresh 표시를 붙였더니** 같은 순간 `tenants`가 svc-sample Application을 다시 적용, 첫 작업(`sample-frontend configured`, Succeeded) 끝나자마자 이전 비교 결과로 **자동 부분 동기화**(frontend·migrate Job만)가 이어져 결과가 `unchanged`로 덮임 → 성공 메일 **0통(누락)**. #21(되돌리기 v0.5.0)은 refresh 없이 자연 반영(약 3분) → 부분 동기화 없음, **성공 1통**, 다음 평가 2회는 `already sent`(중복 없음). 교훈: **배포·시험 중 서비스 앱에 수동 refresh·infra push 금지**(§4-1 "성공 직후 다음 작업" 수용 행과 같은 원인). 30시간 로그에서 서비스 앱 부분 동기화는 이 1건뿐.
- 2026-12-19 **N3-4 ②③④**: ② infra 문서 push(`3a8c71b`) → 두 서비스 새 리비전 비교 Synced, 작업 없음, **0통** ③ svc-sample 같은 리비전 수동 sync(`operation` patch) → Deployment 전부 `unchanged`, **0통** ④ #22(v0.6.0) 자연 반영 → 성공 1통, Healthy 상태(조건 참)에서 알림 컨트롤러 재시작 → `already sent` 2회, **0통**, 오류 0. `notified` annotation은 tenants selfHeal 뒤에도 유지(ignoreDifferences 불필요).
- 2026-12-19 **N3-4 ④-2·⑤~⑦**: ④-2 #23(v0.5.0) 반영 작업 시작 감지 2초 뒤 infra 문서 push(`4fba35f`) → 성공 **1통**(infra 변경은 다음 폴링에 감지, 렌더 변화 없어 작업 없음 → 결과 안 덮임. 덮이는 경우는 ①처럼 같은 순간 다른 작업이 겹칠 때). ⑤~⑦은 infra 임시 브랜치 `notify-test`(main 무관, 끝나고 삭제) + 라벨 단 임시 Application 4개: ⑤ 없는 ns에 ConfigMap(서비스 라벨) → apply 실패 — **ArgoCD 3.6은 retry 설정이 없어도 자동 동기화를 5회 재시도**(약 5분, 그동안 `Running`) 뒤 `Failed` → 실패 **1통**(§4-1 "retry 없음" 정정: 실패 메일은 약 5분 늦게 옴), 없는 경로 → ComparisonError·작업 없음 **0통** ⑥ 없는 이미지 + `progressDeadlineSeconds: 30` → Degraded **1통** ④-3 Degraded 유지 중 시험 브랜치에 무관한 커밋 → 재알림 **1통** ⑦ ⑤를 플랫폼 라벨로 → 실패 **1통**(단일 소스 템플릿 정상). 정리 때 실패 앱이 새 커밋으로 재시도 중(`Running`)이라 finalizer 삭제가 멈춤 → `operationState.phase: Terminating` patch로 종료·삭제(종료가 `Failed`로 끝나 실패 1통 추가 발송, 시험 부산물). 임시 앱·ns·브랜치 삭제, 전체 앱 Synced/Healthy.
- 2026-12-19 **트리거 nil 보호**: 새 앱 생성 직후 몇 초간 `status`가 없어 평가 오류 로그(`cannot fetch operationState from <nil>`) → 세 트리거에 `app.status != nil`(Degraded는 `health != nil`도) 추가(커밋 `1eeac5e`, helm rev 6). 알림 컨트롤러는 ConfigMap을 재시작 없이 다시 읽음. 확인: 새 임시 앱 생성 → 평가 15회 오류 0·발송 0.
- 2026-12-19 **N3-6 복구 키트**: 기존 이미지 비밀번호 입력이 계속 실패 → 사용자 결정으로 **비밀번호 교체(B: 기존 이미지 보관 → `write`로 새 AES-256 이미지 생성)** → Drive 교체 → 종이 비밀번호 `verify` 통과(`argocd-notify.env` 포함). 옛 이미지·옛 종이는 통과 뒤 폐기.
- 2026-12-19 **N4 문서**: docs/01 v4.3(§8-4·§10·§13·§13-1·§15·§20-1·편차 #36~#39·§20-3), docs/06 §6-1 7번(새 서비스 Dozzle·알림 연결), 06-5 R6-2 `NOTIFY=off`·`logs-ui.sh --kubeconfig`·R11-5 알림 확인, `bootstrap/04-argocd.sh` `NOTIFY=off` 옵션, README·CLAUDE.md. 새 최상위 폴더 `platform/argocd-notify`는 `platform/` 아래라 에이전트 deny 목록 변경 없음. N3-5: 사용자가 개인 주소 일부로 `git grep`(1_infra·infra-apps) → 0건(검색어는 Claude에게 알리지 않음). **07 전체 완료.**
- 2026-12-19 **N3-4 ⑧**: 사용자가 시험 메일 이후 8통(배포 완료 3·상태 이상 2·반영 실패 3) 수신 확인, 본문은 허용 목록 필드만(오류 원문 없음).
