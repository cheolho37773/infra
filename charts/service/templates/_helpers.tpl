{{- define "svc.name" -}}{{ required "platform.service 필요" .Values.platform.service }}{{- end -}}
{{- define "svc.ns" -}}svc-{{ include "svc.name" . }}{{- end -}}
{{/* DB·역할 이름의 앞부분. platform.db.name이 비면 서비스 이름에서 만든다 (docs/06-8 §3-1) */}}
{{- define "svc.db" -}}{{ .Values.platform.db.name | default (include "svc.name" . | replace "-" "_") }}{{- end -}}

{{- define "svc.labels" -}}
app.kubernetes.io/part-of: {{ include "svc.name" . }}
app.kubernetes.io/managed-by: service-chart
{{- end -}}

{{/* 크기 프리셋 → requests/limits (docs/01 §15) */}}
{{- define "svc.resources" -}}
{{- $m := dict "xs" (list "64Mi" "128Mi") "s" (list "256Mi" "512Mi") "m" (list "512Mi" "768Mi") "l" (list "768Mi" "1Gi") -}}
{{- $r := index $m . -}}
requests: { cpu: 20m, memory: {{ index $r 0 }}, ephemeral-storage: 64Mi }
limits: { memory: {{ index $r 1 }}, ephemeral-storage: 1Gi }
{{- end -}}

{{/* 공통 보안 설정 (restricted 호환) */}}
{{- define "svc.podSecurity" -}}
runAsNonRoot: true
seccompProfile: { type: RuntimeDefault }
{{- end -}}
{{- define "svc.containerSecurity" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities: { drop: [ALL] }
{{- end -}}

{{/* 이미지 참조: repository:tag@digest */}}
{{- define "svc.image" -}}
{{ .repo }}:{{ .img.tag }}@{{ .img.digest }}
{{- end -}}

{{/* backend·migration 공통: DB 접속 정보 (비밀번호는 관리자 Secret <svc>-db) */}}
{{- define "svc.dbEnv" -}}
- { name: PGHOST, value: {{ include "svc.name" .ctx }}-postgres }
- { name: PGPORT, value: "5432" }
- { name: PGDATABASE, value: {{ include "svc.db" .ctx }} }
- { name: PGUSER, value: {{ include "svc.db" .ctx }}_{{ .role }} }
- name: PGPASSWORD
  valueFrom: { secretKeyRef: { name: {{ include "svc.name" .ctx }}-db, key: {{ .role | upper }}_PASSWORD } }
- { name: DATABASE_URL, value: "postgres://$(PGUSER):$(PGPASSWORD)@$(PGHOST):$(PGPORT)/$(PGDATABASE){{ with .ctx.Values.platform.db.schema }}{{ if ne . "public" }}?schema={{ . }}{{ end }}{{ end }}" }
{{- end -}}

{{/* pg_hba.conf: 첫 번째로 일치하는 규칙 적용. trust 없음 (docs/01 §8-5, §11) */}}
{{- define "svc.pgHba" -}}
{{- $db := include "svc.db" . -}}
local  all          postgres                         peer
local  all          all                              scram-sha-256
{{- if .Values.platform.db.readRole }}
host   {{ $db }}  {{ $db }}_read   127.0.0.1/32         scram-sha-256
host   {{ $db }}  {{ $db }}_read   ::1/128              scram-sha-256
host   all          {{ $db }}_read   0.0.0.0/0            reject
host   all          {{ $db }}_read   ::/0                 reject
{{- end }}
host   all          postgres         0.0.0.0/0            reject
host   all          postgres         ::/0                 reject
host   {{ $db }}  {{ $db }}_owner,{{ $db }}_app  10.42.0.0/16  scram-sha-256
{{- if .Values.platform.db.backupRole }}
host   {{ $db }}  {{ $db }}_backup  10.42.0.0/16         scram-sha-256
{{- end }}
{{- end -}}

{{/* log-proxy nginx 설정: tenant 고정, GET 조회 API만 (docs/01 §13-1) */}}
{{- define "svc.logProxyConf" -}}
server {
  listen 8080;
  server_tokens off;
  # 재부팅 직후 DNS 준비 전에도 기동되도록 upstream 이름은 요청 시점에 해석 (k3s 기본 cluster DNS)
  resolver 10.43.0.10 valid=30s ipv6=off;
  set $loki_upstream http://loki.logging.svc.cluster.local:3100;
  location ~ ^/loki/api/v1/(query|query_range|labels|label/[A-Za-z0-9_]+/values|series|index/stats|index/volume|index/volume_range)$ {
    limit_except GET { deny all; }
    proxy_set_header X-Scope-OrgID "{{ include "svc.ns" . }}";   # 클라이언트가 보낸 값은 덮어씀
    proxy_set_header Authorization "";
    proxy_read_timeout 70s;
    proxy_pass $loki_upstream;   # 변수 사용 → 원래 요청 URI·쿼리 그대로 전달
  }
  location / { return 403; }
}
{{- end -}}
