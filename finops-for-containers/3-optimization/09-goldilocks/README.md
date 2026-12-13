# Chapter 09: Goldilocks

You need chapter 08. After this chapter you can read a recommended CPU request for every workload on one page, and you can compare it with the request that each team set.

## Why

In chapter 08 you wrote one VPA object for `checkout`. A team with 200 workloads cannot do that by hand. Goldilocks makes the VPA objects for you, one for each workload, and shows the requests next to the recommendations on one page. You find the big gaps first.

## What

Goldilocks has two parts. The controller watches the workloads and creates one VPA object for each, in mode `Off`. The dashboard reads those objects and draws the page. The chart can also install VPA and metrics-server, but chapters 07 and 08 already did, so both stay off.

| Release | Chart | What it does |
| :-- | :-- | :-- |
| `goldilocks` in `goldilocks` | `goldilocks` 11.3.2 | The controller (25m request) and one dashboard replica (25m request). |

| File | What it does |
| :-- | :-- |
| `09-goldilocks.tf` | The chart version, and the release with `count = var.chapter >= 9 ? 1 : 0`. It waits for the `vpa` release of chapter 08. |
| `3-optimization/09-goldilocks/values.yaml` | The two subcharts off, `on-by-default`, and one dashboard replica. |
| `3-optimization/09-goldilocks/check.sh` | Exits 0 when each team has a CPU target from Goldilocks, every VPA object is in mode `Off`, and the dashboard lists `checkout`. |

The chart default is 2 dashboard replicas. One is enough here, so the chapter adds 50m to the node, not 75m. The pods request about 5.95 of 8 cores after this chapter.

## How

1. Install Goldilocks. The apply takes about 30 seconds.

   ```bash
   terraform apply -var chapter=9
   ```

   You should see `Plan: 1 to add, 0 to change, 0 to destroy`.

2. Run the check.

   ```bash
   ./3-optimization/09-goldilocks/check.sh
   ```

   You should see a line that starts with `ok: Goldilocks VPA targets`.

3. List the VPA objects.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl get vpa -A
   ```

   You should see 19 objects, all in mode `Off`. One is the `checkout` object of chapter 08. The other 18 are named `goldilocks-<workload>`.

4. Open the dashboard. Leave the command running, and open the address in a browser.

   ```bash
   kubectl port-forward -n goldilocks service/goldilocks-dashboard 8080:80
   ```

   Go to `http://localhost:8080/namespaces`. You should see every namespace in the list. Choose `checkout`.

## Look for

For each workload the page shows the request that the workload has now, and the recommendation of VPA. The numbers below are from a real run. Yours differ a little, and they move for a day as the recommender learns.

| Team | Request now | Target | Gap in USD a month |
| :-- | :-- | :-- | :-- |
| checkout | 1800m | 1101m | 70 |
| search | 1400m | 864m | 54 |
| data | 1000m | 671m | 33 |
| platform | 600m | 379m | 22 |

- The gap is `(request - target)` in vCPU, times 100 USD a month (the price of chapter 04). The four teams together carry about 180 USD a month of request that nobody uses.
- The page also lists the platform services: Prometheus, Grafana, OpenCost, and `kube-system`. They have requests too. Read them in the namespace list.
- OpenCost does not move. A VPA object in mode `Off` changes no pod, so the cost of every team stays the same until a person changes a request.

## Notes

- `controller.flags.on-by-default: "true"` means that a namespace needs no label. Goldilocks makes objects in every namespace, including `kube-system`. To limit it, turn `on-by-default` off and put the label `goldilocks.fairwinds.com/enabled=true` on the namespaces that you want. The recommender then tracks fewer pods.
- `checkout` has two VPA objects from this chapter on: `checkout` (chapter 08, by hand) and `goldilocks-checkout`. Both are in mode `Off`, and both change no pod.
- Goldilocks objects stay when the release goes. `terraform apply -var chapter=8` removes the controller and the dashboard, and the 18 objects stay (checked). They go when chapter 7 or lower removes the VPA CRD. The namespace `goldilocks` stays too, as for chapters 03 to 05.
- The dashboard works behind the API server proxy. Its page sets a `base` tag, so the links for CSS and pages resolve under the proxy path. `check.sh` reads the JSON route `/api/checkout` through the proxy and needs no port-forward.
- Targets appear a few seconds after the objects exist. In a run of this chapter the first check passed at once, because the recommender already had the usage of the pods. A cluster that starts empty needs a few minutes. The check polls for 5 minutes.
- The chart pulls the image with `pullPolicy: Always`. A slow network makes the first start slow.
- The memory column of Goldilocks shows 250Mi for most pods. This is the floor of the recommender, as in chapter 08.

## Versions

| Part | Version |
| :-- | :-- |
| `goldilocks` chart | 11.3.2 |
| Goldilocks image | v4.16.5 (the chart says app v4.16.3, but the image tag in its values is v4.16.5) |
| VPA | 1.8.1 (chapter 08) |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- Goldilocks docs: https://goldilocks.docs.fairwinds.com/
- Chart: https://github.com/FairwindsOps/charts/tree/master/stable/goldilocks
- Labels and flags: https://goldilocks.docs.fairwinds.com/advanced/
- Source of the VPA labels: https://github.com/FairwindsOps/goldilocks/blob/master/pkg/utils/utils.go
- Proxy to a Service: https://kubernetes.io/docs/tasks/access-application-cluster/access-cluster-services/
