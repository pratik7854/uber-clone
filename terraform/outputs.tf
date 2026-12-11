#############################################################################
# Terraform Outputs
#############################################################################

output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of public subnets"
  value       = module.vpc.public_subnet_ids
}

output "ecr_repository_url" {
  description = "URL of the ECR repository"
  value       = aws_ecr_repository.backend.repository_url
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.main.name
}

output "ecs_service_name" {
  description = "Name of the ECS service"
  value       = aws_ecs_service.backend.name
}

output "backend_tunnel_instructions" {
  description = "Instructions to get Cloudflare tunnel URL"
  value       = <<-EOT
    To get the Cloudflare tunnel URL:
    
    1. Get ECS task ARN:
       aws ecs list-tasks --cluster ${aws_ecs_cluster.main.name} --query 'taskArns[0]' --output text
    
    2. View cloudflared logs:
       aws logs tail /ecs/uber-clone-prod --follow --filter-pattern "trycloudflare.com"
    
    3. Look for line like:
       "INF +-------------------------------------------------------------------------------------------+"
       "INF |  Your quick Tunnel has been created! Visit it at (it may take some time to be reachable):"
       "INF |  https://xyz-abc-123.trycloudflare.com"
    
    4. Copy the trycloudflare.com URL and update Netlify environment variable VITE_BASE_URL
  EOT
}

# Frontend deployment - Netlify
output "frontend_deployment_instructions" {
  description = "Instructions for deploying frontend to Netlify"
  value       = <<-EOT
    Frontend Deployment to Netlify:
    
    1. Install Netlify CLI: npm install -g netlify-cli
    2. Login to Netlify: netlify login
    3. Build frontend: cd frontend && npm run build
    4. Deploy: netlify deploy --prod --dir=dist
    5. Get backend tunnel URL from CloudWatch logs (see backend_tunnel_instructions output)
    6. Set Netlify environment variable: VITE_BASE_URL=https://your-tunnel-url.trycloudflare.com
    7. Redeploy frontend after updating environment variable
    8. Your Netlify site will be: https://your-app-name.netlify.app
    
    Note: Netlify provides free HTTPS automatically
    Note: Cloudflare tunnel URL changes on each deployment - update Netlify env var accordingly
  EOT
}

output "secrets_manager_arns" {
  description = "ARNs of Secrets Manager secrets"
  value = {
    mongodb     = aws_secretsmanager_secret.mongodb.arn
    jwt         = aws_secretsmanager_secret.jwt.arn
    google_maps = aws_secretsmanager_secret.google_maps.arn
  }
  sensitive = true
}

output "cloudwatch_log_group" {
  description = "CloudWatch log group name"
  value       = aws_cloudwatch_log_group.ecs.name
}
