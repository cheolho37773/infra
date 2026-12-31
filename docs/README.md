# u-server 인프라 설계 문서

> 최종 갱신: 2026-12-11 · 대상 서버: `u-server` (Intel 맥북 위 Ubuntu VM)
> **선택된 안: A안 v4.0** · 상태: **구축 진행 중** (단계 0~10 완료 · 구축 기록: [01 §20](01-plan-a-k3s-nginx-argocd.md)) · 계획은 Codex 검수 후 진행

## 문서 목록

| 파일 | 내용 | 상태 |
|---|---|---|
| [01-plan-a-k3s-nginx-argocd.md](01-plan-a-k3s-nginx-argocd.md) | **A안 v3.8 (선택)**: k3s + NGINX Ingress + GitHub Actions + ArgoCD + Cloudflare Tunnel + Loki | ✅ v3.8 구축: 실수 방지 장치 시험·에이전트 배포 경로 시험 통과 (에이전트 연결 완료) |
| [00-common-security.md](00-common-security.md) | 보안 기준 v3.7 (현재 상태 / 목표 분리) | ✅ v3.7 (조건부) |
| [../agent/DEPLOY-GUIDE.md](../agent/DEPLOY-GUIDE.md) | **서비스 에이전트 배포 가이드** (에이전트가 읽고 따름: 저장소 요구사항, 배포·마이그레이션·설정 변경·비밀값·롤백·조회·문제 해결) | ✅ Codex 2차 승인 (2026-12-10) |
| [05-stage6-public-exposure.md](05-stage6-public-exposure.md) | 단계 6: 외부 공개 (Cloudflare Tunnel, `jsnspace.com`) | ✅ 구축 완료 (sample로 검증 후 공개 종료). **2026-12-22부터 jblog 공개 중**(06-6). UptimeRobot 설정(결정 50) |
| [06-onboarding-jblog-space-hub.md](06-onboarding-jblog-space-hub.md) | **jblog·space-hub 온보딩** (배포 방식 2: 한 저장소형, 차트 관리자 고정값 C1~C8, 앱 작업, 시험) | 🔨 Codex 2차 조건부 승인 → 조건 반영, 구축 중 |
| [06-7-p7-space-hub-onboarding.md](06-7-p7-space-hub-onboarding.md) | **P7a space-hub 비공개 온보딩**(합성 데이터, 에이전트 설정 병합 → 비밀값 → tenants → 첫 배포 → T-S 수용 시험 → 에이전트·백업 연결). 공개(P7b)는 별도 | ✅ **완료**(2026-12-31, 결정 59·60. 12-29 `v0.1.0` 비공개 배포·수용 시험, 12-30 에이전트·백업 연결, 12-31 03:00 예약 백업 정상) |
| [06-8-p7c-space-hub-demo.md](06-8-p7c-space-hub-demo.md) | **P7c space-hub 데모 서비스**(로그인 없는 체험판, 매시 초기화, 별도 공간·DB·디스크) 계획. 비공개 구축과 외부 공개를 따로 지시받음 | ✅ **공개 중**(2026-12-31 19:48, `v0.2.0`, 결정 64). 1주 관찰 중 |
| [06-5-full-recovery-drill.md](06-5-full-recovery-drill.md) | **새 VM 전체 복구 훈련** (기존 VM 정지 → 같은 사양 새 VM에 git·R2·Drive 키트만으로 재구성 → 되돌림, 결정 46) | ✅ **훈련 통과**(2026-12-22) |
| [06-6-p6-jblog-public.md](06-6-p6-jblog-public.md) | **P6 jblog 공개** (DB 재초기화 → Cloudflare 규칙·route → 외부 시험 → UptimeRobot → 첫 글·백업 내용 확인 → 1주 관찰, 결정 50~52) | 🔨 v0.5(v0.4 Codex 승인 + 구축 중 변경 §9-0). P6-0~P6-5 완료(**12-22 15:50 공개**, 외부 시험 E1~E10 통과), P6-6 첫 글·P6-7 1주 관찰 남음 |
| [07-logs-ui-and-deploy-notify.md](07-logs-ui-and-deploy-notify.md) | **Dozzle 로그 화면 + 배포 결과 메일** (결정 47·48) | ✅ **적용 완료**(2026-12-19, N0~N4) |
| [08-admin-ui-remote-access.md](08-admin-ui-remote-access.md) | **관리 화면(ArgoCD·Dozzle) 상시 접속**: Tailscale serve + 화면 로그인, 관리자 계정 기기만(결정 56). B안(Cloudflare Access)은 기록만 | ✅ **적용 완료**(2026-12-26): `https://u-server.<tailnet>.ts.net`(ArgoCD, viewer)·`:8443`(Dozzle, 로그인). 서버 맥 재부팅 확인만 남음(결정 57) |
| [comms/](comms/README.md) | **관리자 ↔ 서비스 에이전트 소통** (서비스별 파일, 에이전트는 자기 파일만 수정) | 운영 중 |
| [04-nas-storage.md](04-nas-storage.md) | NAS = 서비스별 미디어 저장소 (Garage) v3.3 | ✅ v3.3 Codex 승인 |
| [02-plan-b-k3s-traefik-actions.md](02-plan-b-k3s-traefik-actions.md) | B안 (참고용, 미선택) | v1, 갱신하지 않음 |
| [03-plan-c-k3s-jenkins.md](03-plan-c-k3s-jenkins.md) | C안 (참고용, 미선택) | v1, 갱신하지 않음 |

## 1. 요구사항

| 구분 | 내용 |
|---|---|
| 서버 | Intel 맥북(i5-1038NG7, 500GB, **서버 전용**) 위 Ubuntu 26.04 VM, amd64, 4 vCPU / 11GiB / 275GB |
| 서비스 구성 | 서비스마다 백엔드(Node 또는 Java) + 프론트엔드(주로 Node 빌드) + PostgreSQL |
| 실행 | 모두 컨테이너 이미지로 실행 (k3s, containerd) |
| 외부 공개 | Cloudflare (도메인, Tunnel) |
| NAS | 한 곳(Garage)에서 서비스별 **미디어 파일** 저장소를 분리 |
| 배포 | GitHub Actions(CI) + ArgoCD(CD). **서비스별 AI 에이전트가 git을 통해 배포** |
| 기타 | nginx 활용, 보안 필수, 이후 CI/CD 자동화 확장 |

## 2. 결정 기록

| 날짜 | 결정 |
|---|---|
| 2026-12-04 | 세 안 중 **A안** 선택 |
| 2026-12-04 | 저장소 분리: `infra`(플랫폼, 사용자만) / `infra-apps`(서비스 배포 매니페스트) |
| 2026-12-04 | 배포 주체: 서비스별 에이전트 (클러스터 쓰기 권한 없이 git으로만. v3.4부터: 배포 태그 push → 값 파일 → ArgoCD) |
| 2026-12-04 | NAS 의미: 서비스가 업로드한 미디어 파일 저장소 (S3, SMB/NFS 아님) |
| 2026-12-04 | Linux `dev` 계정 대신 k8s 읽기 전용 kubeconfig로 권한 분리 |
| 2026-12-04 | 프로세스: 계획 → **Codex 검수** → 사용자 승인 → 구축 |
| 2026-12-04 | 에이전트 수정 범위 축소: **값 파일만**(이미지 태그, env, replicas, 크기, 앱 Secret). 구조는 관리자 Helm 차트로 고정 |
| 2026-12-04 | GitHub 계정은 사용자 계정 하나 → git 단계의 서비스 간 격리는 제공하지 않음 (플랫폼 보호와 실수 방지만). 에이전트는 저장소를 지정한 fine-grained PAT 사용 (→ 2026-12-09 결정 11로 PAT 생략) |
| 2026-12-04 | GitHub 저장소는 **공개** |
| 2026-12-04 | A안 v3.1 **Codex 승인** (1차 재작업 → 2차 재작업 → 3차 조건부 승인 → 확인 검수 승인) |
| 2026-12-04 | **백업 Job 2단계로 연기** (실제 데이터가 생기는 첫 서비스 전에 도입 권장) |
| 2026-12-04 | 도메인 없음 → Cloudflare 공개는 도메인 확보 후. 서비스 미정 → 샘플 서비스로 검증 |
| 2026-12-04 | 추가 가상 디스크 없음 → VM 안의 고정 크기 loop 파일시스템. 별도 macOS 계정 없음 → 에이전트 격리는 컨테이너/도구 설정 중 선택 |
| 2026-12-05 | **호스트 맥 잠자기 끄기 보류** (맥이 잠들면 서비스가 멈추는 것을 수용) |
| 2026-12-05 | **DB와 NAS는 VM 안에서 해결**: db 10GiB, media 20GiB, VM 전체 약 70GiB (호스트 저장소 500GB, 소규모 서비스) |
| 2026-12-05 | 호스트 맥(500GB)은 **서버 전용** → 호스트 공간 확인·감시 불필요 |
| 2026-12-05 | A안 **v3.3 Codex 승인** (구축 차단 사항 없음) |
| 2026-12-07 | **배포 태그 방식**: 서비스 저장소에 `vX.Y.Z` 태그를 push했을 때만 빌드·배포. 태그 없는 push는 테스트만 |
| 2026-12-07 | A안 **v3.4 Codex 승인** (조건부 승인 2회 → 보완 → 승인) |
| 2026-12-09 | 저장소 이름 `infra-apps` → **`infra-apps`** |
| 2026-12-09 | 에이전트 권한 확대: **DB 읽기**(읽기 전용 계정), **DB 마이그레이션**(코드 → 태그 배포 → migration Job), **로그 분석**(Loki, 서비스별 tenant), `kubectl top` |
| 2026-12-09 | A안 **v3.5 Codex 승인** (조건부 승인 1회: git 경유 서비스 간 침범은 보장 범위 밖임을 명시 → 승인) |
| 2026-12-09 | GitHub 계정 `cheolho37773`, 플랫폼 저장소 이름 **`infra`** (공개, secret scanning·push protection 켬) |
| 2026-12-09 | 비밀값 원본은 **`.env`**(git에 안 올림), 서버 전달은 **봉인(SealedSecret) 후 git 경유 유지**. **비밀번호 관리자 안 씀**, 암호화 USB 사본은 선택(2단계 백업 때 필수) |
| 2026-12-09 | A안 **v3.6 Codex 승인** (조건부 승인 1회: 복구 시나리오·봉인 예제 보완 → 승인) |
| 2026-12-09 | **구축 시작** (사용자 지시). 단계 1~5, 7~10 완료. 구축 중 발견 19건 반영 → v3.7 (01 §20) |
| 2026-12-09 | 구축 검토 **Codex 조건부 승인**: 에이전트 연결 전 관리자 자격 증명 격리 + §8-2 우회 시험 필수 |
| 2026-12-10 | 에이전트 kubeconfig 토큰(30일)은 **수동 재발급**(`bootstrap/renew-agent-kubeconfig.sh`). 매주 자동 재발급(launchd) A안은 보류로 기록 |
| 2026-12-10 | 구축 후 관리자 권한 축소(v3.9): NOPASSWD sudo 제거(읽기 점검 3개만 예외), `lxd` 그룹 제외, Garage UID 10010. ssh 경로의 root만 막고 관리자 kubeconfig 경로는 결정 11 위험으로 감수 |
| 2026-12-10 | 도메인 **`jsnspace.com`** 구매(Cloudflare Registrar, .dev 대비 범용성). 계정 2FA·DNSSEC·Always Use HTTPS·최소 TLS 1.2 설정 |
| 2026-12-10 | 외부 공개 방식(결정 19): 서비스마다 DNS 레코드, 서브도메인 한 단계, apex·www 없음, 원격 관리 터널 + cloudflared 나가는 통신 제한. `media.`는 첫 미디어 서비스 때. 계획 [05](05-stage6-public-exposure.md) Codex 2회 검토 후 승인 |
| 2026-12-10 | 서비스 에이전트 배포 가이드 `agent/DEPLOY-GUIDE.md` 작성 (infra에 두어 에이전트는 읽기만, 서비스 `CLAUDE.md`가 참조) |
| 2026-12-10 | **단계 6 완료**: `https://sample.jsnspace.com` 공개. 앱은 `X-Real-IP`만 신뢰, `X-Forwarded-Proto` 불신(항상 http) |
| 2026-12-10 | sample **외부 공개 종료** (2026-12-10 사용자 결정: 검증 완료, 공개 시 `/api/hello`가 누구나 DB에 기록 가능. 터널 route·DNS 삭제, 클러스터의 `svc-sample`은 파이프라인 재검증용으로 유지. 다시 공개하려면 route만 추가) |
| 2026-12-10 | UptimeRobot 외부 감시 **보류**: 지금은 sample뿐. 실제 사용자가 있는 첫 서비스 공개 때 설정 (그전까지 외부 접속 장애는 heartbeat로 잡히지 않음 → 수용) |
| 2026-12-10 | 시험 ⑩ 나머지(GHCR 인증·버전 비교 오류 주입) **보류**: 배포 후 확인 절차로 대체, 실데이터 서비스 전 또는 워크플로 수정 시 실시 |
| 2026-12-11 | 첫 실서비스 **jblog·space-hub** 온보딩 계획([06](06-onboarding-jblog-space-hub.md)) Codex 2회(반려 → 조건부 승인). **배포 방식 2종**: 분리형(기존) + 한 저장소형(태그 1개로 backend·frontend, infra 재사용 워크플로). 사용자 결정 U1~U7 추천안 확정: 주소 `jblog.`·`space-hub.jsnspace.com`, jblog는 dev→main 릴리스 PR 후 태그, **실데이터·공개는 백업 단계 11 후**, backend만 공인 IP 443 허용, space-hub 에이전트 DB 조회 계정 없음, svc-sample 유지, jblog의 PR 머지 금지 규칙은 jblog 저장소에만 적용 |
| 2026-12-14 | jblog P3b 준비(사용자 지시): `main` 필수 검사 8개(strict 끔), deploy-bot 변수·시크릿, 태그 ruleset 적용. [06](06-onboarding-jblog-space-hub.md) §4 backend env에 `MEDIA_STORAGE=s3` 추가(jblog 요청 수용). infra-apps에 온보딩 전 서비스의 값 파일을 넣을 때는 **ruleset을 잠깐 끄고 커밋 1개 후 즉시 복구**(values-check는 약화하지 않음) |
| 2026-12-15 | jblog **P3b 워크플로 시험** 실행(사용자 지시, 절차서 [06-1](06-1-p3b-test-procedure.md) Codex 4차 승인): 시험 태그 v0.0.1~v0.0.10, 실패 주입(ownership·deploy-bot 키·GHCR 쓰기)과 재실행 복구, 동시 태그 대기 취소 재현 통과. B4(GHCR 읽기 거부)·T-M6 대체 검증은 사용자 승인 대기. P4는 `v0.1.0` 반영 뒤 tenants 추가 |
| 2026-12-16 | jblog **P3b 완료**(사용자 결정): 결정 20(B4 GHCR 읽기 거부는 패키지 public이라 보류, 하니스를 대체 검증으로 승인), 결정 21(T-M6 frontend 빌드 실패는 B3 + 하니스 L4b 부분 증거로 승인). jblog에 결과 공지 [A-9]. 다음 P4 |
| 2026-12-16 | jblog **P4b 계획**([06-3](06-3-p4b-jblog-migration-drills.md), Codex 5차 승인, 로컬 Prisma 7.10.1 사전 확인 R0): 사용자 결정 31~36(실제 시험 릴리스 v0.1.3~v0.1.5, 같은 이름으로 고침, resolve 전 v0.1.5로 P3009 실증, 관리자 태그, 에이전트 원인 보고, 다음 실제 릴리스 v0.1.6부터). jblog에 작업 요청 [A-15] |
| 2026-12-17 | jblog P4b **B1~B3 통과**([06-3](06-3-p4b-jblog-migration-drills.md) §9, v0.1.3 배포 → infra-apps #19 revert → v0.1.4 의도 실패, jblog 원인 보고 [jblog-20] 일치). **결정 37**(사용자 A안, Codex 7차 반려 → 8차 승인): 시간 기준을 태그 기준 15분에서 T1 CI 30분·T2 Sync 시작 10분·T3 operation 15분으로 나눔(모두 관찰 제한, 06-3 v0.7). 다음 B4 |
| 2026-12-17 | jblog **P4b 완료 = P4 완료**([06-3](06-3-p4b-jblog-migration-drills.md) §9-4~9-7): B4 v0.1.5도 P3009 → B5 관리자 Job으로 `resolve --rolled-back` → B6 사용자 수동 Sync로 v0.1.5 반영, 스키마 = 시작 전·이력 9행·기능 확인 통과(T-M9②). 편차 #29(실패 상태에서 infra push가 sync를 다시 일으킴). jblog 다음 실제 릴리스 v0.1.6, 에이전트 태그 경로 복귀 [A-24]. 다음 **P5 백업** |
| 2026-12-17 | **P5 백업 계획**([06-4](06-4-p5-backup.md), Codex 1~4차 반려 → 5차 승인): docs/01 §12 설계 적용(R2 + rclone crypt, 단일 순차 CronJob, 서비스별 `<db>_backup`, Garage `backup-ro`), 복원 훈련(공유 스냅샷 기준 자료·미디어 과거 시점·맥 단독 복호화), 실패 주입 7종, 복구 키트 USB. **사용자: G1~G8 추천안 확정(결정 38~45: R2, `<db>_backup`, USB 키트, 03:00·23시간 기한, 일정형 감시, 전체 복구 훈련·버킷 잠금 보류, 맥 rclone 설치)**. Q0 일부(읽기) 뒤 **사용자: P5 보류(차후 진행)**, 변경 없음(06-4 §9) |
| 2026-12-18 | **P5 재개**(사용자 지시). Q0 전체 재실행(읽기만) 통과: rclone `1.76.1`·postgres `18.7` digest 확정, healthchecks 핑 형식·일시정지 설정 확인, Sealed Secrets 키 1개·지문 일치. 계획 변경 없음, 다음 Q1(06-4 §9-4) |
| 2026-12-18 | **결정 40 변경**(사용자: USB 없음 → Google Drive 선택): 복구 키트를 **AES-256 암호화 dmg + Google Drive**로. 맥 없이 열 수 있도록 이미지 비밀번호·Google 백업 코드는 종이로 맥 밖 보관, 제작/재난 두 검증 모드, Drive에서 내려받은 이미지로 맥 단독 복호화(06-4 v0.6 §3-8·§8-5, Codex 6·7차 반려 → 8차 승인). docs/00·01의 USB 문구는 Q9-3에서 갱신 |
| 2026-12-19 | **P5 백업 단계 11 완료**([06-4](06-4-p5-backup.md) §9): Q2 비밀값(09 스크립트) → Q3 차트 `backupRole`(렌더 차이 0 → postgres 재시작) → Q4 `<db>_backup`(비노출 검증) → Q5 백업 앱 정지 설치(Codex 2차 승인, 네트워크 16/16, 덤프 동등성) → Q6 수동 실행 → Q7 복원 훈련(DB 전체 diff 0·미디어 과거 시점·키트 Drive 사본 맥 단독 복호화) → Q8 실패 주입 7종·알림 메일 → **Q9 활성화**(매일 03:00 KST, 첫 운영 실행 Complete, 운영 체크 up). 결정 7 해소. docs/01 v4.1(§12·§13·§17·§20, 편차 #30~#34) |
| 2026-12-19 | **결정 46**(사용자: 추천안): 새 VM **전체 복구 훈련을 jblog 공개(P6) 전에 실시**(결정 43 변경). 서버 맥(RAM 16GB)에서 기존 VM 정지 → 같은 사양 새 VM에 git·R2·Drive 키트만으로 재구성 → 기존 VM으로 되돌림. 계획 [06-5](06-5-full-recovery-drill.md)(Codex 1차 반려 → 2차 승인). 검토 중 docs/01 오류·누락 정정(v4.2: 복구 모드 렌더, bootstrap 밖 단계, 편차 #35). 호스트 맥 잠자기(결정 12)는 P6 계획에서 결정 |
| 2026-12-22 | 관리자 화면 도구(사용자 요청): 관리자 맥에 **Headlamp** 0.47.0(brew cask, 서버 변경 없음, 관리자 kubeconfig를 실행 때 지정·보기 전용). ArgoCD 화면은 port-forward http 8081. 클러스터 안 Kubernetes Dashboard는 설치하지 않음 |
| 2026-12-24 | **결정 53**(사용자: 추천안 A): jblog `v0.1.8` migration `20261224000000_site_settings`(새 enum·표 추가만, 기존 데이터 변경 없음, comms [jblog-27] 관리자 확인)은 **배포 직전 수동 백업 생략**, 당일 03:00 정기 세트를 기준으로 함. 03:00 전후 배포 금지, 태그 전 migration이 바뀌면 다시 결정([A-31]). 06-6 P6-6-3(첫 실데이터 세트 내용 확인) 통과 |
| 2026-12-26 | **결정 55**(사용자 직접 적용): **서버 맥 잠자기 방지**(Amphetamine, 결정 12·50의 잠자기 유지 변경). 계기: 04:43경 VM 디스크 쓰기 멈춤 → jblog DB 기능 503·heartbeat 중단(11:00 DOWN 메일), 11:18 VM 재시작으로 복구(DB 손실 없음), 11:29~11:35 잠자기로 공개 사이트 530. 서버 맥 저장 공간 여유 405Gi. docs/01 v4.5 편차 #43. 후속 완료(사용자): Amphetamine 로그인 시 실행·무기한 세션 확인, heartbeat Grace 6시간 → 1시간 |
| 2026-12-28 | **결정 58**(사용자): **space-hub 운영계 준비 재개**(P7, 2026-12-11 보류 해제). 이번 범위는 space-hub 저장소 안의 운영 전환 계획·구현(docs/06 §5 S1~S9, T-S 증명 방법)뿐이고, 배포 태그와 클러스터 온보딩은 §5 완료를 관리자가 확인한 뒤 따로 계획한다. space-hub 에이전트에 [A-2] 요청([comms/space-hub.md](comms/space-hub.md)) |
| 2026-12-28 | **결정 59**(사용자: 추천안): P7a [06-7](06-7-p7-space-hub-onboarding.md) §1 **D1~D8 추천안대로** 확정 + 구축 지시. D1 에이전트 설정 병합 먼저(S0), D2 앱 비밀값 원본 `~/.infra-secrets/space-hub-app.env`, D3 `onboard-secrets.sh`에 `admin --no-read`·`app-random43` 추가, D4 릴리스 PR은 사용자 Merge·`v0.1.0` 태그는 관리자, D5 합성 최초 운영자, D6 백업 P7a에서 연결, D7 수용 시험 스크립트 space-hub에 요청, D8 backend `size: m`. space-hub에 [A-6](S0·S1) 요청 |
| 2026-12-30 | **결정 60**(사용자): P7a S9 대체 검증 2건 승인([06-7](06-7-p7-space-hub-onboarding.md) §11-1). `192.168.x` 비노드 차단은 같은 정책 실측 + 정적 확인, 사진 삭제 실패 재시도는 space-hub 로컬 증거. S10(에이전트 kubeconfig) 진행 |
| 2026-12-30 | **결정 61**(사용자): jblog 영상 업로드(90MB) **보류**. Cloudflare 약관상 Enterprise가 아니면 CDN으로 영상을 제공하려면 전용 서비스(Developer Platform·Images·Stream 등)가 필요. 재개하면 방식(외부 삽입 / R2 / Stream)부터 결정. 한도 변경 없음(`12m`). comms jblog [A-34]·[A-35] |
| 2026-12-31 | **결정 65**(사용자): 데모 배포 태그를 **space-hub 에이전트가 직접** 단다(사용자가 배포를 지시할 때만, 데모만, jblog와 같은 방식). migration·Job·환경 변수·CSP·deploy job 변경은 배포 전에 관리자 확인. comms space-hub [A-24] |
| 2026-12-31 | **결정 64**(사용자): 데모 비공개 시험 T1~T8 통과 뒤 **`space-hub-demo.jsnspace.com` 외부 공개**(19:48, 사용자가 route 추가). T9 통과, UptimeRobot 2개 추가. Cloudflare Web Analytics 자동 삽입이 데모 CSP와 충돌(기능 영향 없음) → 데모 주소만 Configuration Rule로 끔, 재시험 통과([06-8](06-8-p7c-space-hub-demo.md) §10-2) |
| 2026-12-30 | **결정 62**(사용자): space-hub는 **데모 서비스를 먼저 공개**하고 실서비스 공개(P7b)는 그 뒤로 미룸. 데모 = 로그인 없는 게스트, 합성 데이터, 매시 정각 초기화, 별도 namespace·DB(`svc-space-hub-demo`, `space-hub-demo.jsnspace.com`). 방향만 확정, 앱 설계 승인·관리자 계획·Codex 검수·구축 지시는 아직. 데모 준비가 끝날 때까지 space-hub 새 태그 금지. comms space-hub [space-hub-12]·[A-16] |
| 2026-12-30 | **결정 63**(사용자): 데모 계획 [06-8](06-8-p7c-space-hub-demo.md) D1~D5 추천안 확정(에이전트 읽기 허용, UptimeRobot 2개, backend `s`, 안내 띠만, DB 디스크 별도 3GB). **비공개 상태까지(S1~S8) 구축 지시**, 조건 = 12-31 03:00 예약 백업 정상. 외부 공개(S9)는 시험 뒤 따로 지시받음 |
| 2026-12-28 | **P7a 계획**([06-7](06-7-p7-space-hub-onboarding.md) v0.4): space-hub 앱 쪽 운영 전환 완료 보고([space-hub-4], `dev` `850da8a`)를 받아 비공개 온보딩 계획. Codex 1~3차 반려(백업 비밀값 순서, MFA 복구 env, 시험 순서·판정, 백업 수동 실행 절차, 사진 저장 형식) → 4차 승인. 사용자 결정 D1~D8 대기 |
| 2026-12-26 | **08 적용 완료**([08](08-admin-ui-remote-access.md) §9): S0(노드 출발은 정책 무관 허용·serve → ClusterIP 가능) → 커밋 ①~④(`admin-ui` 고정 IP Service, Dozzle 인증 → `:8080`, ArgoCD viewer helm rev 8) → ACL·serve → 시험 T1~T12(T4 휴대폰·T6 생략). 편차 #44~#46(01 v4.6). **결정 57**(사용자: 추천안): 서버 맥 재부팅 확인은 다음 재시작 때, 두 화면 쿠키 상호 전달 수용 |
| 2026-12-26 | **결정 56**(사용자): 관리 화면(ArgoCD·Dozzle) 상시 접속은 **A안 Tailscale serve**(`u-server.<tailnet>.ts.net`, 443 ArgoCD·8443 Dozzle, 공개 주소 없음). F2 관리자 계정 기기 전부, F3 HTTPS(서버 이름이 인증서 투명성 로그에 남음 수용), F4 ArgoCD `viewer`(readonly) 추가, F5 Dozzle simple 인증 필수, F6 같은 맥 에이전트는 주소에 닿고 화면 비밀번호만 경계인 위험 수용(결정 11 연장). B안(Cloudflare Access)은 비교 기록만([08](08-admin-ui-remote-access.md) §7-1). 계획 Codex 1·2차 반려 → 3차 조건부 승인 → 조건 반영(v0.4). 구축 지시 |
| 2026-12-25 | **결정 54**(사용자: 추천안): 배포 결과 메일을 **HTML 카드 양식**으로(`html: true`). 메일 허용 목록에 ns·리소스 이름·훅 단계·KST 시각, 공개 저장소 2개 커밋 링크, `*.jsnspace.com` 서비스 버튼, 서비스 로고(고정 공개 PNG, jblog)를 더함. 오류 원문·로그·값은 계속 제외, 텍스트 대체본 없음 수용. Codex 1·2차 반려 → 3·4차 승인, helm rev 7 적용·시험 발송 4통([07](07-logs-ui-and-deploy-notify.md) §4-2·§9) |
| 2026-12-22 | **jblog 공개**(P6 구축, 사용자 지시, [06-6](06-6-p6-jblog-public.md) §9): P6-0 jblog 확인 [jblog-24] → P6-1 DB 재초기화(빈 DB + migration 8개) → P6-2 Cloudflare `/internal` 차단 규칙(HSTS는 Cloudflare에서 켜지 않음) → jblog **`v0.1.6`**(robots.txt) 배포 확인 → **15:50 route 추가 = 공개** → P6-4 외부 시험 E1~E10·docs/05 대응표 통과(E8 `req.ip` = 실제 공인 IP, 위조 헤더 미채택) → P6-5 UptimeRobot 모니터 2개·시험 알림. 구축 중 변경·추가는 06-6 v0.5 §9-0(대시보드 Routes 탭, 시험 공통 규칙, `X-Powered-By` 후속). 남은 것: P6-6 첫 글·다음 날 백업 내용 확인, P6-7 1주 관찰 |
| 2026-12-22 | **P6 계획**([06-6](06-6-p6-jblog-public.md) v0.4, Codex 1~3차 반려 → 4차 승인) + **결정 50~52**(사용자): 결정 50 = P6 D1 실데이터 반입 없음(공개 후 새로 작성)·D2 서버 맥 잠자기 유지(**결정 12 확정**: 멈춤 수용)·D3 UptimeRobot 무료, 결정 51 = D4 합성 데이터는 DB 재초기화(06-5 R8-4 절차), 결정 52 = D5 에이전트 `jblog_read` 전체 허용 위험 수용(민감 컬럼 목록·운용 규칙·재검토 시점). 구축 지시 대기 |
| 2026-12-22 | **새 VM 전체 복구 훈련 통과**(결정 46, [06-5](06-5-full-recovery-drill.md) §9): R0(도구 01b·11·12 Codex 3차 승인·합성 시험, R8 복원 계약 docker 사전 확인) → 10:01 R1(SET-B) → 기존 VM 정지·새 VM(사용자 설치) → OS·k3s → **Drive 키트·종이 비밀번호로 봉인 키 복원** → ArgoCD(알림 끔)·플랫폼 → Garage 키 → SET-B 복원 = 기준 자료 전부 일치 → 해제·jblog 기능 F 동일·보안 동작·`drill/` 격리 백업·재부팅 복귀 → 기존 VM 원상 복귀(원격 main 차이 0, DB·Garage = R1). 약 1시간 45분. 편차 #40~#42. **P6(jblog 실데이터·공개) 전제 충족** |
| 2026-12-19 | **저장소 README·설명 최신화**(infra·infra-apps, Codex 1차 반려 → 2차 승인: 호스트명·방화벽 문구 제거, 예외 우회 경로 차단). infra-apps `values-check`에 **루트 README.md 수정·추가만인 PR은 값 검사 생략** 예외(`--no-renames`, 삭제·이름변경·혼합은 정상 검사, 임시 저장소 5가지 시험). 이 PR(#24)만 사용자가 ruleset 우회 목록에 Repository admin을 잠깐 추가해 머지 → 복원 확인(배포 봇만). **결정 49**(사용자: 추천안): jblog 값 파일의 관리자 GitHub ID·콜백 주소는 수용, 새 서비스부터 개인 식별 값은 앱 비밀값으로 |
| 2026-12-19 | **07 적용 완료**([07](07-logs-ui-and-deploy-notify.md) §9): Dozzle(N1, 예외 2개 `nodes` list·`default` pods list, 네트워크 8/8, 브라우저 확인) + 배포 결과 메일(N2 사용자 Email Routing·Resend → N3 SealedSecret·helm rev 4~6, 트리거 시험 ①~⑦ 기대 통수 일치, 재시작 중복 0). 편차 #36~#39(한글 발신 표시 이름 불가, 실패 메일 약 5분 지연, **배포 중 수동 refresh 금지**). 복구 키트 비밀번호 교체(새 이미지 B 방식, verify 통과). `04-argocd.sh` `NOTIFY=off`(06-5 훈련용) |
| 2026-12-19 | **결정 47·48**(사용자: 추천안): ① **Dozzle** 관리자 실시간 로그 화면(k8s 모드, 서비스 ns 한정 권한, 셸·재시작·외부 통신 끔, port-forward만) ② **배포 결과 메일**(ArgoCD Notifications, 배포 = backend·frontend Deployment `configured`, `deploy@jsnspace.com` 별칭, Resend). 계획 [07](07-logs-ui-and-deploy-notify.md)(Codex 1·2차 반려 → 3차 승인). 06-5 훈련 중에는 알림 끔 |
| 2026-12-16 | jblog **P4a 완료**([06-2](06-2-p4-jblog-onboarding.md) §12-4): 설정 병합 PR #199(`dev` `1163536`) 관리자 확인(deny 2개만 추가, 플랫폼 값 표 일치), 에이전트 연결 확인 [jblog-13] 통과. 다음 P4b(T-M9②·T-M11②, 별도 계획) → P5 백업. 공개 서비스는 여전히 없음 |
| 2026-12-16 | P4 S11 **가이드 방식 2 반영**(사용자 결정: 서비스별 값은 서비스 `CLAUDE.md` "플랫폼 값" 표로, Codex 4차 승인): `agent/DEPLOY-GUIDE.md`·`CLAUDE.service.md` 갱신, jblog에 설정 병합 요청 [A-13](settings deny 2개 추가, `CLAUDE.md` 편집·`~/.claude` 메모리는 jblog 절차대로 허용) |
| 2026-12-16 | **결정 30**(사용자 A안, Codex 2차 승인): 루트 앱 `platform` live `prune: true` → Git 값 `false`로 정렬, 편차 #27 해소. jblog P4 T-J8 `jblog_read` 확인 통과 |
| 2026-12-16 | jblog P4 2부 보류 항목 **사용자 승인**: 결정 28(T-J5 #7 보상 삭제 실패 → jblog 통합 시험 + 실측 #6·#8로 대체), 결정 29(T-J6 #8b 비노드 192.168 → #7 실측 + 정책 정적 확인으로 대체). 남은 P4a: `jblog_read` 확인, S11 가이드 병합(별도 Codex 검수) |
| 2026-12-16 | jblog **P4 2부 실행**(사용자 지시, [06-2](06-2-p4-jblog-onboarding.md) §11): T-J1~J4·J7·T-M10·T-M11①·T-M12·T-M9① 통과, T-J5 #7·T-J6 #8b는 대체 검증 승인 대기, T-J8 `jblog_read` 확인·가이드 병합(별도 검수) 남음. 편차 #28(T-J7 비교 대상). infra-apps PR #9~#16·#18(#17은 브랜치 이름 위반으로 닫음), jblog 태그 `v0.1.2`·`v0.1.1`(시험용). 공개 서비스는 여전히 없음 |
| 2026-12-16 | jblog **P4 1부**(사용자 지시, [06-2](06-2-p4-jblog-onboarding.md) Codex 6차 1부 승인): 결정 22~27(운영 OAuth App 지금 등록, 앱 비밀값 원본은 관리자 맥, recovery로 먼저 온보딩, P4a/P4b 분리·P4b가 P5 조건, 시험 태그는 관리자, T-M12 v0.1.2→revert→v0.1.1). `v0.1.0` 첫 배포·T-M3·T-M4② 통과. 공개 서비스는 여전히 없음 |
| 2026-12-11 | 관리자 ↔ 에이전트 소통 폴더 `docs/comms/` (공개 저장소라 비밀값·개인정보 금지). 에이전트 거부 규칙을 1_infra 최상위 경로별로 나누고 `docs/comms/<svc>.md`만 수정 허용, 커밋은 관리자가 검토 후 |
| 2026-12-11 | 관리자용 `CLAUDE.md` 추가 (작업 규칙·접근 방법·구축 함정) |
| 2026-12-09 | 호스트 맥 재부팅 시험 통과 (UTM LaunchAgent, log-proxy DNS 수정) |
| 2026-12-09 | **결정 11 확정**: 에이전트는 사용자 맥 계정에서 격리 없이 실행(위험 감수) + 실수 방지 장치 3개(CLAUDE.md 규칙, kubectl 기본 = 에이전트 kubeconfig, Claude Code 거부 규칙). PAT 생략 → v3.8 |

## 3. 현재 서버 상태

| 항목 | 상태 |
|---|---|
| 가상화 | Apple Virtualization VM, 호스트 맥이 잠들거나 꺼지면 함께 멈춤 |
| VM 네트워크 | `192.168.64.2` (호스트 NAT), 집 LAN에서 직접 접근 불가 |
| Tailscale | `u-server` = `100.83.162.35` (`ssh u-server`) |
| 설치된 도구 | tailscale만 (docker, k3s, nginx, cloudflared 없음) |
| SSH | ✅ 강화 (2026-12-04): 공개키만, root 차단, `AllowUsers jason` |
| 방화벽 | ✅ ufw 활성 (2026-12-04): 들어오는 연결 차단, SSH는 Tailscale과 호스트 맥(192.168.64.1)만 |
| 주의 | Tailscale `ts-input`이 tailnet 트래픽을 ufw보다 먼저 허용 → tailnet 제한은 Tailscale ACL로 |

## 4. A안 v3.7 한눈에 보기

```mermaid
flowchart LR
    U["사용자"] -->|HTTPS| CF["Cloudflare<br/>DNS · TLS · WAF"]
    CF -->|Tunnel| CFD["cloudflared"]
    CFD --> NGX["NGINX Ingress<br/>(ClusterIP)"]
    NGX -->|"/"| FE["frontend"]
    NGX -->|"/api"| BE["backend"]
    NGX -->|"media. (서명된 GET)"| NAS
    BE --> DB[("PostgreSQL<br/>서비스별")]
    BE --> NAS[("Garage<br/>서비스별 버킷")]

    AG["🤖 서비스 에이전트"] -->|"배포 태그 push (vX.Y.Z)"| CI["GitHub Actions"]
    CI -->|이미지| GHCR[("GHCR")]
    CI -->|"더 높은 버전이면 tag+digest 커밋"| APPS["infra-apps<br/>(값 파일)"]
    CHART["infra/charts/service<br/>(관리자 템플릿)"] --> ARGO
    ARGO["ArgoCD"] -->|감시| APPS
    ARGO -->|"차트 + 값 → schema 검증 → svc 범위 동기화"| FE & BE
```

## 5. 저장소 구조

```
infra/            # 이 저장소: 플랫폼 + 서비스 차트(charts/) + 온보딩(tenants/) + 문서. 사용자만 수정
infra-apps/       # 서비스별 값 파일(apps/<svc>/*.yaml). deploy-bot·에이전트가 수정
<svc>-frontend/, <svc>-backend/   # 서비스 코드 저장소
```
자세한 구조는 [01 §3](01-plan-a-k3s-nginx-argocd.md)을 보세요.

## 6. 다음 단계

1. ✅ v3.4 (배포 태그 방식) Codex 승인 (2026-12-07)
1. ✅ v3.5 (에이전트 DB 읽기·마이그레이션·로그 분석) Codex 승인 (2026-12-09)
1. ✅ v3.6 (비밀값 원본 `.env`, 비밀번호 관리자 안 씀) Codex 승인 (2026-12-09)
2. 구축 전 사용자 확인: u-server 온라인 상태. 에이전트 격리 방식은 구축 단계 9 전까지. 도메인과 실제 서비스는 구축 후 결정해도 됨 (샘플 서비스로 진행)
3. 사용자의 구축 지시 → [01 §17](01-plan-a-k3s-nginx-argocd.md) 순서로 구축 (단계 6, 11은 보류)
