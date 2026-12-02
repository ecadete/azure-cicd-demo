module "resource_group" {
  source = "./modules/resource-group"

  name     = "${var.prefix}-rg"
  location = var.location
  tags     = var.tags
}
