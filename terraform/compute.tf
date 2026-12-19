data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# ---------------- Web tier: web1 (AZ a) + web2 (AZ b) ----------------
resource "aws_instance" "web" {
  for_each = local.sets

  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.web_instance_type
  subnet_id              = aws_subnet.private[each.value].id
  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile   = aws_iam_instance_profile.instance.name

  user_data = templatefile("${path.module}/user_data/web.sh.tpl", {
    web_port    = var.web_port
    app_alb_dns = aws_lb.app.dns_name
    set_name    = each.key
  })

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  root_block_device {
    volume_size = var.root_volume_size
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "${local.name}-${each.key}-web"
    Set  = each.key
    Tier = "web"
  }

  # A newer "latest" AMI must NOT replace servers that patching keeps current
  lifecycle {
    ignore_changes = [ami]
  }

  depends_on = [aws_nat_gateway.this, aws_route_table_association.private]
}

# ---------------- App tier: app1 (AZ a) + app2 (AZ b) ----------------
resource "aws_instance" "app" {
  for_each = local.sets

  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.app_instance_type
  subnet_id              = aws_subnet.private[each.value].id
  vpc_security_group_ids = [aws_security_group.app.id]
  iam_instance_profile   = aws_iam_instance_profile.instance.name

  user_data = templatefile("${path.module}/user_data/app.sh.tpl", {
    app_port = var.app_port
    set_name = each.key
  })

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_size = var.root_volume_size
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "${local.name}-${each.key}-app"
    Set  = each.key
    Tier = "app"
  }

  lifecycle {
    ignore_changes = [ami]
  }

  depends_on = [aws_nat_gateway.this, aws_route_table_association.private]
}
