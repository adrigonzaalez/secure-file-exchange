# guardrails.tf
#
# Vive en SU PROPIO state, separado del proyecto (infra/), para que sobreviva
# aunque destruyas el proyecto. Avisa por email cuando el gasto de la
# suscripción se acerca a 1 €. No corta nada: solo avisa.

variable "location" {
  default = "swedencentral"
}

variable "alert_email" {
  description = "Email donde llegan los avisos de presupuesto"
  type        = string
}

data "azurerm_subscription" "current" {}

resource "azurerm_resource_group" "guardrails" {
  name     = "rg-guardrails"
  location = var.location
}

# ---------------------------------------------------------------------------
# Grupo de acción: solo email
# ---------------------------------------------------------------------------
resource "azurerm_monitor_action_group" "cost_guard" {
  name                = "ag-cost-guard"
  resource_group_name = azurerm_resource_group.guardrails.name
  short_name          = "costguard"

  email_receiver {
    name          = "owner-email"
    email_address = var.alert_email
  }
}

# ---------------------------------------------------------------------------
# Presupuesto a nivel de SUSCRIPCIÓN (vigila todo, no solo un resource group)
# ---------------------------------------------------------------------------
resource "azurerm_consumption_budget_subscription" "guard" {
  name            = "budget-1eur"
  subscription_id = data.azurerm_subscription.current.id

  amount     = 1
  time_grain = "Monthly"

  time_period {
    start_date = formatdate("YYYY-MM-01'T'00:00:00Z", timestamp())
  }

  # Aviso temprano al 50 %
  notification {
    enabled        = true
    threshold      = 50
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_groups = [azurerm_monitor_action_group.cost_guard.id]
  }

  # Aviso al llegar al 100 % (1 €)
  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_groups = [azurerm_monitor_action_group.cost_guard.id]
  }
}
