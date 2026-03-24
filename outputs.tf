output "app_url" {
  description = "Application URL"
  value       = "https://${local.app_name}"
}

output "alb_dns_name" {
  description = "ALB DNS name"
  value       = module.alb.dns_name
}
