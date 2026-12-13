# Chapter 08: VPA

You need chapters 02 and 07. After this chapter you can read a recommended CPU request for `checkout`, and you can price the gap between that number and the request.

## Why

In chapter 04 you saw that `checkout` requests 1800m and pays for all of it. In chapter 07 you saw that it uses about half. The next question is: what request is right? A guess is risky. A request that is too low gets the pod throttled. The Vertical Pod Autoscaler (VPA) answers with a number that it builds from the real usage of the pod.

## What

VPA has three parts: a recommender, an updater, and an admission controller. The recommender reads usage from the metrics API (chapter 07) and keeps a histogram of it. The updater evicts pods, and the admission controller rewrites their requests. This chapter installs **only the recommender**. A VPA that changes a team pod changes the numbers that the checks of chapters 02, 04 and 05 assert.

| Release | Chart | What it does |
| :-- | :-- | :-- |
| `vpa` in `vpa` | `vertical-pod-autoscaler` 0.18.0 | The recommender (25m request) and the two CRDs. |
| `vpa-objects` in `checkout` | `3-optimization/08-vpa/chart` (local) | One `VerticalPodAutoscaler` for the Deployment `checkout`, mode `Off`. |

| File | What it does |
| :-- | :-- |
| `08-vpa.tf` | The chart version, and both releases with `count = var.chapter >= 8 ? 1 : 0`. |
| `3-optimization/08-vpa/values.yaml` | Updater and admission controller off, one recommender, and `crds.keep: false`. |
| `3-optimization/08-vpa/chart/` | The local chart. One template: the VPA object. |
| `3-optimization/08-vpa/check.sh` | Exits 0 when `checkout` has a CPU target below its request. It prints the gap in USD. |

The recommender adds 25m to the node. The pods request about 5.90 of 8 cores after this chapter.

## How

1. Install VPA. The apply takes about 30 seconds.

   ```bash
   terraform apply -var chapter=8
   ```

   You should see `Plan: 2 to add, 0 to change, 0 to destroy`.

2. Run the check. It waits up to 5 minutes for the first recommendation.

   ```bash
   ./3-optimization/08-vpa/check.sh
   ```

   You should see a line that starts with `ok: VPA checkout target`.

3. Read the recommendation.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl -n checkout get vpa checkout
   kubectl -n checkout get vpa checkout -o jsonpath='{.status.recommendation.containerRecommendations[0]}' | jq .
   ```

   You should see mode `Off`, `PROVIDED True`, and a CPU target near 1100m.

4. Check that nothing else runs and nothing changed.

   ```bash
   kubectl -n vpa get pods
   kubectl get pod -n checkout -o jsonpath='{.items[0].spec.containers[0].resources.requests.cpu}{"\n"}'
   ```

   You should see one pod in `vpa`, and `1800m`.

## Look for

The recommendation has four numbers for each container. The numbers below are from a real run. Yours differ a little.

```text
lowerBound  71m      target  1101m      upperBound  2973801m
```

- **target** is the request that VPA advises: near the 90th percentile of usage, plus a safety margin. `checkout` burns one core for 9 seconds and rests for 1 second. So its high usage is about 1 core, and the target is 1.1 cores.
- **lowerBound** is the least that is safe. **upperBound** is the most that is useful. Both are wide in the first minutes, because the recommender has little data then. A bound narrows as the history grows (the history decays with a half-life of 24 hours). Read the target first, and the bounds after the pod runs for days.
- The gap in money is `(request - target)` in vCPU, times 100 USD a month (the price of chapter 04). For `checkout`: (1.8 - 1.1) x 100 is about 70 USD a month. `check.sh` prints it.
- OpenCost does not move. Mode `Off` changes no pod, so the cost of `checkout` stays at about 181 USD until a person changes the request.

## Notes

- In the run of this chapter, the first recommendation came about 30 seconds after the VPA object existed. The check polls up to 5 minutes. The VPA documentation says "about 5 minutes" for its own demo, and a slower laptop can need more.
- Mode `Off` comes first because it is the safe step. You read the number, you compare it with what you know about the app, and a person changes the request in the manifest. `Initial` and `Recreate` let VPA set requests on new pods, or evict a pod to do it. Every VPA object of this tutorial stays in `Off`.
- For memory, the recommendation shows 250Mi, the floor of the recommender for a pod. The container of `checkout` uses almost none.
- `--memory-saver=true` makes the recommender track only pods that a VPA object selects. `--recommender-interval=30s` reads the metrics API twice a minute, so the demo is quick.
- `crds.keep: false` removes the CRDs with the release. The chart default is `true`. After `terraform apply -var chapter=7`, `kubectl get crd | grep -c verticalpodautoscaler` prints 0. The namespace `vpa` stays, as it does for the namespaces of chapters 03 to 05.
- The VPA object is in a local chart and not in the `vpa` release. Helm checks the kind of every object before it installs a CRD, so an object and its CRD cannot share a release. `depends_on` makes Terraform remove the object first.
- Chapter 09 (Goldilocks) makes its own VPA objects, also in mode `Off`. From then on `checkout` has two. Two objects in mode `Off` change no pod.
- The chart README says that it is "under development and is not ready for production use". This is a tutorial cluster. Do not copy these values to production before you read the chart.

## Versions

| Part | Version |
| :-- | :-- |
| `vertical-pod-autoscaler` chart | 0.18.0 |
| VPA | 1.8.1 (supports Kubernetes 1.36 to 1.38) |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- VPA: https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler
- Chart: https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler/charts/vertical-pod-autoscaler
- Quickstart and the VPA object: https://github.com/kubernetes/autoscaler/blob/vertical-pod-autoscaler-1.8.1/vertical-pod-autoscaler/docs/quickstart.md
- Recommender flags: https://github.com/kubernetes/autoscaler/blob/vertical-pod-autoscaler-1.8.1/vertical-pod-autoscaler/docs/flags.md
