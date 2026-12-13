# Chapter 06: Alertmanager

You need chapters 03 and 04. Chapter 05 is not required. After this chapter an alert tells you when the cluster has too much idle CPU, and you can read that alert in Alertmanager.

## Why

A cost number that nobody reads changes nothing. A chart on a wall does not tell you when to act. An alert does. It turns a number into a message: this is wrong now, and somebody must look. A rule that says "more than 20% of the CPU is idle" is a cost control that runs all day without you.

## What

Four parts work together. Each does one job.

```text
rule  ->  Prometheus  ->  Alertmanager  ->  receiver
```

| Part | Job |
| :-- | :-- |
| Rule | A PromQL query with a threshold. The rule is true or false. |
| Prometheus | Runs the rule every minute. When the rule stays true for the time in `for`, the alert is **firing**, and Prometheus sends it on. |
| Alertmanager | Receives the alert. It groups alerts, hides repeats, and picks a receiver. |
| Receiver | Where the alert goes: e-mail, chat, a pager. |

The rule of this chapter finds idle CPU. The idle share is what the nodes can give, minus what the pods requested.

```text
idle share = 1 - (CPU requested by all pods / CPU the node can allocate)
```

With the four teams, the pods request 5.82 cores of the 8 cores of the node: the four teams 4.8, `kube-system` 0.95, Grafana 0.05 and OpenCost 0.02. The idle share is about 27%. The rule fires when it is above 20%.

This chapter has no `.tf` file. It is one values file, because Alertmanager is part of the `prometheus` release of chapter 03. Chapter 03 loads the file when you set `chapter` to 6 or more.

| File | What it does |
| :-- | :-- |
| `2-allocation/06-alertmanager/prometheus-values.yaml` | Turns Alertmanager on, turns its disk off, sets a null receiver, and adds the rule. |
| `2-allocation/06-alertmanager/check.sh` | Exits 0 when Prometheus lists the rule and Alertmanager holds the alert. |

The receiver is a **null receiver**. It has a name and nothing else, so Alertmanager keeps the alert and sends it nowhere. The tutorial needs no outside service and no secret.

## How

1. Turn on Alertmanager. The apply takes about 1 minute.

   ```bash
   terraform apply -var chapter=6
   ```

   You should see `Plan: 0 to add, 1 to change, 0 to destroy`. The change is the `prometheus` release, edited in place. It is the only change.

2. Run the check. It waits up to 5 minutes. The rule needs a minute to load, and then 1 minute to be true.

   ```bash
   ./2-allocation/06-alertmanager/check.sh
   ```

   You should see `ok: rule IdleCpuShareHigh is listed in Prometheus and the alert is active in Alertmanager`.

3. Open a path to Alertmanager. Run this in a second terminal and leave it open.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl port-forward -n prometheus-system service/prometheus-alertmanager 9093
   ```

   You should see `Forwarding from 127.0.0.1:9093`.

4. Read the alert. Open http://localhost:9093, or print it.

   ```bash
   curl -s http://localhost:9093/api/v2/alerts | jq '.[0] | {labels, annotations, state: .status.state}'
   ```

   You should see `"alertname": "IdleCpuShareHigh"` and `"state": "active"`.

## Look for

- The labels of the alert hold the name of the rule and the `severity` of the rule. The annotation holds the idle share as a percentage.
- The state `active` means that Alertmanager received the alert and no silence hides it. Prometheus has two other states for a rule: `pending` (true, but not yet for 1 minute) and `firing`. Only a firing alert reaches Alertmanager.
- Open the Prometheus rules API and find `IdleCpuShareHigh`.

  ```bash
  kubectl get --raw "/api/v1/namespaces/prometheus-system/services/prometheus-server:80/proxy/api/v1/rules?type=alert" | jq '.data.groups[].rules[] | {name, state, health}'
  ```

  You should see `"state": "firing"` and `"health": "ok"`.
- Look at the pods.

  ```bash
  kubectl get pods -n prometheus-system
  ```

  You should see a new `prometheus-alertmanager-0` pod, `Running`.

## Notes

- A later file wins. Chapter 03 sets `alertmanager.enabled: false`. This chapter sets it to `true`. Terraform loads the files in chapter order, so the value of chapter 06 wins. Set `chapter` back to 5, and the pod goes away at once. The rule leaves the Prometheus rules API after about 1 minute.
- Filter on `job`. The rule uses `job="kubernetes-service-endpoints"` for kube-state-metrics. OpenCost exports the same request metric. Without the filter, the sum counts every request twice, and the idle share is wrong.
- The threshold fits the tutorial. About 27% of the CPU is idle, and the threshold is 20%, so the alert fires. In a real cluster you pick a number that is true only when something is wrong.
- The rule has `for: 1m`. A rule that is true for one moment is noise. Production rules use 10 minutes or more. This tutorial uses 1 minute so that you can see the alert in 5 minutes.
- Alertmanager keeps its silences on a 2Gi volume by default. This chapter turns that off. The tutorial cluster is not kept, and a volume that nobody reads is cost.
- Production sends the alert to a chat, a pager, or a ticket. That needs a secret, such as a webhook URL. The tutorial leaves it out.
- The cost number is real money, so a rule on cost, such as "the cost of a team grew by 20% in a week", is the next step. It needs history that a new cluster does not have.

## Versions

| Part | Version |
| :-- | :-- |
| `prometheus` chart | 30.0.0 |
| Alertmanager | v0.35.0 (subchart 2.5.1) |
| Prometheus | v3.16.0 |

## Sources

- Alertmanager configuration: https://prometheus.io/docs/alerting/latest/configuration/
- Alertmanager API v2: https://github.com/prometheus/alertmanager/blob/v0.35.0/api/v2/openapi.yaml
- Prometheus chart 30.0.0: https://github.com/prometheus-community/helm-charts/tree/prometheus-30.0.0/charts/prometheus
- API server proxy to a service: https://kubernetes.io/docs/tasks/access-application-cluster/access-cluster-services/
