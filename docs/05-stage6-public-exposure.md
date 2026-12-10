# 단계 6: 외부 공개 (Cloudflare Tunnel) 계획

> 상태: **✅ 구축 완료 (2026-12-10. UptimeRobot은 보류, sample 외부 공개는 검증 후 종료 §6-2)** (Codex 1차 지적 9건·2차 지적 3건 반영 후 조건부 승인, 2026-12-10 사용자 승인: 추천안 D1~D4) · 작성 2026-12-10 · 상위 문서: [01 §5, §10, §17](01-plan-a-k3s-nginx-argocd.md), [00 §4](00-common-security.md)
> 도메인: **`jsnspace.com`** (Cloudflare Registrar, 2026-12-10 구매). 기본 설정은 §3-0

## 0. 범위

| 구분 | 내용 |
|---|---|
| **이번에 함 (6-A)** | cloudflared 설치, 원격 관리 터널, `sample.jsnspace.com` 공개, 실제 사용자 IP, WAF 기본·Rate Limit, cloudflared·NGINX 나가는 통신 제한(편차 #19 해소), 서브도메인 규칙을 차트 schema로 강제 |
| **보류 (6-B)** | UptimeRobot 외부 감시 (사용자 계정) — **보류** (2026-12-10 사용자 결정: 지금은 sample뿐. 실제 사용자가 있는 첫 서비스 공개 때 설정) |
| **미룸** | `media.jsnspace.com` (미디어를 실제로 쓰는 첫 서비스 때. 샘플은 미디어 기능 없음 → 공개 면을 늘리지 않음). 그때 [04 §6](04-nas-storage.md)의 WAF 메서드 차단·캐시 우회·`no-store` 헤더와 시험 ⑤⑥을 함께 함 |
| **안 함** | apex(`jsnspace.com`)·`www` 레코드, HSTS, Access(공개할 관리 UI 없음), ArgoCD UI 공개 |

## 1. 결정 (2026-12-10 사용자 확정: 추천안 그대로)

| # | 질문 | 결정 | 이유 |
|---|---|---|---|
| D1 | DNS: 와일드카드 레코드 1개(`*`) vs **서비스마다 레코드** | **서비스마다** (터널 "Public hostname" 추가 = 라우팅 + DNS CNAME 한 번에) | ① 공개에 **Ingress + Cloudflare 등록 두 단계**가 모두 필요 → 실수로 만든 Ingress가 바로 공개되지 않음 ② 없는 서브도메인은 DNS 단계에서 끝남(NXDOMAIN) → 스캐너 요청이 서버까지 오지 않음 ③ 서비스 추가 시 대시보드 작업 1회(1분)로 충분. 인증서는 어느 쪽이든 Universal SSL(`*.jsnspace.com`) |
| D2 | 서브도메인 깊이 | **한 단계만** (`<svc>.jsnspace.com`, 필요 시 `<svc>-api.`) | 무료 인증서 범위. 차트 schema로 강제 (§4-4) |
| D3 | apex·`www` | **지금은 레코드 없음** | 쓸 곳이 생기면 그때 |
| D4 | 터널 관리 방식 | **원격 관리**(대시보드 설정 + 토큰) — 기존 00 §4 결정 유지 | 서버에는 토큰만. 라우팅 규칙은 이 문서 §3에 기록해 git에서 추적. **Cloudflare 계정은 라우팅·Host·헤더를 통제하는 신뢰 주체**(2FA로 보호). 계정이 탈취돼도 클러스터 안에서는 NGINX(=Ingress가 있는 호스트)까지만 닿도록 cloudflared 나가는 통신을 제한 (§4-2). 남는 위험은 §8 |

> D1은 실수 방지 장치(두 단계 등록)이지 강한 접근 통제 경계가 아님. 공개 여부의 실제 경계는 "Ingress는 관리자만 만든다" + NGINX 기본 404

## 2. 구성

```mermaid
flowchart LR
    U["사용자"] -->|"HTTPS sample.jsnspace.com"| CF["Cloudflare<br/>TLS · WAF · Rate Limit"]
    CF -->|"터널 (서버가 연 연결)"| CFD
    subgraph K["u-server k3s"]
        subgraph ING["ingress namespace"]
            CFD["cloudflared<br/>(나가는 통신: 공인 IP 7844, NGINX:80만)"] -->|"HTTP, Host 유지"| NGX["NGINX Ingress<br/>real-ip: CF-Connecting-IP"]
        end
        NGX -->|"Host = sample.jsnspace.com"| SVC["svc-sample<br/>frontend / backend"]
        NGX -.->|"등록 안 된 Host"| X404["404"]
    end
```

- 서버로 **들어오는 포트는 여전히 없음**. cloudflared가 Cloudflare로 나가는 연결(QUIC UDP 7844, 실패 시 HTTP/2 TCP 7844)만 맺음
- Cloudflare → cloudflared 구간은 터널이 암호화. cloudflared → NGINX는 클러스터 안 HTTP (SSL 모드 설정과 무관)

## 3. Cloudflare 설정 (사용자가 대시보드에서, 값은 여기 기록)

### 3-0. 완료된 기본 설정 (2026-12-10, 사용자 대시보드 작업)
| 위치 | 설정 | 확인 |
|---|---|---|
| Registrar | `jsnspace.com` 구매 (1년, 원가) | RDAP 등록 상태, NS `ernest`·`cass`.ns.cloudflare.com |
| 계정 → Profile → Authentication | 2단계 인증(2FA) | 사용자 확인 |
| DNS → Settings | **DNSSEC 켬** | `dig DS jsnspace.com` → DS 레코드(키 태그 2371, 알고리즘 13) 게시 확인 |
| SSL/TLS → Edge Certificates | **Always Use HTTPS** 켬, **Minimum TLS Version 1.2** | 사용자 확인 |
| SSL/TLS → Edge Certificates | Universal SSL (`jsnspace.com`, `*.jsnspace.com`) Active | 사용자 확인 |
| DNS 레코드 | **없음** (서비스마다 터널 Public hostname으로 생성, D1) | `dig jsnspace.com` 응답 없음 |

### 3-1. 터널 (Zero Trust → Networks → Tunnels)
| 항목 | 값 |
|---|---|
| 이름 | `u-server` |
| 종류 | Cloudflared, 원격 관리 |
| Published application route (옛 이름 Public hostname) | `sample.jsnspace.com` → Service URL `http://nginx-ingress-controller.ingress.svc.cluster.local:80` (Additional settings 기본값 = 원래 Host 유지) |
| 터널 ID | 대시보드 `u-server` 행. DNS CNAME 대상 `<터널 ID>.cfargotunnel.com` |
| 나머지 요청 | 기본 catch-all `http_status:404` |
| 토큰 | 대시보드 설치 명령 안의 토큰 → **채팅에 붙이지 않음**. 클립보드 → `bootstrap/06-cloudflared-token.sh`가 `~/.infra-secrets/cloudflared.env`(600) 저장 + SealedSecret 생성 + 클립보드 비움 (§4-1) |

### 3-2. 보안 규칙 (도메인 → Security → **Security rules**, 옛 이름 WAF)
| 항목 | 값 |
|---|---|
| 관리형 규칙 | 무료 관리형 규칙셋 켬 (기본) |
| Rate Limiting (무료 1개, `api-rate-limit`, ✅ 배포) | `starts_with(http.request.uri.path, "/api")` → IP당 **10초에 100회** 초과 시 10초 차단. 무료 플랜은 규칙 1개·10초 집계·10초 차단이고 표현식에 `http.host`를 쓸 수 없음(경로 기반만) → **zone 안 모든 서비스가 같은 IP 카운터를 공유** (수용). 실제 서비스의 로그인·업로드 경로가 생기면 그 경로로 좁힘 |
| Bot Fight Mode | **끔** (UptimeRobot·에이전트 `curl` 확인이 막힐 수 있음) |
| 업로드 상한 | 무료 플랜 100MB, NGINX·앱 95MB (기존 차트 값) |

## 4. 서버 쪽 변경 (infra 저장소)

### 4-1. 터널 토큰 → SealedSecret
- `bootstrap/06-cloudflared-token.sh` (관리자 맥에서 사용자가 실행):
  1. `set -euo pipefail`, **`set -x` 금지**, `umask 077`, `trap`으로 **성공·실패 모두 클립보드 비움**(`pbcopy < /dev/null`)과 임시 파일 삭제
  2. `pbpaste`로 토큰을 읽어 형식만 검사(base64 JSON에 `a`,`t`,`s` 키). **화면에 출력하지 않음** (명령 인자로도 넘기지 않음: 파이프·파일만)
  3. `~/.infra-secrets/`(700) 아래 `cloudflared.env`에 `TUNNEL_TOKEN=…` 저장 (600)
  4. `kubectl create secret generic cloudflared-token -n ingress --from-env-file … --dry-run=client -o yaml | kubeseal --cert ../infra-apps/sealed-secrets-cert.pem --scope strict -o yaml` → `platform/cloudflared/sealed-token.yaml`
- **토큰 교체(유출 의심 시)**: ① 대시보드(또는 API)에서 토큰 회전 ② **기존 커넥터 전부 강제 연결 해제**(회전만으로는 이미 붙은 커넥터가 유지됨, 대시보드 Connectors에서 확인) ③ 스크립트 재실행 → 커밋 → ArgoCD 반영 ④ `kubectl rollout restart deploy/cloudflared` (Secret 환경변수는 실행 중 프로세스에 반영되지 않음) ⑤ 대시보드 커넥터 목록에 새 파드 1개만 있는지 확인. 정확한 메뉴는 구축 시 확인해 여기 기록

### 4-2. `platform/cloudflared/` + `platform/apps/cloudflared.yaml` (project `platform`, namespace `ingress`, prune·selfHeal)
**Deployment `cloudflared`**
- 이미지 `cloudflare/cloudflared:2026.11.2@sha256:55c7e3e8…a3af6` (2026-11-23, 2주 이상 된 최신. 구축 시 digest 재확인)
- `automountServiceAccountToken: false` (API 접근 불필요)
- `args: [tunnel, --no-autoupdate, --metrics, 0.0.0.0:2000, run]`, `TUNNEL_TOKEN`은 Secret에서
- replicas 1, `strategy: RollingUpdate maxUnavailable 0 / maxSurge 1` (새 연결이 붙은 뒤 옛 파드 종료)
- PSS restricted 충족: `runAsNonRoot`, `runAsUser 65532`, `readOnlyRootFilesystem`, `allowPrivilegeEscalation false`, `capabilities drop ALL`, `seccompProfile RuntimeDefault`
- probe: `/ready`는 **Cloudflare 연결 상태**를 보므로 외부 장애 때 재시작이 반복되지 않게 여유를 둠 → startupProbe `/ready` (10초 × 30회), readiness `/ready` (10초, 3회), liveness `/ready` (30초 × 10회 = 5분 연속 실패 시 재시작). Ready는 NGINX·앱 정상까지 뜻하지 않음 (외부 확인은 UptimeRobot)
- 메트릭 서버(2000)는 probe용으로 파드 IP에 열림. 들어오는 통신은 NetworkPolicy로 막지만 **cloudflared 자신의 localhost는 못 막음** → 원격 설정으로 `localhost:2000`을 공개할 수 있음 (§8, Cloudflare 계정 신뢰에 포함)
- 자원: requests 20m/64Mi, limits memory 128Mi (01 §15)
- 라벨 `app.kubernetes.io/name: cloudflared`

**NetworkPolicy (ingress namespace)**
기존 `platform/netpol/platform-ingress.yaml`의 ingress namespace `same-namespace-only`(같은 namespace의 모든 파드·포트 허용)는 **삭제하고 아래로 교체** (허용 정책을 추가만 하면 합집합이 되어 좁혀지지 않음). argocd namespace 정책은 그대로.

| 정책 | 대상 | 허용 |
|---|---|---|
| `default-deny` | ingress 전체 | 들어오고 나가는 것 모두 차단 |
| `nginx-in` | nginx-ingress | **cloudflared 파드에서 TCP 80만** (kubelet probe는 노드 출발이라 별도) |
| `cloudflared-in` | cloudflared | 없음 (메트릭 2000은 kubelet probe만) |
| `allow-dns` | ingress 전체 | kube-dns 53 UDP·TCP |
| `cloudflared-egress` | cloudflared | `nginx-ingress` 파드 80 / 인터넷 `0.0.0.0/0` **except** `10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 100.64.0.0/10, 169.254.0.0/16, 127.0.0.0/8` 의 **7844 TCP·UDP**. 443은 처음엔 허용하고, 빼도 터널이 정상(재연결·재시작 포함)이면 **제거** (구축 시 판단, 결과 기록) |
| `nginx-egress` (편차 #19, ingress 부분) | nginx-ingress | `tenant=true` namespace의 frontend·backend 8080 / `storage`/garage 3900 / **API 서버: `10.43.0.1/32` 443 + `192.168.64.2/32` 6443 둘 다** (ClusterIP DNAT 전후, Alloy 정책과 동일) |

- `10.0.0.0/8` 제외에 파드·서비스 대역이 모두 들어가므로 ClusterIP로 인터넷 허용 규칙을 우회할 수 없음
- NGINX의 API 접근은 **NGINX 파드 재시작 후 Ingress list/watch 정상**으로 확인 (정책 적용 순서·DNAT 체인 실측)
- 결과: 대시보드에서 `garage.storage:3900`·`argocd-server` 같은 내부 주소를 라우팅해도 연결 불가. 클러스터 안에서 닿는 것은 **NGINX(=Ingress가 있는 호스트)와 cloudflared 자신의 localhost뿐**
- argocd namespace 나가는 통신은 여전히 열림 → 편차 #19는 **부분 해소**로 기록

### 4-3. NGINX 설정 (`platform/nginx-ingress/values.yaml`의 `controller.config.entries`)
```yaml
real-ip-header: "CF-Connecting-IP"
set-real-ip-from: "10.42.0.0/16"   # 파드 대역 (NGINX에 들어올 수 있는 파드는 NetworkPolicy로 cloudflared뿐)
```
- 등록 안 된 Host → NGINX 기본 서버 404 (F5 기본 동작, 구축 시 확인)
- 접근 로그의 클라이언트 IP가 실제 사용자 IP가 됨 → Loki에 14일 보관 (개인정보: 토이 프로젝트 수용, 공통 보안 문서에 기록)

### 4-4. 서비스 차트·sample
- `values.schema.json` `platform.host` pattern: `^[a-z0-9]([a-z0-9-]{0,40}[a-z0-9])?\.jsnspace\.com$` (한 단계 서브도메인만, 도메인 고정)
- `tenants/sample/application.yaml`: `host: sample.jsnspace.com`
- 템플릿의 `example.com` 주석·문서 표기를 `jsnspace.com`으로

### 4-5. 에이전트
- `agent/CLAUDE.service.md` 배포 절차 8단계에 `curl -fsS https://<svc>.jsnspace.com/` 확인 추가 (읽기만, 거부 규칙 변경 없음)

## 5. 순서

| # | 누가 | 작업 | 확인 |
|---|---|---|---|
| 1 | 사용자 | 대시보드에서 터널 `u-server` 생성 (**Public hostname은 아직 추가 안 함**), 토큰을 클립보드로 복사 후 `! bash bootstrap/06-cloudflared-token.sh` | `~/.infra-secrets/cloudflared.env` 600, sealed 파일 생성 |
| 2 | 나 | §4-2·4-3·4-4 커밋 → ArgoCD 반영 | cloudflared Ready, 대시보드 터널 **HEALTHY**, 로그 "Registered tunnel connection" 연결 수 확인 |
| 3 | 나 | NetworkPolicy 시험 (§6 ③) | 표대로 |
| 4 | 사용자 | Public hostname `sample.jsnspace.com` 추가 (DNS 자동 생성), WAF·Rate Limit 설정 (§3-2) | `dig sample.jsnspace.com` → Cloudflare IP |
| 5 | 나 | 외부 시험 (§6 ①②④~⑧) | 전부 통과 |
| 6 | 사용자 | ⏸️ 보류 — UptimeRobot: `https://sample.jsnspace.com/api/visits` 5분, 알림 메일. 잠자기 정지(결정 12)를 감안해 연속 실패 시 알림 | 시험 알림 수신 |
| 7 | 나 | 01·00·README 갱신 (§7), 메모리 | — |

## 6. 시험 (통과 기준)

| # | 시험 | 기대 |
|---|---|---|
| ① | `curl -sI https://sample.jsnspace.com/` · `/api/visits` | 200. 응답 헤더·NGINX 기본 오류 페이지(⑤)에 `nginx/<버전>` 문자열 없음 (`server_tokens off` 효과는 오류 본문으로 확인) |
| ② | `curl -sI http://sample.jsnspace.com/` | 301 → `https://` |
| ③ | **NetworkPolicy (대조군 포함)**. 시험용 수신 서버 2개(`policy-test` ns — `tenant=true` 라벨, NetworkPolicy 없음: R1 = `app.kubernetes.io/component: backend` 라벨 + 8080, R2 = 라벨 없음 + 8080)를 목적지로 써서 **목적지 정책 때문에 실패하는 거짓 성공을 배제**. 출발: ⓐ `policy-test`의 대조 파드 ⓑ ingress ns에 cloudflared 라벨을 단 시험 파드 ⓒ ingress ns의 라벨 없는 파드 ⓓ nginx 라벨 시험 파드 | ⓐ→수신 서버(Pod IP·ClusterIP) **성공**(대조군) / ⓑ→수신 서버 Pod IP·ClusterIP, 노드 `192.168.64.2`의 443·6443·10250, 호스트 `192.168.64.1`, `100.83.162.35:22` **실패**, ⓑ→NGINX 80 성공, 공인 IP 7844 성공 / ⓒ→NGINX 80 **실패**, 인터넷 실패 / ⓓ→R1 8080 성공, R2 8080 **실패**, 인터넷 실패. **NGINX 파드 재시작 후 Ingress 반영 정상**. 시험 파드·수신 서버 삭제 |
| ④ | 등록 안 된 호스트: `nothere.jsnspace.com` | NXDOMAIN (DNS 단계에서 끝남) |
| ④-2 | **터널 catch-all**: DNS에만 임시 CNAME `t-catchall` → 터널(Public hostname 규칙 없음) | 404 (cloudflared catch-all). 확인 후 레코드 삭제 |
| ⑤ | NGINX 기본 404: 임시 hostname `t404.jsnspace.com`을 터널 규칙에 추가(→ NGINX) → 요청 → 삭제 | NGINX 404 (Ingress 없는 Host는 공개되지 않음) |
| ⑥ | **실제 사용자 IP·헤더**: 임시 echo 서비스(③의 R1 재사용: `policy-test`(tenant=true), 라벨 `component: backend`, 8080 — NGINX egress 허용 조건과 일치) + Ingress `echo-test.jsnspace.com` + 임시 Public hostname, 시험 후 전부 삭제. 요청: ⓐ 일반 ⓑ `CF-Connecting-IP: 1.2.3.4`·`X-Forwarded-For: 1.2.3.4`·`X-Real-IP: 1.2.3.4` 위조 ⓒ `X-Forwarded-Proto: http`·`X-Forwarded-Host: evil.example` 위조 | 앱이 받는 `X-Real-IP`·XFF 마지막 값 = 내 공인 IP (위조값이 클라이언트 IP로 쓰이지 않음), NGINX 접근 로그(Loki)도 내 공인 IP. `X-Forwarded-Proto`·`X-Forwarded-Host`가 위조값 그대로 전달되는지 기록 → 전달되면 앱이 이 헤더를 신뢰하지 않도록 서비스 규칙에 명시 (§8) |
| ⑦ | 업로드 상한: `/api/hello`에 96MiB POST | 413, **NGINX 접근 로그에 413 기록**으로 발생 위치 확인 (앱 로그에는 없음) |
| ⑧ | Rate Limit: `/api/visits`에 초당 15회로 40초 지속 | 카운터 반영 지연을 감안해 **일정 시간 뒤 429**, 중단 후 회복. Cloudflare Security Events에 규칙 기록 |
| ⑨ | 서버 노출: §5-3 재실행 (NodePort·hostPort 없음, Tailscale·호스트 측 포트 닫힘) | 변화 없음 |
| ⑩ | 재시작 내성: cloudflared 파드 삭제, (선택) VM 재부팅 | 자동 재연결, 사이트 복구 |
| ⑩-2 | **외부 단절 복구** (공개 전, 순서 3에서): `cloudflared` Application 자동 동기화를 잠시 끔 → `cloudflared-egress`에서 7844를 빼도록 정책 수정(허용 정책은 합집합이라 차단 정책 추가로는 못 막음) → 대시보드·로그로 **실제 단절 확인** → 2분 뒤 자동 동기화 복원(selfHeal이 정책 복구) | 단절 중 재시작 폭주 없음(liveness 5분 여유), 복구 후 자동 재연결, 정책이 git과 일치 |
| ⑪ | 토큰 미노출: `git log -p`·작업 출력·Loki에 토큰 문자열 없음 (`grep -c` 개수만 확인) | 0 |

## 6-1. 구축 결과 (2026-12-10)

| # | 결과 |
|---|---|
| 설치 | cloudflared 2026.11.2, QUIC 연결 4개(서울 icn01·05·06·07), 경고 없음 |
| ① | ✅ `/`·`/api/visits` 200 (HTTP/2), 응답에 `server: cloudflare`만, NGINX 버전 없음 |
| ② | ✅ HTTP → 301 `https://` |
| ③ | ✅ **46개 전부 기대대로**. 대조군(정책 없는 namespace) 7개 성공으로 거짓 성공 배제. cloudflared: NGINX 80·CF 7844만 성공, 앱·Garage·ArgoCD·노드(443·6443·10250)·호스트 맥·Tailscale·인터넷 80 차단. NGINX: tenant 앱(R1)·Garage·API 성공, 라벨 없는 대상(R2)·ArgoCD·인터넷 차단. 같은 namespace 비인가 파드 → NGINX·cloudflared 메트릭 차단. NGINX 재시작 후 Ingress 반영 정상 |
| 443 제거 | ✅ 443 없이 터널·원격 설정 정상 (사전 점검만 "degraded transport", API 연결 실패 표시) → **7844만 허용** |
| ④ | ✅ `nothere.`·apex: DNS 레코드 없음 |
| ④-2 | ✅ DNS만 있는 `t-catchall` → 404 (터널 catch-all). 처음 530/1033은 CNAME 대상 터널 ID 오류 → 수정 후 통과, 레코드 삭제 |
| ⑤ | ✅ 터널 route는 있고 Ingress는 없는 호스트 → NGINX 404, 버전 표시 없음 |
| ⑥ | ✅ 앱이 받는 `X-Real-IP` = 실제 IP. `CF-Connecting-IP` 위조 → **Cloudflare가 403(1000)으로 거부**. `X-Forwarded-For` 위조 → 맨 앞에 위조값이 남음(`1.2.3.4,<실제>,<실제>`) → **앱은 XFF를 쓰지 않음**. `X-Forwarded-Host` 위조 → NGINX가 덮어씀. `X-Forwarded-Proto`는 **항상 `http`** (위조값도 덮어씀), 실제 scheme은 `CF-Visitor` → 앱 규칙에 반영 (`agent/CLAUDE.service.md`) |
| 실제 IP | ✅ NGINX 접근 로그 클라이언트 IP = 내 공인 IP |
| ⑦ | ✅ 96MiB POST → 413, NGINX 로그에 413 |
| ⑧ | ✅ 초당 20회 30초 → **7초째부터 429** (600건 중 384건), 제한 중 `/`(프론트엔드)는 200, 15초 뒤 회복. (규칙 배포 전 시험 1,500건은 전부 200 → 규칙 미배포였음) |
| ⑨ | 노드·hostPort·Service 변화 없음 (Service는 모두 ClusterIP 유지, 들어오는 포트 없음) |
| ⑩ | ✅ 파드 삭제·재시작 후 자동 재연결 |
| ⑩-2 | ✅ 7844 차단 → **기존 연결은 유지됨**(conntrack: 정책 변경은 새 연결부터) → 차단 상태에서 파드 재시작 → 연결 실패(startup 503), 재시작 0회 → 정책 복구 후 자동 연결. ArgoCD selfHeal이 정책을 git과 일치시킴 |
| ⑪ | ✅ 토큰 문자열: infra·infra-apps git 기록, 대화 기록, cloudflared 로그, 작업 폴더 모두 0건 |
| UptimeRobot | ⏸️ **보류** (2026-12-10 사용자 결정: 지금은 sample뿐. 실제 사용자가 있는 첫 서비스 공개 때 설정) |

### 구축 중 발견
| 발견 | 조치 |
|---|---|
| NetworkPolicy 변경은 **이미 맺어진 연결을 끊지 않음** (conntrack) | 토큰 유출 대응(§4-1)에 파드 재시작이 이미 포함. 정책으로 "즉시 차단"을 기대하지 않음 |
| F5 NGINX Ingress 기본값이 사용 통계 전송(`-enable-telemetry-reporting=true`) | `controller.telemetryReporting.enable: false` (나가는 통신도 정책으로 차단) |
| 차트 schema(host 패턴)와 sample host 값을 한 커밋에 바꾸자 `svc-sample`이 잠시 `Unknown`(새 차트 + 옛 Application 값) | `tenants` 앱 동기화 후 자동 해소. 이후 schema를 좁힐 때는 값 먼저, schema 나중 |
| Cloudflare 대시보드 이름 변경: 터널 Public hostname → **Published application** route(Service URL에 `http://` 포함), WAF → **Security rules** | 이 문서 §3에 반영 |
| 무료 Rate Limit은 저장만 하고 **Deploy** 안 하면 동작 안 함 | 시험으로 확인 |

## 6-2. sample 공개 종료 (2026-12-10)
- **외부 공개 종료** (2026-12-10 사용자 결정: 검증 완료, 공개 시 `/api/hello`가 누구나 DB에 기록 가능. 터널 route·DNS 삭제, 클러스터의 `svc-sample`은 파이프라인 재검증용으로 유지. 다시 공개하려면 route만 추가)
- 확인: `sample.jsnspace.com` DNS 없음, 접속 불가. cloudflared 원격 설정 = catch-all 404만 (`version=4`). `svc-sample` Synced/Healthy
- 이후 상태: 공개된 서비스 없음. 터널·cloudflared·NetworkPolicy·Cloudflare 규칙은 그대로 (다음 서비스는 Ingress + route 추가만)

## 7. 문서 갱신 (구축 후)
- 01: §1 결정 8 해소(→ 결정 19: 도메인·D1~D4), §2 표, §4·§6 그림 `example.com` → `jsnspace.com`, §5-1, §10 표(cloudflared·NGINX egress), §17 단계 6, §20 결과·편차, 변경 이력 v4.0
- 00: §4 Cloudflare 표 (DNS 행: 와일드카드 → 서비스별), 체크리스트, 실제 사용자 IP 로그 보관
- 04: `media.` 공개는 첫 미디어 서비스 때 (미룸 사유)
- README: 상태·결정 기록

## 8. 위험과 대응

| 위험 | 대응 |
|---|---|
| 터널 토큰 유출 → 다른 곳에서 커넥터를 띄워 트래픽 일부를 가로챔 | `~/.infra-secrets/`·SealedSecret에만. 유출 의심 시 §4-1 토큰 교체 절차(회전 + 기존 커넥터 강제 해제 + 재시작) |
| Cloudflare 계정 탈취 (계정 = 신뢰 주체) | 2FA. 클러스터 안 도달 범위는 NGINX와 cloudflared 자신의 localhost(메트릭·`/debug` 정보)뿐. **남는 위험(수용)**: 공개 서비스 트래픽 조작·차단, Host 헤더 변경으로 다른 Ingress 호스트 선택(모두 공개 대상이라 추가 노출은 없음), 메트릭 정보 노출, 터널 자체를 다른 곳으로 돌림 |
| 공개 후 앱 취약점이 바로 인터넷에 노출 | WAF 관리형 규칙·Rate Limit, 앱 파드 egress 기본 차단(기존), DB는 앱 계정 권한만 |
| 호스트 맥 잠자기 → 사이트 중단 | 결정 12 수용. 장시간 정지는 heartbeat가 알림. 외부 접속만 안 되는 장애는 UptimeRobot 도입 전까지 알림 없음 (보류, 수용) |
| `X-Forwarded-Proto`가 `http`로 전달될 수 있음 (cloudflared→NGINX가 HTTP) | 구축 시 실측. 앱이 절대 URL·Secure 쿠키를 만들 때 문제가 되면 NGINX 설정으로 `CF-Visitor`/원래 값 전달 검토 |

## 9. 되돌리기
- **항상 먼저 비공개로 (필수)**: 대시보드에서 Public hostname 삭제(DNS 레코드도 삭제). 커넥터까지 내리려면 git에서 `replicas: 0` 커밋 (수동 `kubectl scale`은 ArgoCD selfHeal이 되돌리므로 쓰지 않음)
- 서버: `platform/apps/cloudflared.yaml` revert → ArgoCD prune
- NetworkPolicy가 문제를 일으키면 **비공개 상태에서** 필요한 허용만 보정 (정책 전체 revert로 egress를 통째로 여는 것은 공개 상태에서 하지 않음)
