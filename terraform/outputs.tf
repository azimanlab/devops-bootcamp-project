output "web_elastic_ip" {
  description = "Elastic IP address of the web server."
  value       = aws_eip.web.public_ip
}

output "web_url_ip" {
  description = "Web server URL using Elastic IP."
  value       = "http://${aws_eip.web.public_ip}"
}

output "web_url_domain" {
  description = "Web server URL once DNS (A record) is configured."
  value       = "http://web.tukangcloud.my"
}

output "web_instance_id" {
  description = "EC2 instance ID of the web server (10.0.0.5)."
  value       = aws_instance.web.id
}

output "web_ssm_command" {
  description = "SSM Session Manager command for the web server."
  value       = "aws ssm start-session --target ${aws_instance.web.id} --region ${var.aws_region}"
}

output "controller_instance_id" {
  description = "EC2 instance ID of the Ansible controller (10.0.0.135)."
  value       = aws_instance.controller.id
}

output "controller_ssm_command" {
  description = "SSM Session Manager command for the Ansible controller."
  value       = "aws ssm start-session --target ${aws_instance.controller.id} --region ${var.aws_region}"
}

output "monitoring_instance_id" {
  description = "EC2 instance ID of the monitoring server (10.0.0.136)."
  value       = aws_instance.monitoring.id
}

output "monitoring_ssm_command" {
  description = "SSM Session Manager command for the monitoring server."
  value       = "aws ssm start-session --target ${aws_instance.monitoring.id} --region ${var.aws_region}"
}
