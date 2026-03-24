variable "region" {
  description = "AWS region"
  type        = string
  default     = "eu-central-1"
}

variable "assume_role_arn" {
  description = "IAM role ARN to assume for AWS provider (optional)"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "inspector"
}

# using exising hosted zone + ACM wildcard cert for this domain
variable "domain_name" {
  description = "Route53 domain"
  type        = string
  default     = "trussardiops.click"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "app_port" {
  description = "Port the app listens on (inside EC2, ALB target port)"
  type        = number
  default     = 8080
}

variable "allowed_ips" {
  description = "List of CIDR blocks allowed to access ALB"
  type        = list(string)
  default     = ["188.255.144.4/32", "35.157.26.135/32", "63.176.8.218/32"] # secureweb.com IP's
}

variable "db_port" {
  description = "MySQ port"
  type        = number
  default     = 3306
}

variable "allowed_egress_cidrs" {
  description = "CIDR blocks allowed for outbound traffic from EC2 instances"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}
