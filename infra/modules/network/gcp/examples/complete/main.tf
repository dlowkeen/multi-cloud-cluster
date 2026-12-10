module "network" {
  source = "../.."

  name   = var.name
  region = var.region
  cidr   = var.cidr
}
