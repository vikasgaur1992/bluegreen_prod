vpc_cidr                   = "10.20.0.0/16"
public_subnet_cidrs        = ["10.20.0.0/24", "10.20.1.0/24"]
private_subnet_cidrs       = ["10.20.10.0/24", "10.20.11.0/24"]
web_instance_type          = "t3.small"
app_instance_type          = "t3.small"
allowed_ingress_cidrs      = ["0.0.0.0/0"]
enable_deletion_protection = false
