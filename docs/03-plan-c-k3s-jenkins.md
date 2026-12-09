# 추천안 C: Jenkins 학습형

> ⚠️ **참고용 (미선택)**: 2026-12-04 A안이 선택되었습니다. 이 문서는 v1 상태로, Codex 검수 반영 사항(ServiceLB 비활성화, 복구 키트, RBAC 등)이 적용되어 있지 않습니다. 최신 설계는 [01-plan-a](01-plan-a-k3s-nginx-argocd.md)를 보세요.

> **k3s + NGINX Ingress + Jenkins(CI, 클러스터 안) + ArgoCD(CD) + Cloudflare Tunnel**

A안에서 **CI(빌드)만 GitHub Actions 대신 Jenkins**로 바꾼 구성입니다. Jenkins를 쓰는 회사의 실무 흐름을 그대로 경험할 수 있지만, 빌드가 u-server 안에서 돌기 때문에 자원을 가장 많이 씁니다. 공통 보안 기준은 [00-common-security.md](00-common-security.md), NAS는 [04-nas-storage.md](04-nas-storage.md)를 따릅니다.

## 1. 구성 요소

| 역할 | 도구 | 설명 |
|---|---|---|
| 컨테이너 관리 | **k3s** | `--disable traefik` |
| 요청 라우팅 | **NGINX Ingress Controller** | A안과 같음 |
| 외부 공개 | **cloudflared** | A안과 같음 |
| CI (빌드) | **Jenkins** (k3s 안에 Helm으로 설치) | 빌드할 때마다 **임시 에이전트 파드**를 띄웠다가 끝나면 삭제 |
| 이미지 빌드 | **BuildKit** (rootless) 또는 **Kaniko** | Docker 데몬 없이 파드 안에서 이미지 빌드 |
| CD (배포) | **ArgoCD** | A안과 같음 |
| GitHub → Jenkins 트리거 | **Polling** 또는 **Cloudflare Tunnel webhook** | 아래 4번 참고 |
| 이미지 저장소 | **GHCR** | |
| NAS | **Garage** | 서비스별 버킷과 키 |

## 2. 전체 구성도

```mermaid
flowchart TB
    USER["👤 사용자"]
    DEV["👨‍💻 개발자"]

    subgraph GH["GitHub"]
        APP["앱 저장소"]
        INFRA["인프라 저장소 (1_infra)"]
        GHCR[("GHCR")]
    end

    subgraph CF["☁️ Cloudflare"]
        DNS["DNS · TLS · WAF"]
        ACC["Access<br/>jenkins. / argocd. 보호"]
        TUN["Tunnel"]
    end

    subgraph VM["🐧 u-server (Ubuntu VM)"]
        subgraph K3S["k3s"]
            CFD["cloudflared"]
            NGX["NGINX Ingress"]
            subgraph CI["ns: jenkins"]
                JK["Jenkins Controller"]
                AG["빌드 에이전트 파드<br/>(임시: node / jdk / buildkit)"]
            end
            ARGO["ArgoCD"]
            subgraph NS1["ns: svc-app1"]
                FE1["frontend (nginx)"]
                BE1["backend"]
                DB1[("PostgreSQL")]
            end
            NAS["Garage (NAS)<br/>ns: storage"]
        end
    end

    USER --> DNS --> TUN
    DEV -->|push| APP
    DNS --> ACC --> TUN
    TUN -.->|터널| CFD --> NGX
    NGX --> FE1
    NGX -->|/api| BE1
    NGX -->|jenkins.example.com| JK
    NGX -->|argocd.example.com| ARGO
    BE1 --> DB1
    BE1 --> NAS
    APP -->|"webhook (/github-webhook/ 경로만 허용)"| DNS
    JK -->|"빌드 요청"| AG
    AG -->|"clone"| APP
    AG -->|"이미지 push"| GHCR
    AG -->|"태그 갱신 커밋"| INFRA
    ARGO -->|"감시"| INFRA
    ARGO -->|"동기화"| NS1
```

## 3. 배포 흐름 (CI/CD)

```mermaid
sequenceDiagram
    autonumber
    participant DEV as 개발자
    participant APP as 앱 저장소 (GitHub)
    participant JK as Jenkins (k3s)
    participant AG as 에이전트 파드 (임시)
    participant GHCR as GHCR
    participant INFRA as 인프라 저장소
    participant ARGO as ArgoCD
    participant K3S as svc-app1

    DEV->>APP: push (main)
    APP->>JK: webhook (Cloudflare Tunnel 경유)
    JK->>AG: Jenkinsfile 실행 → 에이전트 파드 생성
    AG->>APP: git clone
    AG->>AG: 테스트 (npm test / gradle test)
    AG->>AG: BuildKit으로 이미지 빌드
    AG->>GHCR: 이미지 push (:git-sha)
    AG->>INFRA: 이미지 태그 갱신 커밋
    AG-->>JK: 완료 (에이전트 파드 삭제)
    ARGO->>INFRA: 변경 감지
    ARGO->>K3S: 롤링 업데이트
```

### Jenkinsfile 골격
```groovy
pipeline {
  agent {
    kubernetes {
      yaml '''
        spec:
          containers:
          - name: jdk
            image: eclipse-temurin:21-jdk
            command: [sleep]
            args: [infinity]
          - name: buildkit
            image: moby/buildkit:rootless
            securityContext: { seccompProfile: { type: Unconfined }, appArmorProfile: { type: Unconfined } }
          resources: { limits: { memory: 2Gi } }
      '''
    }
  }
  environment { IMAGE = "ghcr.io/<owner>/app1-backend:${env.GIT_COMMIT}" }
  stages {
    stage('Test')  { steps { container('jdk') { sh './gradlew test' } } }
    stage('Build & Push') {
      steps { container('buildkit') {
        sh 'buildctl-daemonless.sh build --frontend dockerfile.v0 --local context=. --local dockerfile=. --output type=image,name=$IMAGE,push=true'
      } }
    }
    stage('Bump tag') {
      steps { withCredentials([string(credentialsId: 'infra-repo-token', variable: 'T')]) {
        sh '...kustomize edit set image ... && git push'
      } }
    }
  }
}
```

## 4. GitHub → Jenkins 트리거 방식

| 방식 | 동작 | 보안 |
|---|---|---|
| **Polling** (시작 추천) | Jenkins가 1~5분마다 GitHub를 확인 | 외부 노출 없음 ⭐ |
| **Webhook** | GitHub이 push 즉시 `jenkins.example.com/github-webhook/`을 호출 | Jenkins UI는 Cloudflare Access로 보호하고, **webhook 경로만 Access 예외** 처리 + GitHub webhook secret 검증 |

## 5. 이 안의 보안 포인트

| 위험 | 대응 |
|---|---|
| Jenkins는 플러그인 취약점이 잦음 | 플러그인을 최소로 설치하고 정기 업데이트. **UI는 반드시 Cloudflare Access 뒤에 둠** |
| 빌드 파드가 이미지 빌드 권한을 가짐 | Docker 소켓 마운트(`/var/run/docker.sock`)와 privileged 금지 → **rootless BuildKit/Kaniko** 사용 |
| 빌드 파드가 다른 서비스에 접근 | `jenkins` namespace에 NetworkPolicy 적용. 외부(GitHub, GHCR, 패키지 저장소)로 나가는 것만 허용, `svc-*`/`storage`로는 차단 |
| 자격 증명 보관 | Jenkins Credentials에 보관하고, 인프라 저장소 토큰은 해당 저장소 쓰기 권한만 부여 |
| Jenkins 자체 권한 | Jenkins ServiceAccount는 `jenkins` namespace 안에서 파드 생성 권한만 가짐. 배포는 ArgoCD 담당 |

## 6. 자원 예산 ⚠️

| 구성 요소 | 메모리 |
|---|---|
| A안 플랫폼 (OS, k3s, NGINX, cloudflared, ArgoCD, Sealed Secrets, Garage) | 약 2.9GB |
| Jenkins Controller | 약 1.0~1.5GB |
| 빌드 에이전트 (빌드할 때만) | 약 1~2GB (Java/Gradle 빌드는 큼) |
| **플랫폼 합계 (빌드 중)** | **약 5~6GB** |
| 서비스 세트 수용량 | Node 백엔드 약 5개 / Java 백엔드 약 3개 |

> 빌드할 때 메모리가 순간적으로 치솟아 서비스 파드가 OOM으로 죽을 수 있습니다. 에이전트에 `limits`를 꼭 걸고, 동시 빌드 수를 1로 제한하세요.

## 7. 장단점

| 장점 | 단점 |
|---|---|
| Jenkins를 쓰는 회사의 실무 흐름을 경험 (Jenkinsfile, 에이전트, Credentials) | **자원 소모가 가장 큼** → 서비스를 적게 올릴 수 있음 |
| 빌드 시간과 횟수 제한이 없음 (GitHub Actions 무료 분량과 무관) | Jenkins 자체 운영(업데이트, 플러그인, 백업) 부담 |
| 사설 네트워크 안에서 빌드 가능 | 맥북이 꺼지면 CI도 함께 멈춤 |
| CD는 A안과 같아서 A안과 쉽게 오갈 수 있음 | webhook을 쓰면 외부 공개 지점이 하나 늘어남 |

## 8. 추천 활용법

- 처음부터 C안으로 가기보다는 **A안으로 운영하다가 Jenkins를 배우고 싶을 때 CI만 교체**하는 것을 추천합니다.
- 두 CI를 서비스별로 섞어 쓰는 것도 가능합니다. 예를 들어 app1은 GitHub Actions, app2는 Jenkins로 빌드해도 ArgoCD 배포 흐름은 같습니다.

## 9. 구축 순서

1. A안의 1~8단계를 먼저 완료 (GitHub Actions 대신 수동 태그 갱신으로 검증)
2. Jenkins 설치 (Helm, `jenkins` namespace, Kubernetes 플러그인)
3. `jenkins.example.com`에 Cloudflare Access 적용
4. Credentials 등록 (GHCR 토큰, 인프라 저장소 토큰)
5. Jenkinsfile 작성 → Polling으로 첫 빌드
6. (선택) webhook 전환과 Access 예외 경로 설정
