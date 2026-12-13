# Chapter 04: OpenCost

You need chapters 02 and 03. After this chapter you can read the monthly cost of each team, and the cost of the capacity that no team requested.

## Why

Chapter 03 gave you two numbers for each pod: what it requested and what it used. A bill needs one number. OpenCost reads both from Prometheus, multiplies them by a price, and groups the result by namespace, by pod, or by a label such as `team`. This is the number that a team can act on.

## What

The rule is short: **cost = price x max(request, usage)**. A pod that uses less than it requested pays for the request, because the scheduler kept that room for it. A pod that uses more than it requested pays for the usage.

OpenCost adds two names to the result. They are not teams.

| Name | What it is |
| :-- | :-- |
| `__idle__` | The part of the node that no pod requested. Nobody asked for it, and you still pay for it. |
| `__unallocated__` | Cost of pods that have no `team` label, when you group by `label:team`. |

This chapter adds one Helm release, `opencost`, in the namespace `opencost`. It also changes the `prometheus` release in place, so that Prometheus reads the metrics of OpenCost.

| File | What it does |
| :-- | :-- |
| `04-opencost.tf` | The chart version, and the release with `count = var.chapter >= 4 ? 1 : 0`. It waits for the `prometheus` release. |
| `2-allocation/04-opencost/values.yaml` | The address of Prometheus, the cluster name, and the price of the tutorial. |
| `2-allocation/04-opencost/prometheus-values.yaml` | One scrape job for OpenCost. Chapter 03 loads this file. |
| `2-allocation/04-opencost/check.sh` | Exits 0 when the cost of `checkout` is right. |

The price is 0.136986 USD for each vCPU-hour. That is 100 USD for each vCPU for a month of 730 hours. A kind cluster has no price list, so the tutorial sets one.

## How

1. Install OpenCost. The apply takes about 1 minute.

   ```bash
   terraform apply -var chapter=4
   ```

   You should see `Plan: 1 to add, 1 to change, 0 to destroy`. Read the plan before you confirm. The change is the `prometheus` release: Terraform edits it in place, and the edit is the new scrape job. Chapter 03 did not change.

2. Run the check. It waits up to 10 minutes for the first cost data. On a new cluster it took 3 to 7 minutes.

   ```bash
   ./2-allocation/04-opencost/check.sh
   ```

   You should see a line that starts with `ok: checkout`.

3. Open a path to OpenCost. Run this in a second terminal and leave it open. Port 9003 is the API. Port 9090 is the web page.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl port-forward -n opencost service/opencost 9003 9090
   ```

   You should see `Forwarding from 127.0.0.1:9003`.

4. Print the three cost tables. Wait a few minutes after step 1. In the first minutes `costs.sh` can fail with `jq: error ... cannot be divided because the divisor is zero`: an allocation has 0 minutes of data. Wait a minute and run it again.

   ```bash
   API=http://localhost:9003 2-allocation/lab/scripts/costs.sh
   ```

   You should see three tables: cost for each namespace, cost for each `team` label, and the same with idle shared between the teams.

## Look for

Read the second table, the cost for each `team` label. The numbers below are from a real run. Yours differ a little.

```text
NAME             CPU_REQUEST  CPU_USED  USD_PER_MONTH
checkout         1800m        457m      181
search           1400m        365m      141
__unallocated__  970m         39m       101
data             1000m        254m      100
platform         600m         156m      60
__idle__         0m           0m        247
```

- `checkout` requested 1.8 cores and used 0.46. It pays for 1.8 cores: 1.8 x 100 is 180 USD, and the memory adds 1 USD. The unused part of its request is waste that this team pays for.
- The pods of `kube-system` and `opencost` have no `team` label. Their 970m of requests land in `__unallocated__`, and so does their cost.
- The `__idle__` row shows about 250 USD a month within minutes, and it needs no long wait. The node has 8 vCPUs and the pods request about 5.8, so about 2.2 vCPUs x 100 USD are idle. The idle cost is what nobody requested, and the third table shares it between the teams.
- A negative or empty answer in the first minutes is normal. Wait and try again.

Open http://localhost:9090 for the same data on a web page. Then list the pods.

```bash
kubectl get pods -n opencost
```

You should see one `opencost` pod, `Running`, with `2/2` containers: the API and the web page.

## Notes

- OpenCost has no storage of its own. It asks Prometheus for the requests, the usage and the node price, and it does the sums.
- `kube_pod_labels` comes from OpenCost. kube-state-metrics does not export pod labels by default. OpenCost does. So the `team` label reaches Prometheus only after the scrape job of this chapter runs. Query it with `job="opencost"`.
- Filter on `job`. `kube_pod_container_resource_requests` now has two sources: kube-state-metrics (`job="kubernetes-service-endpoints"`) and OpenCost (`job="opencost"`). A query with no filter counts each request twice.
- In the first minutes OpenCost has little data. The API can return an empty answer or a negative number, and the idle cost can still move a little. This is normal. The check does not test idle cost for this reason.
- The check reads CPU only. CPU is the number that the lab price makes simple: `cpuCost` divided by `cpuCoreHours` is the price of one vCPU-hour, 0.137. Memory cost uses the same rule.
- `defaultClusterId` is only a label. OpenCost uses it when the metrics carry no cluster name.
- In production, the price is not a fixed number. OpenCost reads the price list of your cloud, and it can add the cloud bill. This tutorial uses a fixed price so that you can check the sums by hand.

## Versions

| Part | Version |
| :-- | :-- |
| `opencost` chart | 2.5.34 |
| OpenCost | 1.121.4 |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- OpenCost on-premises pricing: https://opencost.io/docs/configuration/on-prem
- OpenCost API: https://opencost.io/docs/integrations/api/
- OpenCost metrics: https://opencost.io/docs/integrations/metrics
- OpenCost chart 2.5.34: https://github.com/opencost/opencost-helm-chart/tree/opencost-2.5.34/charts/opencost
- Prometheus chart 30.0.0, `extraScrapeConfigs`: https://github.com/prometheus-community/helm-charts/tree/prometheus-30.0.0/charts/prometheus
- API server proxy to a service: https://kubernetes.io/docs/tasks/access-application-cluster/access-cluster-services/
