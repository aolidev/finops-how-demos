# Chapter 15: Budgets

You need chapters 06 and 14. Chapter 05 gives the dashboard page, and you need it for the last step. After this chapter a number that your team agreed on sits next to the cost of each team. An alert tells a person when the cost goes over it.

## Why

A quota (chapter 14) stops a pod at the door. It does not say what is fair to spend. A budget does. A budget is a number that somebody agreed to: the team lead and finance say "checkout spends 150 USD a month". It is kept in a file, so a change to it has an author and a review.

A budget does not stop anything. It only tells a person. That is the right tool for a cost that grows slowly, where a hard stop would hurt a service that customers use.

## What

This chapter has no `.tf` file and no release. It is two files that earlier chapters load: a values file for Prometheus (as chapter 06 is) and a dashboard for Grafana.

| File | What it does |
| :-- | :-- |
| `3-optimization/15-budgets/prometheus-values.yaml` | One rule group, `budgets`: two recorded series and one alert. The budget of each team is written here, and nowhere else. |
| `3-optimization/15-budgets/dashboard.json` | The dashboard `finops-budgets`: cost as a share of budget, and a table with cost, budget and quota ceiling. |
| `3-optimization/15-budgets/check.sh` | Exits 0 when the rules, the series, the alert and the dashboard are all there. |

| Series or alert | Meaning |
| :-- | :-- |
| `finops:team_cost_usd_month` | The expression of the panel "Monthly cost per team" of chapter 05, recorded every minute. |
| `finops:team_budget_usd_month` | One rule for each team, `vector(<budget>)` with the label `label_team`. |
| `TeamOverBudget` | The cost is above the budget of the same team, for 1 minute. Label `severity: cost`. |

| Team | Cost a month (measured) | Budget | Share | Ceiling of the quota |
| :-- | :-- | :-- | :-- | :-- |
| checkout | 181 USD | 150 USD | 121% | 200 USD |
| search | 141 USD | 160 USD | 88% | 150 USD |
| data | 100 USD | 120 USD | 84% | 120 USD |
| platform | 60 USD | 80 USD | 75% | 80 USD |

Only `checkout` is over its budget, on purpose. One alert fires and three do not. The receiver is still the null receiver of chapter 06: Alertmanager keeps the alert and sends it nowhere.

Simulated: the cost is the run rate. It is the cost of one hour of the pods that run now, times 730 hours. It is not money that was spent. Production uses the spend of the month so far, and a forecast for the rest of the month.

## How

1. Add the budgets. The apply takes about 30 seconds.

   ```bash
   terraform apply -var chapter=15
   ```

   You should see `Plan: 0 to add, 2 to change, 0 to destroy`. The two changes are the `prometheus` release (the rules) and the `grafana` release (the dashboard). If you built an earlier chapter with `-var fake_nodes=0` or another variable, add it here too. A variable that you leave out goes back to its default.

2. Run the check. The rules load after about 1 minute, and the alert needs 1 more minute. The check waits up to 5 minutes.

   ```bash
   ./3-optimization/15-budgets/check.sh
   ```

   You should see 5 lines that start with `ok:`. The last four give the cost and the budget of each team.

3. Read the alert. The alert goes through the API server, so you need no port-forward.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl get --raw "/api/v1/namespaces/prometheus-system/services/prometheus-alertmanager:9093/proxy/api/v2/alerts" |
     jq '.[] | select(.labels.alertname == "TeamOverBudget") | {labels, summary: .annotations.summary}'
   ```

   You should see `"label_team": "checkout"` and a summary like `Team checkout costs 180.8 USD a month, over its budget`. No other team is in the list.

4. Open the dashboard. Run this in a second terminal, and leave it open.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl -n grafana port-forward svc/grafana 3000:80
   ```

   Open http://localhost:3000/d/finops-budgets. You should see `checkout` in red at 121%, and the three other teams in green. The table shows the three numbers of each team side by side.

5. Raise the budget of `checkout`. Open `3-optimization/15-budgets/prometheus-values.yaml`, change `vector(150)` to `vector(200)`, and run `terraform apply -var chapter=15` again. After the rules reload, the alert goes. Put it back to 150 when you are done.

## Look for

- The three numbers of one team: cost, budget and ceiling. `checkout` costs 181 USD, its budget is 150 USD, and its ceiling is 200 USD. The quota lets the team go to 200 USD, and the budget says that 150 USD is the plan. The quota is the door. The budget is the agreement. They do not have to be equal, but the ceiling should never be below the budget.
- The state of the alert. `pending` is the first minute, when the rule is true and `for: 1m` has not passed. Only a firing alert reaches Alertmanager, where its state is `active`.
- The labels of the alert: `label_team` comes from the series, `severity: cost` from the rule. A receiver can route on both.
- The dashboard has no panel of its own for the quota. The `Ceiling` column is `kube_resourcequota` times 100, with a `job` filter, as in chapter 14.

## Notes

- The rules are in `recording_rules.yml`, not in `alerting_rules.yml`. Helm merges maps and replaces lists. The key `groups` is a list, and chapter 06 owns the one in `alerting_rules.yml`. If this chapter wrote it, `IdleCpuShareHigh` would be gone. The chart loads `recording_rules.yml` by default, and one Prometheus rule file can hold both kinds of rule. The check proves it: it wants `IdleCpuShareHigh` in the rules API too.
- The budget series is a rule: `expr: vector(150)` plus a label. It is the shortest way to put a number into Prometheus. It also keeps the number in the same file as the rule that uses it. A real cluster may load budgets from a database or a file of a finance tool.
- The dashboard comes from `3-optimization/15-budgets/dashboard.json`. Chapter 05 loads every `<section>/NN-slug/dashboard.json` up to the chapter number, so chapter 05 has no edit for this one. A new dashboard makes the Grafana pod restart. Set `chapter` back to 14, and the rules and the dashboard go.
- Filter on `job`. The `Ceiling` column uses `job="kubernetes-service-endpoints"`. OpenCost exports other `kube_*` series, and a query without the filter can count twice (Trap 2).
- A warning at 80% is one more rule: copy `TeamOverBudget`, use `> 0.8 *` on the budget, and give it `severity: warning`. Teams then hear about it before they are over.
- The cost is a run rate, so a team that adds a pod for one hour moves the number at once. `for: 1m` is short so that you can see the alert in 5 minutes. Production uses a longer `for`, or the spend of the month so far.
- A quota stops a pod, and a budget only tells a person. A team can be under its quota and over its budget. `checkout` is an example: 181 USD is under its ceiling of 200 USD and over its budget of 150 USD. The two controls answer two questions: "can this pod start" and "is this still the plan".
- `platform` costs about 66 USD with `reports` (chapter 16) and `orphan` (chapter 13) on top. It stays under 80.

## Versions

| Part | Version |
| :-- | :-- |
| `prometheus` chart | 30.0.0 |
| Prometheus | v3.16.0 |
| Alertmanager | v0.35.0 |
| `grafana` chart | 15.0.0 (Grafana 13.4.0) |

## Sources

- Recording rules: https://prometheus.io/docs/prometheus/latest/configuration/recording_rules/
- Alerting rules, the `for` clause: https://prometheus.io/docs/prometheus/latest/configuration/alerting_rules/
- Values files, how Helm layers them: https://helm.sh/docs/chart_template_guide/values_files/
- Prometheus chart 30.0.0: https://github.com/prometheus-community/helm-charts/tree/prometheus-30.0.0/charts/prometheus
- API server proxy to a service: https://kubernetes.io/docs/tasks/access-application-cluster/access-cluster-services/
