#!/usr/bin/env bash
# Chapter 16 check. Run from finops-for-containers/: ./3-optimization/16-gitops/check.sh
# It drives the demo (C10): it sets the CPU request of reports to 100m by hand, and waits for Argo CD to put 25m back.
# The trap puts 25m back on exit. If this script is killed with kill -9, Argo CD does the same within 5 minutes.
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

app() { kubectl -n argocd get applications.argoproj.io platform-reports -o jsonpath="$1"; }
cpu() { kubectl -n platform get deployment reports -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}'; }
# poll <function>: run it every 10 seconds, up to 5 minutes.
poll() { for _ in $(seq 30); do "$1" && return 0; sleep 10; done; return 1; }

app '{.metadata.name}' >/dev/null 2>&1 ||
  { echo "fail: Application platform-reports not found, run terraform apply -var chapter=16" >&2; exit 1; }

start=$SECONDS
synced() { [ "$(app '{.status.sync.status}')" = Synced ] && [ "$(app '{.status.health.status}')" = Healthy ]; }
poll synced || { echo "fail: platform-reports is $(app '{.status.sync.status}')/$(app '{.status.health.status}') after 5 minutes: $(app '{.status.conditions[*].message}')" >&2; exit 1; }
echo "ok: Application platform-reports is Synced and Healthy (after $((SECONDS - start))s, revision $(app '{.spec.source.targetRevision}'))"

available() { [ "$(kubectl -n platform get deployment reports -o jsonpath='{.status.availableReplicas}')" -ge 1 ] 2>/dev/null; }
poll available || { echo "fail: Deployment reports in platform is not available after 5 minutes" >&2; exit 1; }
[ "$(cpu)" = 25m ] || { echo "fail: reports asks for $(cpu) of CPU, git says 25m" >&2; exit 1; }
team=$(kubectl -n platform get deployment reports -o jsonpath='{.spec.template.metadata.labels.team}')
[ "$team" = platform ] || { echo "fail: reports has team='$team', git says platform" >&2; exit 1; }
echo "ok: reports is available with a 25m CPU request and team=platform"

# The page of Argo CD answers over plain HTTP, with no login (read-only), through the API server proxy.
kubectl get --raw "/api/v1/namespaces/argocd/services/argocd-server:80/proxy/api/v1/applications/platform-reports" |
  jq -e '.metadata.name == "platform-reports"' >/dev/null ||
  { echo "fail: the Argo CD server does not show platform-reports with no login" >&2; exit 1; }
echo "ok: the Argo CD page shows platform-reports with no login"

# Drift: a change by hand. Argo CD sees it and puts the git value back.
trap 'kubectl -n platform set resources deployment reports --requests=cpu=25m >/dev/null' EXIT
kubectl -n platform set resources deployment reports --requests=cpu=100m >/dev/null
echo "ok: set the request to 100m by hand (now $(cpu))"
healed() { [ "$(cpu)" = 25m ]; }
start=$SECONDS
poll healed || { echo "fail: the request is still $(cpu) 5 minutes after the change by hand, Argo CD did not heal it" >&2; exit 1; }
echo "ok: Argo CD put the request back to 25m after $((SECONDS - start))s"
poll synced || { echo "fail: platform-reports is $(app '{.status.sync.status}')/$(app '{.status.health.status}') after the heal" >&2; exit 1; }
echo "ok: platform-reports is Synced and Healthy again"
