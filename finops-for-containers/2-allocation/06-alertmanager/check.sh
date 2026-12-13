#!/usr/bin/env bash
# Chapter 06 check. Run from finops-for-containers/: ./2-allocation/06-alertmanager/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

# Both calls go through the API server proxy. No port-forward.
proxy() { kubectl get --raw "/api/v1/namespaces/$1/services/$2/proxy/$3"; }

# The rule loads a minute after the apply, and the alert needs the rule to be true for 1 minute.
rule="" state=""
for _ in $(seq 30); do
  rule=$(proxy prometheus-system prometheus-server:80 'api/v1/rules?type=alert' 2>/dev/null |
    jq -r '[.data.groups[].rules[] | select(.name == "IdleCpuShareHigh") | .name][0] // empty') || rule=""
  state=$(proxy prometheus-system prometheus-alertmanager:9093 'api/v2/alerts' 2>/dev/null |
    jq -r '[.[] | select(.labels.alertname == "IdleCpuShareHigh") | .status.state][0] // empty') || state=""
  if [ -n "$rule" ] && [ "$state" = active ]; then
    echo "ok: rule $rule is listed in Prometheus and the alert is $state in Alertmanager"
    exit 0
  fi
  sleep 10
done
echo "fail: want rule IdleCpuShareHigh in the Prometheus rules API and an active alert in Alertmanager; got rule='$rule' state='$state'" >&2
exit 1
