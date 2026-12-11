# Kubernetes HPA autoscaling/v2 (Kubernetes 1.37 docs)

Version: autoscaling/v2, docs for Kubernetes v1.37 (HPA page modified 2026-12-03; walkthrough modified 2026-03-15).
Sources:
- Concept: https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/
- Walkthrough: https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/
- Arch issue: https://github.com/kubernetes/website/issues/52532

## Requirements
- Walkthrough needs a server at 1.23 or later and Metrics Server deployed (walkthrough URL). No metrics-server: HPA cannot read CPU.
- Utilization = current usage / the pod's resource request. If a container has no CPU request, utilization is undefined and the HPA does nothing for that metric (concept URL).
- Demo mapping: request 200m + target 50% = 100m average usage per pod (walkthrough URL).

## Manifest (walkthrough URL, application/hpa/php-apache.yaml)
```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: php-apache
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: php-apache
  minReplicas: 1
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 50
```

## Scaling formula (concept URL, Algorithm details)
desiredReplicas = ceil[ currentReplicas * ( currentMetricValue / desiredMetricValue ) ]
- No action if the ratio is within tolerance (default 0.1, cluster-wide). Per-HPA `tolerance` under `behavior.scaleUp|scaleDown` is stable since v1.37 (concept URL, Tolerance).

## Behavior defaults and demo shortening (concept URL)
Defaults:
```yaml
behavior:
  scaleDown:
    stabilizationWindowSeconds: 300
    policies:
    - type: Percent
      value: 100
      periodSeconds: 15
  scaleUp:
    stabilizationWindowSeconds: 0
    policies:
    - type: Percent
      value: 100
      periodSeconds: 15
    - type: Pods
      value: 4
      periodSeconds: 15
    selectPolicy: Max
```
Shorten scale-down window (docs example uses 60):
```yaml
behavior:
  scaleDown:
    stabilizationWindowSeconds: 60
```
Add this under `spec:` next to `metrics:`. 0 is allowed (no smoothing).

## Status fields (walkthrough URL, `kubectl get hpa php-apache -o yaml`)
`.status.currentReplicas`, `.status.desiredReplicas`, `.status.currentMetrics[].resource.current.averageUtilization`.
`kubectl get hpa` shows `TARGETS` as `current% / target%`.

## Walkthrough app and load (walkthrough URL)
Image: `registry.k8s.io/hpa-example` (no tag in the docs, so `latest`). Deployment: container `php-apache`, port 80, requests cpu 200m, limits cpu 500m, label `run: php-apache`; Service `php-apache` on port 80.
Load generator:
```bash
kubectl run -i --tty load-generator --rm --image=busybox:1.28 --restart=Never -- /bin/sh -c "while sleep 0.01; do wget -q -O- http://php-apache; done"
```
Watch: `kubectl get hpa php-apache --watch`. Stop load: Ctrl-C the load-generator. Scale down takes minutes (300 s window by default).

## ARM64 warning
- `registry.k8s.io/hpa-example` is amd64 only. On arm64 the pod fails with `exec /usr/local/bin/apache2-foreground: exec format error` (https://github.com/kubernetes/website/issues/52532, open, reported 2025-09-26; fix PR kubernetes/website#52649 listed, not read).
- Walkthrough page (modified 2026-03-15) does not mention the arch limit.
- busybox:1.28 is a multi-arch Docker Hub image (not checked here).

## Not found
- No official, verified arm64 image that burns CPU per request. Candidate: `agnhost resource-consumer` subcommand (kubernetes/kubernetes#131893 comment, PR #139650 partial fix). Release status and usage not verified. `registry.k8s.io/e2e-test-images/resource-consumer` not verified.
- Exact tag and manifest list of hpa-example not read from the registry.
- Fallback for Apple silicon: run the kind node as amd64 (slow, emulated), or use a self-built arm64 PHP/Apache CPU-burn image, or `stress`-style image in the pod.
