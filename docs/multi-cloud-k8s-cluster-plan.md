# Multi-Cloud Kubernetes Lab Plan (EKS + GKE)

Nov 18, 2026 · @Donovan

## Goals and scope

The lab proves that two independent Kubernetes clusters, one on EKS and one on GKE, can run the same services from one Git repo and fail over at the edge without sharing a control plane.

- Learn multi-cluster GitOps, per-cluster rollout ordering, ring-based version rollouts, and edge routing by building each one.
- Measure failover time with DNS routing versus a proxy-based load balancer.
- Practice the layout used at scale: registry-driven clusters, per-cluster state, label-based add-ons.

**Out of scope for the first pass:** Cilium Cluster Mesh (each cluster stays self-contained), stateful services, shared services (Keycloak, Backstage, Artifactory), per-app cloud resources, and workload identity federation between clouds.

## Architecture overview

Two self-contained clusters sit behind an edge layer that chooses which one serves each request, while Terraform builds both and each cluster pulls its own configuration from Git. No cluster calls the other at runtime.

&#91;embedded content: architecture · 2 clusters, edge, Flux, Git, Terraform\]

Requests flow down through the edge to a cluster's ingress. Each cluster's Flux pulls from Git, and Terraform builds the clusters and bootstraps Flux, so a failure in one cluster does not reach the other.

## Decisions made

Every choice favors independent failure domains: a bad change or outage in one cluster should not reach the other.

| Area | Choice | Why |
| --- | --- | --- |
| Topology | One cluster per cloud, no stretched cluster | Separate control planes, independent upgrades, smaller blast radius |
| Cross-cluster networking | No Cilium Cluster Mesh | Each cluster handles itself; no VPN or pod CIDR planning needed |
| Provisioning | Terraform | The common CLI. The public EKS and GKE modules, and their docs, target it |
| State | Remote S3 bucket, one state file per live directory | No secrets in Git, locking, an apply in one directory cannot block another |
| Live stacks | One directory per state, module source `ref` pinned there | A partial Terraform rollout is a diff. The registry keeps identity and sizing, not a version per module |
| CI credentials | GitHub OIDC to a tooling account, which assumes `terraform-apply` in the account named by the registry | One login covers every account. Billing stays per account, and a new cluster adds no GitHub secret |
| GitOps controller | Flux, running in each cluster (pull model) | No hub to share fate with or to hold credentials for every cluster. Argo CD would add a central view and ApplicationSets, at the cost of a hub |
| Shared config | Kustomize bases in `base/` that every cluster includes | Change defaults once; each cluster directory stays thin |
| Version rollouts | Rings: one version-pin ConfigMap per ring (`canary`, `ring-1`, `ring-2`) | A new version reaches one ring at a time through reviewed PRs |
| Per-cluster exceptions | Optional `cluster-overrides` ConfigMap, listed last in variable substitution | Pin one cluster ahead of or behind its ring, visibly and temporarily |
| App placement | Each cluster's `apps.yaml` defines which services run there | One file answers "what runs on cluster X" |
| Ordering within a cluster | `dependsOn` between Flux Kustomizations | Per-cluster by design; one cluster's failure never stalls another |
| App manifests | App owns its Helm chart; GitOps repo holds the HelmRelease, pins, and overrides | Developers own manifests, deployment state stays in one place |
| Cluster routing | Weighted DNS first, then a proxy-based global load balancer | Compare failover times directly |
| DNS records | Managed in Terraform first, ExternalDNS later | Keeps the routing layer visibly separate from the clusters |
| Repo | One repo with `infra/` and `gitops/` | Solo lab; the directory boundary teaches the lifecycle split |

## Repo layout

One repo, two top-level directories. `infra/` is applied by you or a pipeline; `gitops/` is the only path each cluster's Flux reads.

```
multicloud-lab/
├── README.md
├── Makefile                        # make apply DIR=infra/live/clusters/aws-usw2-lab-01/cluster
├── infra/
│   ├── registry/                   # identity of each network and cluster
│   │   ├── networks/
│   │   │   ├── aws-usw2-lab.yaml
│   │   │   └── gcp-usc1-lab.yaml
│   │   └── clusters/
│   │       ├── aws-usw2-lab-01.yaml
│   │       └── gcp-usc1-lab-01.yaml
│   ├── modules/                    # reusable, no state of their own
│   │   ├── network/
│   │   │   ├── aws/
│   │   │   └── gcp/
│   │   ├── cluster/
│   │   │   ├── eks/
│   │   │   └── gke/
│   │   ├── platform/
│   │   │   └── flux-bootstrap/     # installs Flux, points it at gitops/clusters/<name>
│   │   └── edge/
│   │       └── dns-weighted/       # weighted/failover records + health checks
│   ├── scripts/
│   │   ├── load-registry.sh        # registry file -> tfvars JSON
│   │   ├── matrix.sh               # clusters grouped by ring for CI
│   │   └── check-rings.sh          # registry ring must match the ring each cluster includes
│   └── live/                       # one directory per state file
│       ├── bootstrap/              # S3 state bucket (local state, applied once)
│       ├── networks/
│       │   ├── aws-usw2-lab/
│       │   └── gcp-usc1-lab/
│       ├── clusters/
│       │   ├── aws-usw2-lab-01/
│       │   │   ├── cluster/        # module ref pinned here
│       │   │   └── flux/
│       │   └── gcp-usc1-lab-01/
│       │       ├── cluster/
│       │       └── flux/
│       ├── edge/                   # once: DNS zone, records, health checks
│       └── apps/                   # deferred: per-app cloud resources
├── gitops/                         # each cluster's Flux reads its own directory
│   ├── base/                       # shared config, versions are variables
│   │   ├── addons/
│   │   │   ├── gateway-api-crds/
│   │   │   ├── ingress-controller/
│   │   │   ├── cert-manager/
│   │   │   └── external-dns/       # optional, later
│   │   ├── apps/
│   │   │   └── demo-app/           # HelmRelease with ${DEMO_APP_TAG}
│   │   └── shared-services/        # deferred
│   ├── rings/                      # one ring-versions ConfigMap per ring
│   │   ├── canary/
│   │   └── ring-1/
│   └── clusters/
│       ├── aws-usw2-lab-01/
│       │   ├── flux-system/        # generated by flux bootstrap
│       │   ├── kustomization.yaml  # includes one ring and the files below
│       │   ├── cluster-vars.yaml   # name, provider, region
│       │   ├── cluster-overrides.yaml  # optional: per-cluster version overrides
│       │   ├── addons.yaml         # Flux Kustomization -> base/addons
│       │   └── apps.yaml           # one Flux Kustomization per service, with dependsOn
│       └── gcp-usc1-lab-01/
│           └── ...
├── apps-src/                       # stand-in for separate app repos
│   └── demo-app/
│       ├── src/                    # tiny HTTP app: returns "served by <cluster>"
│       ├── Dockerfile
│       └── chart/                  # app owns its chart
├── .github/workflows/              # plan on PR, apply by ring; OIDC, no per-account secrets
└── docs/
    ├── failover-runbook.md
    └── decisions.md
```

Shared config lives once in `base/`. Each cluster directory includes exactly one ring from `rings/`, and optionally a `cluster-overrides.yaml`. Version pins live in the ring files, never in `base/`, so a change to `base/` changes structure and a change to a ring file is a rollout.

Modules are grouped by what they produce. Each directory under `live/` is one state file. Its root module pins each module it calls with a git `ref` on the source, so rolling a module forward on one cluster is a change to that directory. The registry file supplies identity and sizing. It does not list module versions.

## Registry and naming

Each network and each cluster has a registry file. That file is the identity Terraform and GitOps both read: name, provider, region, account or project, size, ring, and which network a cluster uses.

Names follow `provider-region-env-ordinal` (clusters) and `provider-region-env` (networks), for example `aws-usw2-lab-01` and `gcp-usc1-lab`. Avoid names like `eks` that imply there is only one.

Why networks and clusters are separate: a network changes rarely, can be shared by several clusters in the same account, and holds the CIDR plan, so it gets its own stack and state. A cluster and its network share an account id, because the VPC lives in the cluster's account.

```yaml
# infra/registry/networks/aws-usw2-lab.yaml
name: aws-usw2-lab
provider: aws
region: us-west-2
account_id: "<aws-account-id>" # same account as the clusters that use this network
cidr: 10.10.0.0/16
```

```yaml
# infra/registry/clusters/aws-usw2-lab-01.yaml
name: aws-usw2-lab-01
provider: aws
region: us-west-2
env: lab
network: aws-usw2-lab
account_id: "<aws-account-id>" # billing boundary; matches network aws-usw2-lab
k8s_version: "1.33"
node_count: 2
ring: canary        # rollout order: canary, then ring-1, then ring-2
```

The GKE cluster file has the same shape with `provider: gcp`, `region: us-central1`, `network: gcp-usc1-lab`, `project_id` in place of `account_id`, and `ring: ring-1`. Adding another cluster adds one registry file and a thin directory under `infra/live/clusters/<name>/`, with a `cluster/` stack and a `flux/` stack. Module version pins live in those directories, because a cluster is built by several modules that roll out on their own.

The `flux/` stack reads that cluster's registry file and points Flux at `gitops/clusters/<name>`. The registry `ring` must match the ring that cluster's `kustomization.yaml` includes, and `check-rings.sh` compares the two in CI so they cannot drift. `CLUSTER_NAME` in `cluster-vars.yaml` must equal the registry `name`.

## Terraform stacks and state

State lives in one S3 bucket, never in Git, with one state file per live directory. A cluster has two, `cluster/` and `flux/`, so reinstalling Flux does not touch the cluster state. An apply in one directory cannot lock or rewrite another.

A Kubernetes upgrade is a change to that cluster's registry `k8s_version`, then an apply of its `cluster/` directory. A module upgrade is a new `ref` in that directory's module source. Apply the canary directory, watch it, then make the same `ref` change in the next ring's directory.

| Live directory | Runs | State key |
| --- | --- | --- |
| `bootstrap` | Once | Local; creates the state bucket |
| `networks/<name>` | Once per network | `networks/<name>.tfstate` |
| `clusters/<name>/cluster` | Once per cluster | `clusters/<name>/cluster.tfstate` |
| `clusters/<name>/flux` | Once per cluster | `clusters/<name>/flux.tfstate` |
| `edge` | Once | `edge/edge.tfstate` |

Applying the AWS cluster:

```
make apply DIR=infra/live/clusters/aws-usw2-lab-01/cluster
```

That runs `terraform init` and `terraform apply` in the directory. The backend key is in the directory, so moving to another cluster does not need `-reconfigure`. The stack reads `infra/registry/clusters/aws-usw2-lab-01.yaml` and the network stack's outputs. `matrix.sh` turns the registry into one job per cluster, grouped by ring, with an approval gate between rings.

- **Module pins:** the `ref` on a module source is its version. Terraform requires that source to be a literal, so the pin is visible in the diff. A relative path into `infra/modules/` would point every cluster at the same working tree.
- **Locking:** recent Terraform versions support native S3 lockfile locking; a DynamoDB table is the older approach. Check the current docs for your version.
- **Bucket bootstrap:** the bucket is created by its own tiny stack with local state, so it is not managed by the state it holds.
- **Cross-cloud resources:** a stack's backend is only where its state is stored, so one stack can manage AWS and GCP resources at once. Stacks are split by lifecycle and ownership, not by cloud.
- **Repeated boilerplate:** Terragrunt can generate the backend block and the module stanza. The per-directory layout stays either way.

## CI credentials

Each cluster has its own AWS account or GCP project, so its bill is separate. GitHub stores no credential per account.

Actions authenticates once, with OIDC, to a role in a tooling account. That role can assume a role named `terraform-apply` in the account the registry file names. The workflow reads `account_id` or `project_id` from the registry and hops there. A new cluster adds an account, that role trusting the tooling role, a registry file, and a live directory.

```
GitHub OIDC
  → role in the tooling account
      → terraform-apply in the account from the registry
```

State stays in the tooling account. The S3 backend uses the tooling role, and the AWS or Google provider assumes the target, so the resources and their bill land in the cluster's account. The role name is fixed, so the ARN is `arn:aws:iam::<account-id>:role/terraform-apply` and is not a secret. On GCP the provider impersonates `terraform-apply@<project-id>.iam.gserviceaccount.com`.

A GCP stack needs both logins in the same job: the AWS tooling role to read and write state, and Workload Identity Federation to impersonate the project's apply service account.

The edge stack assumes `terraform-apply` in the tooling account, because one record set points at every cluster. The Cloudflare token for the proxy load balancer is the one static GitHub secret, added in phase 2.

Before the first apply in a new account, create the account and stamp `terraform-apply` so it trusts the tooling role. `bootstrap` creates the state bucket, the GitHub OIDC provider, and the tooling role. It does not create the per-account role, because it cannot sign in to an account that has no role yet.

Pull requests run `terraform plan`. Apply runs on main, one live directory at a time. GitHub Environments `canary` and `ring-1` are the approval gate, and `ring-1` requires a reviewer. The environment holds no cloud credentials.

The tooling role's trust is the login that can reach every account. Limit it to this repo, the main branch, and the apply workflow.

Flux's pull of this repo is a different credential. The `flux/` stack creates a read-only deploy key and stores it in the cluster. That private key ends up in the stack's state, which is why the state bucket stays limited to the tooling role.

## GitOps design

Flux runs inside each cluster and pulls from that cluster's own directory in Git, so there is no hub and no central credential with admin access to every cluster. Shared config lives once in `base/`, and each cluster directory is a thin layer that picks a ring, sets variables, and wires the dependency order. The cost is no single view across clusters: use `flux get all` per cluster and your monitoring.

**Layers**

- `base/`: shared HelmReleases for add-ons and apps. Versions are variables such as `${CERT_MANAGER_VERSION}`, never literals.
- `rings/<ring>/`: a ConfigMap of version pins. A rollout is a change to a ring file.
- `clusters/<name>/`: includes one ring, plus `cluster-vars`, an optional `cluster-overrides`, and the Flux Kustomizations for add-ons and apps.

**Ring file.** One ConfigMap of pins per ring.

```yaml
# gitops/rings/canary/ring-versions.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: ring-versions
  namespace: flux-system
data:
  CERT_MANAGER_VERSION: "<pinned chart version>"
  SERVICE_1_TAG: "<pinned image tag>"
  SERVICE_4_TAG: "<pinned image tag>"
```

**Cluster directory.** Joining a ring is one include. Moving a cluster to another ring is a one-line change.

```yaml
# gitops/clusters/aws-usw2-lab-01/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - flux-system
  - ../../rings/canary          # this cluster's ring
  - cluster-vars.yaml
  - cluster-overrides.yaml      # only present when this cluster has overrides
  - addons.yaml
  - apps.yaml
```

```yaml
# gitops/clusters/aws-usw2-lab-01/cluster-vars.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: cluster-vars
  namespace: flux-system
data:
  CLUSTER_NAME: aws-usw2-lab-01
  PROVIDER: aws
  REGION: us-west-2
```

**Base manifests reference the variables.**

```yaml
# gitops/base/addons/cert-manager/helmrelease.yaml
apiVersion: helm.toolkit.fluxcd.io/v2
kind: HelmRelease
metadata:
  name: cert-manager
  namespace: cert-manager
spec:
  interval: 10m
  chart:
    spec:
      chart: cert-manager
      version: "${CERT_MANAGER_VERSION}"
      sourceRef:
        kind: HelmRepository
        name: jetstack
        namespace: flux-system
  values:
    crds:
      enabled: true
```

**Variable substitution.** Each cluster's Flux Kustomization lists the ConfigMaps to substitute from. `cluster-overrides` goes last so it wins over the ring, and `optional: true` lets clusters without overrides work unchanged.

```yaml
# gitops/clusters/aws-usw2-lab-01/addons.yaml
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: addons
  namespace: flux-system
spec:
  interval: 10m
  sourceRef:
    kind: GitRepository
    name: flux-system
  path: ./gitops/base/addons
  prune: true
  wait: true
  postBuild:
    substituteFrom:
      - kind: ConfigMap
        name: cluster-vars
      - kind: ConfigMap
        name: ring-versions
      - kind: ConfigMap
        name: cluster-overrides
        optional: true
```

**Add-ons.** Every cluster's `addons.yaml` points at `base/addons`, so anything added there reaches every cluster at once. For a risky new add-on, put it in one cluster's directory first and move it into the base later.

**Apps.** A service runs on a cluster only if that cluster's `apps.yaml` defines a Flux Kustomization for it, so "what runs on cluster X" is one file and "where does app 1 run" is a grep. Keep placement in this one mechanism.

**Chart ownership (hybrid).** The app repo owns the chart (Deployment, Service, HTTPRoute, HPA, PDB). The GitOps repo holds the HelmRelease in `base/apps/<app>/`, the version pins in the ring files, and any per-cluster overrides. CI in the app repo builds the image and opens a PR that bumps the pin in the canary ring file. For the lab, `apps-src/` stands in for the app repos.

## Per-cluster phased rollouts

Rollouts have two independent axes: the order of services within a cluster, and the order in which clusters receive a new version. Flux's `dependsOn` handles the first, and the rings handle the second.

**Order within a cluster.** Each service is a Flux Kustomization with `wait: true`, and `dependsOn` holds it until its dependencies are Ready. Each cluster reads only its own `apps.yaml`, so orderings differ per cluster, and a failure in one cluster never stalls the other.

On GCP, services 1, 2, and 3 start after the add-ons, and service 4 waits for all three:

```yaml
# gitops/clusters/gcp-usc1-lab-01/apps.yaml (services 2 and 3 have the same shape as service-1)
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: service-1
  namespace: flux-system
spec:
  interval: 10m
  dependsOn:
    - name: addons
  sourceRef:
    kind: GitRepository
    name: flux-system
  path: ./gitops/base/apps/service-1
  prune: true
  wait: true
  postBuild:
    substituteFrom:
      - kind: ConfigMap
        name: cluster-vars
      - kind: ConfigMap
        name: ring-versions
      - kind: ConfigMap
        name: cluster-overrides
        optional: true
---
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: service-4
  namespace: flux-system
spec:
  # sourceRef, path (base/apps/service-4), wait, and postBuild as in service-1
  dependsOn:
    - name: service-1
    - name: service-2
    - name: service-3
```

On AWS, `service-2`, `service-3`, and `service-4` each depend only on `service-1`. That is the only difference between the two clusters' files.

**What "succeed" means.** Flux gates on Ready, which comes from the health checks `wait: true` runs on a Kustomization's resources and from each HelmRelease's readiness. For a real check such as a smoke test, run a Helm test or a hook job, so service 1 is not Ready until it passes. Check the current Flux docs for how Helm test settings interact with readiness.

**Order across clusters: rings.** The registry defines `canary`, `ring-1`, and `ring-2`. A rollout is a sequence of small PRs, one per ring:

```diff
# PR 1: gitops/rings/canary/ring-versions.yaml
-  SERVICE_4_TAG: "<old tag>"
+  SERVICE_4_TAG: "<new tag>"
```

Merge it, and only clusters in the canary ring change. Watch them, then open the same change for `ring-1`, then `ring-2`. A bad version never reaches later rings. A script can open the next PR, but a person approves each one.

**Per-cluster overrides.** To run a different version on one cluster, add a `cluster-overrides.yaml` to that cluster's directory and list it in its `kustomization.yaml`:

```yaml
# gitops/clusters/gcp-usc1-lab-01/cluster-overrides.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: cluster-overrides
  namespace: flux-system
data:
  SERVICE_4_TAG: "<newer tag>"   # only this cluster runs it
```

Services without an entry keep the ring's pin. Keep overrides visible and temporary:

- An override silently opts a cluster out of ring promotion. CI lists every overrides file and fails when one is older than two weeks.
- A good use is pinning one cluster ahead of its ring to test a change, then promoting the pin into the ring file and deleting the override.
- Permanent differences belong in their own ring or a proper base parameter, not in an override.
- Verify precedence by rendering with `flux build kustomization` and confirming the override value wins over the ring's.

**Argo CD comparison.** Argo's ApplicationSets give fleet-wide fan-out and a single UI. This design trades those for having no hub. If a central view matters later, Argo CD is the follow-up comparison.

## Edge routing and failover

Which cluster serves a request is decided above the clusters, at the edge. Each cluster runs its own ingress controller and cloud load balancer; the edge layer chooses between them. Health checks make the live failover decision, and the Terraform config only defines the policy.

**Phase 1: weighted DNS.** One hostname, for example `api.<your-domain>`, with a weighted record pointing at each cluster's ingress load balancer plus a health check on each. Start at 50/50, then try failover mode (primary EKS, secondary GKE). Resolvers cache answers, so switchover takes about the record TTL plus health check time. Use a low TTL in the lab.

**Phase 2: proxy-based global load balancer.** Cloudflare Load Balancing is the easiest to try: one anycast entry point, two origin pools (the EKS and GKE ingress load balancers), health monitors, and a steering policy. Because it sees each request, failover takes seconds rather than TTL-minutes, and it can route on headers or hostnames.

|  | Weighted DNS | Proxy-based load balancer |
| --- | --- | --- |
| Decision point | DNS answer | Each request |
| Failover speed | TTL plus health check | Health check interval |
| Routing on request contents | No | Yes (host, path, header) |
| Cost | Low | Low to moderate |

**Rules that hold in both phases**

- Health first, geography second: geo steering is only a tie-breaker when everything is healthy.
- Path and service routing stays inside each cluster's ingress, defined with Gateway API `HTTPRoute`s reconciled by Flux.
- A per-tenant hostname (`tenant-x.<domain>`) is the simplest way to pin a tenant to a home cluster later.
- The `edge` stack can only be applied after the ingress add-on has synced and each load balancer has a hostname. Read those from cluster stack outputs for two clusters; at larger scale, look them up by tag instead.
- DNS records are managed in Terraform at first. ExternalDNS is an optional later step, and each instance would need its own owner ID so instances do not overwrite each other.

## Build order

The order follows the dependencies: state bucket, networks, clusters, Flux, add-ons, apps, then the edge, which needs the ingress load balancer hostnames.

1. **Repo and state bucket.** Create the repo skeleton and apply `bootstrap` in the tooling account. Done when the state bucket exists, GitHub OIDC can assume the tooling role, and `terraform init` works against the S3 backend from another directory.
2. **Registry and networks.** Write the two network files and apply `infra/live/networks/aws-usw2-lab` and `infra/live/networks/gcp-usc1-lab`. Each account already has a `terraform-apply` role trusting the tooling role. Done when both VPCs exist with the planned CIDRs.
3. **Clusters.** Write the two cluster files and apply each `infra/live/clusters/<name>/cluster`, one at a time. Done when `kubectl get nodes` shows two ready nodes in each.
4. **Flux on each cluster.** Apply `infra/live/clusters/<name>/flux` once per cluster. Done when `flux get kustomizations` shows each cluster's `flux-system` Ready and pointed at its own `gitops/clusters/<name>` directory.
5. **Add-ons.** Write the base add-on HelmReleases, the ring files, and each cluster's `addons.yaml`. Done when the Gateway API CRDs, ingress controller, and cert-manager are Ready on both clusters and each ingress has a load balancer hostname.
6. **Demo app.** Build the image, add its pins to the ring files, and write both `apps.yaml` files. Done when `curl` against each cluster's ingress returns "served by \<cluster>".
7. **Dependencies, rings, and overrides.** Give the clusters different `dependsOn` orders and put them in different rings. Bump a version in `canary` only, then add a `cluster-overrides.yaml` on the other cluster. Done when the canary cluster runs the new version and the other does not, service 4 starts only after its dependencies are Ready in each cluster independently, and the override wins over the ring's pin.
8. **Weighted DNS.** Apply `infra/live/edge` with weighted records and health checks. Done when repeated requests to the hostname split roughly by weight.
9. **Failover drill.** Take one cluster down and time the switchover. Done when you have a measured number written in the runbook.
10. **Proxy-based load balancer.** Add the Cloudflare pools and repeat the drill. Done when you can compare both failover times.
11. **Optional.** ExternalDNS, a Kubernetes version upgrade rolled canary-first, or a stateful service.

## Experiments and game days

A failover plan that has never run tends to fail the first time it is needed. Record each result in `docs/failover-runbook.md`.

| Drill | What to do | Measure |
| --- | --- | --- |
| Cluster loss | Scale the GKE node pool to zero or block its ingress, with DNS routing | Time until traffic reaches EKS only |
| Same drill, proxy | Repeat with the Cloudflare load balancer | Time until failover; compare with DNS |
| Headroom | Kill one cluster under steady load | Whether the survivor absorbs 2x traffic, and how long node autoscaling takes |
| Bad rollout | Push a broken version to the canary ring only | Whether the other rings and clusters stay untouched |
| Phase gating | Break the health check of a service others depend on | Dependent services should not start in that cluster, and the other cluster should proceed |
| Git unreachable | Block one cluster's access to the Git repo | The cluster keeps serving its last applied state; Flux reports the source as failing |
| Optional: stretched cluster | A small k3s cluster with nodes in both clouds over a VPN, then cut the link | Time to NotReady and eviction; watch the hairpinning |

Watch downstream limits too. Databases, caches, and rate-limited APIs often become the bottleneck during failover, even when pods scale fine.

## Cost control and teardown

Keep both clusters small and short-lived. EKS charges an hourly control plane fee, while GKE's free tier covers one zonal cluster, so prefer a zonal GKE cluster.

- Two or three small nodes per cluster, using spot or preemptible instances where the demo app tolerates it.
- Destroy at the end of each session, in reverse order: `edge`, each cluster's `flux`, each cluster's `cluster`, then networks. Keep `bootstrap` and the registry, since they cost almost nothing.
- NAT gateways and load balancers bill by the hour even when idle; check both after teardown.
- Set a billing alert in each cloud before the first apply.
- Cloudflare's free tier covers DNS; the load balancing add-on is a small monthly fee, so enable it only for phase 2.

## Caveats and deferred items

**Verify against current docs before building**

- **Flux API versions and field names** in the sketches (HelmRelease, Kustomization, `postBuild`) are from memory. Check them against the Flux version you install.
- **Substitution precedence.** Confirm that a ConfigMap listed later in `substituteFrom` overrides an earlier one and that `optional: true` behaves as expected, using `flux build kustomization`.
- **`$` and missing variables.** Substitution rewrites any `${...}`, so literal ones must be escaped as `$${...}`, and a missing variable may become an empty string. Add a CI check that every referenced variable exists in the ring files.
- **`dependsOn` and readiness.** Confirm how `wait: true` and HelmRelease readiness behave in your version, and how Helm tests fit in.
- **Bootstrap and Git access.** Decide before step 4 how each cluster authenticates to the repo (a read-only deploy key is typical) and whether `flux-bootstrap` uses the Flux Terraform provider or `flux bootstrap`.
- **S3 native locking** (`use_lockfile`) depends on your Terraform version.

**Deferred**

- Cilium Cluster Mesh, if cross-cluster service calls are ever needed
- Shared services such as Keycloak, Backstage, and Artifactory, ideally in a separate management cluster
- Stateful services and cross-cloud data replication
- Per-app cloud resources under `infra/live/apps/`, using platform-owned stacks first and Crossplane to compare
- Workload identity federation for GKE pods reaching AWS resources
- Argo CD on one cluster as a comparison with Flux, for a central view and fleet fan-out
