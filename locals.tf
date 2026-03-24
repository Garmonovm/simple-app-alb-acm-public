locals {
  name_prefix = "${var.project_name}-${var.environment}"
  app_name    = "app-lab.${var.domain_name}" # ALB DNS Name
}
