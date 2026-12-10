# AWS network

VPC, subnets, one NAT gateway, and a free S3 gateway endpoint for a lab EKS cluster. Destroying the stack that calls this module deletes the NAT gateway and its public IPv4 address, which is what stops the hourly charge.

The VPC, subnets, route tables, and internet gateway do not have an hourly fee. A NAT gateway does, from the moment apply finishes, whether or not any instance is using it.

## What bills

| Resource | us-west-2 list price | When it starts |
| --- | --- | --- |
| NAT gateway | $0.045 per hour, partial hours billed as a full hour | Apply |
| Public IPv4 on that NAT | $0.005 per hour | Apply |
| NAT data processing | $0.045 per GB | Traffic through the NAT |
| S3 gateway endpoint | $0 | — |
| VPC, subnets, internet gateway | $0 | — |

`single_nat_gateway` defaults to true, so a two-AZ network has one NAT. Setting it false creates one NAT per AZ and multiplies the hourly charge. A NAT in one zone still serves the other zone's subnets. Cross-zone traffic to that NAT is a separate data charge, which is the trade for keeping a single gateway in a lab.

## Load balancers

This module does not create a load balancer. An idle ALB or NLB would bill about $0.02–$0.03 per hour from the moment the network exists, before any ingress is installed.

Public subnets are tagged `kubernetes.io/role/elb=1` and private subnets `kubernetes.io/role/internal-elb=1`. When an ingress controller later creates a load balancer, it lands in these subnets. That load balancer is owned by the Kubernetes Service, not by this state. It keeps billing after the cluster is gone if the Service is deleted without its finalizer running. Before destroying the cluster, delete the Ingress or Service and confirm the load balancer is gone.

## Subnet carve

From `10.10.0.0/16` with `az_count` 2, in the first two availability zones:

| Subnet | CIDR |
| --- | --- |
| public, zone 0 | 10.10.0.0/24 |
| public, zone 1 | 10.10.1.0/24 |
| private, zone 0 | 10.10.16.0/20 |
| private, zone 1 | 10.10.32.0/20 |

Pass `private_subnet_ids` to the EKS module as `subnet_ids`. Nodes stay in the private subnets and pull images through the NAT. Neither public nor private subnets assign a public IPv4 to instances.

## Usage

```hcl
module "network" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/network/aws?ref=v0.1.0"

  name = "aws-usw2-lab"
  cidr = "10.10.0.0/16"
}
```

A working root module is in `examples/complete`. The live stack is `infra/live/networks/aws-usw2-lab`.

## Teardown

Destroy the cluster first. EKS network interfaces hold the subnets, and a failed network destroy leaves the NAT billing. Then:

```bash
terraform destroy
```

Run that in `infra/live/networks/aws-usw2-lab`. The VPC and the NAT gateway go away together. Check the EC2 console for a leftover NAT gateway, Elastic IP, or load balancer if destroy was interrupted.

## Inputs

| Name | Description | Default |
| --- | --- | --- |
| `name` | Name tag prefix. | required |
| `cidr` | VPC CIDR, /20 or larger. | required |
| `az_count` | Availability zones. EKS needs two. | `2` |
| `public_subnet_cidrs` | Public CIDRs, one per AZ. | carved from `cidr` |
| `private_subnet_cidrs` | Private CIDRs, one per AZ. | carved from `cidr` |
| `single_nat_gateway` | One shared NAT gateway. | `true` |
| `enable_s3_endpoint` | Free S3 gateway endpoint. | `true` |
| `tags` | Extra tags. | `{}` |

## Outputs

| Name | Description |
| --- | --- |
| `vpc_id` | VPC ID for the EKS module. |
| `vpc_cidr` | VPC CIDR. |
| `private_subnet_ids` | Private subnet IDs for the EKS module. |
| `public_subnet_ids` | Public subnet IDs. No load balancer is created. |
| `nat_gateway_ids` | NAT gateways deleted on destroy. |
| `availability_zones` | Zones used for the subnets. |
