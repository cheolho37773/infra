# 00. 보안 기준 v3.7 (A안 v3.7 기준)

> 상태 표기: ✅ 적용됨(날짜) · ⏳ 구축 시 적용 · 📝 운영 절차
> 세부 설계(통신 표, 권한 모델, 백업)는 [01-plan-a](01-plan-a-k3s-nginx-argocd.md)가 기준입니다. 이 문서와 다르면 01이 우선합니다.

## 0. 보안 경계

```mermaid
flowchart LR
    subgraph NET["인터넷"]
        U["사용자"]
        GH["GitHub / GHCR"]
    end
    subgraph CF["Cloudflare"]
        EDGE["DNS · TLS · WAF"]
    end
    subgraph TS["Tailscale (사설망)<br/>경계 = Tailscale ACL"]
        ADMIN["관리자 맥북"]
    end
    subgraph MAC["호스트: Intel 맥북 (FileVault)"]
        subgraph VM["u-server VM<br/>경계 = ufw (enp0s1)"]
            CFD["cloudflared<br/>(나가는 연결만)"]
            K3S["k3s<br/>경계 = RBAC · AppProject · NetworkPolicy · PSS"]
            SSHD["sshd<br/>공개키만"]
        end
    end

    U -->|HTTPS| EDGE
    EDGE -.->|"터널 (VM이 먼저 연결)"| CFD --> K3S
    ADMIN -->|"SSH 22 · kubectl 6443"| SSHD
    K3S -->|"git · 이미지 pull (나감)"| GH
```

| 경계 | 담당 | 막는 것 |
|---|---|---|
| Cloudflare | Tunnel, WAF | 서버 IP와 포트 직접 노출 |
| VM NIC (`enp0s1`) | **ufw** | NAT 쪽 접근 (호스트 맥 SSH 예외 1개만 허용) |
| Tailscale (`tailscale0`) | **Tailscale ACL(grants)** | 어떤 tailnet 기기가 어느 포트에 접근하는지. ufw는 이 경계를 막지 못합니다 (아래 2-3) |
| 클러스터 | RBAC, ArgoCD AppProject, NetworkPolicy, Pod Security | 서비스 간 침범, 권한 상승 |
| 저장소 | `infra`(사용자만. 에이전트는 규칙·거부 설정으로 수정 금지, 실수 방지만 — 결정 11) / `infra-apps`(값 파일만, ruleset) | CI나 에이전트를 통한 플랫폼 변조 |
| 에이전트 실행 환경 | (결정 11, v3.8) 격리 없음 — 사용자 맥 계정에서 실행. 규칙 문서 + `kubectl` 기본 = 에이전트 kubeconfig + 도구 거부 규칙으로 **실수 방지만**. 관리자 자격 증명 오용 위험은 감수 | 에이전트가 실수로 관리자 권한을 쓰는 것 ([01 §8-2](01-plan-a-k3s-nginx-argocd.md)) |

## 1. 호스트 맥북

| 항목 | 상태 | 조치 |
|---|---|---|
| FileVault | ⏳ | 켜기 (노트북 분실 시 VM 디스크 보호) |
| 잠자기 | ⏸️ 보류 | 잠자기 끄기는 보류 (A안 결정 12). 맥이 잠들면 서비스가 멈추는 것을 수용 |
| VM 자동 시작 | ⏳ | 맥 재부팅 시 VM 자동 기동 |
| 디스크 | ⏳ | 추가 가상 디스크 없음 → VM 안의 고정 크기 loop 파일시스템 `/srv/db`, `/srv/media` ([01 §11](01-plan-a-k3s-nginx-argocd.md)) |
| 호스트 용도 | ✅ | **서버 전용** (500GB, 다른 용도 없음) → 호스트 저장소가 다른 파일로 차는 위험 없음. VM 사용량은 약 70GiB(DB·NAS 포함) |
| VM 네트워크 | ✅ | NAT(`192.168.64.0/24`) 유지 → 집 LAN에 직접 노출되지 않음 |

> 한계: 노트북 이동, 배터리 소진, macOS 업데이트로 서비스가 멈출 수 있습니다. 잠자기는 2026-12-26부터 방지(결정 55). heartbeat는 유예 1시간으로 약 1시간 30분 무신호면 알립니다([01 §13](01-plan-a-k3s-nginx-argocd.md)).

## 2. Ubuntu VM

### 2-1. 계정
| 계정 | 상태 | 용도 |
|---|---|---|
| `jason` | ✅ | 관리자. 공개키 SSH, **비밀번호 sudo** (2026-12-10 결정, 아래 2-1-1). 구축 중에는 NOPASSWD였음 |
| Linux `dev` 계정 | 만들지 않음 | 개발과 에이전트 작업은 서버 셸 없이 **k8s 읽기 전용 kubeconfig**(+ 자기 namespace port-forward)로 ([01 §8-4](01-plan-a-k3s-nginx-argocd.md)). 협업자가 생기면 그때 생성 |

#### 2-1-1. 구축 후 관리자 권한 축소 (2026-12-10 사용자 결정, ✅ 적용·확인)
에이전트가 격리 없이 관리자 맥에서 돌기 때문에(결정 11), `ssh u-server` 한 줄로 서버 root가 되는 경로를 **비밀번호 입력**으로 막습니다. 에이전트는 `jason`의 비밀번호를 모릅니다.

| 조치 | 내용 |
|---|---|
| ① NOPASSWD 제거 | `/etc/sudoers.d/90-jason-nopasswd` 삭제 → `%sudo ALL=(ALL:ALL) ALL`(비밀번호). 서버 sudo는 **sudo-rs 0.2.13**(Ubuntu 26.04 기본), 인증 캐시는 세션(tty)별이라 사용자가 입력한 인증을 다른 ssh 세션이 재사용하지 못함 |
| ② 읽기 전용 점검만 비밀번호 없이 | `/etc/sudoers.d/50-jason-readonly`: `jason ALL=(root) NOPASSWD: /usr/sbin/aa-status "", /usr/sbin/ufw status, /usr/sbin/ufw status verbose` (인자까지 고정: `""`는 인자 없음, 나머지는 적힌 인자와 정확히 일치). 저널·서비스 상태는 `adm` 그룹으로 sudo 없이 읽음 |
| ③ root 우회 그룹 제거 | `jason`을 `lxd` 그룹에서 제외(`lxd-installer.socket`이 그룹 사용자의 LXD 설치를 허용 → root 우회), `lxd-installer`·`lxd-agent-loader` 제거. 기존 세션은 그룹을 유지하지만 설치 소켓이 사라지므로 그룹이 남아도 효과 없음 → 소켓·유닛 부재 확인 |
| ④ UID 충돌 정리 | Garage 컨테이너가 UID/GID 1000(= `jason`)으로 실행돼 `/srv/media/garage`를 `jason`이 소유 → UID/GID **10010**으로. 순서: 시험 객체 기록 → ArgoCD `storage` 자동 동기화 중지 → StatefulSet 0 → Pod 종료 확인 → `chown -R 10010:10010`(meta·data 포함) → 매니페스트 runAsUser/runAsGroup 10010 커밋 → 자동 동기화 재개 → 기존 시험 객체 읽기·새 객체 쓰기 확인. PV·PVC·`claimRef`·경로는 그대로(삭제·재생성 안 함), fsGroup은 쓰지 않음 |
| 적용 순서 | ③④ 먼저 → 새 sudoers `visudo -cf` 검사 후 설치(root, 0440) → 전체 `visudo -c` → **자동 복구 타이머**(20분 뒤 NOPASSWD 파일 복원) 설치 → 기존 파일 삭제 → `sudo -k` 후 `sudo -n true` 실패·`sudo -n /usr/sbin/aa-status` 성공·`ufw status` 성공·`ufw disable` 거부 확인 → 사용자가 `ssh -t u-server sudo systemctl stop sudo-rollback.timer`로 비밀번호 sudo 확인 겸 타이머 해제. 실패해도 20분 뒤 자동 복원, 최후 수단은 UTM 콘솔. `timestamp_type`(tty) 확인 |

- **운영 방식**: 클러스터 작업은 관리자 kubeconfig(`~/.kube/u-server.yaml`, sudo 불필요). 서버 변경(패키지·설정·k3s 업그레이드)은 관리자가 명령을 준비하고 사용자가 `! ssh -t u-server sudo …`로 비밀번호를 입력해 실행. 보안 업데이트는 unattended-upgrades가 계속 처리(root 서비스)
- **남는 경로 (감수, 결정 11)**: ⓐ 관리자 맥의 관리자 kubeconfig(`~/.kube/u-server.yaml`)는 cluster-admin이라 **특권 Pod·hostPath 마운트로 서버 root까지 도달 가능**(admission 정책은 서비스 namespace에만 적용). 에이전트가 이 파일을 쓰면 비밀번호 sudo로도 막지 못함 → 실수 방지 장치(②③)만 적용 ⓑ `jason` 셸 자체(사용자 파일, `adm` 그룹의 로그 읽기). 즉 이번 조치는 **`ssh` 경로의 root만** 막음

### 2-2. SSH: ✅ 적용됨 (2026-12-04)
`/etc/ssh/sshd_config.d/10-hardening.conf` (기존 `50-cloud-init.conf`보다 먼저 읽혀서 우선 적용)
```
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
AllowUsers jason
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
```
검증 완료: 공개키 접속 성공, 비밀번호 접속은 `Permission denied (publickey)`로 거부됨.

### 2-3. 방화벽 (ufw)

**현재 (✅ 2026-12-04)**
```
기본: deny incoming / allow outgoing / routed disabled
22/tcp on tailscale0           ALLOW   (SSH via Tailscale)
22/tcp on enp0s1 from 192.168.64.1 ALLOW (호스트 맥 비상 통로)
```

**k3s 설치 시 추가 (⏳)**
```bash
ufw allow from 10.42.0.0/16 to any comment "k3s pods"
ufw allow from 10.43.0.0/16 to any comment "k3s services"
# 6443(API)은 tailscale0으로만 사용. ts-input이 이미 허용하므로 ufw 규칙은 추가하지 않음
```
- 설치 후 반드시 검증합니다: 파드 DNS 해석, 파드 → 인터넷, 파드 → ClusterIP Service. (NodePort는 kube-proxy 규칙이 ufw보다 먼저 처리될 수 있어 **ufw로 막힌다고 가정하지 않음** → NodePort 자체를 차트와 admission으로 금지) 실패하면 `/etc/default/ufw`의 `DEFAULT_FORWARD_POLICY`와 flannel FORWARD 규칙을 확인합니다.

**⚠️ Tailscale과 ufw의 관계 (2026-12-04 확인)**
Tailscale은 iptables `ts-input` 체인에서 `-i tailscale0 -j ACCEPT`로 **tailnet 트래픽을 ufw보다 먼저 전부 허용**합니다. 따라서:
- ufw는 **VM NIC(`enp0s1`)** 경계만 담당합니다.
- tailnet 쪽 제한은 **Tailscale ACL(grants)** 로 합니다 (아래 3).

### 2-4. 자동 보안 업데이트 / 로그 (⏳)
- `unattended-upgrades` (보안 패치만, 자동 재부팅은 끔. 재부팅은 점검 시간에)
- journald `SystemMaxUse=1G`

## 3. Tailscale ACL (⏳)

| 규칙 | 내용 |
|---|---|
| 기본 "모두 허용" 정책 | **삭제** |
| 관리자 기기 → `u-server` | `tcp:22`, `tcp:6443` |
| 관리자(`autogroup:admin`) → `u-server` | `tcp:443`(ArgoCD)·`tcp:8443`(Dozzle) — `tailscale serve`, Funnel 없음(결정 56, [08](08-admin-ui-remote-access.md)). 정책 원본 `bootstrap/tailscale-policy.hujson`, 저장 시 `tests`(전용 태그 `tag:test`) |
| `u-server` → 다른 기기 | 없음 |
| 에이전트 실행 기기(관리자 맥) → `u-server` | `tcp:6443` (에이전트 kubeconfig: 읽기 + 자기 namespace port-forward) |
| 키 만료 | `u-server`는 만료 비활성화 (`tag:server` 노드, 2026-12-10 관리 콘솔에서 "Expiry disabled" 확인) |
| 오래된 노드 | `ubuntu-server`, `ubuntu-server-2`(35일 이상 오프라인) 삭제 |

## 4. Cloudflare (도메인 `jsnspace.com`, 단계 6 상세: [05](05-stage6-public-exposure.md))

| 항목 | 조치 |
|---|---|
| 계정·도메인 | ✅(2026-12-10) 계정 2FA, Cloudflare Registrar 구매, **DNSSEC 켬**(DS 게시 확인), Universal SSL(`jsnspace.com`, `*.jsnspace.com`) Active |
| Tunnel | ✅(2026-12-10) 원격 관리 터널, 규칙: **서비스마다** `<svc>.jsnspace.com` → NGINX Ingress(ClusterIP), 나머지는 catch-all 404. Cloudflare 계정은 라우팅을 통제하는 신뢰 주체 → cloudflared 나가는 통신은 NGINX 80·공인 IP 7844만 |
| DNS | ✅ 서비스마다 터널 CNAME(프록시 켬, Public hostname 추가 시 자동 생성). 와일드카드·apex·`www` 레코드 없음. 서브도메인은 한 단계만(무료 인증서 범위) |
| TLS | ✅(2026-12-10) Always Use HTTPS, 최소 TLS 1.2. (SSL "Full" 모드는 cloudflared → Ingress 내부 구간과 무관) |
| 와일드카드의 의미 | **Ingress가 생기는 순간 그 호스트가 공개됨** → Ingress는 `infra`(관리자)에서만 생성 |
| Access | 관리 UI는 기본적으로 공개하지 않음. 공개가 필요하면 **Access 앱(관리자 이메일만 허용)을 먼저 만든 뒤** Ingress 추가 |
| WAF | 무료 관리형 규칙, 로그인·업로드 API에 Rate Limiting 1개 |
| 업로드 크기 | 무료 플랜의 요청 상한은 100MB → 앱과 Ingress는 95MB로 맞춤 |
| 터널 토큰 | SealedSecret (재발급 가능) |

## 5. k3s 클러스터 (⏳)

| 항목 | 조치 |
|---|---|
| 설치 옵션 | `--disable traefik --disable servicelb --secrets-encryption --write-kubeconfig-mode 600 --tls-san 100.83.162.35` |
| 외부 노출 | Service는 관리자 차트에서만 생성. **ValidatingAdmissionPolicy**로 `svc-*`에서 ClusterIP 외 타입, externalIPs, hostNetwork/hostPort/hostPath 거부. Ingress Controller는 ClusterIP ([01 §5](01-plan-a-k3s-nginx-argocd.md)) |
| Pod Security | `svc-*`: `enforce=baseline`, `warn/audit=restricted` (목표는 restricted) |
| NetworkPolicy | [01 §10 통신 표](01-plan-a-k3s-nginx-argocd.md)가 기준. namespace 이름: `ingress`, `argocd`, `storage`, `ops`, `svc-<name>` (`backup`은 2단계) |
| RBAC | [01 §8](01-plan-a-k3s-nginx-argocd.md): 에이전트 kubeconfig는 자기 namespace 읽기 전용 + `kubectl top` + **자기 namespace port-forward**(DB 읽기·로그 조회용, v3.5). Secret·exec·attach 불가. 에이전트는 자기 서비스 **DB 내용과 로그를 직접 읽는 주체**이며, 그 내용이 AI 모델 제공자에게 전달될 수 있음(사용자 수용) |
| 서비스 템플릿 | 관리자 Helm 차트 + `values.schema.json`(`additionalProperties: false`). 에이전트는 값 파일만 수정 |
| ArgoCD | `default` project 잠금, 서비스별 AppProject, UI 비공개 |
| 리소스 | 모든 컨테이너 requests/limits, namespace마다 ResourceQuota와 LimitRange |
| 컨테이너 | non-root, `allowPrivilegeEscalation: false`, capabilities drop ALL, 가능하면 `readOnlyRootFilesystem` |
| 이미지 | `latest` 금지, 서비스 이미지는 **버전 태그(vX.Y.Z) + digest 고정**, 플랫폼 이미지는 버전 고정 |
| ServiceAccount | 앱은 전용 SA, `automountServiceAccountToken: false` |

## 6. PostgreSQL (⏳)

- ClusterIP만 사용하고, backend·migration Job에서만 접근합니다 (NetworkPolicy). backup은 2단계
- 계정 분리: `postgres`(관리) / `<svc>_owner`(migration) / `<svc>_app`(runtime) / `<svc>_read`(에이전트 조회: public 스키마 SELECT만, `pg_authid` 불가, 읽기 전용 트랜잭션, 30초 제한, `127.0.0.1`에서만) / (`backup`은 2단계)
- 마이그레이션: 에이전트가 코드로 작성 → 태그 배포 때 migration Job이 owner 계정으로 실행. owner 비밀번호는 에이전트에게 주지 않음. 되돌릴 수 없는 변경은 관리자 승인 + 수동 백업 후 ([01 §8-5](01-plan-a-k3s-nginx-argocd.md))
- 데이터는 `/srv/db` (VM 안의 고정 크기 loop 파일시스템), 정적 local PV, `Retain`
- 관리자 직접 접속: Tailscale + `kubectl port-forward`. 에이전트는 자기 서비스 DB에 `<svc>_read`로만

## 7. 비밀값 (⏳ / 📝)

| 비밀값 | 보관 |
|---|---|
| 비밀값 원본 | **`.env` 파일** (git에 올리지 않음). 관리자 비밀값은 관리자 맥 `~/.infra-secrets/`(권한 600, 에이전트 환경에서 차단), 앱 비밀값은 서비스 저장소의 `.env`(`.gitignore`·`.dockerignore`) ([01 §9-4](01-plan-a-k3s-nginx-argocd.md)) |
| DB 비밀번호, S3 키, 터널 토큰, 앱 비밀값 | `.env` 값을 공개 인증서로 봉인한 **Sealed Secrets** (strict scope: namespace와 이름에 묶임)를 git으로 전달 |
| CI 비밀값 | GitHub Actions secrets (deploy-bot 개인 키는 서비스 저장소에, `infra-apps`에만 설치된 App) |
| 에이전트 GitHub 토큰 | (결정 11, v3.8) 별도 토큰 없음 — 사용자 `gh` 로그인 사용. 격리가 없어 PAT로 범위를 좁혀도 실효가 없기 때문. `infra-apps` main은 ruleset으로 관리자 계정도 직접 push 불가 |
| **복구 키트** | `.env` 원본 + Sealed Secrets 개인 키 + (2단계, 2026-12-19 적용) rclone crypt 비밀번호·R2 토큰 → 관리자 맥 `~/.infra-secrets/` + **AES-256 dmg의 Google Drive 사본 필수**(USB 대신, 결정 40 변경). dmg 비밀번호·Google 백업 코드는 종이로 두 맥이 있는 장소 밖. 비밀번호 관리자는 쓰지 않음. 값이 바뀌면 `bootstrap/10-recovery-kit.sh write` → Drive → `verify`(종이 비밀번호로) ([01 §12-3](01-plan-a-k3s-nginx-argocd.md)) |

📝 Sealed Secrets: **자동 키 갱신 끔**(`keyrenewperiod: "0"`). 키 갱신은 정기 점검 때 수동으로 **갱신 → 복구 키트에 백업 확인 → 새 공개 인증서 게시 → 새 키로 봉인** 순서로만 진행

## 8. CI/CD와 저장소 (⏳)

| 항목 | 조치 |
|---|---|
| `infra` | 사용자만 push. CI 토큰 없음 |
| `infra-apps` | PR 필수, 필수 검사 `values-check`(`pull_request`), 자동 머지 허용, force push 금지, 우회는 deploy-bot만 (버전 tag + digest 두 필드 커밋). values-check는 **실수 방지용**. 단일 계정이라 서비스 간 격리는 보장하지 않음 |
| 공개 저장소 | secret scanning + push protection, 로컬 gitleaks, 이미지에 비밀값 금지, 외부 기여자 워크플로는 승인 후 실행 ([01 §18](01-plan-a-k3s-nginx-argocd.md)) |
| GitHub Actions | 액션은 커밋 SHA로 고정, `permissions:` 최소화, 토큰을 URL에 넣지 않음 |
| 이미지 스캔 | Trivy 1단계 보고만 → 2단계 HIGH/CRITICAL 차단 |
| 배포 태그 | 서비스 저장소에 `vX.Y.Z` 태그를 push할 때만 배포. main에 머지된 커밋만, 같은 버전 이미지 덮어쓰기 금지, 태그 ruleset으로 `v*` 수정·삭제 금지, 값 파일에 digest 고정 ([01 §7](01-plan-a-k3s-nginx-argocd.md)) |
| 에이전트 | 클러스터 쓰기 권한 없음, `infra-apps`의 값 파일로만 변경 |

## 9. 감시 (⏳, 필수)
[01 §13](01-plan-a-k3s-nginx-argocd.md): heartbeat(정지 감지, 유예 1시간, 2026-12-26 결정 55), VM 디스크 80%, 로그 회전, **Loki 로그 수집(14일, 서비스별 tenant, 에이전트는 tenant가 고정된 log-proxy로만 조회)**. 로그에 비밀값을 남기지 않음. 호스트 공간 감시는 하지 않음(서버 전용). 외부 HTTP 확인은 도메인 확보 후, 백업 최신성은 2단계.

## 10. 체크리스트

- [x] SSH 비밀번호·root 로그인 차단, AllowUsers (2026-12-04)
- [x] ufw 활성화: NIC 쪽 차단, Tailscale·호스트 맥 SSH만 허용 (2026-12-04)
- [ ] 맥: FileVault, VM 자동 시작 (잠자기 끄기는 보류, 서버 전용)
- [ ] Tailscale ACL(grants)로 기본 전체 허용 정책 교체, 오래된 노드 삭제
- [ ] unattended-upgrades, journald 제한
- [ ] k3s 설치 옵션 + ufw k3s 규칙 + 통신 검증
- [ ] 80/443/NodePort 미노출 검증 ([01 §5](01-plan-a-k3s-nginx-argocd.md))
- [ ] Sealed Secrets + 키를 `~/.infra-secrets/`로 내보내기(복구 키트에 포함) + 공개 인증서 게시
- [ ] 모든 저장소 `.gitignore`·`.dockerignore`에 `.env*`
- [ ] ArgoCD default project 잠금, 서비스별 AppProject + 정적 Application
- [ ] `infra-apps` 브랜치 보호 + values-check, deploy-bot 우회 설정
- [ ] admission 정책 (Service 타입, externalIPs, host* 거부) + 거부 실험
- [ ] 에이전트 실수 방지 장치 ①~③ 설치 + 실수 방지 확인 시험 통과 ([01 §8-2](01-plan-a-k3s-nginx-argocd.md))
- [ ] 공개 저장소: secret scanning, push protection (✅ `infra`, `infra-apps` 2026-12-09), gitleaks
- [ ] ⏸️ 첫 미디어 서비스 때: Cloudflare `media.`: WAF 메서드 차단, 캐시 우회, no-store 헤더
- [ ] Pod Security, NetworkPolicy(허용·차단 실험), ResourceQuota, RBAC `auth can-i`(port-forward는 자기 namespace만)
- [ ] DB 읽기 계정: 쓰기·DDL 거부, 앱 파드에서 접속 거부, 조회 시간 제한
- [ ] Loki: tenant 강제(log-proxy가 헤더 덮어쓰기), 앱 파드에서 Loki 접근 차단, 다른 서비스 로그 조회 불가
- [x] ✅(2026-12-10) Cloudflare Tunnel(`sample.jsnspace.com`), 관리형 규칙, Rate Limit(`/api` IP당 10초 100회), DNSSEC, cloudflared·NGINX 통신 제한 ([05](05-stage6-public-exposure.md))
- [ ] ⏸️ UptimeRobot 외부 감시: **보류** (2026-12-10 사용자 결정: 지금은 sample뿐. 실제 사용자가 있는 첫 서비스 공개 때 설정)
- 📝 실제 사용자 IP가 NGINX 접근 로그(Loki 14일)에 남음 → 토이 프로젝트 수용
- [ ] ⏸️ 2단계: 백업(DB, 미디어) + healthchecks 알림 + **복원 훈련** (실제 데이터가 생기는 첫 서비스 전에)
