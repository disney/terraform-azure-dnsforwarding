# Azure Monitor Integration for DNS Forwarding Solution
# This file contains monitoring, alerting, and observability resources

# Log Analytics Workspace for centralized logging
resource "azurerm_log_analytics_workspace" "dns_forwarding" {
  count               = var.enable_monitoring ? 1 : 0
  name                = var.log_analytics_workspace_name
  location            = var.vnet_location
  resource_group_name = azurerm_resource_group.dns_forwarding.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days

  tags = local.tags
}

# Application Insights for application monitoring
resource "azurerm_application_insights" "dns_forwarding" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "ai-${var.vmss_name}"
  location            = var.vnet_location
  resource_group_name = azurerm_resource_group.dns_forwarding.name
  workspace_id        = azurerm_log_analytics_workspace.dns_forwarding[0].id
  application_type    = "other"

  tags = local.tags
}

# Action Group for alert notifications
resource "azurerm_monitor_action_group" "dns_forwarding" {
  count               = var.enable_monitoring && length(var.alert_email_addresses) > 0 ? 1 : 0
  name                = "ag-${var.vmss_name}"
  resource_group_name = azurerm_resource_group.dns_forwarding.name
  short_name          = "dnsalerts"

  dynamic "email_receiver" {
    for_each = var.alert_email_addresses
    content {
      name          = "email-${email_receiver.key}"
      email_address = email_receiver.value
    }
  }

  tags = local.tags
}

# Data Collection Rule for VMSS monitoring
resource "azurerm_monitor_data_collection_rule" "dns_forwarding" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "dcr-${var.vmss_name}"
  resource_group_name = azurerm_resource_group.dns_forwarding.name
  location            = var.vnet_location

  destinations {
    log_analytics {
      workspace_resource_id = azurerm_log_analytics_workspace.dns_forwarding[0].id
      name                  = "destination-log"
    }
  }

  data_flow {
    streams      = ["Microsoft-Syslog", "Microsoft-Perf"]
    destinations = ["destination-log"]
  }

  data_sources {
    syslog {
      facility_names = ["*"]
      log_levels     = ["Debug", "Info", "Notice", "Warning", "Error", "Critical", "Alert", "Emergency"]
      name           = "datasource-syslog"
    }

    performance_counter {
      streams                       = ["Microsoft-Perf"]
      sampling_frequency_in_seconds = 60
      counter_specifiers = [
        "\\Processor Information(_Total)\\% Processor Time",
        "\\Memory\\Available Bytes",
        "\\Network Interface(*)\\Bytes Total/sec",
        "\\Network Interface(*)\\Packets/sec"
      ]
      name = "datasource-perfcounter"
    }
  }

  tags = local.tags
}

# DNS Query Failure Rate Alert
resource "azurerm_monitor_metric_alert" "dns_query_failure" {
  count               = var.enable_monitoring && length(var.alert_email_addresses) > 0 ? 1 : 0
  name                = "alert-dns-query-failure-${var.vmss_name}"
  resource_group_name = azurerm_resource_group.dns_forwarding.name
  scopes              = [azurerm_lb.dns_forwarding.id]
  description         = "Alert when DNS query failure rate exceeds ${var.dns_failure_threshold_percent}%"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Network/loadBalancers"
    metric_name      = "VipAvailability"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = 100 - var.dns_failure_threshold_percent
  }

  action {
    action_group_id = azurerm_monitor_action_group.dns_forwarding[0].id
  }

  tags = local.tags
}

# VMSS Unhealthy Instances Alert
resource "azurerm_monitor_metric_alert" "vmss_unhealthy_instances" {
  count               = var.enable_monitoring && length(var.alert_email_addresses) > 0 ? 1 : 0
  name                = "alert-vmss-unhealthy-${var.vmss_name}"
  resource_group_name = azurerm_resource_group.dns_forwarding.name
  scopes              = [azurerm_linux_virtual_machine_scale_set.dns_forwarding.id]
  description         = "Alert when VMSS unhealthy instances exceed ${var.vmss_unhealthy_threshold_percent}%"
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachineScaleSets"
    metric_name      = "Percentage CPU"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 90

    dimension {
      name     = "VMName"
      operator = "Include"
      values   = ["*"]
    }
  }

  action {
    action_group_id = azurerm_monitor_action_group.dns_forwarding[0].id
  }

  tags = local.tags
}

# Load Balancer Health Probe Alert
resource "azurerm_monitor_metric_alert" "lb_health_probe" {
  count               = var.enable_monitoring && length(var.alert_email_addresses) > 0 ? 1 : 0
  name                = "alert-lb-health-probe-${var.vmss_name}"
  resource_group_name = azurerm_resource_group.dns_forwarding.name
  scopes              = [azurerm_lb.dns_forwarding.id]
  description         = "Alert when Load Balancer health probe fails"
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Network/loadBalancers"
    metric_name      = "DipAvailability"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = var.vmss_unhealthy_threshold_percent
  }

  action {
    action_group_id = azurerm_monitor_action_group.dns_forwarding[0].id
  }

  tags = local.tags
}

# VMSS Instance Count Alert
resource "azurerm_monitor_metric_alert" "vmss_instance_count" {
  count               = var.enable_monitoring && length(var.alert_email_addresses) > 0 ? 1 : 0
  name                = "alert-vmss-instance-count-${var.vmss_name}"
  resource_group_name = azurerm_resource_group.dns_forwarding.name
  scopes              = [azurerm_linux_virtual_machine_scale_set.dns_forwarding.id]
  description         = "Alert when VMSS instance count is below expected"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachineScaleSets"
    metric_name      = "VMCount"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = var.quantity_of_instances
  }

  action {
    action_group_id = azurerm_monitor_action_group.dns_forwarding[0].id
  }

  tags = local.tags
}

# Network Security Group Flow Logs (for network monitoring)
resource "azurerm_network_watcher_flow_log" "dns_forwarding" {
  count                     = var.enable_monitoring ? 1 : 0
  network_watcher_name      = "NetworkWatcher_${var.vnet_location}"
  resource_group_name       = "NetworkWatcherRG"
  name                      = "flowlog-${var.vmss_name}"
  network_security_group_id = azurerm_network_security_group.dns_forwarding.id
  storage_account_id        = azurerm_storage_account.flow_logs[0].id
  enabled                   = true

  retention_policy {
    enabled = true
    days    = 7
  }

  traffic_analytics {
    enabled               = true
    workspace_id          = azurerm_log_analytics_workspace.dns_forwarding[0].workspace_id
    workspace_region      = var.vnet_location
    workspace_resource_id = azurerm_log_analytics_workspace.dns_forwarding[0].id
    interval_in_minutes   = 10
  }

  tags = local.tags
}

# Storage Account for NSG Flow Logs
resource "azurerm_storage_account" "flow_logs" {
  count                    = var.enable_monitoring ? 1 : 0
  name                     = "st${replace(lower(var.vmss_name), "-", "")}flowlogs"
  resource_group_name      = azurerm_resource_group.dns_forwarding.name
  location                 = var.vnet_location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  tags = local.tags
}

# Diagnostic Settings for Load Balancer
resource "azurerm_monitor_diagnostic_setting" "lb_diagnostics" {
  count              = var.enable_monitoring ? 1 : 0
  name               = "diag-${local.lb_name}"
  target_resource_id = azurerm_lb.dns_forwarding.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.dns_forwarding[0].id

  log {
    category = "LoadBalancerAlertEvent"
  }

  log {
    category = "LoadBalancerProbeHealthStatus"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Diagnostic Settings for Network Security Group
resource "azurerm_monitor_diagnostic_setting" "nsg_diagnostics" {
  count              = var.enable_monitoring ? 1 : 0
  name               = "diag-${local.nsg_name}"
  target_resource_id = azurerm_network_security_group.dns_forwarding.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.dns_forwarding[0].id

  log {
    category = "NetworkSecurityGroupEvent"
  }

  log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}
