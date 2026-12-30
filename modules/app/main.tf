# =============================================================================
# LESSON 4: a network with public and private parts
#
#   Browser
#     | internet gateway
#   Load balancer   public subnet    accepts everyone, port 80
#     |
#   App (Fargate)   public subnet    accepts only the load balancer, port 8000
#     |
#   Database (RDS)  private subnet   accepts only the app, port 5432
#
# (The load balancer, app and database themselves arrive in lesson 5.)
#
# To reach something, traffic needs BOTH:
#   1. a path        route table      "is there a corridor to the room?"
#   2. permission    security group   "is the caller on the guest list?"
# The internet can't reach the database because both answers are no.
#
# Files:  main.tf = network   security.tf = firewall rules   variables.tf = inputs
# Run:    terraform plan -var="env=dev"
# Cost:   everything in this folder is free.
# =============================================================================

terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# VPC: your own private network. 10.0.0.0/16 = every address starting "10.0.".
resource "aws_vpc" "demo_vpc" {
  cidr_block = "10.0.0.0/16"

  tags = { Name = "${local.prefix}-vpc" } # "Name" is what the console displays
}

# INTERNET GATEWAY: the VPC's door to the internet. A door alone does nothing:
# a subnet also needs a route that leads to it.
#
# Using aws_vpc.demo_vpc.id also tells Terraform to create the VPC first.
resource "aws_internet_gateway" "demo_internet_gateway" {
  vpc_id = aws_vpc.demo_vpc.id

  tags = { Name = "${local.prefix}-igw" }
}

# SUBNETS: slices of the VPC, each in one availability zone (AZ).
# Two AZs per kind, because load balancers and RDS need at least two.
# each.key = the AZ, each.value = the IP range.
resource "aws_subnet" "demo_public_subnets" {
  for_each = var.public_subnets

  vpc_id            = aws_vpc.demo_vpc.id
  availability_zone = each.key
  cidr_block        = each.value

  # Gives new EC2 instances a public IP. This does NOT make the subnet public;
  # the route below does.
  map_public_ip_on_launch = true

  tags = { Name = "${local.prefix}-public-${each.key}" }
}

# Nothing here says "private". These subnets are private because they are never
# attached to the public route table. They use the VPC's main route table, whose
# only route is 10.0.0.0/16 -> local: the whole VPC, but not the internet.
#
# They can't reach OUT to the internet either. A NAT gateway would allow that,
# but it charges by the hour.
resource "aws_subnet" "demo_private_subnets" {
  for_each = var.private_subnets

  vpc_id            = aws_vpc.demo_vpc.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = { Name = "${local.prefix}-private-${each.key}" }
}

# ROUTE TABLE: where traffic leaving a subnet goes.
# 0.0.0.0/0 = any address without a more specific route (so: the internet).
# This route is what makes a subnet PUBLIC.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.demo_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.demo_internet_gateway.id
  }

  tags = { Name = "${local.prefix}-public" }
}

# ASSOCIATION: attaches the route table to a subnet, one per public subnet.
# Loops over the real subnets (not var.public_subnets) because it needs their
# IDs. each.value is one whole subnet.
resource "aws_route_table_association" "public" {
  for_each = aws_subnet.demo_public_subnets

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}