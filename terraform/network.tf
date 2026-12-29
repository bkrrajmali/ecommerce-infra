# Public subnets hold the NAT gateway and the load balancer.
# Private subnets hold the EKS nodes and the database.

data "aws_availability_zones" "available" {
  state            = "available"
  exclude_zone_ids = ["use1-az3"] # EKS can't use this zone
}

locals {
  cluster_name = "${var.name}-eks"
  azs          = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/vpc?ref=v1.3.0"

  vpc_name = "${var.name}-vpc"
  vpc_cidr = "10.90.0.0/16"
}

module "internet_gateway" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/internet-gateway?ref=v1.3.0"

  name   = "${var.name}-igw"
  vpc_id = module.vpc.vpc_id
}

module "public_subnets" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/subnet?ref=v1.3.0"

  name        = "${var.name}-public"
  vpc_id      = module.vpc.vpc_id
  cidr_blocks = ["10.90.0.0/24", "10.90.1.0/24"]
  azs         = local.azs

  # Tells EKS where to put the load balancer
  subnet_tags = {
    "kubernetes.io/role/elb"                      = "1"
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
  }
}

module "private_subnets" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/subnet?ref=v1.3.0"

  name        = "${var.name}-private"
  vpc_id      = module.vpc.vpc_id
  cidr_blocks = ["10.90.16.0/20", "10.90.32.0/20"]
  azs         = local.azs
}

module "nat_eip" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/elastic-ip?ref=v1.3.0"

  name = "${var.name}-nat"
}

module "nat_gateway" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/nat-gateway?ref=v1.3.0"

  name          = "${var.name}-nat"
  allocation_id = module.nat_eip.allocation_id
  subnet_id     = module.public_subnets.subnet_ids[0]

  depends_on = [module.internet_gateway]
}

module "public_route_table" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/route-table?ref=v1.3.0"

  name       = "${var.name}-public"
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.public_subnets.subnet_ids
  routes     = [{ cidr_block = "0.0.0.0/0", gateway_id = module.internet_gateway.internet_gateway_id }]
}

module "private_route_table" {
  source = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/route-table?ref=v1.3.0"

  name       = "${var.name}-private"
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.private_subnets.subnet_ids
  routes     = [{ cidr_block = "0.0.0.0/0", nat_gateway_id = module.nat_gateway.nat_gateway_id }]
}
