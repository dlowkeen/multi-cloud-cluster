module "network" {
  source = "../.."

  name = var.name
  cidr = var.cidr
  tags = var.tags
}
