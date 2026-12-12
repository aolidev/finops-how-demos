#!/usr/bin/env bash
# Chapter 05 check. Run from finops-for-containers/: ./2-allocation/05-grafana/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

kubectl -n grafana get service grafana >/dev/null ||
  { echo "fail: service grafana not found, run terraform apply -var chapter=5" >&2; exit 1; }

# All calls go through the API server proxy. No port-forward.
proxy() { kubectl get --raw "/api/v1/namespaces/$1/services/$2/proxy/$3"; }
grafana() { proxy grafana grafana:80 "$1"; }
promql() { proxy prometheus-system prometheus-server:80 "api/v1/query?query=$(jq -rn --arg q "$1" '$q|@uri')"; }

# Anonymous Viewer can read the datasource and the dashboard (legacy /api paths work on Grafana 13.4.0).
for _ in $(seq 30); do
  health=$(grafana api/health 2>/dev/null | jq -r '.database // empty') || health=""
  datasource=$(grafana api/datasources/uid/prometheus 2>/dev/null | jq -r '.type // empty') || datasource=""
  # The query comes from the dashboard, so the check proves the panel and not a copy of it.
  expr=$(grafana api/dashboards/uid/finops-showback 2>/dev/null |
    jq -r '.dashboard.panels[] | select(.title | startswith("Monthly cost per team")) | .targets[0].expr') || expr=""
  if [ "$health" = ok ] && [ "$datasource" = prometheus ] && [ -n "$expr" ]; then
    # The cost data arrives late: four team series, and checkout near 180 USD (1.8 vCPU x 100 USD, plus memory).
    row=$(promql "$expr" 2>/dev/null |
      jq -r '[.data.result[] | {(.metric.label_team): (.value[1] | tonumber)}] | add // {} | select(length == 4) | "\(.checkout | round)"') || row=""
    if [ -n "$row" ] && awk '{exit !($1 >= 170 && $1 <= 190)}' <<<"$row"; then
      echo "ok: health $health, datasource $datasource, dashboard finops-showback, 4 team series, checkout $row USD per month"
      exit 0
    fi
  fi
  sleep 10
done
echo "fail: want health ok, datasource prometheus, dashboard finops-showback, 4 team series with checkout 170-190; got health='${health:-}' datasource='${datasource:-}' expr_found=$([ -n "${expr:-}" ] && echo yes || echo no) checkout='${row:-}'" >&2
exit 1
