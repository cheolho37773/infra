# 새 VM 전체 복구 훈련 계획 (v0.5, 2026-12-22) — Codex 1차 반려 → v0.2(§8) → **2차 승인**(권장 3 반영 v0.3). 구축 지시(2026-12-19) → R0 → **2026-12-22 훈련 통과**(§9). v0.4: R0 도구 구현에 맞춘 절차 보정, v0.5: 실행 중 발견한 명령 경로 정정

근거: docs/01 §9-4(복구 시나리오)·§12-4(복구 모드)·§17(구축 순서)·§20, docs/00 §2(서버 보안 기준), [06-4](06-4-p5-backup.md)(P5 백업, 복원 훈련 Q7), 결정 46(결정 43 변경), docs/06 P6(공개) 전제.

**kubeconfig는 항상 명시한다.** 기존 서버 `~/.kube/u-server.yaml`, 훈련 VM **`~/.kube/u-server-drill.yaml`**(따로 만듦). 관리자 맥 기본 `~/.kube/config`는 에이전트용이라 쓰지 않는다. kubeconfig를 쓰지 않는 bootstrap 스크립트(04·07)는 `KUBECONFIG=~/.kube/u-server-drill.yaml`로 실행하고, 실행 전마다 **대상 확인 게이트**(`kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}'` = 훈련 VM Tailscale IP, 노드 이름 `u-server`, 노드 생성 시각이 훈련 당일)를 통과해야 한다.

## 0. 목적과 범위

**"서버 VM이 통째로 사라졌다"고 가정하고, git(공개 저장소) + R2 백업 + 복구 키트(Google Drive dmg + 종이 비밀번호)만으로 같은 서비스를 다시 세울 수 있음을 증명한다.** 06-4 Q7은 데이터 경로를 증명했고, 이번에는 OS부터 플랫폼·서비스까지 **전체 재구성 절차**를 증명한다. jblog 실데이터·공개(P6) 전 조건이다(결정 46).

| 포함 | 제외 |
|---|---|
| 같은 서버 맥(Intel, 16GB)에 같은 사양 새 VM → Ubuntu 26.04 → `bootstrap/01·01b·02·04·07·08` → Sealed Secrets 키 복원(키트) → ArgoCD·플랫폼 → **복구 모드** → Garage 재구성 → DB·미디어 복원 → 검증 → 복구 모드 해제 → 보안·백업 경로 확인 → 재부팅 복귀 | GitHub·Cloudflare·healthchecks·Tailscale **계정** 복구(계정은 그대로 사용), 에이전트 kubeconfig, 외부 공개, 호스트 맥 재설치·다른 하드웨어 |
| 비밀값은 **Google Drive에서 내려받은 키트 dmg**에서(D2). 관리자 맥 `~/.infra-secrets`는 쓰지 않음 | |

**완료 기준**
1. 새 VM 플랫폼 앱 전부 Synced/Healthy, SealedSecret 전부 복호화(키 복원 증명).
2. 복원 DB = R1 기준 자료: 스키마(소유자·권한)·행 수·내용 해시·시퀀스·함수·트리거 + **DB ACL·`pg_default_acl`·역할 속성/설정**(06-4 §9-9 역할 기준표) 일치.
3. 미디어: **R1에 있던 객체 전부 존재·sha256 일치**. history 합집합 때문에 생긴 추가 객체는 출처(history 날짜)를 확인해 기록(§12-2상 허용).
4. 복구 모드 해제 뒤 jblog 기능 확인 F·sample health 통과, migration "No pending".
5. 보안 동작: admission 거부 1건, 서비스 NetworkPolicy 허용·차단 핵심, 에이전트 RBAC 핵심(관리자 자격의 `--as` impersonation으로 권한 판정 — 실제 토큰 발급은 범위 밖), Loki 조회(tenant 강제), cloudflared `/ready`, heartbeat 실제 수신(사용자 대시보드), DNS·Service 통신.
6. 새 VM **재부팅** 뒤 마운트 → AppArmor → k3s → 앱 자동 복귀.
7. 백업 경로: 새 VM에서 수동 백업 1회 Complete — **R2의 격리 경로**(`u-server-backup/drill/`)에만 씀(R10).
8. 기존 VM으로 되돌린 뒤 모든 앱 Synced/Healthy, DB·Garage가 R1과 같음, 다음 예약 백업 정상.
9. 걸린 시간·막힌 곳을 docs/01 §12-4·§17에 반영.

## 1. 결합 지점 (2026-12-19 기존 서버에서 확인)

| 지점 | 사용처 | 훈련 VM 처리 |
|---|---|---|
| 호스트 이름 `u-server` | 노드 이름 → `platform/storage/garage.yaml:15`, `platform/logging/storage.yaml:15`, `tenants/*/db-pv.yaml:15` nodeAffinity | 새 VM 호스트 이름 `u-server`(Tailscale 기기 이름만 `u-server-drill`) |
| VM 내부 IP `192.168.64.2` | `bootstrap/k3s-config.yaml:5` node-ip, `platform/netpol/platform-ingress.yaml:55`, `platform/logging/networkpolicy.yaml:27` | netplan **고정 IP**. 다르면 중단 |
| Tailscale IP `100.83.162.35` | `k3s-config.yaml:4` tls-san, `~/.ssh/config`, `~/.kube/u-server.yaml` | 새 IP를 **`/tmp/k3s-config.yaml`에 추가**(`02-k3s.sh:6`이 이 파일을 복사), git 파일은 그대로. ssh 별칭·kubeconfig 따로 |
| `/srv/db/<svc>` `2770 999:999`, `/srv/logs/loki` `2770 10001:10001`, `/srv/media/garage` `700 10010:10010`(+`meta`·`data`) | DB·Loki·Garage PV(`local.path`) | `01-os.sh`는 마운트 루트만 만듦(`:19`) → **`01b-host-extra.sh`**(신규)가 만듦 |
| ufw 기본 정책·SSH 예외·활성화 | docs/00 §2-3 | `01-os.sh`는 k3s 대역 허용만(`:54`) → 01b |
| sshd `10-hardening.conf` | docs/00 §2-2 | 01b |
| sudoers `50-jason-readonly`, NOPASSWD 없음, `lxd` 그룹·설치 도구 없음 | docs/00 §2-1-1 | 01b가 설치·확인(새 Ubuntu 기본값 확인) |
| `/etc/infra/healthchecks.env`(root 600) | `08-disk-check.sh:6` | R5 도구가 새 VM 사용자 홈에 600으로 놓고 01b가 root로 설치 후 삭제 |
| AppArmor 보정·journald·unattended-upgrades·k3s drop-in | `01-os.sh` | 그대로 |
| 플랫폼 앱 순서 | `platform/apps/*.yaml`에 sync-wave 없음(자동 재시도로 수렴) | R6에 **대기 게이트** |
| Garage 버킷·쿼터·키 | `07-garage-init.sh`는 layout만(`:5`) | R7에서 버킷·쿼터·키 import·권한 |
| 서비스 recovery 렌더 | `charts/service/templates/{backend,frontend}.yaml:25` replicas 0, `ingress.yaml:2`·`migration.yaml:3` 미렌더, **postgres·log-proxy·Secret은 렌더** | §12-4 문구 정정(docs/01) |

## 2. 사용자 결정

| # | 결정 | 선택지 | 추천 | 이유 |
|---|---|---|---|---|
| D1 | 훈련 VM 위치 | **A. 서버 맥, 기존 VM 정지**(확정 2026-12-19) | A | 같은 CPU·아키텍처·스크립트 |
| D2 | 비밀값 출처 | **A. Drive 키트(종이 비밀번호)** / B. 관리자 맥 `~/.infra-secrets` | **A** | 맥 + 서버 손실 경로 증명 |
| D3 | 훈련 뒤 | **A. 기존 VM으로 되돌림** / B. 훈련 VM 유지 | **A** | 기존 VM의 IP·kubeconfig·문서가 맞음 |
| D4 | 시간대 | **A. 낮(10:00~20:00 KST) 한 번에** | **A** | 03:00 백업과 겹치지 않게 |
| D5 | 사양 | **A. 기존과 같음(4 vCPU/11GiB/275GB, Ubuntu 26.04)** | **A** | 결합 지점·loop 크기가 같아야 함 |
| D6 | 배포 동결 | **A. jblog 태그·infra-apps 변경 동결(comms) + 진행 중 CI 없음 확인** | **A** | 기준 자료·되돌림 혼란 방지 |

## 3. 절차

**(사)** 사용자, **(C)** Claude. sudo는 사용자가 `! ssh -t … sudo …`. 단계마다 시각·판정·걸린 시간 기록.

### R0. 사전 준비 (기존 VM 가동 중, 훈련 전날까지)
1. (C) 기존 상태 기록: 앱 목록·상태, 버전(k3s·ArgoCD·Sealed Secrets·Garage), `pv,pvc -A`, Garage 버킷·키 이름·권한 표, CronJob suspend, 서비스 이미지 digest.
2. (C) **도구 작성·Codex 검수·합성 시험**: `bootstrap/01b-host-extra.sh`, `bootstrap/11-restore-kit-to-cluster.sh`, `bootstrap/12-garage-import-keys.sh`(§3-1).
3. (C) **R8 복원 계약 사전 확인**(로컬 docker): 두 서비스의 **현재 렌더 초기화 SQL**(`backupRole` 포함)로 postgres 18.7을 초기화 → 최신 운영 세트 덤프(backup ns 조회 파드에서 스트림)를 `postgres` 연결로 `pg_restore --exit-on-error --single-transaction` → rc 0, 그리고 복원본 vs 운영 기준 자료(스키마·행·시퀀스·정의·DB ACL·`pg_default_acl`·역할 설정) 비교. 다르면 차이를 분석해 R8 절차를 고친 뒤 Codex 재검수.
4. (사) 서버 맥 여유 공간 ≥ 100GB, Ubuntu 26.04 ISO, 자동 시작 plist 경로·UTM VM 이름 확인(`bootstrap/host-mac-utm-autostart.plist`).
5. (C) comms 배포 동결 공지(D6). 훈련 당일 시작 전 `gh run list`로 jblog·infra-apps 진행 중 실행 0 확인.

### R1. 기준 자료와 마지막 백업 (기존 VM, 훈련 시작 직전)
1. (C) 기준 SHA 기록: `infra` main, `infra-apps` main(원격 `git ls-remote`), 서비스 이미지 digest.
2. (C) CronJob **suspend true 커밋**(06-4 §3-2 규칙) → Active 0 → 06-4 Q7-2 방식: 스냅샷 세션 → 같은 스냅샷 기준 자료(위 완료 기준 2의 항목 전부) → `DUMP_SNAPSHOT_*` 수동 백업(`HC_MODE=prod`) → 시퀀스 직전 = 직후 → 세션 종료. 이 세트가 **SET-B**.
3. (C) 미디어 기준: 버킷별 객체 키·크기·sha256 목록(backup ns 조회 파드).
4. (C) 이후 git main 변경은 훈련 절차 커밋만.

### R2. 기존 VM 정지, 새 VM 설치
1. (사) **자동 시작 먼저 끄기**: `launchctl unload <plist>` → 기존 VM `u-server` 정지(삭제 금지) → UTM 목록에서 정지 확인.
2. (사) 새 VM(UTM 이름 `u-server-drill`): D5 사양, Shared 네트워크, Ubuntu 26.04, 사용자 `jason`, 호스트 이름 **`u-server`**, OpenSSH.
3. (사) netplan 고정 IP `192.168.64.2/24`(기존과 같은 게이트웨이·DNS) → `ip -4 addr`. 다르면 중단.
4. (사) Tailscale: `tailscale up --hostname u-server-drill --advertise-tags=tag:server` → (C) 새 IP 확인, ACL(`tag:server` 22·6443) 적용 확인.
5. (C) `~/.ssh/config` `Host u-server-drill`, 공개키 등록은 (사)(설치 화면 또는 `ssh-copy-id`).
6. (C) `hostname` = `u-server`, `uname -m` = x86_64.

### R3. OS 준비
1. (C) `bootstrap/` 복사(`scp`, 비밀 없음).
2. (사) `sudo bash /home/jason/bootstrap/01-os.sh` → `sudo bash /home/jason/bootstrap/01b-host-extra.sh jblog sample`(R5 전이라 healthchecks 설치는 건너뜀, R5 뒤 `--healthchecks`로 다시). sshd 설정이 바뀌면 15분 자동 되돌림 타이머가 걸림 → (사) **다른 터미널에서 새 ssh 접속 확인** 후 `sudo bash /home/jason/bootstrap/01b-host-extra.sh --confirm-ssh`. 공개키(`authorized_keys`)가 없거나 쓸 수 없으면 sshd 전에 중단.
   - (2026-12-31 추가, 06-8 D5) `space-hub-demo`까지 되살릴 때는 이어서 `sudo bash /home/jason/bootstrap/14-demo-disk.sh`(데모 DB 전용 3GB, 백업 없음). 건너뛰면 데모 DB 파드만 시작하지 못하고 다른 서비스는 영향 없다.
3. (C) 확인: `findmnt` 3개, sparse 아님, 폴더 소유·권한 = §1 표, `aa-status`, `ufw status verbose` = docs/00 §2-3, `sshd -T`의 하드닝 값, `sudo -n true` 실패(비밀번호 필요)·`sudo -n ufw status` 성공, `groups jason`에 lxd 없음.

### R4. k3s
1. (C) `/tmp/k3s-config.yaml` 준비: `bootstrap/k3s-config.yaml` + `tls-san`에 새 Tailscale IP 추가(파일 내용은 비밀 없음) → `scp`.
2. (사) `sudo bash /home/jason/bootstrap/02-k3s.sh`.
3. (C) 실제 `/etc/rancher/k3s/config.yaml` 확인(SAN 두 개·node-ip·disable·secrets-encryption·kubelet-arg), 노드 Ready·IP 192.168.64.2, 버전 = R0, local-path default 해제, `k3s secrets-encrypt status`(사).
4. (사) 관리자 kubeconfig: `sudo install -m 600 -o jason /etc/rancher/k3s/k3s.yaml ~/k3s.yaml` → (C) `scp`로 `~/.kube/u-server-drill.yaml`(600) → 서버 쪽 사본 삭제 → server 주소를 새 Tailscale IP로(`kubectl config set-cluster`). 내용은 출력하지 않음. 대상 확인 게이트 통과.

### R5. Sealed Secrets 키 복원 (키트, D2)
1. (사) Drive에서 키트 dmg 내려받기 → `bash ~/IdeaProjects/toy_project/1_infra/bootstrap/11-restore-kit-to-cluster.sh <dmg> --server https://<R2-4 새 Tailscale IP>:6443`(§3-1): 대상 확인 게이트 → 읽기 전용 attach(종이 비밀번호) → 키트 키 형식·지문(= infra-apps 공개 인증서)·healthchecks 형식을 **apply 전에** 확인 → 키 apply → healthchecks URL을 정규화해 새 VM `~/.hc.env`(600)로 → detach → 출력은 키 Secret 이름·개수·인증서 지문. healthchecks 전달만 실패하면 `--hc-only`로 다시.
2. (C) 키 Secret 1개, 지문 = `infra-apps/sealed-secrets-cert.pem`(06-4 §9-4).
3. (사) `sudo bash /home/jason/bootstrap/01b-host-extra.sh --healthchecks` → `/etc/infra/healthchecks.env` root 600, `~/.hc.env` 삭제 → `sudo bash /home/jason/bootstrap/08-disk-check.sh` → `sudo systemctl start disk-check.service` 성공(80% 미만이라 ping 없음 = 정상).

### R6. 복구 모드 커밋과 ArgoCD (§12-4)
1. (C) **복구 모드 커밋**(main): `platform/backup/cronjob.yaml` `suspend: true`(R1에서 이미 true), `tenants/{jblog,sample}/application.yaml` `platform.mode: recovery` + `syncPolicy.automated` 제거. 기존 VM은 꺼져 있음. 원격 main SHA 기록.
2. (C) `KUBECONFIG=~/.kube/u-server-drill.yaml NOTIFY=off bash bootstrap/04-argocd.sh`(대상 게이트 후). **배포 결과 메일은 훈련 내내 끔**(새 클러스터는 발송 기록이 없어 기존 상태로 메일이 다시 가고, 훈련 중 실패가 실제 알림처럼 보임, docs/07 §4-4). 로그 화면이 필요하면 `bash bootstrap/logs-ui.sh --kubeconfig ~/.kube/u-server-drill.yaml`.
3. (C) **대기 게이트**(각 단계 Healthy를 확인한 뒤 다음): ① sealed-secrets 컨트롤러 Ready, 키 Secret 1개 그대로(새 키 생성 없음) ② **이 시점에 생성된** 플랫폼·tenants SealedSecret 전부 `Synced=True`(앱·frontend Secret은 서비스 차트가 만들므로 R8-1에서 재확인) ③ storage-classes·admission-policies·platform-netpol ④ storage(Garage 파드 Running) ⑤ logging·ops·cloudflared·nginx-ingress·backup ⑥ tenants Synced(서비스 앱은 수동 대기). ⑦ `kubectl get jobs -A`에 백업 Job 0, backup CronJob suspend true.

### R7. Garage 재구성
1. (C) `KUBECONFIG=… bash bootstrap/07-garage-init.sh`(layout 16GiB).
2. (C) 버킷 `jblog-media`·`sample-media` 생성, 쿼터 5GiB(`tenants/<svc>/storage.md`) — **12가 함께 수행**(멱등).
3. (C) `bash bootstrap/12-garage-import-keys.sh --server https://<새 IP>:6443 jblog sample`(§3-1). ※ Garage는 **한 번 지운 키 ID를 다시 가져오지 못함**(KeyAlreadyExists) → 훈련 중 키를 지우지 않는다. 막히면 Garage 데이터를 비우고 R7-1부터: 클러스터 Secret(`svc-<svc>/<svc>-s3`의 RW·RO, `backup/backup-secrets`의 GARAGE_BACKUP_*)에서 키를 읽어 **`garage json-api ImportKey -`에 stdin JSON**으로(인자 노출 없음) → 이름 `<svc>-media-rw`·`-ro`·`backup-ro` → 권한(R0 표와 같게: rw=RW, ro=R, backup-ro=R) → 키 이름·권한 표 = R0.

### R8. 서비스 DB 기동과 복원 (복구 모드)
1. (C) svc-jblog·svc-sample **수동 sync**: 렌더 = Secret·PostgreSQL·log-proxy, backend·frontend replicas 0, ingress·migration 없음. postgres Ready → 차트 초기화가 만든 역할 4개·DB ACL·기본 권한 = 역할 기준표(06-4 §9-9). 서비스 SealedSecret(`<svc>-db`·`<svc>-s3`·앱 Secret·jblog frontend Secret) 기대 목록 전부 `Synced=True`.
2. (C) SET-B 복원: backup ns 조회 파드의 `r2crypt` 스트림 → sha256 = backup-set.json → **`postgres` 슈퍼유저 연결**(`k exec -i <svc>-postgres-0 -- pg_restore -U postgres -d <db> --exit-on-error --single-transaction`), 대상은 **차트 초기화 직후 DB**(R0-3 사전 확인으로 성립 증명).
3. (C) 비교: 완료 기준 2 전부.
4. **재시도 초기화**: `kubectl scale sts <svc>-postgres --replicas=0` → (사) `sudo find /srv/db/<svc> -mindepth 1 -delete` → replicas 1 → 초기화 재실행 → 2부터. ※ 초기화 SQL의 기존 세 역할 비밀번호는 `psql -v` 인자로 전달됨(기존 알려진 노출, docs/01 §20-3) — 새 VM 첫 기동 때도 같음(수용, 개선은 별도).

### R9. 미디어 복원
1. (C) 임시 쓰기 키(`garage key create`, 출력은 600 파일) → §12-2 규칙: `media/current/<b>` + **SET-B 날짜 당일 포함 이후** `media/history/*/<b>` → `garage:<b>`(`--ignore-existing`) → 임시 키 삭제.
2. (C) 판정: R1 객체 전부 존재·sha256 일치. 추가 객체는 history 출처와 함께 기록.

### R10. 복구 모드 해제와 서비스·보안 확인 (새 VM)
1. (C) 커밋: tenants `mode: normal` + `automated` 복원(**백업 suspend는 true 유지**) → svc sync → migration "No pending" → backend·frontend Ready.
2. (C) jblog F(06-4 §9-8), sample health, heartbeat CronJob 성공 → (사) healthchecks에서 수신 확인, cloudflared `/ready`.
3. (C) 보안 동작(완료 기준 5): admission 거부(서비스 ns에 NodePort Service 생성 시도), 서비스 netpol(backup·backend 경로 몇 개), RBAC(`kubectl auth can-i --as=system:serviceaccount:svc-jblog:agent-jblog` 핵심 4개), Loki 조회(tenant 없이 거부, platform tenant 조회).
4. (C) 백업 경로(격리): 수동 Job 1회, `HC_MODE=off` + **`R2CRYPT_BASE=r2:u-server-backup/drill`**(upload.sh가 지원) → Complete, `drill/sets/<SET>/COMPLETE`. 공유 `sets/`·`media/`·`locks/`는 건드리지 않음. 네트워크 핵심 4개(postgres·Garage 열림, API 서버·backend 막힘).
5. (사) 새 VM **재부팅** → (C) 마운트·AppArmor·k3s·앱 Synced/Healthy 복귀.
5-1. (2026-12-26 추가, 결정 56) **관리 화면**: [08 §3-5](08-admin-ui-remote-access.md) 순서 — R6 게이트 ⑤에서 `admin-ui` 고정 IP 확인 → Dozzle 로그인 확인 → (사) `13-admin-ui-secrets.sh restore-admin --kubeconfig <훈련 kubeconfig>` → `set-viewer` → 새 노드 Tailscale(태그·HTTPS·funnel 없음) → (사) `sudo bash /home/jason/bootstrap/13-admin-ui-serve.sh apply`. 훈련에서는 기존 VM과 tailnet 이름이 겹치지 않게 새 노드 이름을 확인하고, 되돌릴 때(R11) 새 노드 serve는 `reset`.
6. (C) 시간 합계·막힌 곳 기록.

### R11. 기존 VM으로 되돌리기 (D3-A) — 순서 고정
1. (C) 새 VM의 Job·작업 없음 확인(`get jobs -A`에 Active 0).
2. (사) **새 VM 정지** → UTM에서 정지 확인. (C) Tailscale에서 `u-server-drill` 오프라인 확인.
3. (C) git 되돌림: 복구 모드 커밋 revert + `cronjob.yaml` `suspend: false` → push → `git ls-remote` 원격 main으로 `git diff <R1 infra SHA>..origin/main -- platform tenants charts` = 0(백업 suspend 제외), `infra-apps` main = R1 SHA.
4. (사) 기존 VM 시작 → `launchctl load <plist>`.
5. (C) `~/.kube/u-server.yaml`: 노드 Ready, 앱 Synced/Healthy, DB 행 수·Garage 객체 수 = R1, CronJob suspend false, heartbeat. 알림 컨트롤러 Ready·로그 오류 0(기존 VM은 알림 켜진 그대로), R10 새 VM에서는 `argocd-notifications-secret` 복호화(`Synced=True`)만 확인.
6. (C) R2 공유 경로 점검: `locks/` 없음, 훈련 기간 새 세트 = SET-B뿐, `media/current` 변화 없음(R1 이후).

### R12. 정리
1. (사) 훈련 VM 삭제, Tailscale `u-server-drill` 기기 제거.
2. (C) `~/.ssh/config` 항목·`~/.kube/u-server-drill.yaml` 삭제, R2 `drill/` 경로 삭제(rclone purge, 조회 파드).
3. (C) comms 동결 해제 공지. 문서: §9, docs/01 §12-4·§17(실측 시간·보완), §20(편차), §20-3, 결정 46, CLAUDE.md.

### 3-1. 새 도구 요구사항 (R0-2에서 작성·Codex 검수·합성 시험)
| 도구 | 실행 | 요구사항 |
|---|---|---|
| `bootstrap/01b-host-extra.sh <svc>… \| --healthchecks \| --confirm-ssh` | 서버 root | 멱등. 폴더(§1 표 값), ufw(docs/00 §2-3: default deny in/allow out, 22 tailscale0, 22 enp0s1 from 192.168.64.1, enable, **예상 밖 허용 규칙 있으면 중단**; routed는 설정 안 함 — k3s가 ip_forward를 켜면 기존 서버처럼 deny로 보임), sshd `10-hardening.conf`(docs/00 §2-2): 공개키 실제 1개 이상·소유·권한 검사 → 백업 → `sshd -t`(실패 시 복원) → 15분 자동 되돌림 타이머 → reload → 새 접속 확인 후 `--confirm-ssh`(대기 중 재변경 차단), sudoers `50-jason-readonly`(`visudo -cf`) + NOPASSWD 파일 없음 확인, `lxd` 그룹 제외·`lxd-installer` 제거, `--healthchecks`: `~/.hc.env`(정확히 1줄 `HC_PING_URL=https://<호스트>/<경로>`만) → 값만 꺼내 `/etc/infra/healthchecks.env` root 600으로 새로 씀(root가 source하는 파일) 후 원본 삭제. 값 출력 없음 |
| `bootstrap/11-restore-kit-to-cluster.sh <dmg> --server <URL>` | 관리자 맥(사) | `10-recovery-kit.sh`의 attach·trap·잠금·`set +x`·`umask 077` 재사용(`KIT_LIB=1`), 대상 확인 게이트(kubeconfig 주소 = `--server`, 운영 주소 아님, 노드 1개·오늘(KST) 생성, ssh 호스트 machine-id = 노드), apply 전에 키 형식·지문(= 공개 인증서)·**개인키와 인증서 짝**·healthchecks 형식 확인, 키 apply는 stdin(오류 출력 차단), healthchecks는 정규화해 ssh stdin(600) 후 원격 권한 확인, `--hc-only`, 출력은 이름·개수·지문만, 실패·신호 시 detach |
| `bootstrap/12-garage-import-keys.sh --server <URL> <svc>…` | 관리자 맥(C) | 대상 게이트(11과 같음), 버킷·쿼터 생성(R7-2), Secret 값은 변수·파이프로만, `garage json-api ImportKey -`(stdin JSON), 이미 있는 키는 **ID·비밀 모두 같으면** 건너뜀·아니면 중단(`key info --show-secret` 출력은 변수에만, 키 없음은 `NoSuchAccessKey`만 인정), 권한 부여 후 표 확인(ID 비출력, 남는 권한이면 실패·안내), `set +x` |

## 4. 중단 규칙과 되돌리기

**어느 단계에서 멈추든 R11 순서(새 VM 작업 없음 → 새 VM 정지 → git 원복 push·확인 → 기존 VM 시작)를 그대로 쓴다.** 기존 VM 디스크는 건드리지 않지만 **R2는 공유**이므로 R11-6 점검을 반드시 한다.

| 상황 | 조치 |
|---|---|
| 20:00 KST까지 끝나지 않음, 또는 막힘 | R11 |
| 새 VM 내부 IP ≠ 192.168.64.2 | 고정 IP 재설정, 안 되면 R11 |
| 키 복원 후 SealedSecret 복호화 실패 | 키트 키 ≠ 활성 키 → 기록, R11 |
| 기존·새 VM 동시 가동 | 즉시 새 VM 정지 |
| R8 복원 실패 | 새 VM에서만 조사, R8-4로 재시도, 시간 넘으면 R11 |
| 중단 시 남은 것 | 키트 detach·임시 Garage 키·`~/.hc.env`·kubeconfig 사본·배포 동결 해제까지 R12 목록으로 추적 |

## 5. 위험과 수용

| 위험 | 대응 |
|---|---|
| 훈련 중 jblog·sample 중단(수 시간) | 비공개·합성 데이터, 배포 동결 |
| 복구 모드 커밋이 남은 채 기존 VM 시작 | R11-3 원격 diff = 0이 기존 VM 시작 조건 |
| 새 VM 백업이 공유 R2를 바꿈 | CronJob suspend 유지, 수동 Job은 `drill/` 경로, R11 순서 고정 |
| 같은 터널 토큰·heartbeat 공유 | 동시 가동 금지. heartbeat는 의도한 대체 |
| `psql -v` 비밀번호 인자(기존) | 수용, docs/01 §20-3 개선 항목 |
| 서버 맥 공간 | R0-4 ≥ 100GB |

## 6. Codex 검수 요청 항목
1. 1차 필수 7개·권장 반영(§8)의 충분성.
2. R0-3 사전 확인으로 R8 복원 계약이 성립하는지.
3. R11 순서와 R2 격리(`R2CRYPT_BASE`)로 공유 상태가 보호되는지.

## 8. Codex 1차 반영표 (반려 → v0.2)

| # | 분류 | 지적 | 반영 |
|---|---|---|---|
| 1 | 필수 | R11에서 suspend 해제가 새 VM 정지보다 먼저 → 새 VM이 공유 R2에 백업 | R11 순서 고정(작업 없음 → 새 VM 정지 → git 원복 → 기존 VM), 새 VM 백업은 suspend 유지 + 수동 Job `drill/` 격리, R11-6 R2 점검, 중단도 같은 순서 |
| 2 | 필수 | `02-k3s.sh`는 `/tmp/k3s-config.yaml`을 복사, 07·도구 kubeconfig 미지정 | R4-1 `/tmp` 준비·설치 후 실제 설정 확인, 모든 도구에 `KUBECONFIG`·대상 확인 게이트 |
| 3 | 필수 | bootstrap 밖 호스트 준비(Loki·Garage 폴더, ufw, sshd, sudoers·lxd, healthchecks 설치·즉시 실행) | `01b-host-extra.sh`(§3-1), R3·R5-3 확인 항목 |
| 4 | 필수 | 앱 순서 보장 없음, 07은 layout만, Job 없음 확인 누락 | R6-3 대기 게이트 ①~⑦, R7 버킷·쿼터·키·권한 명시 |
| 5 | 필수 | 차트 초기화 DB 위 복원 계약 미검증 | R0-3 docker 사전 확인(현재 렌더 init + 실제 덤프), R8 슈퍼유저 연결·비교 항목 확대(DB ACL·default ACL·역할 설정)·재시도 초기화 |
| 6 | 필수 | history 합집합과 "완전 일치" 모순 | 완료 기준 3·R9: R1 객체 전부·해시 일치, 추가 객체는 출처 기록, "당일 포함" |
| 7 | 필수 | 새 비밀 도구 미구체화, import 인자 노출, `sudo cat` | §3-1(대상 게이트·`set +x`·trap), Garage `json-api ImportKey -` stdin, kubeconfig는 `install` → `scp` → 삭제, `psql -v` 기존 노출 명시 |
| 권장 | — | 원격 SHA·두 저장소·digest·진행 중 CI | R1-1, R0-5, R11-3 |
| 권장 | — | 재부팅·보안 동작·cloudflared·heartbeat 수신 | 완료 기준 5·6, R10-2·3·5 |
| 권장 | — | 자동 시작 차단 순서, 중단 정리 추적, 기준은 R1 | R2-1, §4 마지막 행, 비교 기준 R1로 통일 |
| 참고 | — | recovery에서도 log-proxy 렌더 | §1 표·R8-1, docs/01 §12-4 정정 |
- Codex 2차 **승인**(필수 0). 권장 3 반영(v0.3): docs/01 흐름도 옛 문구, SealedSecret 확인을 R6(그 시점 생성분)·R8(서비스 차트분) 두 단계로, RBAC는 impersonation 판정으로 기준 통일.

## 9. 진행 기록
- 2026-12-19: 사용자 결정 — 공개 전 전체 복구 훈련 실시(결정 43 보류 → **결정 46**), D1 = 서버 맥에서 기존 VM 정지(RAM 16GB). v0.1 작성 → Codex 1차 반려(필수 7) → v0.2. 기존 서버 폴더 권한 확인(`/srv/db/<svc>` 2770 999, `/srv/logs/loki` 2770 10001, `/srv/media/garage` 700 10010, sudoers `50-jason-readonly`만, sshd `10-hardening.conf`, lxd 없음). Garage CLI `key import`는 비밀을 인자로만 받음 → `json-api ImportKey -`(stdin) 사용.
- 2026-12-19 **구축 지시 → R0-1 기존 상태 기록**(운영 VM): 노드 `u-server` k3s `v1.37.3+k3s1`·Ubuntu 26.04.1·커널 7.0.0-48·amd64. 앱 16개 Synced/Healthy(admission-policies·argocd-notify·backup·cloudflared·dozzle·logging·nginx-ingress·ops·platform·platform-netpol·sealed-secrets·storage·storage-classes·svc-jblog·svc-sample·tenants). ArgoCD v3.6.4, Sealed Secrets 컨트롤러 0.41.2(차트 2.22.0), Garage v2.6.0(layout dc1 16.0 GiB). PV: db-jblog 5Gi `/srv/db/jblog`, db-sample 10Gi `/srv/db/sample`, garage-media 19Gi `/srv/media/garage`, loki-logs 4Gi `/srv/logs/loki`. CronJob backup `0 3 * * *` suspend false, heartbeat `*/30`. 이미지: jblog-backend·frontend `v0.1.5`, sample-backend `v0.2.1`, sample-frontend `v0.5.0`(digest는 R1에서 기록), log-proxy nginx-unprivileged 1.30.6. **Garage**: 버킷 jblog-media·sample-media(객체 0, 쿼터 5.0 GiB), 키 5개 — 버킷마다 `R <svc>-media-ro`·`R backup-ro`·`RW <svc>-media-rw`. 서버: ufw deny in/allow out/(routed deny), 22 tailscale0(v4·v6)·22 enp0s1 from 192.168.64.1·10.42/10.43, 폴더 `/srv/db/<svc>` 2770 999, `/srv/logs/loki` 2770 10001, `/srv/media/garage` 700 10010, sudoers `50-jason-readonly`만, lxd 없음, sudo-rs 0.2.13, **기존 VM IP는 DHCP**(192.168.64.2, 새 VM은 R2-3 고정 IP). 자동 시작 plist는 UTM VM 이름 `u-server`.
- 2026-12-19 **R0-2 도구 작성·시험·Codex 검수**(1차 반려 필수 3 → 2차 반려 필수 1 → **3차 승인**): `bootstrap/01b-host-extra.sh`·`11-restore-kit-to-cluster.sh`·`12-garage-import-keys.sh`, `10-recovery-kit.sh` 라이브러리 모드(`KIT_LIB=1`). 합성 시험(로컬 docker k3s v1.37.3 노드 `u-server` + 운영과 같은 Garage, 가짜 키·가짜 dmg·가짜 ssh 호스트, Ubuntu 26.04 특권 컨테이너): 01b 13건·11 13건·12 13건 통과. **시험에서 발견·수정**: ① 11의 yq 식에서 `,`가 `|`보다 약하게 묶여 형식 오류 메시지에 키 파일 전체가 출력됨(가짜 키) → 괄호·이름 형식 가드·apply 오류 출력 차단 ② 12가 없는 키 조회에서 `set -e`로 조용히 종료 ③ `garage key info`는 비밀 키를 출력 → 변수에만 ④ **Garage는 한 번 지운 키 ID를 다시 가져오지 못함**(KeyAlreadyExists) → 훈련 중 키 삭제 금지 ⑤ 미리 넣은 키로 sealed-secrets 2.22.0이 새 키 없이 복호화(R5 → R6 순서 확인). Codex 반영: 대상 게이트(`--server` 필수, 운영 IP·kubeconfig 대조, 노드 1개·오늘 생성), sshd 공개키 실제 검사·15분 자동 되돌림·`--confirm-ssh`, healthchecks 1줄 엄격 검사·정규화(root가 source), 키트 개인키·인증서 짝 확인, Garage 키 없음 판정 한정, ufw 예상 밖 규칙 중단.
- 2026-12-19 **R0-3 복원 계약 사전 확인 통과**(로컬 docker postgres 18.7): 현재 차트 렌더 초기화 SQL(backupRole 포함, 46줄)로 초기화 → 최신 운영 세트 `2026-12-19T090009-backup-29960280` 덤프를 backup ns 임시 조회 파드(upload와 같은 env·라벨)에서 스트림(디스크에 안 씀) → `postgres` 연결 `pg_restore --exit-on-error --single-transaction` **두 서비스 rc 0**, sha256 = backup-set.json. 운영과 비교: DB 소유·ACL, 역할 4개 속성·설정, `pg_default_acl`, 스키마 소유·ACL, 시퀀스, `pg_dump --schema-only`(jblog 529줄·sample 70줄) **모두 같음**, 테이블 내용은 jblog `job_states` 1행만 다름(예약 발행 작업이 1분마다 `updated_at` 갱신 — 백업 이후 변경, R1은 같은 스냅샷이라 해당 없음). R8 절차 변경 불필요. 조회 파드·컨테이너 삭제.
- 남은 R0: R0-4(사용자 — 서버 맥 공간 ≥100GB, Ubuntu 26.04 **amd64** ISO, UTM VM 이름 확인, Drive 키트·종이 비밀번호·Google 로그인, Tailscale 관리 화면), R0-5(훈련 날짜가 정해지면 comms 배포 동결 공지).
- 2026-12-21: 사용자 R0-4 준비 완료 → 시작 요청(21:53, 낮 시간 규칙으로 다음 날 10:00로) → R0-5 comms [A-26] 동결 공지(12-22 09:30~).
- 2026-12-22 **훈련 실행** (시각 KST):
  - 10:01 R1: 진행 중 CI 0, 백업 suspend true 커밋(`40d3640`) → 같은 스냅샷 기준 자료(스키마 jblog 529·sample 70줄, 테이블 23·2, 역할 4·4, 정의) → **SET-B `2026-12-22T100210-backup-drill-r1-1002`**(HC_MODE=prod, 스냅샷 지정) → 시퀀스 직전 = 직후, 세션 0 → 미디어 0·0. 기준 SHA infra `40d3640`, infra-apps `d81e6d3`. 기존 VM 디스크 300G(LVM 루트 280G)·UTC 기록.
  - R2(사용자): 자동 시작 unload → 기존 VM poweroff(Tailscale offline) → UTM `u-server-drill`(4C·11264MB·300GB·Shared) → Ubuntu 26.04.1 설치(설치 화면에서 고정 IP 192.168.64.2, LVM 루트 최대 292G, 호스트 이름 `u-server`, 임시 비밀번호 ssh) → Tailscale `u-server-drill` 100.114.30.113(tag:server) → `ssh-copy-id`(GitHub에 공개키 없음). 10:54 공개키 접속.
  - R3: `01-os.sh`(loop 3개) → `01b jblog sample`(폴더·sshd·ufw·lxd·sudoers, 새 접속 확인 → `--confirm-ssh`), 비밀번호 ssh 거부 확인. ※ `~` 확장 문제로 서버 경로를 `/home/jason/…`로 정정(편차 #41).
  - 11:01 R4: tls-san에 새 IP를 넣은 `/tmp/k3s-config.yaml` → `02-k3s.sh` → 노드 Ready `v1.37.3+k3s1`·192.168.64.2, 로그 10Mi×3, traefik·servicelb 없음, 새 IP 인증서 검증 접속, `secrets-encrypt` Enabled, kubeconfig `~/.kube/u-server-drill.yaml`(서버 사본 삭제).
  - R5: 사용자 `11 … --server`(Drive 키트, 종이 비밀번호 1회 통과) → 키 1개·지문 일치·개인키 짝 → `01b --healthchecks` → `08-disk-check.sh` → disk-check 성공.
  - 11:07 R6: 복구 모드 커밋(`ef68d8f`) → `NOTIFY=off 04-argocd.sh`(알림 컨트롤러 없음) → 약 3분 만에 플랫폼 앱 13개 + tenants Healthy, 키 1개 그대로(새 키 없음), SealedSecret 9개 Synced=True, 백업 Job 0.
  - 11:11 R7: `07`(layout 16GiB) → `12 --server … jblog sample` 키 5개 가져옴·권한 표·쿼터 = R0.
  - 11:12 R8: 수동 sync(복구 모드 렌더: backend·frontend 0, log-proxy·postgres) → 서비스 SealedSecret 6개 Synced → 초기화 직후 역할·DB ACL·기본 권한·스키마 = 기준 → **SET-B 복원 rc 0, sha256 = backup-set.json, 비교 전 항목 같음**(DB·역할·기본 권한·스키마·정의·테이블 내용·schema 덤프·시퀀스).
  - R9: R2 `media/current` 0, SET-B 이후 history 없음 → 복원 대상 0(R1 0과 일치). `backup-ro` 가져온 키로 Garage 조회 성공.
  - 11:14 R10: 해제 커밋(`980f4b0`, tenants = R1과 차이 0) → 11:19 migration "No pending"·backend·frontend Ready → jblog 기능 F = 이전 결과와 같음(오류 로그 0), sample backend `/healthz` 200, cloudflared 연결 4개, **11:30 heartbeat 새 VM에서 성공·사용자 대시보드 확인**. 보안: NodePort 거부, agent-jblog RBAC 7개 기대대로, 백업 파드 → postgres·Garage 열림·API·backend 막힘, Loki tenant 없음 401·platform 200. 격리 백업 `drill/sets/2026-12-22T112053-backup-drill-r10` COMPLETE(공유 sets·locks 변화 없음). 재부팅 → 약 1분 만에 마운트·AppArmor·k3s·앱 16개 복귀, jblog F 다시 같음.
  - 11:36 R11: 새 VM Job 0 → 사용자 poweroff(Tailscale offline) → 백업 suspend false 커밋 → 원격 main vs 훈련 전 차이 0, infra-apps = R1 → 사용자 기존 VM 시작·자동 시작 load → 앱 16개 Synced/Healthy, suspend false, DB 행 수 = R1(내용 차이는 1분마다 갱신되는 jblog `job_states` 1행), Garage 0 = R1, 알림 컨트롤러 오류 0·발송 0, R2 locks 0·훈련 중 공유 세트 = SET-B뿐·미디어 변화 없음.
  - R12: R2 `drill/` purge, 관리자 맥 ssh 설정·훈련 kubeconfig·known_hosts 정리, comms [A-27] 동결 해제. 남은 사용자 정리: UTM `u-server-drill` 삭제, Tailscale 기기 제거, 서버 맥 `ssh-keygen -R 192.168.64.2`.
  - **완료 기준 1~8 통과**(9는 이 기록과 docs/01 v4.4). 걸린 시간: 10:01 시작 → 11:46 기존 VM 복귀(약 1시간 45분), 새 VM 설치 약 50분이 가장 큼. 막힌 곳: `~` 확장·`!` 실행 폴더(명령 정정만), 그 외 없음.
