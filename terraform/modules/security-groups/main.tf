#############################################################################
# Security Groups Module - Interview Demo (No ALB)
#############################################################################

# ECS Tasks Security Group - No public inbound, only outbound
resource "aws_security_group" "ecs_tasks" {
  name_prefix = "${var.project_name}-ecs-tasks-"
  description = "Security group for ECS tasks (no public inbound)"
  vpc_id      = var.vpc_id

  # NO inbound rules - backend port 4000 not exposed publicly
  # Cloudflare tunnel handles HTTPS externally

  # Allow all outbound (for Cloudflare tunnel, MongoDB, Google Maps, ECR, etc.)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.project_name}-ecs-tasks-sg"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}
