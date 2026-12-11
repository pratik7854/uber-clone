#############################################################################
# VPC Module - Cost Optimized (No NAT Gateway)
#############################################################################

# VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-vpc"
    }
  )
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-igw"
    }
  )
}

# Public Subnets (for ALB and ECS with public IPs)
resource "aws_subnet" "public" {
  count                   = length(var.public_subnet_cidrs)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true # ECS tasks get public IPs for MongoDB Atlas

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-public-subnet-${count.index + 1}"
      Type = "Public"
    }
  )
}

# Route Table for Public Subnets
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-public-rt"
    }
  )
}

# Route Table Associations
resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# VPC Flow Logs (optional, commented out for cost)
# resource "aws_flow_log" "main" {
#   vpc_id                   = aws_vpc.main.id
#   traffic_type             = "ALL"
#   log_destination_type     = "cloud-watch-logs"
#   log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
#   iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
#
#   tags = merge(
#     var.common_tags,
#     {
#       Name = "${var.project_name}-vpc-flow-logs"
#     }
#   )
# }
