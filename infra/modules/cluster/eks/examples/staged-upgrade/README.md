# Staged upgrade from 1.32 to 1.33

This is the same root module as `examples/complete`. The cluster is already running 1.32: the control plane, both node groups, and `addon_kubernetes_version` are `1.32`. Each stage is its own pull request and its own `terraform apply`. Do not combine them.

`addon_kubernetes_version` only chooses which EKS default add-on build to pass in. It is not the control plane version. Leaving it at `1.32` while the control plane moves to `1.33` keeps the add-on pins still.

## Stage 1: control plane

```hcl
cluster_version          = "1.33"
node_kubernetes_version  = "1.32"
addon_kubernetes_version = "1.32"
```

```bash
terraform apply -var-file=env/lab.tfvars
aws eks describe-cluster --name aws-usw2-lab-01 --query 'cluster.{version:version,status:status}'
```

Wait until the status is `ACTIVE` and the version is `1.33`. Workloads keep running on the 1.32 nodes.

## Stage 2: node groups

```hcl
cluster_version          = "1.33"
node_kubernetes_version  = "1.33"
addon_kubernetes_version = "1.32"
```

```bash
terraform apply -var-file=env/lab.tfvars
kubectl get nodes
```

EKS cordons and drains nodes within `max_unavailable`. Both groups move in this apply because the example uses one `node_kubernetes_version` for both. To move `system` first, set `kubernetes_version` on each group separately in `main.tf` and apply twice.

## Stage 3: add-ons

```hcl
cluster_version          = "1.33"
node_kubernetes_version  = "1.33"
addon_kubernetes_version = "1.33"
```

```bash
terraform apply -var-file=env/lab.tfvars
aws eks describe-addon --cluster-name aws-usw2-lab-01 --addon-name vpc-cni --query 'addon.{version:addonVersion,status:status}'
```

Apply succeeds only if the default add-on builds for 1.33 are compatible with the cluster. If you need to move one add-on at a time, pin `addons["vpc-cni"].version` to a literal and leave the other three lookups on `1.32`.

## What the module rejects

- A node group version ahead of the control plane.
- A new node group created behind the control plane.
- A control plane or node group jump of more than one minor version.
- A downgrade, unless `allow_kubernetes_downgrade` is true. EKS still rejects a control plane downgrade.
