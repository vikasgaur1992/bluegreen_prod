# Internet -> public web ALB
resource "aws_security_group" "web_alb" {
  name_prefix = "${local.name}-web-alb-"
  description = "Public web ALB"
  vpc_id      = aws_vpc.this.id

  ingress {
    description = "HTTP from allowed CIDRs"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.allowed_ingress_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle { create_before_destroy = true }
}

# Web ALB -> web instances
resource "aws_security_group" "web" {
  name_prefix = "${local.name}-web-"
  description = "Web instances"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "From web ALB"
    from_port       = var.web_port
    to_port         = var.web_port
    protocol        = "tcp"
    security_groups = [aws_security_group.web_alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle { create_before_destroy = true }
}

# Web instances -> internal app ALB
resource "aws_security_group" "app_alb" {
  name_prefix = "${local.name}-app-alb-"
  description = "Internal app ALB"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "From web tier"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle { create_before_destroy = true }
}

# App ALB -> app instances
resource "aws_security_group" "app" {
  name_prefix = "${local.name}-app-"
  description = "App instances"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "From app ALB"
    from_port       = var.app_port
    to_port         = var.app_port
    protocol        = "tcp"
    security_groups = [aws_security_group.app_alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle { create_before_destroy = true }
}
