# ============ Public ALB -> web tier ============
resource "aws_lb" "web" {
  name                       = "${local.name}-web"
  load_balancer_type         = "application"
  internal                   = false
  security_groups            = [aws_security_group.web_alb.id]
  subnets                    = aws_subnet.public[*].id
  enable_deletion_protection = var.enable_deletion_protection
}

resource "aws_lb_target_group" "web" {
  name                 = "${local.name}-web-tg"
  port                 = var.web_port
  protocol             = "HTTP"
  vpc_id               = aws_vpc.this.id
  target_type          = "instance"
  deregistration_delay = var.deregistration_delay

  health_check {
    path                = "/health"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_listener" "web" {
  load_balancer_arn = aws_lb.web.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}

resource "aws_lb_target_group_attachment" "web" {
  for_each         = local.sets
  target_group_arn = aws_lb_target_group.web.arn
  target_id        = aws_instance.web[each.key].id
  port             = var.web_port
}

# ============ Internal ALB -> app tier ============
resource "aws_lb" "app" {
  name                       = "${local.name}-app"
  load_balancer_type         = "application"
  internal                   = true
  security_groups            = [aws_security_group.app_alb.id]
  subnets                    = aws_subnet.private[*].id
  enable_deletion_protection = var.enable_deletion_protection
}

resource "aws_lb_target_group" "app" {
  name                 = "${local.name}-app-tg"
  port                 = var.app_port
  protocol             = "HTTP"
  vpc_id               = aws_vpc.this.id
  target_type          = "instance"
  deregistration_delay = var.deregistration_delay

  health_check {
    path                = "/health"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_listener" "app" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

resource "aws_lb_target_group_attachment" "app" {
  for_each         = local.sets
  target_group_arn = aws_lb_target_group.app.arn
  target_id        = aws_instance.app[each.key].id
  port             = var.app_port
}
