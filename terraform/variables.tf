#############################################################################
# General Variables
#############################################################################

variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "ap-south-1"
}

variable "environment" {
  description = "Environment name (dev/staging/prod)"
  type        = string
  default     = "prod"
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "uber-clone"
}

#############################################################################
# Network Variables
#############################################################################

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones for multi-AZ deployment"
  type        = list(string)
  default     = ["ap-south-1a", "ap-south-1b"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

#############################################################################
# ECS Variables
#############################################################################

variable "ecs_task_cpu" {
  description = "CPU units for ECS task (256 = 0.25 vCPU)"
  type        = number
  default     = 256 # Minimum for cost optimization
}

variable "ecs_task_memory" {
  description = "Memory for ECS task in MB"
  type        = number
  default     = 512 # Minimum for cost optimization
}

variable "ecs_desired_count" {
  description = "Desired number of ECS tasks"
  type        = number
  default     = 1 # Single task for cost optimization
}

variable "backend_container_port" {
  description = "Port for backend container"
  type        = number
  default     = 4000
}

#############################################################################
# Application Variables  
#############################################################################

variable "mongodb_connection_string" {
  description = "MongoDB Atlas connection string (stored in Secrets Manager)"
  type        = string
  sensitive   = true
}

variable "jwt_secret" {
  description = "JWT secret for authentication"
  type        = string
  sensitive   = true
}

variable "google_maps_api_key" {
  description = "Google Maps API key"
  type        = string
  sensitive   = true
}

# Anthropic API key removed - AI support not included in MVP

#############################################################################
# Domain & SSL Certificate Variables
#############################################################################

variable "domain_name" {
  description = "Domain name for the backend API (e.g., api.yourdomain.com)"
  type        = string
  default     = ""
}

variable "enable_https" {
  description = "Enable HTTPS listener with ACM certificate"
  type        = bool
  default     = false
}

variable "cors_origins" {
  description = "Allowed CORS origins (comma-separated)"
  type        = string
  default     = "" # Will be set after CloudFront deployment
}

#############################################################################
# S3 & CloudFront Variables
#############################################################################

variable "frontend_bucket_name" {
  description = "S3 bucket name for frontend"
  type        = string
  default     = "uber-clone-frontend-prod"
}

variable "cloudfront_price_class" {
  description = "CloudFront price class"
  type        = string
  default     = "PriceClass_200" # US, Europe, Asia (excluding South America, Australia)
}

#############################################################################
# Monitoring Variables
#############################################################################

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7 # Short retention for cost optimization
}

#############################################################################
# Tags
#############################################################################

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    CostCenter = "Development"
    Backup     = "false"
  }
}
