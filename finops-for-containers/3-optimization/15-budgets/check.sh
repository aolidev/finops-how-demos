#!/usr/bin/env bash
# Chapter 15 check. Run from finops-for-containers/: ./3-optimization/15-budgets/check.sh
# It only reads. The rules load about a minute after the apply, and the alert needs 1 more minute.
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

# All calls go through the API server proxy. No port-forward.
proxy() { kubectl get --raw "/api/v1/namespaces/$1/services/$2/proxy/$3"; }
promql() { proxy prometheus-system prometheus-server:80 "api/v1/query?query=$(jq -rn --arg q "$1" '$q|@uri')"; }
# series <query>: the result of an instant query as one {team: value} object.
series() { promql "$1" | jq -c '[.data.result[] | {(.metric.label_team): (.value[1] | tonumber)}] | add // {}'; }

rules="" budget="{}" cost="{}" alerts="" expr="" panel="{}"
for _ in $(seq 30); do
  rules=$(proxy prometheus-system prometheus-server:80 'api/v1/rules' 2>/dev/null |
    jq -r '[.data.groups[].rules[] | select(.name == "TeamOverBudget" or .name == "IdleCpuShareHigh") | .name] | sort | join(",")') || rules=""
  if [ "$rules" = "IdleCpuShareHigh,TeamOverBudget" ]; then
    budget=$(series 'finops:team_budget_usd_month' 2>/dev/null) || budget="{}"
    cost=$(series 'finops:team_cost_usd_month' 2>/dev/null) || cost="{}"
    # The alert goes to Alertmanager only after it has been true for 1 minute.
    alerts=$(proxy prometheus-system prometheus-alertmanager:9093 'api/v2/alerts' 2>/dev/null |
      jq -r '[.[] | select(.labels.alertname == "TeamOverBudget" and .status.state == "active") | .labels.label_team] | sort | join(",")') || alerts=""
    # The query comes from the dashboard, so the check proves the panel and not a copy of it.
    expr=$(proxy grafana grafana:80 api/dashboards/uid/finops-budgets 2>/dev/null |
      jq -r '.dashboard.panels[0].targets[0].expr // empty') || expr=""
    panel=$([ -n "$expr" ] && series "$expr" 2>/dev/null) || panel="{}"
    if jq -en --argjson b "$budget" --argjson c "$cost" --argjson p "$panel" \
      '($b | length) == 4 and ($c | length) == 4 and ($p | length) == 4 and $c.checkout >= 170 and $c.checkout <= 190' >/dev/null &&
      [ "$alerts" = checkout ]; then
      echo "ok: rules TeamOverBudget and IdleCpuShareHigh are listed, the alert is active for $alerts only, the dashboard finops-budgets answers with 4 series"
      jq -rn --argjson b "$budget" --argjson c "$cost" \
        '$b | to_entries[] | "ok: \(.key) costs \($c[.key] | round) USD a month, budget \(.value | round)"'
      exit 0
    fi
  fi
  sleep 10
done
echo "fail: want rules TeamOverBudget and IdleCpuShareHigh, 4 budget and 4 cost series with checkout 170-190, an active alert for checkout only, and 4 series from the dashboard; got rules='$rules' budget=$budget cost=$cost alerts='$alerts' dashboard_expr_found=$([ -n "$expr" ] && echo yes || echo no) panel=$panel" >&2
exit 1
