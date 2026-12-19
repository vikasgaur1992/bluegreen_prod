variable "region" {
  type        = string
  description = "AWS region (passed by Jenkins)"
}

variable "project" {
  type    = string
  default = "webapp"
}

variable "environment" {
  type        = string
  description = "dev / prod (passed by Jenkins)"
}

variable "az_suffixes" {
  type        = list(string)
  description = "AZ letters. Index 0 = Set1, index 1 = Set2"
  default     = ["a", "b"]

  validation {
    condition     = length(var.az_suffixes) == 2
    error_message = "Exactly two AZ suffixes are required (Set1 and Set2)."
  }
}

variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.20.0.0/24", "10.20.1.0/24"]
}

variable "private_subnet_cidrs" {
  type    = list(string)
  default = ["10.20.10.0/24", "10.20.11.0/24"]
}

variable "allowed_ingress_cidrs" {
  type        = list(string)
  description = "CIDRs allowed to reach the public web ALB"
  default     = ["0.0.0.0/0"]
}

variable "web_instance_type" {
  type    = string
  default = "t3.small"
}

variable "app_instance_type" {
  type    = string
  default = "t3.small"
}

variable "root_volume_size" {
  type    = number
  default = 20
}

variable "web_port" {
  type    = number
  default = 80
}

variable "app_port" {
  type    = number
  default = 8080
}

variable "deregistration_delay" {
  type        = number
  description = "Connection draining time (seconds) when a target is deregistered"
  default     = 30
}

variable "enable_deletion_protection" {
  type    = bool
  default = false
}
