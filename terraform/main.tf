module "resource_group" {
  source = "./modules/resource-group"

  name     = "${var.prefix}-rg"
  location = var.location
  tags     = var.tags
}

resource "azurerm_container_app_environment" "demo" {
  name                = "cicd-demo-env"
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

resource "azurerm_container_app" "demo" {
  name                         = "cicd-demo-app"
  container_app_environment_id = azurerm_container_app_environment.demo.id
  resource_group_name          = module.resource_group.name
  revision_mode                = "Single"
  tags                         = var.tags

  template {
    min_replicas = 0
    max_replicas = 1

    container {
      name   = "app"
      image  = "ghcr.io/ecadete/azure-cicd-demo:latest"
      cpu    = 0.25
      memory = "0.5Gi"
    }
  }

  ingress {
    external_enabled = true
    target_port      = 8000

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }
}

output "app_url" {
  value = "https://${azurerm_container_app.demo.ingress[0].fqdn}"
}
