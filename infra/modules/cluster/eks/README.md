# EKS cluster

Terraform module for one EKS cluster: a private-by-default API, encrypted secrets, managed node groups, and the four EKS managed add-ons. Control plane, node group, and add-on versions are separate inputs, so one apply upgrades one stage.

```
vpc_id + private subnet_ids
        │
        ▼
  aws_eks_cluster          cluster_version
        │
        ├── vpc-cni, kube-proxy     pinned add-on versions, before nodes
        ▼
  aws_eks_node_group       kubernetes_version per group
        │
        ▼
  coredns, aws-ebs-csi-driver
```

The module does not create a VPC. Pass private subnets from the network stack.

## Prerequisites

- Terraform >= 1.9 and the AWS provider 6.x.
- A VPC with at least two private subnets in different availability zones, a NAT gateway so nodes can pull images, and DNS hostnames enabled.
- An apply principal that can create EKS, EC2, IAM, KMS, and CloudWatch Logs resources, and can call `eks:ListClusters`.
- For an existing cluster, the same principal needs `eks:DescribeCluster` and `eks:DescribeNodegroup`. The version guards read the live cluster before planning an upgrade.

## Usage

```hcl
module "eks" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/cluster/eks?ref=v0.1.0"

  cluster_name    = "aws-usw2-lab-01"
  cluster_version = "1.33"
  vpc_id          = "vpc-0123456789abcdef0"
  subnet_ids      = ["subnet-aaa", "subnet-bbb"]

  node_groups = {
    system = {
      kubernetes_version = "1.33"
      min_size           = 2
      max_size           = 3
      desired_size       = 2
    }
  }

  addons = {
    vpc-cni            = { version = "v1.19.0-eksbuild.1" }
    coredns            = { version = "v1.11.4-eksbuild.2" }
    kube-proxy         = { version = "v1.33.0-eksbuild.2" }
    aws-ebs-csi-driver = { version = "v1.40.0-eksbuild.1" }
  }
}
```

The version strings above are illustrations. Look up builds that match the cluster version:

```bash
aws eks describe-addon-versions \
  --kubernetes-version 1.33 \
  --addon-name vpc-cni \
  --query 'addons[].addonVersions[].addonVersion'
```

A working root module is in `examples/complete`. It selects the EKS default add-on build for `addon_kubernetes_version`, so the example does not hardcode build numbers. `examples/staged-upgrade` is the 1.32 to 1.33 upgrade.

## First apply

1. Confirm the subnets are private and in at least two AZs.
2. Set `cluster_version`, every node group `kubernetes_version`, and the add-on lookup version to the same minor. A new node group has to be created at the control plane version.
3. Plan, then apply. The control plane comes up first, then vpc-cni and kube-proxy, then the node groups, then CoreDNS and the EBS CSI driver.
4. Check the result:

```bash
aws eks update-kubeconfig --name aws-usw2-lab-01 --region us-west-2
kubectl get nodes
aws eks describe-cluster --name aws-usw2-lab-01 --query 'cluster.status'
```

The private API endpoint is on by default and the public endpoint is off. Turn on `endpoint_public_access` and set `endpoint_public_access_cidrs` when the apply runs from outside the VPC. Prefer a runner inside the VPC and leave the public endpoint off.

## Upgrade one stage per apply

EKS upgrades one minor version at a time, and the control plane has to move before nodes. The module keeps the three version inputs independent and rejects a plan that skips a minor, downgrades, or puts a node group ahead of the control plane.

1. Change only `cluster_version`, for example `1.32` to `1.33`. Leave node group `kubernetes_version` and add-on versions as they are. Apply.
2. Wait until `aws eks describe-cluster` reports `ACTIVE` and the new version. `kubectl get nodes` should still show the old version.
3. Set each node group `kubernetes_version` to the control plane version. Apply. EKS cordons and drains, replacing nodes within `max_unavailable` or `max_unavailable_percentage`.
4. Wait until every node is `Ready` and reports the new version. Watch workloads that have PodDisruptionBudgets.
5. Set each add-on `version` to a build `describe-addon-versions` lists for the new Kubernetes version. Apply.

Put each of those edits in its own pull request. Apply that pull request and confirm health before opening the next one. Applying all three edits together upgrades the control plane, the nodes, and the add-ons in one run, which is the blast radius this layout avoids.

`allow_kubernetes_downgrade` turns off the guards. EKS still refuses a control plane downgrade. Leave the variable false.

`upgrade_support_type` defaults to `STANDARD`. `EXTENDED` keeps a minor version past standard support and costs more.

## Managed node groups

A managed node group is an Auto Scaling group EKS owns. EKS picks the AMI for `ami_type`, rolls nodes when `kubernetes_version` changes, and cordons and drains for you. Use this for the system and application pools.

A self-managed group is an Auto Scaling group you own, usually backed by a launch template you update yourself. Use it when you need a custom AMI pipeline or bootstrap this module does not cover. This module does not create self-managed groups. Pass `launch_template` on a managed group when you need extra node configuration (extra volumes, user data, a custom security group). A launch template replaces `disk_size`, `instance_types`, and `ami_type`. If that template uses a custom AMI, do not also expect EKS to roll the Kubernetes version; follow the AWS launch template rules for custom AMIs.

`max_unavailable` is the number of nodes EKS may replace at once. `max_unavailable_percentage` is the same limit as a percentage. Set one. The default is one node at a time.

## Managed add-ons

`vpc-cni`, `kube-proxy`, `coredns`, and `aws-ebs-csi-driver` are EKS add-ons, not Helm releases. The cluster is created with `bootstrap_self_managed_addons = false`, so these four resources are the only install of those components. Changing that flag recreates the cluster.

`vpc-cni` and `kube-proxy` are installed before node groups, because nodes cannot become Ready without them. CoreDNS and the EBS CSI driver are installed after the node groups, because their pods need a node to schedule on.

vpc-cni and the EBS CSI driver get IAM roles for their service accounts. The trust policy is limited to `kube-system/aws-node` and `kube-system/ebs-csi-controller-sa`. Pass `service_account_role_arn` to use a role you already created. The node role gets `AmazonEKSWorkerNodePolicy` and `AmazonEC2ContainerRegistryReadOnly` only. It does not get the CNI policy.

`resolve_conflicts_on_create` is `NONE` or `OVERWRITE`. `resolve_conflicts_on_update` is `NONE`, `OVERWRITE`, or `PRESERVE`. Both default to `OVERWRITE`. `PRESERVE` keeps field changes made outside Terraform and can block an add-on version change.

## Inputs

| Name | Description | Default |
| --- | --- | --- |
| `cluster_name` | Cluster name. At most 45 characters. | required |
| `cluster_version` | Control plane minor version, such as `1.33`. | required |
| `vpc_id` | VPC that owns the subnets. | required |
| `subnet_ids` | Private subnet IDs in at least two AZs. | required |
| `endpoint_private_access` | Private API endpoint. | `true` |
| `endpoint_public_access` | Public API endpoint. | `false` |
| `endpoint_public_access_cidrs` | CIDRs for the public endpoint. Required when public access is on. | `[]` |
| `additional_security_group_ids` | Extra security groups on the control plane ENIs. | `[]` |
| `service_ipv4_cidr` | Kubernetes service CIDR. Changing it recreates the cluster. | `null` |
| `authentication_mode` | `API_AND_CONFIG_MAP`, `API`, or `CONFIG_MAP`. | `API_AND_CONFIG_MAP` |
| `bootstrap_cluster_creator_admin_permissions` | Grant the creating principal admin. Create-time only. | `true` |
| `enabled_cluster_log_types` | Control plane logs. Empty disables them. | `api`, `audit`, `authenticator` |
| `cluster_log_retention_in_days` | Log group retention. | `30` |
| `deletion_protection` | Refuse to delete the cluster until this is false. | `false` |
| `force_update_version` | Override control plane upgrade checks. | `false` |
| `allow_kubernetes_downgrade` | Skip the version guards. | `false` |
| `upgrade_support_type` | `STANDARD` or `EXTENDED`. | `STANDARD` |
| `kms_key_arn` | Existing secrets key. Null creates one with rotation. | `null` |
| `kms_key_deletion_window_in_days` | Window for the created key. | `7` |
| `node_groups` | Map of managed node groups. `kubernetes_version` is required on each. | required |
| `addons` | Optional overrides for the four add-ons. `version` is required on each. | `{}` |
| `tags` | Tags for created resources. | `{}` |

## Outputs

| Name | Description |
| --- | --- |
| `cluster_name` | Cluster name. |
| `cluster_arn` | Cluster ARN. |
| `cluster_endpoint` | API server endpoint. |
| `cluster_certificate_authority_data` | Base64 CA data. Sensitive. |
| `cluster_security_group_id` | Cluster security group created by EKS. |
| `cluster_oidc_issuer_url` | OIDC issuer URL. |
| `oidc_provider_arn` | IAM OIDC provider ARN. |
| `cluster_iam_role_arn` | Control plane IAM role. |
| `node_iam_role_arn` | Node IAM role. |
| `kms_key_arn` | Secrets encryption key. |
| `node_groups` | Name and ARN of each node group. |
| `addons` | Name and version of each add-on. |

## Troubleshooting

**A node group update stays in `Updating` or pods are not evicted.** A PodDisruptionBudget can block the drain when `minAvailable` cannot be met. Scale the workload up, relax the budget for the window, or drain that workload yourself. `force_update_version = true` on the node group tells EKS to continue despite the budget. Use it only when losing those pods is acceptable.

**New nodes stay `NotReady`.** vpc-cni is not healthy, the nodes have no route to the API, or the subnets have no free IPs. `kubectl -n kube-system get pods -l k8s-app=aws-node` and the node group health in the EKS console are the two places to look.

**An add-on update fails with a conflict.** A field was changed outside Terraform. `resolve_conflicts_on_update = "OVERWRITE"` makes the add-on version win. `PRESERVE` keeps the outside edit and will keep failing until that edit is removed or the setting is moved into `configuration_values`.

**An add-on version is rejected.** The build is not published for this Kubernetes version or this region. Run `describe-addon-versions` for the control plane version and pin one of those builds. Add-on builds are not portable across minors.

**`terraform plan` wants to replace the cluster.** `bootstrap_self_managed_addons`, `service_ipv4_cidr`, and the secrets encryption key are create-time settings. Plan the change before applying. Encryption cannot be turned off later.
