# These outputs are read by the Jenkins pipeline for the patch stages.

output "set1_web_id" { value = aws_instance.web["set1"].id }
output "set1_app_id" { value = aws_instance.app["set1"].id }
output "set2_web_id" { value = aws_instance.web["set2"].id }
output "set2_app_id" { value = aws_instance.app["set2"].id }

output "web_tg_arn" { value = aws_lb_target_group.web.arn }
output "app_tg_arn" { value = aws_lb_target_group.app.arn }

output "web_port" { value = var.web_port }
output "app_port" { value = var.app_port }

output "web_alb_dns_name" { value = aws_lb.web.dns_name }
output "app_alb_dns_name" { value = aws_lb.app.dns_name }
