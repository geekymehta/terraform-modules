variable "service_name_prefix" {
  description = "Prefix for the service name"
  type        = string
}

variable "enable_alert_manager" {
  description = "Enable Alert Manager for the Prometheus workspace"
  type        = bool
  default     = false
}

variable "alert_manager_definition" {
  description = "Alert Manager configuration definition in YAML format"
  type        = string
  default     = ""
}

variable "rule_group_namespaces" {
  description = "Map of rule group namespaces (name => rule definition in YAML)"
  type        = map(string)
  default     = {}
}

