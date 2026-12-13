# Chapter 07: metrics-server

You need chapters 02 and 03. After this chapter `kubectl top` works, and you can compare the usage of a pod with its request.

## Why

Chapters 01 to 06 told you what each team pays. They did not tell you what to change. To right-size a request, you must know how much of it a pod uses now. Kubernetes has no such number built in. The autoscalers of the next chapters read it from the **resource metrics API**, and a small service called metrics-server serves that API.

## What

metrics-server asks the kubelet of each node for the CPU and memory of each pod, every 15 seconds. It keeps only the last value. It has no history. For history you use Prometheus (chapter 03). This chapter adds one Helm release, `metrics-server`, in the namespace `kube-system`.

| File | What it does |
| :-- | :-- |
| `07-metrics-server.tf` | The chart version, and the release with `count = var.chapter >= 7 ? 1 : 0`. |
| `3-optimization/07-metrics-server/values.yaml` | The flag `--kubelet-insecure-tls` for kind, and a request of 50m CPU. |
| `3-optimization/07-metrics-server/check.sh` | Exits 0 when the API is available, shows one node, and shows CPU usage for `checkout`. |

The request adds 50m to the node. The pods request about 5.87 of 8 cores after this chapter.

## How

1. Install metrics-server. The apply takes about 1 minute.

   ```bash
   terraform apply -var chapter=7
   ```

   You should see `Plan: 1 to add, 0 to change, 0 to destroy`. Only the `metrics-server` release is new.

2. Run the check. It waits up to 5 minutes for the first scrape.

   ```bash
   ./3-optimization/07-metrics-server/check.sh
   ```

   You should see a line that starts with `ok: APIService Available`.

3. Read the usage of the nodes and of the `checkout` pod.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl top nodes
   kubectl top pod -n checkout
   ```

   You should see one node, and one `checkout` pod that uses more than 100m of CPU.

4. Read the request of the same pod.

   ```bash
   kubectl get pod -n checkout -o jsonpath='{.items[0].spec.containers[0].resources.requests.cpu}{"\n"}'
   ```

   You should see `1800m`.

## Look for

- `checkout` requests 1800m and uses about half of it. The gap is the waste that chapter 04 priced. Now you read it without Prometheus.
- The same data is in the raw API. `kubectl top` is only a reader of it.

  ```bash
  kubectl get --raw /apis/metrics.k8s.io/v1beta1/namespaces/checkout/pods | jq .
  ```

  CPU is in nanocores (`123456n`), and memory is in `Ki`.
- `kubectl get apiservice v1beta1.metrics.k8s.io` shows `AVAILABLE True`. The API server forwards each call to the `metrics-server` service. If the column says `False`, no autoscaler can work.

## Notes

- metrics-server keeps only the last value. It answers "how much now". It cannot answer "how much last week". The recommender of chapter 08 builds its own history from these values.
- Without this chapter, `kubectl top`, HPA and VPA fail with "Metrics API not available". This is trap 4 of `AGENTS.md`.
- `--kubelet-insecure-tls` skips the check of the kubelet certificate. The cluster CA does not sign the kind kubelet certificate. In production the certificate has a valid signature, and you do not set this flag.
- The chart appends `args` to its own `defaultArgs`, so the resolution of 15 seconds stays.
- The chart does not set a namespace, so `07-metrics-server.tf` sets `kube-system`, where the upstream manifests live.

## Versions

| Part | Version |
| :-- | :-- |
| `metrics-server` chart | 3.14.0 |
| metrics-server | 0.9.0 |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- metrics-server: https://github.com/kubernetes-sigs/metrics-server
- Chart: https://github.com/kubernetes-sigs/metrics-server/tree/metrics-server-helm-chart-3.14.0/charts/metrics-server
- Repository README: https://github.com/kubernetes-sigs/metrics-server/blob/metrics-server-helm-chart-3.14.0/README.md
