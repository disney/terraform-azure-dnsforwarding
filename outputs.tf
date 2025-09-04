# Outputs for DNS Forwarding Solution

# DNS Service Outputs
output "load_balancer_ip" {
  description = "The IP address of the DNS load balancer"
  value       = var.load_balancer_static_ip
}

output "dns_forwarder_fqdn" {
  description = "FQDN of the DNS forwarders"
  value       = azurerm_lb.dns_forwarding.frontend_ip_configuration[0].private_ip_address
}

output "resource_group_name" {
  description = "Name of the resource group containing DNS forwarding resources"
  value       = azurerm_resource_group.dns_forwarding.name
}

output "vmss_name" {
  description = "Name of the Virtual Machine Scale Set"
  value       = azurerm_linux_virtual_machine_scale_set.dns_forwarding.name
}

output "vmss_id" {
  description = "ID of the Virtual Machine Scale Set"
  value       = azurerm_linux_virtual_machine_scale_set.dns_forwarding.id
}

output "load_balancer_id" {
  description = "ID of the load balancer"
  value       = azurerm_lb.dns_forwarding.id
}

# Monitoring Outputs
output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace for monitoring"
  value       = var.enable_monitoring ? azurerm_log_analytics_workspace.dns_forwarding[0].id : null
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = var.enable_monitoring ? azurerm_log_analytics_workspace.dns_forwarding[0].name : null
}

output "application_insights_id" {
  description = "ID of the Application Insights instance"
  value       = var.enable_monitoring ? azurerm_application_insights.dns_forwarding[0].id : null
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights"
  value       = var.enable_monitoring ? azurerm_application_insights.dns_forwarding[0].instrumentation_key : null
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights"
  value       = var.enable_monitoring ? azurerm_application_insights.dns_forwarding[0].connection_string : null
  sensitive   = true
}

output "action_group_id" {
  description = "ID of the monitoring action group"
  value       = var.enable_monitoring && length(var.alert_email_addresses) > 0 ? azurerm_monitor_action_group.dns_forwarding[0].id : null
}

output "monitoring_alerts" {
  description = "List of configured monitoring alerts"
  value = var.enable_monitoring && length(var.alert_email_addresses) > 0 ? {
    dns_query_failure   = azurerm_monitor_metric_alert.dns_query_failure[0].name
    vmss_unhealthy      = azurerm_monitor_metric_alert.vmss_unhealthy_instances[0].name
    lb_health_probe     = azurerm_monitor_metric_alert.lb_health_probe[0].name
    vmss_instance_count = azurerm_monitor_metric_alert.vmss_instance_count[0].name
  } : {}
}

# Network Security Outputs
output "network_security_group_id" {
  description = "ID of the network security group"
  value       = azurerm_network_security_group.dns_forwarding.id
}

output "application_security_group_id" {
  description = "ID of the application security group"
  value       = azurerm_application_security_group.dns_forwarding.id
}

# NAT Gateway Outputs (conditional)
output "nat_gateway_id" {
  description = "ID of the NAT gateway (if created)"
  value       = var.subnet_has_nat_gateway ? null : azurerm_nat_gateway.dns_forwarding[0].id
}

output "nat_gateway_public_ip" {
  description = "Public IP of the NAT gateway (if created)"
  value       = var.subnet_has_nat_gateway ? null : azurerm_public_ip.dns_forwarding[0].ip_address
}

# Monitoring Dashboard URL
output "azure_portal_monitoring_url" {
  description = "URL to Azure Portal monitoring dashboard"
  value       = var.enable_monitoring ? "https://portal.azure.com/#@/resource${azurerm_log_analytics_workspace.dns_forwarding[0].id}/overview" : null
}

# DNS Configuration Summary
output "dns_configuration_summary" {
  description = "Summary of DNS forwarding configuration"
  value = {
    dns_zones                = var.dns_zones
    load_balancer_ip         = var.load_balancer_static_ip
    vmss_instance_count      = var.quantity_of_instances
    vm_sku                   = var.vm_sku
    monitoring_enabled       = var.enable_monitoring
    alert_email_count        = length(var.alert_email_addresses)
    dns_failure_threshold    = "${var.dns_failure_threshold_percent}%"
    vmss_unhealthy_threshold = "${var.vmss_unhealthy_threshold_percent}%"
  }
}
