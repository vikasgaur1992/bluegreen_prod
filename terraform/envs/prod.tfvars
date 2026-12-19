vpc_cidr                   = "10.30.0.0/16"
public_subnet_cidrs        = ["10.30.0.0/24", "10.30.1.0/24"]
private_subnet_cidrs       = ["10.30.10.0/24", "10.30.11.0/24"]
web_instance_type          = "t3.medium"
app_instance_type          = "t3.medium"
allowed_ingress_cidrs      = ["0.0.0.0/0"] # tighten this
enable_deletion_protection = true
