#############################################################################
# Main Terraform Configuration - Uber Clone AWS Deployment
# Region: ap-south-1 (Mumbai)
# Cost-Optimized Architecture
#############################################################################

locals {
  common_tags = merge(
    var.common_tags,
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  )
}

#############################################################################
# VPC Module
#############################################################################

module "vpc" {
  source = "./modules/vpc"

  project_name        = var.project_name
  vpc_cidr            = var.vpc_cidr
  availability_zones  = var.availability_zones
  public_subnet_cidrs = var.public_subnet_cidrs
  common_tags         = local.common_tags
}

#############################################################################
# Security Groups Module
#############################################################################

module "security_groups" {
  source = "./modules/security-groups"

  project_name           = var.project_name
  vpc_id                 = module.vpc.vpc_id
  backend_container_port = var.backend_container_port
  common_tags            = local.common_tags
}

#############################################################################
# ECR Repository
#############################################################################

resource "aws_ecr_repository" "backend" {
  name                 = "${var.project_name}-backend"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = local.common_tags
}

resource "aws_ecr_lifecycle_policy" "backend" {
  repository = aws_ecr_repository.backend.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 5 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = {
        type = "expire"
      }
    }]
  })
}

#############################################################################
# AWS Secrets Manager
#############################################################################

resource "aws_secretsmanager_secret" "mongodb" {
  name                    = "${var.project_name}-mongodb-${var.environment}"
  description             = "MongoDB Atlas connection string"
  recovery_window_in_days = 0 # Immediate deletion for dev/testing

  tags = local.common_tags
}

resource "aws_secretsmanager_secret_version" "mongodb" {
  secret_id     = aws_secretsmanager_secret.mongodb.id
  secret_string = var.mongodb_connection_string
}

resource "aws_secretsmanager_secret" "jwt" {
  name                    = "${var.project_name}-jwt-${var.environment}"
  description             = "JWT secret for authentication"
  recovery_window_in_days = 0

  tags = local.common_tags
}

resource "aws_secretsmanager_secret_version" "jwt" {
  secret_id     = aws_secretsmanager_secret.jwt.id
  secret_string = var.jwt_secret
}

resource "aws_secretsmanager_secret" "google_maps" {
  name                    = "${var.project_name}-google-maps-${var.environment}"
  description             = "Google Maps API key"
  recovery_window_in_days = 0

  tags = local.common_tags
}

resource "aws_secretsmanager_secret_version" "google_maps" {
  secret_id     = aws_secretsmanager_secret.google_maps.id
  secret_string = var.google_maps_api_key
}

# Anthropic secret removed - AI support not included in MVP

#############################################################################
# IAM Roles
#############################################################################

# ECS Task Execution Role
resource "aws_iam_role" "ecs_task_execution" {
  name = "${var.project_name}-ecs-task-execution-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Policy for Secrets Manager access
resource "aws_iam_policy" "secrets_access" {
  name        = "${var.project_name}-secrets-access-${var.environment}"
  description = "Allow ECS tasks to access Secrets Manager"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        aws_secretsmanager_secret.mongodb.arn,
        aws_secretsmanager_secret.jwt.arn,
        aws_secretsmanager_secret.google_maps.arn
      ]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "secrets_access" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = aws_iam_policy.secrets_access.arn
}

# ECS Task Role (for application permissions)
resource "aws_iam_role" "ecs_task" {
  name = "${var.project_name}-ecs-task-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })

  tags = local.common_tags
}

#############################################################################
# CloudWatch Log Group
#############################################################################

resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.project_name}-${var.environment}"
  retention_in_days = var.log_retention_days

  tags = local.common_tags
}

#############################################################################
# Frontend Deployment - Netlify
# Backend Tunnel - Cloudflare Quick Tunnel (no ALB needed)
#############################################################################
# Frontend: Netlify provides FREE HTTPS
# Backend: Cloudflare Quick Tunnel provides FREE HTTPS
# No ALB, no custom domain, no ACM certificate needed
# Perfect for temporary interview demonstrations
#############################################################################

resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-cluster-${var.environment}"

  setting {
    name  = "containerInsights"
    value = "disabled" # Disabled for cost optimization
  }

  tags = local.common_tags
}

resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name = aws_ecs_cluster.main.name

  capacity_providers = ["FARGATE", "FARGATE_SPOT"]

  default_capacity_provider_strategy {
    capacity_provider = "FARGATE"
    weight            = 1
    base              = 1
  }
}

#############################################################################
# ECS Task Definition
#############################################################################

resource "aws_ecs_task_definition" "backend" {
  family                   = "${var.project_name}-backend-${var.environment}"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.ecs_task_cpu
  memory                   = var.ecs_task_memory
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn
  task_role_arn            = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([
    # Main backend container
    {
      name      = "backend"
      image     = "${aws_ecr_repository.backend.repository_url}:latest"
      essential = true

      portMappings = [{
        containerPort = var.backend_container_port
        protocol      = "tcp"
        hostPort      = var.backend_container_port
      }]

      environment = [
        { name = "NODE_ENV", value = "production" },
        { name = "PORT", value = tostring(var.backend_container_port) },
        { name = "FRONTEND_URL", value = var.cors_origins },
        { name = "CORS_ORIGINS", value = var.cors_origins }
      ]

      secrets = [
        {
          name      = "DB_Connect"
          valueFrom = aws_secretsmanager_secret.mongodb.arn
        },
        {
          name      = "JWT_SECRET"
          valueFrom = aws_secretsmanager_secret.jwt.arn
        },
        {
          name      = "GOOGLE_MAPS_API_KEY"
          valueFrom = aws_secretsmanager_secret.google_maps.arn
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "backend"
        }
      }

      healthCheck = {
        command     = ["CMD-SHELL", "curl -f http://localhost:${var.backend_container_port}/health || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }
    },
    # Cloudflare Tunnel sidecar container
    {
      name      = "cloudflared"
      image     = "cloudflare/cloudflared:latest"
      essential = false # Non-essential so backend failures don't kill tunnel

      command = [
        "tunnel",
        "--no-autoupdate",
        "--url",
        "http://localhost:${var.backend_container_port}",
        "--metrics",
        "localhost:9090"
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "cloudflared"
        }
      }

      # Cloudflared starts independently
      # Backend dependsOn ensures it starts after cloudflared
    }
  ])

  tags = local.common_tags
}

#############################################################################
# ECS Service
#############################################################################

resource "aws_ecs_service" "backend" {
  name            = "${var.project_name}-backend-${var.environment}"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.backend.arn
  desired_count   = var.ecs_desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = module.vpc.public_subnet_ids
    security_groups  = [module.security_groups.ecs_tasks_sg_id]
    assign_public_ip = true # Required for Cloudflare tunnel, MongoDB Atlas, and ECR access
  }

  enable_execute_command = true

  tags = local.common_tags
}

#############################################################################
# Frontend Deployment - Netlify
#############################################################################
# Frontend is deployed to Netlify (not AWS)
# - Free Netlify hosting with HTTPS: https://your-app.netlify.app
# - No S3 bucket required
# - No CloudFront distribution required
# - Cost savings: ~$3/month
#############################################################################

