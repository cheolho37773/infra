# 08. 관리 화면(ArgoCD·Dozzle) 상시 접속 계획 (v0.4, 2026-12-26) — Codex 1차 반려(필수 9) → 2차 반려(필수 7) → **3차 조건부 승인**(필수 2) → v0.4 조건 반영(§11-2). **결정 56**(2026-12-26 사용자: A안, F2~F6 추천안) · **구축 지시**(2026-12-26) → **적용 완료**(S0~S6, §9) · 결정 57(T9·T11)

근거: docs/00 §2-3·§3(Tailscale 경계)·§4(Cloudflare Access 원칙), docs/01 §8·§10, docs/05 §0·§4-2·§8(cloudflared 도달 범위), docs/06-5(전체 복구), docs/07 §3(Dozzle, 결정 47 E1), CLAUDE.md "서버와 클러스터 접근"·"비밀값", 결정 11(에이전트가 관리자 맥 같은 OS 계정에서 격리 없이 실행).
사용자 요청(2026-12-26): ArgoCD·Dozzle은 지금 관리자 맥에서 port-forward를 띄워야 화면을 볼 수 있다. **운영 서버에 상시 띄워서** 보고 싶다. **나만 접근 가능**해야 한다.

관리자 명령은 `kubectl --kubeconfig ~/.kube/u-server.yaml`(아래 `k`).

## 0. 목적·범위·보장 범위

| 포함 | 제외 |
|---|---|
| ArgoCD·Dozzle 화면을 port-forward 없이 **관리자 기기 브라우저에서 주소로 바로** 연다 | 인터넷 공개, Tailscale Funnel, 에이전트의 화면 사용 |
| 접근 = **관리자 Tailscale 계정의 기기**(네트워크) **+ 화면 로그인**(앱) 두 겹 | Loki·Headlamp 화면, ArgoCD SSO(Dex) |
| port-forward 도구(`bootstrap/logs-ui.sh`, ArgoCD port-forward)는 **예비 경로로 유지** | 에이전트를 별도 OS 계정·VM으로 격리(결정 11 재검토는 별도) |

**"나만"의 정확한 뜻 (보장하는 것 / 못 하는 것)**

| 누가 | 결과 | 경계 |
|---|---|---|
| 인터넷의 누구나 | **닿지 않음** | 공개 주소 없음(DNS·터널 route·Funnel 없음) |
| 관리자 계정이 아닌 tailnet 기기·사용자·태그 | **닿지 않음** | Tailscale ACL(grants + `tests`) |
| argocd·dozzle namespace **밖**의 파드(서비스·플랫폼 파드) | **닿지 않음** | NetworkPolicy(기존 argocd `same-namespace-only`, dozzle `default-deny`) |
| argocd namespace **안**의 ArgoCD 구성요소 | 닿음(지금과 같음) | ArgoCD 자신이므로 신뢰 영역 |
| u-server 노드의 프로세스(tailscaled·kubelet·k3s 등) | 닿음 | **노드는 신뢰 영역**. 같은 노드 출발 통신은 NetworkPolicy로 확실히 제한된다고 보장하지 않음(쿠버네티스 규약). 노드 출발 허용 정책은 "의도 기록"이지 접근 통제가 아님. hostNetwork 파드 없음 유지 |
| 관리자 계정으로 로그인한 **모든** 기기(맥·휴대폰) | 닿음 → 화면 로그인 필요 | ACL은 사용자 계정 단위(F2) |
| **같은 맥·같은 OS 계정에서 도는 서비스 에이전트** | **주소에는 닿음** → 화면 로그인이 유일한 경계, **강한 격리는 제공하지 않음** | 같은 OS 계정이므로 파일 권한 600·브라우저 프로필·클립보드·도구 deny는 모두 실수 방지일 뿐(결정 11). **이 위험은 사용자 수용이 필요(F6)** |

**완료 기준**
1. 관리자 맥에서 ArgoCD·Dozzle 주소가 port-forward 없이 열리고 실시간 갱신(ArgoCD 상태 스트림, Dozzle 로그 스트림)이 유지된다.
2. 위 표의 "닿지 않음" 세 줄이 §6 시험(양성 대조군 포함)으로 확인된다.
3. 두 화면 모두 쿠키 없이 목록·로그·스트림 API가 거부된다(Dozzle은 지금 인증 없음 → 비밀번호 추가).
4. VM 재부팅·**서버 맥 재부팅 → VM 자동 기동** 후 자동 복구, 새 VM 복구 절차(06-5)에 단계가 들어간다.
5. 공개 저장소에 개인 메일·tailnet 이름·비밀값·해시 없음(`git grep` + gitleaks). 비밀값 누출 검사는 사용자 실행 스크립트가 개수만 출력.

## 1. 현재 상태 (2026-12-26 확인)

| 항목 | 상태 |
|---|---|
| tailnet 기기 | 관리자 맥(사용자 기기) + `u-server`(`tag:server`) 2대. 사용자 1명. ACL: 관리자 → `u-server` `tcp:22`·`tcp:6443`만(docs/00 §3) — **전체 ACL 원문은 S0에서 사용자가 확인**(넓은 허용·공유 기기·태그 소유자·funnel 속성) |
| `u-server` Tailscale | 1.104.7, serve 설정 없음. 도움말 예시는 같은 서버 안 주소(`localhost`)뿐 → **클러스터 주소로 프록시가 되는지는 S0에서 실측** |
| k3s | v1.37.3. 서비스 대역 `10.43.0.0/16`, 노드 cni0 `10.42.0.1`, 노드 IP `192.168.64.2`. 고정 ClusterIP는 대역 **아래쪽 256개(`10.43.0.1~10.43.1.0`)가 고정 할당 우선 구간**(자동 할당은 위쪽부터, 위쪽이 다 차야 아래쪽 사용) |
| ArgoCD | helm 직접 설치(`bootstrap/04-argocd.sh` = helm upgrade + `projects.yaml`·`root-app.yaml` 재적용), v3.6.4, `server.insecure: true`, Service `argocd-server` ClusterIP 자동 할당, admin 로컬 계정, Dex 없음, `exec.enabled: false`. argocd ns NetworkPolicy = 같은 namespace에서만 들어옴(모든 파드·포트) |
| Dozzle | v11.6.3, `DOZZLE_ADDR=127.0.0.1:8080`, `DOZZLE_AUTH_PROVIDER=none`, Service 없음, dozzle ns default-deny. 자식 앱 `dozzle` prune·selfHeal |
| 루트 앱 `platform` | `prune: false` → `platform/apps/*.yaml`을 지워도 자식 Application은 **자동 삭제되지 않음** |
| hostNetwork 파드 | 없음 |

## 2. 사용자 결정 (2026-12-26 확정 → 결정 56: F1 = A안, F2~F6 추천안 그대로)

| # | 질문 | 추천 | 다른 안 | 이유 |
|---|---|---|---|---|
| F1 | 접속 경로 | **A. Tailscale `serve`**(tailnet 안에서만 닿는 주소) | B. Cloudflare Tunnel + Access(`argocd.jsnspace.com` 등, 메일 인증 후 어디서나) | A는 인터넷에 주소가 없고 "관리 = Tailscale, 공개 = Cloudflare" 경계(docs/00·05)와 cloudflared가 NGINX만 닿는 제한(05 §4-2·§8)을 그대로 둠. B는 Tailscale 없는 기기에서도 되지만 로그인 화면이 인터넷 경로에 생기고 Access 설정·Cloudflare 계정이 첫 경계가 됨(앱 로그인은 남음, §7-1) |
| F2 | 접속 기기 | **관리자 계정으로 Tailscale에 로그인한 기기 전부**(맥 + 원하면 휴대폰) | 맥만(기기 태그로 제한 — 맥에 태그를 달면 사용자 기기가 아니게 되어 기존 22·6443 규칙도 다시 써야 함) | 사용자 1명 tailnet이라 계정 단위가 단순. 휴대폰 추가 = 앱 로그인. 분실 시 콘솔에서 그 기기 삭제 |
| F3 | 주소 형식 | **HTTPS**(`https://u-server.<tailnet>.ts.net`, Tailscale 자동 인증서) | HTTP(`http://100.83.162.35:…`) | 브라우저 경고·쿠키 문제 없음. 대가: **서버 전체 주소(`u-server.<tailnet>.ts.net`)가 공개 인증서 투명성 로그에 남음** — 이름만 보이고 접속은 ACL로 막힘 |
| F4 | ArgoCD 계정 | **평소 보기용 `viewer`(읽기 전용) 추가**, admin은 수동 Sync·복구 때만 | admin 하나 | 지금은 "관리자 kubeconfig + 비밀번호"가 필요했지만 상시 화면은 비밀번호만으로 sync·삭제 가능. 단 readonly는 **모든 앱·리소스 조회**(최소 권한은 아님) |
| F5 | Dozzle 로그인 | **필수: simple 인증(사용자 1명, bcrypt)** | — | F6 때문에 필수 |
| F6 | 같은 맥 에이전트 위험 | **수용**(결정 11 연장): 에이전트는 주소에 닿지만 비밀번호를 모르는 한 화면을 못 봄. 에이전트가 같은 OS 계정 권한으로 비밀 파일·클립보드·브라우저 세션에 닿는 경우는 막지 못함 | 에이전트를 별도 OS 계정·VM으로 격리(별도 계획) | 지금도 같은 계정이라 `~/.kube/u-server.yaml`(관리자 kubeconfig)에 대해 같은 위험을 수용 중. 이번 변경으로 새로 생기는 위험은 "주소에 닿음" 하나이고 경계는 비밀번호 |

**확정(결정 56)**: 사용자가 A안을 고르고("A안으로 진행", B안은 기록만), F2~F6은 추천안 그대로 선택. F6 위험 수용을 명시적으로 확인함. docs/07 E1(결정 47 "port-forward만")은 구축 후 변경으로 표시한다.

## 3. 설계 (A안)

```mermaid
flowchart LR
    ME["관리자 계정 기기<br/>(맥·휴대폰)"] -->|"WireGuard<br/>ACL: tcp 443·8443"| TS["u-server tailscaled<br/>serve (HTTPS 종료)"]
    TS -->|"http 10.43.0.200:80"| SA["Service argocd-ui<br/>(고정 ClusterIP)"] --> AS["argocd-server :8080<br/>로그인"]
    TS -->|"http 10.43.0.201:80"| SD["Service dozzle-ui<br/>(고정 ClusterIP)"] --> DZ["dozzle :8080<br/>로그인"]
    X["argocd·dozzle ns 밖 파드"] -.->|"NetworkPolicy 차단"| AS & DZ
    NET["인터넷·다른 tailnet 기기"] -.->|"주소 없음·ACL 거부"| TS
```

### 3-1. Tailscale (사용자가 관리 콘솔·서버에서. 개인 메일·tailnet 이름은 git에 쓰지 않음)

| 위치 | 설정 |
|---|---|
| 관리 콘솔 → DNS | MagicDNS 켬, **HTTPS Certificates 켬**(F3) |
| 관리 콘솔 → 설정 | 계정 2FA 확인(로그인 제공자), **Device approval 켬**(새 기기는 승인 후 접속) 검토 |
| 관리 콘솔 → Access controls | grant 추가: src = 관리자 사용자(기존 22·6443과 같은 src), dst = `tag:server`, ip = `tcp:443`,`tcp:8443`. **확인**: 넓은 허용(`*`, `autogroup:member` 전체 포트 등) 없음, 공유(Share) 기기 없음, `tagOwners`의 `tag:server` 소유자 = 관리자만, `nodeAttrs`에 `funnel` 없음(와일드카드 대상 포함). **`tests`**: accept 관리자 → `tag:server:443`,`:8443`,`:22`,`:6443` / deny 관리자 → `tag:server:80`,`:8080`, `tag:server` → 관리자 기기 `:22`·`:443`, **가상 다른 사용자(`other@example.com`)·다른 태그(`tag:test`) → `tag:server:443`,`:8443`** (콘솔이 저장 시 검사, 실패하면 저장 안 됨) |
| `u-server`(사용자 sudo) | `bootstrap/13-admin-ui-serve.sh apply`: `tailscale serve --bg --https=443 http://10.43.0.200:80` / `--https=8443 http://10.43.0.201:80` → `tailscale serve status --json`을 jq로 검사해 **`AllowFunnel`이 하나도 true가 아님**, 웹 핸들러가 정확히 두 개이고 **각각 포트·HTTPS·경로 `/`·대상(`http://10.43.0.200:80`, `http://10.43.0.201:80`)이 기대값과 같음**을 판정·출력(다르면 실패 종료). `check`(판정만), `reset`(긴급 차단 + 핸들러 0개 판정) |

- **구현(S2)**: 정책 원본은 `bootstrap/tailscale-policy.hujson`(git, 콘솔 JSON editor에 붙여 넣음). 새 grant의 src는 `autogroup:admin`(기존 22·6443의 `autogroup:member`보다 좁힘 — 나중에 다른 사용자를 초대해도 관리 화면은 관리자만). `tests`는 메일 주소를 git에 쓰지 않도록 **태그만** 사용: 전용 태그 `tag:test`(어떤 기기에도 붙이지 않음) → `tag:server` 22·443·6443·8443 거부, `tag:server` → `tag:test` 거부. 관리자 → 443·8443 허용은 T1 실측으로 확인.
- ufw는 tailnet 트래픽을 막지 못함(`ts-input`, docs/00 §2-3) → 경계는 ACL. serve는 tailscaled 사용자 공간에서 처리되어 `ss`로 다 보이지 않을 수 있으므로 **LAN·외부에서 실제 연결 시험**(T4)으로 판정.
- serve 설정은 tailscaled 상태에 남아 재부팅 후 유지(T9로 확인). git 밖이므로 스크립트로 재현하고 06-5 복구 순서에 넣음(§3-5).

### 3-2. 클러스터 (git, 새 플랫폼 앱 `admin-ui`)

| 위치 | 내용 |
|---|---|
| `platform/apps/admin-ui.yaml` | ArgoCD 앱 `admin-ui`(project `platform`, prune·selfHeal, **`resources-finalizer.argocd.argoproj.io` finalizer** — 앱 삭제 시 리소스도 삭제되게), 원본 `platform/admin-ui/` |
| `platform/admin-ui/services.yaml` | Service `argocd-ui`(ns `argocd`, **`clusterIP: 10.43.0.200`**, selector = argocd-server 파드 라벨, 80→8080) / Service `dozzle-ui`(ns `dozzle`, **`clusterIP: 10.43.0.201`**, 80→8080). 고정 할당 우선 구간이라 자동 할당과 충돌 가능성이 낮지만 **예약은 아님** → 복구 때 선점되면 §3-5 |
| ~~`platform/admin-ui/networkpolicy.yaml`~~ | **S0-b 결과로 만들지 않음**: 노드 출발 통신은 정책과 무관하게 허용되고(kube-router), 다른 파드는 기존 dozzle `default-deny`·argocd `same-namespace-only`가 막음. 노드 허용 정책은 "의도 기록"일 뿐이라 오해를 줄 수 있어 생략 |
| `platform/dozzle/deployment.yaml` | **커밋 ②(루프백 유지)**: `DOZZLE_AUTH_PROVIDER=simple`, `DOZZLE_AUTH_TTL=12h`, Secret `dozzle-users`를 `/data/users.yml`에 읽기 전용 subPath(볼륨 `defaultMode: 0440` + 파드 `fsGroup: 65532`로 UID 65532가 읽음), pod template 주석 `u-server/dozzle-users-rev: "<회전 번호>"`(git에 기록되므로 selfHeal과 충돌 없음. subPath는 Secret 변경이 자동 반영되지 않으므로 **§3-3-1 순서**로 별도 커밋). **커밋 ③(인증 확인 뒤)**: `DOZZLE_ADDR` → `:8080`(IPv4·IPv6 둘 다, healthcheck의 `localhost`가 `::1`로 먼저 가는 문제 대응) |
| `platform/dozzle/sealed-users.yaml` | 위 Secret(`users.yml`: 사용자 1명, `password`에는 **bcrypt 해시만**). 생성은 §3-3 |
| `platform/argocd/values.yaml` (F4) | `configs.cm.accounts.viewer: login`, `configs.cm.users.anonymous.enabled: "false"`(명시), `configs.rbac."policy.csv"`에 `g, viewer, role:readonly`, `configs.rbac."policy.default": ""`(문자열). 반영은 07 N3·결정 54 때와 같은 방식: `KUBECONFIG=~/.kube/u-server.yaml bash bootstrap/04-argocd.sh` — **helm upgrade + projects·루트 앱 재적용**이므로 실행 전 `k diff -f platform/argocd/projects.yaml -f platform/argocd/root-app.yaml`이 비어 있음(git = live) 확인, 루트 앱 autosync를 끈 상태가 아님 확인 |

커밋 순서(CLAUDE.md 함정·되돌리기 단위): ① `admin-ui` 앱(Service·정책) → ② Dozzle 인증(루프백 그대로, port-forward로 로그인 확인) → ③ Dozzle 주소 → ④ ArgoCD values(helm). 각 커밋 뒤 Synced/Healthy 확인 후 다음. **주소를 먼저 여는 커밋은 만들지 않음.**

### 3-3. 비밀값 (`bootstrap/13-admin-ui-secrets.sh`, 관리자 맥에서 **사용자가** 실행)

공통: 클러스터를 다루는 하위 명령(`set-viewer`·`restore-admin`·`init`의 봉인 제외)은 **`--kubeconfig <파일>` 필수**(기본값 없음, `~/.kube/config` 사용 금지). 실행 전 **대상 확인 게이트**: kubeconfig의 server 주소와 노드 이름을 출력하고 사용자가 `yes` 입력 — 운영은 `~/.kube/u-server.yaml`, 06-5 훈련·새 VM은 `~/.kube/u-server-drill.yaml`(또는 새 VM 복구본)이며 `logs-ui.sh --kubeconfig`와 같은 방식. `restore-admin`은 추가로 **`argocd-initial-admin-secret`이 존재하는 클러스터에서만** 동작(운영 클러스터에는 없음 → 잘못 겨눠도 실패 종료). `set -euo pipefail`, `set -x` 금지, `umask 077`, trap으로 임시 파일 삭제·클립보드 비움(`06-cloudflared-token.sh` 방식). 비밀번호·해시·토큰을 명령 인자·화면·오류 출력에 내지 않음(하위 명령의 stderr도 버리거나 개수로만). 에이전트(나)는 이 스크립트를 실행하지 않고 원본 파일을 읽지 않음.

| 하위 명령 | 동작 |
|---|---|
| `init` | 무작위 비밀번호 2개(Dozzle, viewer) → `~/.infra-secrets/admin-ui.env`(600). Dozzle 해시: **고정 이미지 `amir20/dozzle:v11.6.3@sha256:…`의 `dozzle generate`가 표준 입력으로 받는지 S0 확인**, 안 되면 `htpasswd -niB`(표준 입력)의 `사용자:해시` 중 **해시 부분만** → `users.yml` → `kubectl create secret … --dry-run=client -o yaml \| kubeseal --cert ../infra-apps/sealed-secrets-cert.pem --scope strict` → `platform/dozzle/sealed-users.yaml` |
| `set-viewer` | ArgoCD API로 viewer 비밀번호 설정(인자 없음): 임시 port-forward(127.0.0.1) → `POST /api/v1/session`(admin 계정, 본문은 `~/.infra-secrets/argocd.env`·`admin-ui.env`에서 만들어 **`curl --data @-` 파이프**) → 토큰은 600 임시 파일·`-H @파일` → `PUT /api/v1/account/password`(`name=viewer`, `currentPassword`=호출자 admin 비밀번호, `newPassword`) → `DELETE /api/v1/session`(쿠키만 비움. **발급된 JWT 자체는 만료 전까지 유효**하므로 토큰 파일 즉시 삭제가 실제 정리) → port-forward 종료. 모든 응답 본문·헤더는 600 임시 파일로만 받고(화면 출력 없음) 2xx가 아니면 실패 종료, 임시 파일은 trap으로 성공·실패 모두 삭제. 출력은 HTTP 상태 숫자만. 필드 형식은 S0-d에서 고정 버전 소스로, 실제 동작은 **S3에서 실측** |
| `restore-admin` | (새 VM 복구 전용, §3-5) 새 ArgoCD의 `argocd-initial-admin-secret`을 파이프에서만 읽어 로그인 → `PUT /api/v1/account/password`(`name=admin`, 새 값 = `argocd.env`) → 새 비밀번호로 로그인 성공 확인 → initial secret 삭제. 출력은 상태 숫자만 |
| `restore-local <키트 마운트 경로>` | (관리자 맥도 잃었을 때만) 마운트한 키트에서 `argocd.env`·`admin-ui.env`를 `~/.infra-secrets`로 600 복사, 결과는 파일 이름·권한만. 키트 내용은 내가 읽지 않음 |
| `clip dozzle\|viewer\|admin` | 해당 비밀번호를 클립보드에만(30초 뒤 비움). 화면 로그인용 |
| `rotate dozzle\|viewer` | viewer: 새 비밀번호 → `set-viewer`. dozzle: 새 비밀번호 → 봉인 파일만 갱신(주석은 §3-3-1에서 따로). 커밋은 내가 검토 후 |
| `check` | 누출 검사: `admin-ui.env`의 값이 infra·infra-apps git 기록, 작업 폴더, (선택) Loki 최근 로그에 몇 번 나오는지 **개수만** 출력(값은 파이프로 `grep -c -F -f -`). `grep` 종료 코드 1(0건)은 정상, 2 이상은 검사 오류로 구분해 실패 종료 |

#### 3-3-1. Dozzle 비밀번호 교체 순서 (subPath 경합 방지)

1. 커밋 A: `sealed-users.yaml`만(주석 그대로) → push → `dozzle` 앱 Synced.
2. 실제 Secret 갱신 확인: SealedSecret `Synced=True`이고 `status.observedGeneration` = `metadata.generation`(값은 보지 않음).
3. 커밋 B: `dozzle-users-rev`를 **이전 값 + 1**(정수 문자열, 하루 여러 번도 고유) → push → `k -n dozzle rollout status deploy/dozzle`.
4. 확인: 새 비밀번호 로그인 성공, **옛 비밀번호 실패**(사용자 화면). 옛 비밀번호가 통하면 Secret 갱신 전에 파드가 뜬 것 → rev를 한 번 더 올림.
5. 기존 로그인 세션의 무효화 시점은 T11 결과에 따름.

- `init`·`rotate` 뒤 **복구 키트 갱신**: `write` → Drive 업로드 → 종이 비밀번호로 `verify`(CLAUDE.md, 06-4 §3-8). 키트 안 파일 내용은 내가 읽지 않음.

### 3-4. 운영 규칙

- 평소엔 ArgoCD `viewer`. 수동 Sync·복구 등 쓰기는 admin으로 로그인 → **끝나면 로그아웃**.
- 에이전트 브라우저 도구(Chrome 확장 등)를 쓰는 브라우저 프로필에서는 두 화면에 로그인하지 않음(실수 방지, F6).
- 두 화면은 같은 호스트의 다른 포트라 **쿠키가 포트별로 나뉘지 않음** → 쿠키 이름 충돌·상호 전달을 S0/T11에서 확인(ArgoCD `argocd.token`, Dozzle 쿠키 이름은 S0 기록).
- 기기 분실: 콘솔에서 그 기기 삭제 → `rotate dozzle`·`rotate viewer`(필요하면 admin도) → 복구 키트 갱신.
- 인증 실패 관찰: Dozzle·argocd-server 로그의 로그인 실패를 Dozzle/Loki로 가끔 확인(자동 알림은 이번 범위 밖).
- 새 서비스 온보딩(docs/06 §6-1) 변경 없음.

### 3-5. 새 VM 복구(06-5)에 추가할 순서

06-5 R6 대기 게이트에 `admin-ui`를 넣고, 화면 접속은 **모든 인증이 확인된 뒤 마지막에** 연다. 이 절의 `k`와 13 스크립트는 **복구 대상 kubeconfig**(06-5: `~/.kube/u-server-drill.yaml`, 실제 재난: 새 VM용으로 만든 관리자 kubeconfig)를 `--kubeconfig`로 명시하고, 대상 확인 게이트(server 주소·노드 이름)를 통과한 뒤에만 실행한다.
1. (R6 게이트 ⑤ 안) `admin-ui` 앱: Service 두 개의 ClusterIP = `10.43.0.200`·`.201`. **선점으로 생성 실패하면 이 항목만 멈추고** 처리(`admin-ui`에 의존하는 앱이 없어 다른 게이트는 계속 진행 가능):
   - 선점한 Service의 관리 주체(ArgoCD 앱·helm·수동)와 영향을 먼저 확인. **삭제로 해결하지 않는 것이 기본**(helm 리소스는 ArgoCD가 다시 만들지 않고, 삭제 동안 그 서비스가 끊김).
   - 기본 해결: git의 고정 IP를 고정 구간의 다른 빈 값으로 바꾸고(`k get svc -A`로 확인) `13-admin-ui-serve.sh`의 대상도 같은 값으로. ClusterIP는 바꿀 수 없는 필드라 기존 Service가 있으면 재생성이 필요 → 루트 앱·`admin-ui` autosync를 끄고(CLAUDE.md, 06-2 §5 JSON patch) Service 삭제 → sync → autosync 복원·Synced/Healthy 확인.
2. Dozzle: `dozzle-users` SealedSecret `Synced=True` → Dozzle Ready → port-forward로 로그인 성공·틀린 비밀번호 거부.
3. 관리자 맥 `~/.infra-secrets/argocd.env`·`admin-ui.env` 있음 확인(맥도 잃었으면 사용자 `13-admin-ui-secrets.sh restore-local <키트 마운트 경로>`).
4. 사용자: `13-admin-ui-secrets.sh restore-admin`(새 ArgoCD admin 비밀번호를 기존 값으로 — 키트·맥에 파일이 있는 것만으로는 새 클러스터에 반영되지 않음) → `set-viewer`(viewer 비밀번호도 git에 없음) → port-forward로 admin·viewer 로그인 성공.
5. 새 노드 Tailscale: `tag:server` 태그·키 만료 끔, 콘솔 ACL은 태그 기준이라 그대로 적용, HTTPS Certificates 켜짐, funnel 속성 없음.
6. 사용자: `13-admin-ui-serve.sh apply` → `check`. **2·4가 통과하기 전에는 apply하지 않음.**
7. T1·T2 간이 확인. 06-5 문서의 R6·R10에 이 순서를 반영(§8).

## 4. 순서

S0부터 클러스터·Tailscale을 건드리므로(시험 파드·시험 serve 포함) **사용자의 구축 지시 뒤에** 시작한다. S0 결과가 가정과 다르면 멈추고 계획을 고쳐 다시 검수받는다.

| # | 누가 | 작업 | 확인 |
|---|---|---|---|
| S0-a | 사용자 | 콘솔 ACL 원문 확인(§3-1 확인 항목) — 원문을 채팅에 붙이지 말고 항목별 예/아니오로 알려 줌 | 넓은 허용·공유·funnel 없음 |
| S0-b | 나(시험 자원: S0-b가 **실패하면 즉시 정리**, 성공하면 S0-c까지 유지하고 S0-c 끝에 serve·시험 Service·파드·정책·`policy-test` ns를 모두 정리) | ns `policy-test`(정책 없음)에 echo 수신 파드 + 고정 IP 시험 Service(`10.43.0.250`) → 노드에서 `curl`로 ClusterIP·파드 IP 접속, echo가 본 **출발 주소 기록** → 같은 수신 파드에 **default-deny 적용 → 노드 출발 재시도**(새 연결) → ipBlock 허용 추가 → 재시도. 다른 ns의 시험 파드(egress 제한 없음)에서도 같은 순서로 시도 → 파드 출발 연결이 노드 주소로 바뀌어 허용되는 경로가 없는지 확인. 두 고정 IP(`.200`·`.201`) 미사용 확인 | **진행 조건**: ① 최종 구성(default-deny + 노드 ipBlock 허용)에서 노드 출발 성공 ② 같은 구성에서 다른 ns 파드 출발은 ClusterIP·파드 IP **둘 다 TCP 실패**(대조: 정책 없을 때 같은 파드에서 성공). ②가 성공하면(파드 출발이 허용한 노드 주소로 바뀜) **중단·재설계** |
| S0-c | 사용자(콘솔·sudo) + 나 | 선행: 사용자 콘솔 **HTTPS Certificates 켬**(S4에서 앞당김), S0-b 최종 정책 상태 유지, 노드에서 `curl http://10.43.0.250/` 성공(대상 정상 확인). → 사용자 `sudo tailscale serve --bg --https=8443 http://10.43.0.250:80` → 관리자 맥에서 `https://u-server.<tailnet>.ts.net:8443/` 응답 = echo 내용 → `serve status --json` 형식 기록 → **성공·실패와 관계없이** `sudo tailscale serve reset` + 빈 상태 확인 → S0-b 시험 자원 전부 삭제(`policy-test` ns NotFound) | 되면 계속. 대상은 정상인데 프록시가 안 되면 **중단**하고 대안(노드 루프백 중계 등) 재설계·재검수 |
| S0-d | 나(맥 docker, 고정 digest) | Dozzle `generate` 입력 방식, simple 인증 해시 형식, `:8080` 바인드에서 healthcheck, 쿠키 이름. ArgoCD v3.6.4 세션·계정 API 형식은 고정 버전 소스(`v3.6.4` 태그)로 확인하고 **S3에서 실측** | §9 기록 |
| S1 | 사용자 | `! bash bootstrap/13-admin-ui-secrets.sh init` | `admin-ui.env` 600, sealed 파일 |
| S2 | 나 | 커밋 ①~③(§3-2) 하나씩 push·확인. ② 뒤: **클러스터 k8s 모드에서** 인증 켠 Dozzle의 readiness·liveness·port-forward·로그인, 잘못된 비밀번호 거부. ③ 뒤: healthcheck·port-forward 재확인, T3 | Synced/Healthy |
| S3 | 나 + 사용자 | 커밋 ④ ArgoCD values → 사용자 `KUBECONFIG=… bash bootstrap/04-argocd.sh`(diff 0 확인 후) → 사용자 `13-admin-ui-secrets.sh set-viewer` | helm 새 revision, 루트 앱 Synced, viewer 로그인 |
| S4 | 사용자 | 콘솔: Device approval(선택), ACL grant·tests 저장(HTTPS는 S0-c에서 켬). 가상 사용자·태그 tests가 저장되지 않으면 그 사실을 기록하고, 대신 `tag:test`를 tagOwners에 임시 추가해 시험 → 삭제 | 저장 성공 = tests 통과 |
| S5 | 사용자 | `! ssh -t u-server sudo bash /home/jason/bootstrap/13-admin-ui-serve.sh apply` | `check` 통과 |
| S6 | 나 + 사용자 | 시험 §6 | 전부 통과 |
| S7 | 나 | 문서 갱신 §8, 사용자에게 복구 키트 갱신 요청 | verify 통과 |

## 6. 시험 (통과 기준)

공통: 모든 시험은 **새 연결**(conntrack), `curl --max-time 5`, 결과는 **종료 코드 + HTTP 상태 + 응답 종류**(TCP 연결 실패 / 401·403 / 로그인 화면 / 실제 내용)로 기록. 네트워크 차단 성공 = TCP 연결 실패(또는 시간 초과)이며, 로그인 화면·401은 **네트워크 차단이 아님**(앱 인증 결과).

| # | 시험 | 기대 |
|---|---|---|
| T1 | 관리자 맥 브라우저: ArgoCD 주소 → viewer 로그인 → 앱 목록·상태 실시간 갱신 / Dozzle 주소 → 로그인 → jblog 로그 실시간 | 정상, port-forward 없음 |
| T2 | **쿠키 없이**(관리자 맥, tailnet 경유. 스트림은 HTTP 상태 + 받은 바이트 수로 판정 — 시간 초과 종료 코드만으로 판정하지 않음): ArgoCD `GET /api/v1/applications`·`/api/v1/stream/applications`·`/api/v1/applications/<앱>/resource-tree` / Dozzle 컨테이너 목록·로그 스트림 API(S0-d에서 경로 확정) / 틀린 비밀번호 로그인 | ArgoCD 401, Dozzle 401 또는 로그인으로 이동(로그·목록 본문 없음), 로그인 거부 |
| T2-b | **(구축 때 변경, §9-2)** 권한 질의 API(`can-i`) + 존재하지 않는 앱에만 쓰기 시도로 대체(운영·시험 앱 변경 없음). 원래 계획: viewer 권한(API, viewer 토큰) — **쓰기 요청 대상은 폐기용 시험 앱만**: admin이 `viewer-test` ns의 **Deployment 하나**(replicas 0, ArgoCD 기본 action `restart`가 있는 종류 — 미지원 action 오류와 RBAC 거부를 구별)를 관리하는 임시 Application `viewer-test`(임시 project, autosync 끔)를 만들고, viewer로 sync·앱 수정(PATCH)·리소스 삭제·리소스 action `restart`·앱 삭제를 요청. 같은 요청을 admin으로 하나(`restart`) 보내 성공하는지 양성 대조. 운영 앱에는 **읽기 요청만**(목록·로그) | 쓰기는 전부 403. 하나라도 성공하면 즉시 중단 → 시험 앱·project 정리, F4 RBAC 재검토. 로그 조회 허용 여부 기록(F4 설명 반영). 끝나면 시험 앱·project·`viewer-test` ns 삭제 |
| T3 | **클러스터 안 네트워크**(시험용 `policy-test` ns를 이때 새로 만들고 T3 끝에 삭제): 출발 = ⓐ `policy-test`의 egress 무제한 시험 파드 ⓑ 실제 서비스 파드(`svc-jblog` backend에서 `k exec`가 막혀 있으므로 같은 라벨·ns의 시험 파드) / 목적지 = 기존 `argocd-server` Service, `argocd-ui`·`dozzle-ui` Service, 두 파드 IP 8080, 서버 Tailscale 주소 443·8443. **대조군**: ⓐ → 정책 없는 echo 수신 서버 성공(송신 측이 막혀서 생긴 거짓 성공 배제) | ⓐⓑ → 관리 화면 목적지 전부 **TCP 실패**, 대조군 성공. (ⓑ는 서비스 egress 정책 때문에도 막힐 수 있어 ⓐ가 주 판정) |
| T4 | **외부**: `dig`(공개 DNS 없음), 휴대폰 LTE·Tailscale 끔 → 서버 공인 IP는 원래 경로 없음, 같은 LAN 기기(Tailscale 없음) → `192.168.64.2`·호스트 맥 IP의 443·8443, 관리자 맥 Tailscale 끔 → 주소 | 전부 연결 실패 |
| T5 | ACL: 콘솔 `tests` 통과(§3-1, 다른 사용자·태그 → 443·8443 거부 포함) + `u-server`에서 관리자 맥 22·443 시도 | tests 통과, 서버 → 관리자 기기 차단 |
| T6 | (F2) 휴대폰 Tailscale 켬 | T1과 같음 |
| T7 | `bootstrap/logs-ui.sh`·ArgoCD port-forward | 예비 경로 정상(Dozzle은 로그인 화면) |
| T8 | Dozzle 나가는 통신 차단 유지(07 ④ 재실행, 양성 대조군 포함), 브라우저 Network 탭 외부 요청 없음 | 07 기준 그대로 |
| T9 | 재시작: dozzle·argocd-server 파드 삭제 / VM 재부팅 / **서버 맥 재부팅 → VM 자동 기동** | serve 유지(`check` 통과), 두 화면 자동 복구 |
| T10 | 긴급 차단: Dozzle 로그 스트림을 연 채 `13-admin-ui-serve.sh reset` | 새 연결 실패, **열려 있던 스트림도 끊기는지 기록**(안 끊기면 §10 1번에 Dozzle 재시작 추가) |
| T11 | 세션: Dozzle `rotate` 뒤 기존 세션이 언제 무효가 되는지, ArgoCD·Dozzle에 동시에 로그인했을 때 서로의 인증 쿠키를 받는지(개발자 도구) | 결과 기록, 분실 대응 절차에 반영. 상대 앱 쿠키를 받으면 두 앱 모두 관리자 전용·같은 브라우저라 **수용 여부를 사용자에게 물어 기록**(거부 시 재설계) |
| T12 | 누출: `13-admin-ui-secrets.sh check`(사용자 실행, 개수만), 나는 `git grep`으로 개인 메일·tailnet 이름 0건 + gitleaks | 0 |

## 7. 위험과 대응

| 위험 | 대응·수용 |
|---|---|
| 같은 맥·같은 계정의 에이전트 | **격리 없음**(F6 수용). 화면 비밀번호가 유일한 경계이고, 비밀 파일·클립보드·브라우저 세션은 같은 OS 권한으로 닿을 수 있음. 실수 방지: deny 규칙(`~/.infra-secrets`), 클립보드 30초, 브라우저 프로필 규칙, viewer 기본 사용 |
| ArgoCD 쓰기가 "비밀번호 하나"로 가능해짐 | F4 viewer 기본, admin 로그인 실패 잠금(ArgoCD 기본), exec 꺼짐 유지, 쓰기 뒤 로그아웃 |
| Tailscale 계정 탈취 → 기기 추가 | 계정 2FA, Device approval(권장), 화면 로그인이 두 번째 경계 |
| 서버 주소가 인증서 투명성 로그에 공개 | 이름만 공개, 접속은 ACL로 차단(F3 수용) |
| serve 설정이 git 밖 | `13-admin-ui-serve.sh`로 재현·판정, 06-5에 추가(§3-5) |
| 고정 ClusterIP 선점 | 고정 우선 구간 사용(예약 아님), 복구 절차 §3-5-1 |
| 노드 프로세스는 접근 가능 | 노드 = 신뢰 영역(§0). hostNetwork 파드 금지 유지 |

### 7-1. B안(Cloudflare Access) 기록 — 검토했으나 미선택 (결정 56)

사용자 질문(2026-12-26): "Cloudflare로도 나만 접속 가능하게 할 수 있나?" → **가능**. 비교 후 A안을 골랐고 B안은 기록만 남긴다.

**동작**: `argocd.jsnspace.com`·`logs.jsnspace.com`을 터널 route로 연결하고 그 앞에 **Access 앱**을 둔다. 주소를 열면 Cloudflare 로그인 화면이 먼저 나오고, 허용 목록의 메일 주소만(One-time PIN 또는 Google 로그인) 통과한다. 통과한 뒤 ArgoCD·Dozzle 자체 로그인이 한 번 더 있다. 무료 플랜(50명)으로 충분하다.

| | A. Tailscale(선택) | B. Cloudflare Access(미선택) |
|---|---|---|
| 접속 가능한 곳 | Tailscale 앱이 있는 내 기기 | 아무 브라우저(메일 인증) |
| 인터넷에 주소 | 없음 | 있음(Access 로그인 화면이 앞을 막음) |
| 첫 경계 | Tailscale 계정·기기·ACL | Access 정책 + 메일 계정 |
| 설정 실수 하나의 영향 | tailnet 안에서만 | Access 앱 누락·정책 오류 = 관리 화면 로그인 페이지가 인터넷에 노출 |
| Cloudflare 계정 탈취 | 관리 화면과 무관 | Access를 끄고 관리 화면에 닿음(앱 로그인만 남음) |
| 서버 쪽 변경 | Service 2개·Dozzle·serve | NGINX Ingress 2개, cloudflared → NGINX → argocd·dozzle 통신 허용(05 §4-2 제한 완화) |
| 기존 결정 | 유지 | 05 §0 "ArgoCD UI 공개 안 함"·§8 "계정 탈취 시 도달 범위 = 공개 서비스" 변경 필요 |
| 같은 맥 에이전트 | 주소에 닿음(앱 로그인이 경계) | 같음(메일 코드는 못 받지만 브라우저 세션 위험은 같음) |

**B안을 다시 검토할 때 필수 안전장치**: ① **Access 앱을 route보다 먼저** 만든다(docs/00 §4) ② route의 "Access JWT 검증"(cloudflared가 Access 토큰 없는 요청을 거부) 켬 — 같은 계정 안 설정이라 계정 탈취는 못 막음 ③ 허용 정책은 관리자 메일 하나, 세션 짧게(12시간) ④ Dozzle 비밀번호·ArgoCD viewer는 그대로 필요 ⑤ (선택) WARP 기기 조건을 걸면 A안과 비슷해져 "어디서나" 장점이 줄어듦.

**다시 검토할 계기**: Tailscale을 설치할 수 없는 기기에서 관리 화면을 봐야 할 때.

## 8. 문서 갱신 (구축 후)

이 문서 §9 구축 기록, docs/01 §10(통신 표)·§20(결과·편차)·변경 이력, docs/00 §3(ACL 표 443·8443, tests), docs/07 E1(결정 47 변경)·§3·완료 기준 ⑤("다른 파드 접속 불가" 범위), docs/06-5 복구 순서(§3-5), `docs/README.md` 결정 56, CLAUDE.md "서버와 클러스터 접근"(화면 주소는 문서에서 `<tailnet>` 표기, port-forward는 예비, 비밀값 스크립트 13), 메모리. `agent/claude-settings.json`: 새 최상위 파일·폴더 없음 → deny 변경 없음 확인.

## 9. 구축 기록

### 9-1. S0 사전 확인 (2026-12-26)

| # | 결과 |
|---|---|
| S0-a | ✅ 사용자 확인(원문은 채팅에 붙이지 않음): 규칙은 ① 내 기기 → `u-server` 22·6443 ② 내 기기끼리 전부 허용, 두 개. `u-server` 공유 없음, `tagOwners`의 `tag:server` = 관리자만, `funnel` 0건. 보강 실측: 관리자 맥 → `u-server` 22·6443 열림, **10250(kubelet, 서버는 모든 주소에서 듣는 중)·443 차단** → ②는 태그 기기 `u-server`에 적용되지 않음 |
| S0-b | ✅ 시험 ns `policy-test`(echo = `traefik/whoami`, 고정 IP Service `10.43.0.250`) + `policy-test-client`(curl 파드). **노드 → ClusterIP·파드 IP: 출발 주소 `10.42.0.1`(cni0)**, 정책 없음·default-deny·default-deny+노드 ipBlock **세 경우 모두 200** → kube-router가 같은 노드 출발 통신을 정책과 무관하게 허용. **다른 ns 파드 → 같은 두 주소: 정책 없음 200(대조군), default-deny 연결 실패(rc 7), default-deny+노드 ipBlock도 연결 실패(rc 7)**, 파드 출발 주소는 자기 파드 IP(`10.42.0.87`, SNAT 없음). 진행 조건 ①② 충족. → **노드 허용 정책(`*-ui-from-node`)은 만들지 않음**(§3-2 변경, 편차 후보): dozzle `default-deny`가 그대로 다른 파드를 막고, 노드는 신뢰 영역(§0). 고정 IP `.200`·`.201` 미사용 확인 |
| S0-d Dozzle | ✅ 고정 digest 이미지(맥 docker, amd64 에뮬레이션). `dozzle generate`는 비밀번호를 **인자로만** 받음 → 사용 안 함. **`htpasswd -niB`(표준 입력) 해시 부분(`$2y$…`)으로 simple 인증 동작**: 쿠키 없이 `/api/events/stream` 401, `/` → 307 `/login`, 틀린 비밀번호 `POST /api/token` 401, 맞는 비밀번호 200 + 쿠키 **`jwt`**(HttpOnly, SameSite=Lax). 세션 서명 키는 시작 때 `/data/session_secret`에 새로 만듦(emptyDir → **재시작하면 기존 세션 전부 무효**, §3-3-1 5번·T11 근거). `DOZZLE_ADDR=:8080`에서 `dozzle healthcheck` rc 0. 시험에는 가짜 비밀번호만 사용, 컨테이너·파일 삭제 |
| S0-d ArgoCD | ✅ `v3.6.4` 태그 소스: `PUT /api/v1/account/password` 본문 `{newPassword, currentPassword, name}`, 로그인 `POST /api/v1/session` `{username, password}`, 로그아웃 `DELETE /api/v1/session`. 쿠키 `argocd.token` → Dozzle `jwt`와 이름 충돌 없음(포트별 분리는 안 되므로 서로의 쿠키를 받음 — T11에서 확인 후 수용 여부 질문) |

### 9-2. 적용 (S1~S5, 2026-12-26)

| # | 결과 |
|---|---|
| S1 | 사용자 `13-admin-ui-secrets.sh init` → `admin-ui.env`(600, Dozzle·viewer **무작위 32자**), `platform/dozzle/sealed-users.yaml`. 스크립트는 먼저 가짜 홈 폴더로 시험(init·check·누출 양성 1건 검출) — 그때 python 코드를 표준 입력으로 넘겨 비밀번호 파이프와 겹치는 버그를 발견해 `-c`로 고침 |
| 커밋 ① `fd08750` | `admin-ui` 앱(finalizer) + Service `argocd-ui` `10.43.0.200`·`dozzle-ui` `10.43.0.201` + 13 스크립트 2개 + `bootstrap/tailscale-policy.hujson`(grant `autogroup:admin` → `tag:server` 443·8443, `tag:test`·tests). Synced/Healthy, 노드 → `10.43.0.200` 200 |
| 커밋 ② `7628f00` | Dozzle simple 인증(루프백 유지, fsGroup 65532, Secret 0440 subPath, `dozzle-users-rev: "1"`, TTL 12h). port-forward: `/` 307 → `/login`, 스트림 401, 틀린 비밀번호 401. 파드 안 `users.yml` 109바이트 `root:65532 0440` |
| 로그인 혼선 | 사용자가 **직접 정한 비밀번호**를 넣어 계속 실패(무작위 값이라는 안내 누락). 진단용 `test-dozzle`(클러스터 해시 ↔ 맥 비밀번호 일치 + 실제 로그인) 추가, 가짜 비밀번호로 init 전 과정 재현(kubeseal 대역)해 정상 확인 → 원인 확인 후 `clip dozzle` 붙여넣기로 로그인 성공. **운영 규칙에 반영**: 비밀번호는 무작위, 처음 한 번 `clip`으로 붙여넣고 브라우저에 저장 |
| 커밋 ③ `6f35e2a` | `DOZZLE_ADDR=:8080` + **`enableServiceLinks: false`**(편차: Service 이름 `dozzle-ui`가 파드에 `DOZZLE_UI_*` 환경 변수 8개를 넣어 Dozzle이 자기 설정으로 읽으려 함 → 경고 8건 → 0건). push 직후 ArgoCD가 이전 리비전으로 확인해 약 8분 늦게 반영(GitHub 반영 지연, 다음 주기에 정상). 첫 readiness 1회 실패(듣기 시작 1초 전) 후 Ready. 노드 → `dozzle-ui` 307·스트림 401, port-forward 정상 |
| 커밋 ④ `c22469f` | ArgoCD `accounts.viewer: login`, `users.anonymous.enabled: "false"`, `policy.default: ""`, `g, viewer, role:readonly`. 렌더 차이 = `argocd-cm`·`argocd-rbac-cm`(+ checksum 재시작)뿐, projects·루트 앱 diff 0 → `KUBECONFIG=… 04-argocd.sh`(**helm rev 8**), 앱 17개 Synced/Healthy |
| set-viewer | 사용자 실행: admin 로그인 200 → viewer 비밀번호 변경 200 → 로그아웃 → viewer 로그인 200 |
| S4 | 사용자: 콘솔 HTTPS Certificates 켬(S0-c), ACL을 `tailscale-policy.hujson`으로 교체 — 저장 성공(tests 통과) |
| S5 | 서버에 `/home/jason/bootstrap/13-admin-ui-serve.sh` 복사(체크섬 일치) → 사용자 `sudo … apply` → `정상: 443 → http://10.43.0.200:80, 8443 → http://10.43.0.201:80, Funnel 없음` |

### 9-3. 시험 (S6, 2026-12-26)

| # | 결과 |
|---|---|
| T1 | ✅ 사용자 브라우저: ArgoCD(viewer)·Dozzle(admin) 로그인, 실시간 갱신 |
| T2 | ✅ 맥(tailnet): ArgoCD `/` 200(로그인 화면, 인증서 정상), `/api/v1/applications`·`/api/v1/stream/applications` 401 / Dozzle `/` 307 → `/login`, `/api/events/stream` 401 |
| T2-b | ✅ `test-viewer`(사용자 실행): `can-i` applications get·logs get = **yes**, sync·update·delete·action·override·exec create·projects update·clusters update·accounts update = **no**, 없는 앱 sync·삭제 403, 앱 목록 200(17개). **readonly는 로그 조회를 허용**(F4: viewer로 서비스 로그도 봄) |
| T3 | ✅ `policy-test` 시험 파드 → `10.43.0.200`·`.201`, 두 파드 IP 8080, 기존 `argocd-server` ClusterIP, Tailscale 주소 443 = 전부 연결 실패(rc 7). 대조군(같은 파드 → kube-dns 메트릭) 200 |
| T4 | 맥 tailnet 포트: 22·6443·443·8443 열림, 80·8080·10250 차단. 공개 DNS 레코드 없음. **휴대폰 LTE 시험은 사용자가 하지 않음**(공개 경로가 없어 위험 낮음, 기록만) |
| T5 | ✅ ACL 저장 = tests 통과(`tag:test` → `tag:server` 22·443·6443·8443 거부, `tag:server` → `tag:test` 거부) |
| T6 | 휴대폰 미사용(F2 범위 안, 필요하면 Tailscale 앱 로그인만) |
| T7 | ✅ port-forward 예비 경로(`logs-ui.sh`, ArgoCD port-forward) 정상 |
| T8 | ✅ Dozzle 파드 netns 시험 컨테이너: 1.1.1.1:443·GitHub 443 차단, API `10.43.0.1:443` 열림(대조군). `networkpolicy.yaml` 변경 없음 |
| T9 | ✅ dozzle·argocd-server 파드 삭제 → 약 40초 만에 두 화면 복구 / ✅ **VM 재부팅**: 약 1분 안에 serve(443·8443) 유지·두 화면 복구, 앱 17개 Synced/Healthy, jblog `/`·`/api/health` 200 / ⏳ **서버 맥 재부팅은 다음 재시작 때 확인**(결정 57) |
| T10 | ✅ Dozzle 로그 스트림을 연 채 `reset` → **열린 스트림도 끊김**(사용자 확인), 새 연결 rc 7, serve `{}` → `apply`로 복구. 긴급 차단에 Dozzle 재시작은 불필요 |
| T11 | 쿠키 `argocd.token`(ArgoCD)·`jwt`(Dozzle, HttpOnly·SameSite=Lax): 같은 호스트라 포트와 관계없이 양쪽에 함께 전달됨 → **수용**(결정 57: 둘 다 관리자 전용 화면). Dozzle 재시작 시 세션 키(`/data/session_secret`, emptyDir)가 새로 생겨 기존 로그인 전부 무효 → 비밀번호 교체 후 재시작(§3-3-1)으로 옛 세션도 끊김 |
| T12 | ✅ 사용자 `check`: 전체 0개. `git grep`(tailnet 이름·개인 메일) 0건, 커밋마다 gitleaks 통과 |

**결정 57**(2026-12-26 사용자: 추천안): ㉠ T9 서버 맥 재부팅 확인은 다음에 맥을 재시작할 때(VM 재부팅으로 serve 유지는 확인) ㉡ T11 두 화면의 쿠키 상호 전달 수용.

**복구 키트**: 2026-12-26 사용자가 `10-recovery-kit.sh write` → Google Drive 업로드 → 내려받은 사본으로 `verify` 완료(`admin-ui.env` 포함).

### 9-4. 계획과 달라진 점

| 계획 | 실제 | 이유 |
|---|---|---|
| `platform/admin-ui/networkpolicy.yaml`(노드 출발 허용) | 만들지 않음 | S0-b: 같은 노드 출발은 정책과 무관하게 허용, 다른 파드는 기존 정책이 막음 |
| T2-b 폐기용 시험 앱에 쓰기 요청 | `can-i` 질의 + 없는 앱 쓰기 | 운영·시험 리소스를 바꾸지 않고 같은 판정(권한 거부)을 얻음 |
| Dozzle 해시 = `dozzle generate` 또는 htpasswd | htpasswd만 | `generate`는 비밀번호를 인자로만 받음 |
| S3·S5 사용자 실행 | `04-argocd.sh`는 내가 실행(비밀값 없음) | 비밀값을 다루는 set-viewer·serve(sudo)만 사용자 |
| 스크립트 하위 명령 | `test-dozzle`·`test-viewer` 추가 | 진단·T2-b용(출력은 숫자·판정만) |
| Dozzle Deployment | `enableServiceLinks: false` 추가 | Service 이름 접두어가 Dozzle 환경 변수 접두어와 겹침 |

## 10. 되돌리기

1. **접근 차단(가장 빠름)**: 사용자 `13-admin-ui-serve.sh reset` → 핸들러 0개 판정. T10 결과에 따라 Dozzle 재시작.
2. 콘솔: ACL grant 443·8443과 해당 tests 삭제.
3. Dozzle: 커밋 ③ revert(루프백 복귀) 먼저 → Synced·Ready. 인증까지 없애려면 커밋 ② revert — 그 사이 §3-3-1 회전 커밋(봉인 파일·rev)이 있으면 함께 되돌리거나 `sealed-users.yaml`·주석·마운트를 지우는 커밋으로 정리. **권장: 인증은 유지.** `admin-ui.env`와 복구 키트는 그대로 둠(다시 켤 때 사용, 지우면 키트 갱신 필요).
4. `admin-ui` 앱: `platform/apps/admin-ui.yaml` 삭제 커밋 → push → 루트 앱 Synced(자식 Application은 `prune: false`라 남음) → **`k -n argocd delete application admin-ui --wait=true`**(finalizer가 관리 리소스를 먼저 지움) → 완료 게이트: `k -n argocd get application admin-ui`, `k -n argocd get svc argocd-ui`, `k -n dozzle get svc dozzle-ui`, `k -n dozzle get netpol dozzle-ui-from-node`(S0 결과로 만들었다면 `k -n argocd get netpol argocd-ui-from-node`)가 모두 NotFound. **`argocd-server` Service·`same-namespace-only`·dozzle `default-deny`·`dozzle-egress`는 남아 있어야 함**.
5. ArgoCD(F4): viewer를 없애려면 커밋 ④ revert → diff 0 확인 → `04-argocd.sh`. `argocd-secret`의 viewer 비밀번호 키는 계정이 없으면 쓰이지 않음(정리는 선택: 사용자가 키 삭제 JSON patch). `admin-ui.env`의 viewer 줄은 남겨도 됨.
6. port-forward 예비 경로로 계속 운영.

## 11. Codex 1차 지적 반영표 (v0.1 → v0.2)

| 지적 | 반영 |
|---|---|
| 1 argocd ns `same-namespace-only`가 ns 안 모든 파드 허용 | §0 보장 표: ns 안 ArgoCD 구성요소는 신뢰 영역, 완료 기준을 "ns 밖 파드"로 |
| 2 노드 출발은 NetworkPolicy로 보장 불가, S0 전후 비교 | §0 노드 = 신뢰 영역, 정책은 의도 기록. S0-b 정책 전후·파드 출발 변환 확인 |
| 3 비관리자 → 서버 거부 시험, ACL 전체·funnel 판정 | §3-1 확인 항목·tests(다른 사용자·태그), JSON으로 AllowFunnel 판정, S0-a |
| 4 같은 맥 에이전트 강한 격리 없음 | §0 표, F6 수용 결정, §7 |
| 5 Dozzle 해시만·순서·파일 권한·subPath 회전·k8s 모드 확인·세션 | §3-2 커밋 ②③, fsGroup·defaultMode, rev 주석, S2 k8s 확인, T11 |
| 6 ArgoCD 비밀번호 인자 없는 방법, policy.default, 익명, 04 스크립트가 루트 앱 재적용 | `set-viewer` API 파이프 방식, 토큰 600·삭제, `""`·anonymous false, S3 diff 0 확인 |
| 7 누출 검사는 사용자 스크립트, 06-5 복구 단계 | `check` 하위 명령, §3-5(태그·ACL·HTTPS·funnel, 복호화 후 serve, viewer 재설정, 키트 사용자 경로, IP 선점) |
| 8 시험: 경로 확대, TCP 실패 vs 401 구분, API 지정, viewer 쓰기 거부, 실제 외부 연결, 서버 맥 재부팅 | §6 공통 규칙, T2·T2-b·T3·T4·T9 |
| 9 루트 앱 prune false, 커밋 모순 | finalizer + 명시적 Application 삭제(§10-4), 커밋 ②③ 분리 |
| 권장: serve → ClusterIP 실측 | S0-c(안 되면 중단·재설계) |
| 권장: CT 로그에 서버 FQDN, 쿠키 포트 비격리, Device approval·2FA, 긴급 차단 후 스트림 | F3, §3-4·T11, §3-1, T10 |

### 11-1. Codex 2차 지적 반영표 (v0.2 → v0.3)

| 지적 | 반영 |
|---|---|
| 1 로그아웃은 `DELETE`이고 JWT는 폐기 안 됨, 임시 파일·오류 처리, S0-d/S3 불일치 | §3-3 `set-viewer`(DELETE, 토큰 파일 즉시 삭제, 본문 임시 파일·2xx 판정·trap), S0-d 소스 확인 + S3 실측으로 통일 |
| 2 Secret 갱신 → 재시작 순서, 고유 rev | §3-3-1(봉인 커밋 → Secret 갱신 확인 → rev +1 커밋 → 새/옛 비밀번호 판정), rev는 정수 |
| 3 새 VM admin 인증 복원, IP 충돌 처리를 게이트 앞에 | §3-3 `restore-admin`·`restore-local`, §3-5(R6 게이트 안에서 처리, 인증 확인 뒤 serve) |
| 4 선점 Service 삭제·재생성 보장 안 됨 | §3-5-1: 삭제하지 않는 것이 기본, 고정 IP 변경 + 필요 시 autosync 중지·재생성·복원 |
| 5 되돌리기 명령·완료 게이트 | §10-4 namespace별 NotFound 게이트, 남아야 할 기존 리소스 명시, §10-3 회전 커밋·키트 처리 |
| 6 S0-b/S0-c 합격 조건·HTTPS 순서·정리 | S0-b 진행 조건(파드 출발 성공 시 중단), S0-c 선행(HTTPS 켬·대상 정상)·무조건 reset |
| 7 T2-b 폐기용 시험 앱, 스트림 판정 | T2-b `viewer-test` 앱·임시 project, 성공 시 중단. T2 상태 + 바이트 판정 |
| 권장: 고정 구간 경계, serve check 정확 비교, grep 종료 코드, 쿠키 수용 여부 | §1 `10.43.0.1~10.43.1.0`, §3-1 check 대상 비교, §3-3 check, T11 |

### 11-2. Codex 3차 조건부 승인 조건 반영 (v0.3 → v0.4)

| 조건·권장 | 반영 |
|---|---|
| 필수 1 S0-b·S0-c 시험 자원 수명 | S0-b 실패 시 즉시 정리, 성공 시 S0-c 끝에 serve·Service·파드·정책·ns 전부 정리 |
| 필수 2 복구 도구의 대상 kubeconfig | §3-3 공통: `--kubeconfig` 필수(기본값 없음)·대상 확인 게이트, `restore-admin`은 initial admin Secret이 있는 클러스터에서만. §3-5 머리말 |
| 권장 T2-b/T3 namespace 충돌 | T2-b는 `viewer-test` ns, T3는 `policy-test`를 새로 만들고 끝에 삭제 |
| 권장 resource action 구체화 | 폐기용 Deployment(replicas 0) + `restart` action, admin 양성 대조 |
