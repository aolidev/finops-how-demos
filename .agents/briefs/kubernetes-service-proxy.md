# Kubernetes API server proxy to a Service

Cluster 1.37. Docs are unversioned kubernetes.io pages (page modified 2026-08-26): https://kubernetes.io/docs/tasks/access-application-cluster/access-cluster-services/ (section "Manually constructing apiserver proxy URLs"). Also https://kubernetes.io/docs/tasks/extend-kubernetes/http-proxy-access-api/ (kubectl proxy).

## Path
`/api/v1/namespaces/<ns>/services/<[scheme:]name[:port]>/proxy/<path>`
- `name` : default or unnamed port, http
- `name:<port_name|port_number>` : that port, http
- `https:name:` : default port, https (trailing colon required)
- `https:name:<port>` : that port, https
No port name set: you may use the port number.

## kubectl
```sh
kubectl get --raw "/api/v1/namespaces/monitoring/services/grafana:80/proxy/api/health"
kubectl get --raw "/api/v1/namespaces/monitoring/services/https:my-svc:8443/proxy/healthz"
```
(`kubectl get --raw` form is standard kubectl; not shown on the scraped pages.)

## Query string
Append it after the proxy path, as in the docs example:
`.../services/elasticsearch-logging/proxy/_cluster/health?pretty=true`
Quote the whole URL in the shell. Not shown on the pages: `get --raw` passes the string as-is; encode special characters (`%22`, `%7B`) yourself.

## Limits (from the docs)
- HTTP/HTTPS only.
- API server does authn and authz first; the caller needs RBAC `get` on `services/proxy` (RBAC detail not on the page, unverified).
- Proxies may break web apps whose client JS builds URLs unaware of the proxy prefix. Use for API calls, not UIs (Grafana UI under a subpath needs `root_url`/`serve_from_sub_path`; unverified here).
- Browsers cannot pass tokens.
- Alternative for browsers: `kubectl proxy --port=8080`, then `http://localhost:8080/api/v1/namespaces/<ns>/services/<name>:<port>/proxy/`.
