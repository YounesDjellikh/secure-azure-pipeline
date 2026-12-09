# Serverless container hosting. A consumption environment has no fixed cost;
# container logs go to the Log Analytics workspace from the platform module.
resource "azurerm_container_app_environment" "env" {
  name                       = "cae-${var.name_prefix}"
  location                   = var.location
  resource_group_name        = var.resource_group_name
  log_analytics_workspace_id = var.log_analytics_workspace_id
  tags                       = var.tags

  # Azure adds this profile automatically. Declaring it stops a perpetual diff
  # where every plan tries to remove it.
  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }
}

# The app gets its own identity, so it can pull from the registry without any password.
resource "azurerm_user_assigned_identity" "app" {
  name                = "id-${var.name_prefix}-app"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

# Least privilege: the app can only pull images, not push or delete them.
resource "azurerm_role_assignment" "acr_pull" {
  scope                = var.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

# Role assignments take a short while to reach every Azure service.
# Without this pause the first image pull can fail with "unauthorized".
resource "time_sleep" "wait_for_acr_pull" {
  depends_on      = [azurerm_role_assignment.acr_pull]
  create_duration = "60s"
}

resource "azurerm_container_app" "api" {
  name                         = "ca-${var.name_prefix}"
  container_app_environment_id = azurerm_container_app_environment.env.id
  resource_group_name          = var.resource_group_name
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"
  tags                         = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }

  registry {
    server   = var.acr_login_server
    identity = azurerm_user_assigned_identity.app.id
  }

  ingress {
    external_enabled = true
    target_port      = 8000

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    # Scale to zero when idle: no requests, no compute cost.
    min_replicas = 0
    max_replicas = 1

    container {
      name   = "api"
      image  = var.container_image
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "APP_VERSION"
        value = var.app_version
      }

      env {
        name  = "APP_ENV"
        value = var.app_environment
      }

      # Game-day switch (see app/main.py). Normally false.
      env {
        name  = "FAULT_INJECTION"
        value = tostring(var.fault_injection)
      }

      liveness_probe {
        transport = "HTTP"
        path      = "/health"
        port      = 8000
      }

      readiness_probe {
        transport = "HTTP"
        path      = "/health"
        port      = 8000
      }
    }
  }

  depends_on = [time_sleep.wait_for_acr_pull]
}
