# Multi-cloud Kubernetes lab

Two independent clusters, one on EKS and one on GKE, deployed from this repo. `infra/` is applied with Terraform. Each cluster's Flux reads only its own directory under `gitops/clusters/`.

The plan, decisions, and build order are in [docs/multi-cloud-k8s-cluster-plan.md](docs/multi-cloud-k8s-cluster-plan.md).

## Layout

- `infra/registry/` — identity of each network and cluster, including the account or project that owns it
- `infra/modules/` — reusable Terraform modules, grouped by what they produce, no state of their own
- `infra/live/` — one directory per state file; the module `ref` in that directory is the rollout pin
- `infra/scripts/` — registry loading, the CI ring matrix, and the ring check
- `gitops/base/` — shared add-ons and apps; versions are variables
- `gitops/rings/` — one version-pin ConfigMap per ring
- `gitops/clusters/` — thin per-cluster layer: one ring, variables, and Flux Kustomizations
- `apps-src/` — stand-in for separate application repos
- `docs/` — plan, decisions, and the failover runbook

Apply a stack with:

```
make apply DIR=infra/live/clusters/aws-usw2-lab-01/cluster
```

CI assumes a role in the account named by the registry. The credential plan is in [docs/multi-cloud-k8s-cluster-plan.md](docs/multi-cloud-k8s-cluster-plan.md#ci-credentials).
