variable "prefix" {
  description = "Prefix used when naming resources"
  type        = string
  default     = "cicd-demo"
}

variable "location" {
  description = "Azure region for the resources"
  type        = string
  default     = "eastus"
}

variable "tags" {
  description = "Tags applied to every resource"
  type        = map(string)
  default = {
    environment = "demo"
    managed_by  = "terraform"
    project     = "azure-cicd-demo"
  }
}


