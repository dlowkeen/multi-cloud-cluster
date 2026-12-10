data "aws_region" "current" {}

data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "zone-type"
    values = ["availability-zone"]
  }
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)

  public_subnet_cidrs = var.public_subnet_cidrs != null ? var.public_subnet_cidrs : [
    for i in range(var.az_count) : cidrsubnet(var.cidr, 8, i)
  ]

  private_subnet_cidrs = var.private_subnet_cidrs != null ? var.private_subnet_cidrs : [
    for i in range(var.az_count) : cidrsubnet(var.cidr, 4, i + 1)
  ]

  subnet_cidrs = concat(local.public_subnet_cidrs, local.private_subnet_cidrs)
  prefix_lengths = {
    for cidr in concat(local.subnet_cidrs, [var.cidr]) : cidr => tonumber(split("/", cidr)[1])
  }

  # One NAT in the first AZ, or one per AZ. Both private route tables point at
  # the single NAT when single_nat_gateway is true.
  nat_azs = var.single_nat_gateway ? toset([local.azs[0]]) : toset(local.azs)

  # A CIDR sits inside another when its prefix is at least as long and its
  # network address belongs to the containing network.
  subnet_cidrs_fit = (
    length(local.public_subnet_cidrs) == var.az_count &&
    length(local.private_subnet_cidrs) == var.az_count &&
    alltrue([
      for cidr in local.subnet_cidrs :
      local.prefix_lengths[cidr] >= local.prefix_lengths[var.cidr] &&
      cidrhost("${cidrhost(cidr, 0)}/${local.prefix_lengths[var.cidr]}", 0) == cidrhost(var.cidr, 0)
    ]) &&
    alltrue(flatten([
      for i, left in local.subnet_cidrs : [
        for j, right in local.subnet_cidrs :
        i == j || !(
          local.prefix_lengths[right] >= local.prefix_lengths[left] &&
          cidrhost("${cidrhost(right, 0)}/${local.prefix_lengths[left]}", 0) == cidrhost(left, 0)
        )
      ]
    ]))
  )
}

resource "aws_vpc" "this" {
  cidr_block           = var.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.tags, {
    Name = var.name
  })

  lifecycle {
    precondition {
      condition     = local.subnet_cidrs_fit
      error_message = "Each AZ needs one public and one private subnet CIDR inside cidr, and those CIDRs must not overlap."
    }
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, {
    Name = "${var.name}-igw"
  })
}

resource "aws_subnet" "public" {
  for_each = { for index, az in local.azs : az => index }

  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.key
  cidr_block              = local.public_subnet_cidrs[each.value]
  map_public_ip_on_launch = false

  tags = merge(var.tags, {
    Name                     = "${var.name}-public-${each.key}"
    "kubernetes.io/role/elb" = "1"
  })
}

resource "aws_subnet" "private" {
  for_each = { for index, az in local.azs : az => index }

  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.key
  cidr_block              = local.private_subnet_cidrs[each.value]
  map_public_ip_on_launch = false

  tags = merge(var.tags, {
    Name                              = "${var.name}-private-${each.key}"
    "kubernetes.io/role/internal-elb" = "1"
  })
}

resource "aws_eip" "nat" {
  for_each = local.nat_azs

  domain = "vpc"

  tags = merge(var.tags, {
    Name = "${var.name}-nat-${each.key}"
  })

  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  for_each = local.nat_azs

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.public[each.key].id

  tags = merge(var.tags, {
    Name = "${var.name}-nat-${each.key}"
  })

  depends_on = [aws_internet_gateway.this]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, {
    Name = "${var.name}-public"
  })
}

resource "aws_route" "public_default" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  for_each = local.nat_azs

  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, {
    Name = "${var.name}-private-${each.key}"
  })
}

resource "aws_route" "private_default" {
  for_each = local.nat_azs

  route_table_id         = aws_route_table.private[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[each.key].id
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[var.single_nat_gateway ? local.azs[0] : each.key].id
}

resource "aws_vpc_endpoint" "s3" {
  count = var.enable_s3_endpoint ? 1 : 0

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids = concat(
    [aws_route_table.public.id],
    [for route_table in aws_route_table.private : route_table.id],
  )

  tags = merge(var.tags, {
    Name = "${var.name}-s3"
  })
}
