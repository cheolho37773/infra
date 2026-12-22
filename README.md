# infra

개인 홈 서버 한 대에서 여러 웹 서비스를 운영하기 위한 **플랫폼 저장소**입니다.
k3s(경량 Kubernetes) 위에 GitOps(ArgoCD) 방식으로 플랫폼을 구성하고, 서비스마다 같은 Helm 차트로 백엔드·프론트엔드·DB를 배포합니다.

> 공개 저장소입니다. 비밀값은 커밋하지 않고, 서버에 전달해야 하는 값은 **Sealed Secrets로 암호화한 암호문만** 커밋합니다.

## 저장소 구성

| 저장소 | 역할 | 누가 바꾸나 |
|---|---|---|
| **infra** (이 저장소) | 플랫폼 구성, 서비스 공통 Helm 차트, 서비스 온보딩, 설계 문서 | 관리자 |
| [infra-apps](https://github.com/cheolho37773/infra-apps) | 서비스별 배포 값(이미지 버전, 환경변수, 봉인된 비밀값) | 배포 봇(버전 기록), 서비스 에이전트(PR) |
| 서비스 저장소 (예: `sample-backend`, `jblog`) | 애플리케이션 코드, 버전 태그로 배포 시작 | 서비스 개발자·에이전트 |

ArgoCD는 두 저장소(`infra`, `infra-apps`)의 `main`을 감시하며, 바뀐 내용을 클러스터에 자동으로 반영합니다.

## 기술 스택

| 영역 | 사용 기술 |
|---|---|
| 서버 | macOS 호스트 위 UTM 가상 머신, Ubuntu |
| 컨테이너 오케스트레이션 | **k3s** (단일 노드) |
| 배포(CD) | **ArgoCD** (app-of-apps, 자동 동기화) |
| 빌드(CI) | **GitHub Actions** → GitHub Container Registry |
| 패키징 | **Helm** (서비스 공통 차트 + JSON Schema 값 검증) |
| 외부 공개 | **Cloudflare Tunnel** |
| 인그레스 | **F5 NGINX Ingress Controller** |
| 비밀값 | **Sealed Secrets** (git에는 암호문만) |
| 데이터베이스 | **PostgreSQL** (서비스마다 독립 인스턴스) |
| 오브젝트 스토리지 | **Garage** (S3 호환, 업로드 미디어) |
| 로그 | **Grafana Alloy** → **Loki** (서비스별 tenant 분리), **Dozzle** (관리자 실시간 화면) |
| 정책 | Kubernetes **NetworkPolicy**(기본 차단), **ValidatingAdmissionPolicy**, Pod Security Standards |
| 백업 | Kubernetes CronJob → **rclone**(암호화) → 클라우드 오브젝트 스토리지 |
| 알림 | ArgoCD Notifications(배포 결과 메일), 외부 heartbeat 감시, 외부 가동 감시(UptimeRobot) |

## 인프라 구성

```mermaid
flowchart TB
  user([사용자 브라우저]) --> cf[Cloudflare<br/>DNS · WAF · Tunnel]
  subgraph host[호스트 Mac]
    subgraph vm[Ubuntu VM]
      subgraph k3s[k3s 클러스터]
        cfd[cloudflared] --> ngx[NGINX Ingress]
        subgraph svc[서비스 namespace svc-*]
          fe[frontend] --> be[backend]
          be --> pg[(PostgreSQL)]
          lp[log-proxy]
        end
        ngx --> fe
        ngx --> be
        svc -.파드 로그.-> alloy
        be --> garage[(Garage S3<br/>미디어)]
        argocd[ArgoCD] -.동기화.-> svc
        alloy[Alloy] --> loki[(Loki)]
        lp -.서비스별 조회.-> loki
        backup[백업 CronJob] --> pg
        backup --> garage
      end
    end
  end
  cf <==>|아웃바운드 터널| cfd
  backup ==>|암호화 업로드| r2[(클라우드 백업 저장소)]
  argocd -.감시.-> gh[(GitHub<br/>infra · infra-apps)]
  k3s -.이미지 pull.-> reg[(Container Registry)]
```

- 서비스마다 독립 namespace(`svc-<이름>`)를 가지며, 기본 차단 NetworkPolicy 위에 필요한 통신만 허용합니다.
- 플랫폼 구성요소도 각자의 namespace에서 실행되고, 같은 방식으로 통신을 제한합니다.

## 배포 흐름

서비스 코드는 **버전 태그**를 push할 때만 배포됩니다. 태그 없는 push는 테스트만 실행합니다.

```mermaid
sequenceDiagram
  autonumber
  participant Dev as 서비스 저장소
  participant GA as GitHub Actions
  participant Reg as Container Registry
  participant Apps as infra-apps
  participant Argo as ArgoCD
  participant K as k3s
  Dev->>GA: vX.Y.Z 태그 push
  GA->>GA: 테스트 · 빌드 (main에 머지된 커밋만)
  GA->>Reg: 이미지 push (backend · frontend)
  GA->>Apps: 배포 봇이 이미지 tag+digest 커밋<br/>(이전 최고 버전보다 높을 때만)
  Argo->>Apps: 변경 감지
  Argo->>K: Helm 렌더링 → migration → backend → frontend
  Argo-->>Dev: 배포 결과 메일 (성공 · 실패 · 상태 이상)
```

- 환경변수 변경·롤백은 `infra-apps`에 PR로 올리며, PR 검사가 경로·형식·차트 렌더링을 확인합니다.
- 관리자 고정값(리소스, 보안 설정, 도메인 등)은 이 저장소의 `tenants/<svc>/application.yaml`이 값 파일보다 우선합니다.

## 운영 기능

| 기능 | 방식 |
|---|---|
| 로그 | 서비스별 tenant로 Loki에 14일 보관. 서비스 에이전트는 자기 서비스 로그만 조회. 관리자는 Dozzle 실시간 화면 |
| 배포 알림 | 서비스 배포 완료·반영 실패·상태 이상을 메일로 (본문은 허용된 필드만) |
| 감시 | 서버 생존 heartbeat, 디스크 사용량, 백업 성공 여부, 공개 서비스의 외부 접속 가능 여부를 외부 서비스로 감시 |
| 백업 | 매일 DB 덤프 + 미디어를 암호화해 클라우드에 보관, 복원 훈련으로 검증 |
| 롤백 | `infra-apps`에서 버전 커밋을 revert → ArgoCD가 이전 이미지로 되돌림 |
| 재해 복구 | 서버가 통째로 사라져도 git 저장소 + 암호화 백업 + 별도 보관한 복구 키트만으로 새 서버를 다시 세우는 절차와 도구. 실서비스 공개 전에 전체 복구 훈련으로 검증 |

## 디렉터리 구조

| 경로 | 내용 |
|---|---|
| `platform/apps/` | ArgoCD 루트 앱이 관리하는 플랫폼 Application 목록 (app-of-apps) |
| `platform/<구성요소>/` | 구성요소별 매니페스트·Helm 값 (argocd, nginx-ingress, cloudflared, storage, logging, backup, dozzle 등) |
| `charts/service/` | 서비스 공통 Helm 차트. `values.schema.json`이 허용 값을 강제 |
| `tenants/<svc>/` | 서비스 온보딩: Application(관리자 고정값), AppProject, RBAC, NetworkPolicy, 봉인된 DB 비밀값 |
| `bootstrap/` | OS·k3s·ArgoCD 설치, 새 서버 재구성(복구)용 도구, 운영 보조 스크립트 |
| `agent/` | 서비스 에이전트(AI 코딩 도구)용 작업 규칙과 배포 가이드 템플릿 |
| `docs/` | 설계·구축 기록·결정 기록 ([docs/README.md](docs/README.md)부터) |

## 문서

- 설계 기준: [docs/01-plan-a-k3s-nginx-argocd.md](docs/01-plan-a-k3s-nginx-argocd.md)
- 문서 색인과 결정 기록: [docs/README.md](docs/README.md)
- 서비스 배포 가이드(에이전트용): [agent/DEPLOY-GUIDE.md](agent/DEPLOY-GUIDE.md)
