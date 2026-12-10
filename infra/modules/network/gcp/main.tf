locals {
  node_cidr    = var.node_cidr != null ? var.node_cidr : cidrsubnet(var.cidr, 4, 0)
  pod_cidr     = var.pod_cidr != null ? var.pod_cidr : cidrsubnet(var.cidr, 4, 1)
  service_cidr = var.service_cidr != null ? var.service_cidr : cidrsubnet(var.cidr, 8, 32)

  pod_range_name     = "${var.name}-pods"
  service_range_name = "${var.name}-services"

  ranges = [local.node_cidr, local.pod_cidr, local.service_cidr]
  prefix_lengths = {
    for cidr in concat(local.ranges, [var.cidr]) : cidr => tonumber(split("/", cidr)[1])
  }

  # A CIDR sits inside another when its prefix is at least as long and its
  # network address belongs to the containing network.
  ranges_fit = alltrue([
    for cidr in local.ranges :
    local.prefix_lengths[cidr] >= local.prefix_lengths[var.cidr] &&
    cidrhost("${cidrhost(cidr, 0)}/${local.prefix_lengths[var.cidr]}", 0) == cidrhost(var.cidr, 0)
  ])
  ranges_overlap = alltrue(flatten([
    for i, left in local.ranges : [
      for j, right in local.ranges :
      i == j || !(
        local.prefix_lengths[right] >= local.prefix_lengths[left] &&
        cidrhost("${cidrhost(right, 0)}/${local.prefix_lengths[left]}", 0) == cidrhost(left, 0)
      )
    ]
  ]))
}

resource "google_compute_network" "this" {
  name                    = var.name
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"

  lifecycle {
    precondition {
      condition     = local.ranges_fit && local.ranges_overlap
      error_message = "The node, pod, and service CIDRs must sit inside cidr and must not overlap."
    }
  }
}

resource "google_compute_subnetwork" "this" {
  name                     = var.name
  region                   = var.region
  network                  = google_compute_network.this.id
  ip_cidr_range            = local.node_cidr
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = local.pod_range_name
    ip_cidr_range = local.pod_cidr
  }

  secondary_ip_range {
    range_name    = local.service_range_name
    ip_cidr_range = local.service_cidr
  }
}

resource "google_compute_router" "this" {
  count = var.enable_cloud_nat ? 1 : 0

  name    = "${var.name}-router"
  region  = var.region
  network = google_compute_network.this.id
}

resource "google_compute_router_nat" "this" {
  count = var.enable_cloud_nat ? 1 : 0

  name   = "${var.name}-nat"
  router = google_compute_router.this[0].name
  region = var.region

  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  subnetwork {
    name                    = google_compute_subnetwork.this.self_link
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }
}
