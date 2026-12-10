# GCP network

A custom VPC, one regional subnet with secondary ranges for GKE pods and services, and Cloud NAT. Destroying the stack that calls this module deletes Cloud NAT and releases the external IP it allocated.

The VPC and subnet do not have an hourly fee. Cloud NAT bills while nodes without public IPs are using it, and for the external IP the gateway holds.

## What bills

| Resource | List price | When it starts |
| --- | --- | --- |
| Cloud NAT gateway | $0.0014 per hour for each VM using it | Nodes exist and have no external IP |
| External IP used by Cloud NAT | $0.005 per hour | The gateway allocates an address |
| Data processed by Cloud NAT | $0.045 per GiB, each direction | Traffic through the NAT |
| VPC and subnet | $0 | — |

Two lab nodes are about $0.003 per hour for the gateway, plus $0.005 per hour for one external IP. There is no flat gateway fee while the subnet is empty. Destroying the module still matters: it releases that IP and removes the gateway so a later session does not inherit it.

`enable_cloud_nat` defaults to true. Private GKE nodes cannot pull images without it. This module does not reserve a static external address, so destroy does not leave an unused address behind.

## Load balancers

This module does not create a load balancer. A forwarding rule bills by the hour from the moment it exists, before any ingress is installed.

GKE creates the ingress load balancer from a Kubernetes Service or Ingress. That load balancer is not in this state. Delete the Service or Ingress and confirm the forwarding rule is gone before destroying the cluster. Destroy the network after the cluster, because the cluster holds the subnet.

## Address plan

From `10.20.0.0/16`:

| Range | CIDR | Use |
| --- | --- | --- |
| Subnet | 10.20.0.0/20 | Nodes |
| `gcp-usc1-lab-pods` | 10.20.16.0/20 | Pods. About 16 nodes at 110 pods per node. |
| `gcp-usc1-lab-services` | 10.20.32.0/24 | ClusterIP services |

Pass `network_name`, `subnet_name`, `pod_range_name`, and `service_range_name` to the GKE module. The subnet has Private Google Access, so nodes reach Google APIs without public IPs. Use a zonal GKE cluster so the control plane stays inside the free tier.

## Usage

```hcl
module "network" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/network/gcp?ref=v0.1.0"

  name   = "gcp-usc1-lab"
  region = "us-central1"
  cidr   = "10.20.0.0/16"
}
```

A working root module is in `examples/complete`. The live stack is `infra/live/networks/gcp-usc1-lab`.

## Teardown

Destroy the GKE cluster first, then:

```bash
terraform destroy
```

Run that in `infra/live/networks/gcp-usc1-lab`. Confirm Cloud NAT and any ingress forwarding rule are gone if destroy was interrupted.

## Inputs

| Name | Description | Default |
| --- | --- | --- |
| `name` | VPC and subnet name. | required |
| `region` | Subnet, router, and NAT region. | required |
| `cidr` | Supernet, /16 or larger. | required |
| `node_cidr` | Node subnet CIDR. | first /20 of `cidr` |
| `pod_cidr` | Pod secondary range. | second /20 of `cidr` |
| `service_cidr` | Service secondary range. | /24 after the pod range |
| `enable_cloud_nat` | Cloud NAT for private nodes. | `true` |

## Outputs

| Name | Description |
| --- | --- |
| `network_name` | VPC name for the GKE module. |
| `network_id` | VPC ID. |
| `subnet_name` | Subnet name for the GKE module. |
| `subnet_id` | Subnet ID. |
| `region` | Subnet region. |
| `pod_range_name` | Secondary range name for pods. |
| `pod_cidr` | Pod range CIDR. |
| `service_range_name` | Secondary range name for services. |
| `service_cidr` | Service range CIDR. |
| `nat_name` | Cloud NAT name, or null when NAT is disabled. |
