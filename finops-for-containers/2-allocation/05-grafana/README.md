# Chapter 05: Grafana

You need chapter 04. After this chapter a team can open one page and read its own monthly cost.

## Why

Chapter 04 printed the cost of each team in a terminal. The people who pay do not use a terminal. **Showback** means that each team sees the cost of its own workloads, with no invoice and no transfer of money. A team that sees its number can act on it. Grafana draws that number on a page that anyone can open.

## What

Grafana does not store data. It asks Prometheus and draws the answer. This chapter adds one Helm release, `grafana`, in the namespace `grafana`. The chart sets up everything from values, so nobody clicks in the web page.

| File | What it does |
| :-- | :-- |
| `05-grafana.tf` | The chart version, and the release. It waits for the `opencost` release. |
| `2-allocation/05-grafana/values.yaml` | The Prometheus datasource, anonymous Viewer access, and the dashboard provider. |
| `2-allocation/05-grafana/dashboard.json` | The dashboard `finops-showback`. Terraform puts it into the chart values. |
| `2-allocation/05-grafana/check.sh` | Exits 0 when the dashboard shows four teams and the cost of `checkout` is right. |

The dashboard has three panels:

| Panel | The question it answers |
| :-- | :-- |
| Monthly cost per team | What does each team pay for a month of 730 hours? |
| Idle CPU share of the cluster | How much of the node did nobody request? |
| CPU request against usage per team | How much of the request does the team really use? |

## How

1. Install Grafana. The apply takes about 1 minute, and the first image pull takes longer.

   ```bash
   terraform apply -var chapter=5
   ```

   You should see `Plan: 1 to add, 0 to change, 0 to destroy`. Only the `grafana` release is new.

2. Run the check. It waits up to 5 minutes for cost data.

   ```bash
   ./2-allocation/05-grafana/check.sh
   ```

   You should see a line that starts with `ok: health ok, datasource prometheus`.

3. Open a path to Grafana. Run this in a second terminal and leave it open.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl port-forward -n grafana service/grafana 3000:80
   ```

   You should see `Forwarding from 127.0.0.1:3000`.

4. Open http://localhost:3000/d/finops-showback in a browser. You do not need to sign in.

   You should see the three panels. The cost bars read about 181, 141, 100 and 60 USD.

## Look for

Compare the first panel with the table that `costs.sh` printed in chapter 04. The numbers are the same, because both sum the CPU and memory that each pod holds, times the node price.

```text
team       dashboard   costs.sh
checkout   181         181
search     141         141
data       100         100
platform   60          60
```

- In the third panel, `checkout` requests 1.8 cores and uses less than 0.5. The line for the request is flat. The line for the usage is low. The distance between them is waste that the team pays for.
- The idle share in the second panel is about 27%: the cluster has 8 cores, and the pods request about 5.8. Chapter 06 turns this number into an alert.
- Empty panels in the first minutes are normal. Wait for two scrapes of one minute each.

## Notes

- Data stays in Prometheus. Grafana holds no cost data. A dashboard is a saved list of PromQL queries and a drawing for each.
- Filter on `job`. The team label comes from `kube_pod_labels{job="opencost"}`. The requests come from kube-state-metrics, `job="kubernetes-service-endpoints"`. Without the filter, a query counts each request twice.
- OpenCost exports `container_cpu_allocation` and the node price `node_cpu_hourly_cost`. The query multiplies them, adds the memory in the same way, joins the team label by `namespace` and `pod`, sums by team, and multiplies by 730.
- The datasource and the dashboard are in files. A fresh install gives the same page, and a reader can see every change in `git diff`. The dashboard has a fixed `uid`, so a link to it never breaks.
- The chart key `file:` reads from inside the chart folder, so it cannot read our file. `05-grafana.tf` reads `dashboard.json` and passes it to the chart as inline `json:` text with `yamlencode`.
- A later chapter adds a dashboard with a `dashboard.json` in its folder. `05-grafana.tf` loads every such file up to the chapter you build, and the `uid` in the file is its key.
- Anonymous visitors get the Viewer role: they read, and they cannot save. The chart makes a random admin login and keeps it in the Secret `grafana`. The login is not in this repository.
- Chart 15.0.0 is a new major version, and it checks the values against a schema. A wrong type fails the install. The pod needs more than `256Mi` of memory: Kubernetes killed it at that limit, so the limit here is `1Gi`.
- In production, people sign in with the company login, and anonymous access is off. Dashboards stay in git, as here.

## Versions

| Part | Version |
| :-- | :-- |
| `grafana` chart (grafana-community) | 15.0.0 |
| Grafana | 13.4.0 |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- Grafana chart: https://github.com/grafana-community/helm-charts/tree/main/charts/grafana
- Grafana anonymous access: https://grafana.com/docs/grafana/latest/setup-grafana/configure-access/configure-authentication/anonymous-auth/
- OpenCost metrics: https://opencost.io/docs/integrations/metrics
- API server proxy to a service: https://kubernetes.io/docs/tasks/access-application-cluster/access-cluster-services/
