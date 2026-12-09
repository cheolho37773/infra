# 추천안 B: 경량 시작형

> ⚠️ **참고용 (미선택)**: 2026-12-04 A안이 선택되었습니다. 이 문서는 v1 상태로, Codex 검수 반영 사항(ServiceLB 비활성화, 복구 키트, RBAC 등)이 적용되어 있지 않습니다. 최신 설계는 [01-plan-a](01-plan-a-k3s-nginx-argocd.md)를 보세요.

> **k3s(기본 Traefik) + GitHub Actions(CI + CD) + Tailscale + Cloudflare Tunnel**

구성 요소를 최소로 줄여 **가장 빨리 서비스를 띄우는** 구성입니다. 나중에 A안으로 단계적으로 올라갈 수 있습니다. 공통 보안 기준은 [00-common-security.md](00-common-security.md), NAS는 [04-nas-storage.md](04-nas-storage.md)를 따릅니다.

## 1. 구성 요소

| 역할 | 도구 | 설명 |
|---|---|---|
| 컨테이너 관리 | **k3s** | 기본 설치 그대로 (Traefik 포함) |
| 요청 라우팅 | **Traefik** (k3s 기본 Ingress) | 따로 설치할 필요 없음 |
| nginx | **frontend 컨테이너 안에서만** | 정적 파일 서빙 (`nginx-unprivileged`) |
| 외부 공개 | **cloudflared** | Cloudflare Tunnel |
| CI + CD | **GitHub Actions** | 빌드부터 배포(`kubectl apply`)까지 Actions가 모두 수행 |
| CI → 서버 접속 | **Tailscale GitHub Action** | runner가 잠시 tailnet에 참여해 k3s API(6443)에 접속 |
| 이미지 저장소 | **GHCR** | |
| NAS | **Garage** | 서비스별 버킷과 키 |
| 비밀값 | **Sealed Secrets** | |

## 2. 전체 구성도

```mermaid
flowchart TB
    USER["👤 사용자"]

    subgraph CF["☁️ Cloudflare"]
        DNS["DNS *.example.com<br/>TLS · WAF"]
        TUN["Tunnel"]
    end

    subgraph TS["🔒 Tailscale (사설망)"]
        ADMIN["관리자 맥북"]
        RUNNER["GitHub Actions runner<br/>(배포할 때만 잠시 참여, tag:ci)"]
    end

    subgraph VM["🐧 u-server (Ubuntu VM)"]
        API["k3s API :6443<br/>(Tailscale에서만 접근)"]
        subgraph K3S["k3s"]
            CFD["cloudflared"]
            TRF["Traefik (Ingress)"]
            subgraph NS1["ns: svc-app1"]
                FE1["frontend<br/>(nginx)"]
                BE1["backend<br/>(Node / Java)"]
                DB1[("PostgreSQL")]
            end
            subgraph NS2["ns: svc-app2"]
                FE2["frontend"]
                BE2["backend"]
                DB2[("PostgreSQL")]
            end
            subgraph NSS["ns: storage"]
                NAS["Garage (NAS)<br/>app1-files / app2-files"]
            end
        end
    end

    USER -->|HTTPS| DNS --> TUN
    TUN -.->|"터널 (VM → Cloudflare 방향으로 연결)"| CFD
    CFD --> TRF
    TRF --> FE1
    TRF -->|/api| BE1
    TRF --> FE2
    TRF -->|/api| BE2
    BE1 --> DB1
    BE2 --> DB2
    BE1 --> NAS
    BE2 --> NAS
    ADMIN -->|"SSH / kubectl"| API
    RUNNER -->|"kubectl (svc-* 권한만)"| API
    API --- K3S
```

## 3. 요청 흐름

```mermaid
flowchart LR
    U["사용자"] -->|"① HTTPS"| CF["Cloudflare<br/>TLS 종료 · WAF"]
    CF -->|"② 터널"| CFD["cloudflared"]
    CFD -->|"③ HTTP"| TRF["Traefik"]
    TRF -->|"④ Host=app1, /"| FE["frontend (nginx)"]
    TRF -->|"④ Host=app1, /api"| BE["backend"]
    BE -->|"⑤ SQL"| DB[("PostgreSQL")]
    BE -->|"⑥ S3 API"| NAS[("Garage<br/>app1-files")]
```

## 4. 배포 흐름 (Push 방식)

```mermaid
sequenceDiagram
    autonumber
    participant DEV as 개발자
    participant GH as 앱 저장소
    participant GHA as GitHub Actions runner
    participant GHCR as GHCR
    participant TS as Tailscale
    participant K3S as k3s API (u-server)

    DEV->>GH: push / PR merge (main)
    GH->>GHA: 워크플로 실행
    GHA->>GHA: 테스트 · 빌드 · 스캔
    GHA->>GHCR: 이미지 push (:git-sha)
    GHA->>TS: OAuth 키로 tailnet 참여 (tag:ci, 임시 노드)
    GHA->>K3S: kubectl set image (deployer SA, svc-app1만 허용)
    K3S->>GHCR: 새 이미지 pull
    K3S-->>GHA: rollout status 성공
    GHA->>TS: 작업이 끝나면 노드 자동 삭제
```

### 워크플로 골격
```yaml
name: deploy
on:
  push:
    branches: [main]
permissions:
  contents: read
  packages: write
jobs:
  build-deploy:
    runs-on: ubuntu-latest
    environment: prod                      # 수동 승인 단계도 걸 수 있음
    steps:
      - uses: actions/checkout@v4
      - uses: docker/login-action@v3
        with: { registry: ghcr.io, username: "${{ github.actor }}", password: "${{ secrets.GITHUB_TOKEN }}" }
      - uses: docker/build-push-action@v6
        with:
          push: true
          tags: ghcr.io/${{ github.repository }}:${{ github.sha }}
      - uses: tailscale/github-action@v3
        with:
          oauth-client-id: ${{ secrets.TS_OAUTH_CLIENT_ID }}
          oauth-secret: ${{ secrets.TS_OAUTH_SECRET }}
          tags: tag:ci
      - name: Deploy
        env:
          KUBECONFIG_DATA: ${{ secrets.KUBECONFIG_APP1 }}   # svc-app1 전용 ServiceAccount 토큰
        run: |
          echo "$KUBECONFIG_DATA" > kubeconfig && export KUBECONFIG=$PWD/kubeconfig
          kubectl -n svc-app1 set image deploy/backend backend=ghcr.io/${{ github.repository }}:${{ github.sha }}
          kubectl -n svc-app1 rollout status deploy/backend --timeout=180s
```

## 5. 이 안의 보안 포인트

| 위험 | 대응 |
|---|---|
| GitHub에 클러스터 접속 정보가 보관됨 | 서비스별 ServiceAccount 사용. 권한은 **해당 namespace의 Deployment 이미지 변경만** 허용 (Role: `deployments` get/patch). cluster-admin 금지 |
| CI가 서버 네트워크에 들어옴 | Tailscale ACL로 `tag:ci`는 **`u-server:6443`만** 접근 가능. SSH(22)는 차단 |
| 토큰 유출 | ServiceAccount 토큰은 만료 기간을 두고 발급해 주기적으로 교체. GitHub Environment 보호 규칙 사용 |
| 배포 이력 추적이 어려움 | GitHub Actions 실행 기록으로 추적. git으로 상태를 관리하지 않음 (A안과의 차이) |

## 6. 자원 예산

| 구성 요소 | 메모리 |
|---|---|
| OS + 여유 | 1.0GB |
| k3s + Traefik | 0.9GB |
| cloudflared + Sealed Secrets | 0.1GB |
| NAS (Garage) | 0.2GB |
| **플랫폼 합계** | **약 2.2GB** |
| 서비스 세트 수용량 | Node 백엔드 약 9개 / Java 백엔드 약 5~6개 |

## 7. 장단점

| 장점 | 단점 |
|---|---|
| 구성 요소가 가장 적어 **하루 안에 첫 서비스 배포 가능** | GitHub에 클러스터 접속 권한(제한적)을 두어야 함 |
| 메모리 사용이 가장 적음 | 배포 상태가 git에 남지 않음 (누가 `kubectl`로 수동 변경해도 알기 어려움) |
| CI/CD 전체를 GitHub Actions 하나로 이해 가능 | nginx를 Ingress로 써 보지 못함 (frontend 안에서만 사용) |
| A안으로 단계적 전환 가능 (ArgoCD 추가, Ingress 교체) | 서비스가 늘어날수록 워크플로마다 kubeconfig 관리가 번거로움 |

## 8. A안으로 올라가는 경로

```mermaid
flowchart LR
    B["B안<br/>Traefik + Actions push"] -->|"① ArgoCD 설치<br/>매니페스트를 git으로 이전"| B2["Actions는 빌드와 태그 커밋만"]
    B2 -->|"② NGINX Ingress 설치<br/>Ingress class 교체 후 Traefik 비활성화"| A["A안"]
    B2 -->|"③ Tailscale CI 키와 kubeconfig Secret 삭제"| A
```

## 9. 구축 순서

1. 공통 보안 기준 적용
2. k3s 설치 (`--secrets-encryption`, Traefik 포함 기본값)
3. Cloudflare Tunnel과 cloudflared 배포, 와일드카드 DNS 연결
4. Sealed Secrets, NAS(Garage) 배포
5. `svc-app1` namespace, deployer ServiceAccount, Role 생성
6. Tailscale OAuth 클라이언트와 ACL(`tag:ci → u-server:6443`) 설정
7. 앱 저장소에 워크플로 추가 → push → 배포 확인
8. DB와 NAS 백업, 복원 테스트
