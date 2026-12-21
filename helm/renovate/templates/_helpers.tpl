{{/* Common labels for all objects. */}}
{{- define "renovate.labels" -}}
app.kubernetes.io/name: renovate
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{/* Per-target object name, e.g. "renovate-github". */}}
{{- define "renovate.targetName" -}}
{{- printf "renovate-%s" .name -}}
{{- end -}}
