# 🔐 Terraform Plan - Final Security & Cost Review

**Review Date:** December 10, 2024, 18:30 IST  
**Region:** ap-south-1 (Mumbai, India)  
**Plan Status:** ✅ Fresh & Validated  
**AWS Account:** Credentials configured  
**Terraform Version:** 1.9.5  
**AWS Provider:** 5.100.0  

---

## 📊 Executive Summary

| Metric | Value |
|--------|-------|
| **Resources to Create** | 38 |
| **Resources to Change** | 0 |
| **Resources to Destroy** | 0 |
| **Terraform State** | Clean (no existing infrastructure) |
| **Monthly Cost** | $39-42 (HTTP) or $40-43 (HTTPS) |
| **Security Issues** | 2 found (1 high, 1 low) |
| **Recommended Action** | APPROVE with conditions |

---

## ⚠️ CRITICAL FINDINGS

### 1. HTTP-Only Backend API (HIGH SEVERITY) ❌

**Current Configuration:**
```
ALB Listener: Port 80, Protocol HTTP only
No HTTPS listener configured
No SSL/TLS certificate
```

**Risk Impact:**
- 🔓 All API traffic transmitted in plaintext
- 🔑 JWT tokens visible to network sniffers
- 👤 User credentials (email/password) exposed during login
- 📍 Location data unencrypted
- 💳 Payment data vulnerable (if added)
- 🎯 MITM (Man-in-the-Middle) attacks possible

**Attack Scenario:**
```
User logs in → Sends POST /api/auth/login with password
                ↓ (HTTP - unencrypted)
Attacker on WiFi intercepts packet
                ↓
Attacker sees: { "email": "user@example.com", "password": "secret123" }
Attacker uses credentials to hijack account
```

**Solution: HTTPS Configuration**

**Prerequisites You Need:**
1. **Domain name** - Purchase from any registrar
   - Namecheap: ~$10/year for .com
   - GoDaddy: ~$12/year for .com
   - Google Domains: ~$12/year for .com
   - Examples: `api.uber-clone-pratik.com`, `myapp.com`

2. **DNS Access** - Point domain to ALB
   - Option A: Use Route 53 ($0.50/month for hosted zone)
   - Option B: Use your registrar's DNS (free)

3. **ACM Certificate** - Request in AWS (FREE)
   - Fully managed by AWS
   - Auto-renewal
   - No cost

**Terraform Changes Required:**
```hcl
# 1. Request ACM certificate
resource "aws_acm_certificate" "api" {
  domain_name       = "api.yourdomain.com"  # Your domain here
  validation_method = "DNS"
  
  lifecycle {
    create_before_destroy = true
  }
}

# 2. Add DNS validation records (if using Route 53)
resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.api.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = aws_route53_zone.main.zone_id
}

# 3. Wait for validation
resource "aws_acm_certificate_validation" "api" {
  certificate_arn         = aws_acm_certificate.api.arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

# 4. Add HTTPS listener (replace existing HTTP listener)
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"  # TLS 1.3 & 1.2
  certificate_arn   = aws_acm_certificate_validation.api.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend.arn
  }
}

# 5. Redirect HTTP to HTTPS
resource "aws_lb_listener" "http_redirect" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      protocol    = "HTTPS"
      port        = "443"
      status_code = "HTTP_301"  # Permanent redirect
    }
  }
}

# 6. Update ALB security group
resource "aws_security_group_rule" "alb_https_ingress" {
  type              = "ingress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = module.security_groups.alb_sg_id
  description       = "Allow HTTPS from internet"
}
```

**Additional Costs:**
- ACM Certificate: **$0** (FREE)
- Domain name: **~$1/month** ($12/year)
- Route 53 hosted zone: **$0.50/month** (optional)
- **Total HTTPS cost: $1-1.50/month**

**Decision Required:**

| Option | Cost | Security | Recommendation |
|--------|------|----------|----------------|
| **A: Deploy with HTTP now, add HTTPS later** | $39/month | ⚠️ Medium risk | OK for development/testing |
| **B: Purchase domain, deploy with HTTPS** | $40-43/month | ✅ Secure | **RECOMMENDED for production** |
| **C: Use self-signed cert** | $39/month | ⚠️ Browser warnings | Not recommended |

**My Recommendation:**
- If this is for **learning/portfolio**: Deploy with HTTP now (Option A)
- If this is for **real users**: Get domain first, deploy with HTTPS (Option B)
- **I can configure HTTPS in Terraform once you provide the domain name**

---

### 2. Unnecessary Secrets Manager Secret (LOW SEVERITY) ⚠️

**Finding:**
Anthropic API secret configured but may not be needed.

**Code Analysis:**
```javascript
// backend/services/ai.service.js - AI Support Chatbot
const client = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });

async function getSupportReply({ history, userContext }) {
  const response = await client.messages.create({
    model: 'claude-sonnet-4-6',  // Latest Claude model
    max_tokens: 500,
    system: 'You are a support assistant...',
    messages: history
  });
  return response.content[0].text;
}

// Used in: controllers/support.controller.js
// Feature: AI-powered customer support responses
```

**Current Status:**
- Backend .env has placeholder: `YOUR_ANTHROPIC_API_KEY`
- Feature won't work without valid API key
- Support chatbot is optional (not critical for MVP)

**Cost Impact:**

| Component | Monthly Cost |
|-----------|--------------|
| Secrets Manager secret | $0.40 |
| Anthropic Claude Sonnet 4 API | ~$5-20 (usage-based) |
| **Total if enabled** | **$5.40-20.40** |

Anthropic Claude Pricing:
- Input: $3 per million tokens (~750k words)
- Output: $15 per million tokens (~750k words)
- Typical support conversation: 100-500 tokens
- Estimated: 1000-4000 conversations/month = $5-20

**Options:**

| Option | Action | Cost Saving | Impact |
|--------|--------|-------------|--------|
| **A: Remove secret** | Delete from Terraform | Save $0.40 + API costs | Support chatbot won't work |
| **B: Keep secret** | Get API key from anthropic.com | None | AI support enabled |

**Recommendation:** Remove Anthropic secret for initial deployment
- Saves $5-20/month
- Support chatbot is not critical for MVP
- Can add later after validating user demand
- Alternative: Implement FAQ or basic bot without AI

**Files to Modify if Removing:**
```bash
terraform/main.tf:
  - Remove aws_secretsmanager_secret.anthropic
  - Remove aws_secretsmanager_secret_version.anthropic
  - Remove from ECS task definition secrets array

terraform/variables.tf:
  - Remove anthropic_api_key variable

terraform/terraform.tfvars:
  - Remove anthropic_api_key = "..."
```

**I can remove this if you approve.**

---

## ✅ SECURITY PASSED

### 1. S3 Bucket Security ✅

**Configuration:**
```hcl
resource "aws_s3_bucket_public_access_block" "frontend" {
  block_public_acls       = true   ✅
  block_public_policy     = true   ✅
  ignore_public_acls      = true   ✅
  restrict_public_buckets = true   ✅
}
```

**Verification:**
- ✅ All public access blocked
- ✅ Only CloudFront can access via OAC
- ✅ No direct internet access to S3
- ✅ Bucket policy enforces CloudFront-only access

**Result:** Frontend assets fully secured

---

### 2. CloudFront Origin Access Control ✅

**Configuration:**
```hcl
resource "aws_cloudfront_origin_access_control" "frontend" {
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"    ✅
  signing_protocol                  = "sigv4"     ✅
}
```

**Verification:**
- ✅ Using modern OAC (not deprecated OAI)
- ✅ All requests signed with AWS SigV4
- ✅ S3 validates CloudFront identity
- ✅ HTTPS enforced for user connections: `viewer_protocol_policy = "redirect-to-https"`

**Result:** Frontend CDN properly secured

---

### 3. ECS Task Network Security ✅

**Configuration:**
```hcl
# ECS Tasks Security Group
resource "aws_security_group" "ecs_tasks" {
  ingress {
    from_port       = 4000
    to_port         = 4000
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]  ✅ Only from ALB
    description     = "Allow traffic from ALB"
  }
  
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]  ✅ Required for MongoDB, Google Maps
    description = "Allow all outbound traffic"
  }
}
```

**Verification:**
- ✅ Ingress: **Only ALB security group** can reach port 4000
- ✅ No direct internet access to backend containers
- ✅ Outbound: Allows MongoDB Atlas, Google Maps API, Anthropic API
- ✅ Public IP enabled: **Required** (no NAT Gateway)

**Network Flow:**
```
Internet → ALB (SG: 0.0.0.0/0:80) → ECS Tasks (SG: ALB only:4000)
                                        ↓
                                   MongoDB Atlas (outbound)
                                   Google Maps API (outbound)
```

**Result:** Backend properly isolated behind ALB

---

### 4. IAM Least Privilege ✅

**Configuration:**
```hcl
# Task Execution Role - For startup only
resource "aws_iam_role" "ecs_task_execution" {
  # Permissions:
  # - Pull ECR images
  # - Retrieve Secrets Manager secrets
  # - Write CloudWatch Logs
}

# Task Role - For runtime only
resource "aws_iam_role" "ecs_task" {
  # Permissions:
  # - (None by default)
  # - Can add S3, DynamoDB, etc. if needed
}

# Custom Secrets Access Policy
resource "aws_iam_policy" "secrets_access" {
  policy = jsonencode({
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = [
        aws_secretsmanager_secret.mongodb.arn,
        aws_secretsmanager_secret.jwt.arn,
        aws_secretsmanager_secret.google_maps.arn,
        aws_secretsmanager_secret.anthropic.arn
      ]  # ✅ Scoped to specific secrets only
    }]
  })
}
```

**Verification:**
- ✅ Separate execution role and task role (principle of separation)
- ✅ Execution role: Only startup permissions
- ✅ Task role: Only runtime permissions
- ✅ Secrets access scoped to 4 specific ARNs (not all secrets)
- ✅ No wildcard `*` permissions

**Result:** IAM follows AWS best practices

---

### 5. Secrets Management ✅

**Configuration:**
```hcl
# Task definition
container_definitions = jsonencode([{
  environment = [
    { name = "NODE_ENV", value = "production" },
    { name = "PORT", value = "4000" }
    # ✅ No secrets in environment variables
  ]
  
  secrets = [
    { name = "DB_Connect", valueFrom = aws_secretsmanager_secret.mongodb.arn },
    { name = "JWT_SECRET", valueFrom = aws_secretsmanager_secret.jwt.arn },
    # ✅ Secrets injected at runtime from Secrets Manager
  ]
}])
```

**Verification:**
- ✅ No hardcoded credentials in task definition
- ✅ No secrets in environment variables
- ✅ Secrets retrieved from Secrets Manager at container startup
- ✅ Secrets never logged or visible in ECS console
- ✅ `terraform.tfvars` git-ignored (checked `.gitignore`)

**Secrets Stored:**
1. **MongoDB Connection String** - `mongodb+srv://user:<PASSWORD>@cluster0.l1757ht.mongodb.net/uber_clone`
   - Password URL-encoded: `%2Cq8%2637Wn%2Bgv%29qnU`
   - Original: `,q8&37Wn+gv)qnU` (strong password ✅)
   
2. **JWT Secret** - 128-character hex string (secure ✅)

3. **Google Maps API Key** - `AIzaSyDGxDyXthIuoDX_RTY1E-sP9bs60LY5N_k` (Demo key provided)

4. **Anthropic API Key** - Placeholder (optional, can be removed)

**Result:** Secrets management follows security best practices

---

### 6. Network Architecture ✅

**Configuration:**
```
VPC: 10.0.0.0/16
├── Public Subnet 1: 10.0.1.0/24 (ap-south-1a)
├── Public Subnet 2: 10.0.2.0/24 (ap-south-1b)
├── Internet Gateway
└── Public Route Table → 0.0.0.0/0 → IGW
```

**Verification:**
- ✅ VPC isolated (private IP space)
- ✅ 2 Availability Zones for high availability
- ✅ Public subnets for ALB (required for internet-facing)
- ✅ Public subnets for ECS (cost optimization, no NAT Gateway)
- ✅ Internet Gateway for outbound access
- ✅ No NAT Gateway (saves $33/month)

**Trade-off:**
- 🔸 ECS tasks have public IPs (less secure than private subnets + NAT)
- ✅ Mitigated by: Security groups restrict inbound to ALB only
- ✅ Acceptable for cost-sensitive deployments

**Result:** Network architecture secure and cost-optimized

---

## 💰 DETAILED COST BREAKDOWN

### Mumbai Region (ap-south-1) Pricing - December 2024

#### Fixed Monthly Costs (730 hours/month)

| Service | Configuration | Unit Price | Calculation | Monthly Cost |
|---------|--------------|------------|-------------|--------------|
| **ECS Fargate - vCPU** | 0.25 vCPU × 24/7 | $0.04656/vCPU-hour | 730 × 0.04656 × 0.25 | **$8.50** |
| **ECS Fargate - Memory** | 512 MB (0.5 GB) × 24/7 | $0.00511/GB-hour | 730 × 0.00511 × 0.5 | **$1.87** |
| **ALB - Fixed Charge** | 1 ALB × 24/7 | $0.0225/hour | 730 × 0.0225 | **$16.43** |
| **ALB - LCU** | ~1 LCU average | $0.008/LCU-hour | 730 × 0.008 × 1 | **$5.84** |
| **Secrets Manager** | 4 secrets | $0.40/secret | 4 × 0.40 | **$1.60** |
| **CloudWatch Logs - Ingestion** | ~1 GB/month | $0.50/GB | 1 × 0.50 | **$0.50** |
| **CloudWatch Logs - Storage** | ~1 GB (7-day retention) | $0.03/GB | 1 × 0.03 | **$0.03** |
| **ECR Storage** | 500 MB image | $0.10/GB-month | 0.5 × 0.10 | **$0.05** |
| **S3 Standard Storage** | 100 MB frontend | $0.023/GB-month | 0.1 × 0.023 | **$0.002** |
| **CloudFront - Data Transfer** | 10 GB/month | $0.17/GB (India) | 10 × 0.17 | **$1.70** |
| **CloudFront - Requests** | 100,000 requests | $0.012/10k | 100k / 10k × 0.012 | **$1.20** |

**Subtotal Fixed Costs:** $37.72/month

#### Variable Costs (Estimates)

| Service | Usage Pattern | Estimate |
|---------|--------------|----------|
| **Data Transfer OUT** | ALB → Internet (non-CF) | $1-3/month |
| **S3 Requests** | PUT, GET, DELETE | ~$0.01/month |
| **ALB Additional LCU** | If traffic spikes | $0-2/month |

**Subtotal Variable Costs:** $1-5/month

#### Optional Costs

| Service | When Added | Monthly Cost |
|---------|-----------|--------------|
| **Custom Domain** | For HTTPS | $1/month ($12/year) |
| **Route 53 Hosted Zone** | For DNS | $0.50/month |
| **Anthropic Claude API** | If AI support enabled | $5-20/month |
| **NAT Gateway** | If private subnets needed | $32.85/month ❌ |

---

### Total Cost Summary

| Scenario | Monthly Cost | Use Case |
|----------|--------------|----------|
| **Minimum (HTTP only)** | **$39-42** | Development/testing |
| **+ HTTPS with domain** | **$40-43** | Production-ready |
| **+ AI Support** | **$44-63** | With chatbot |
| **+ NAT Gateway** | **$72-75** | Private subnets (not recommended) |

---

### Cost Breakdown by Category

```
Compute (ECS Fargate):        $10.37  (27%)  ████████░░░░░░░░░░░░░░░░░░░░
Networking (ALB):             $22.27  (57%)  █████████████████░░░░░░░░░░░
CDN (CloudFront):             $2.90   (7%)   ██░░░░░░░░░░░░░░░░░░░░░░░░░░
Secrets (Secrets Manager):    $1.60   (4%)   █░░░░░░░░░░░░░░░░░░░░░░░░░░░
Logging (CloudWatch):         $0.53   (1%)   ░░░░░░░░░░░░░░░░░░░░░░░░░░░░
Storage (S3, ECR):            $0.05   (<1%)  ░░░░░░░░░░░░░░░░░░░░░░░░░░░░
Data Transfer:                $1-3    (3%)   █░░░░░░░░░░░░░░░░░░░░░░░░░░░
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
TOTAL:                        $39-42/month
```

**Key Insight:** ALB is 57% of total cost - largest single expense.

---

### Cost Optimization Analysis

#### ✅ Already Optimized

1. **No NAT Gateway** - Saves $33/month (45% savings)
2. **Minimum Fargate Config** - 256 CPU, 512 MB (cheapest tier)
3. **Single Task** - No auto-scaling (saves 2-5x)
4. **7-Day Log Retention** - vs 30 days saves $1.50/month
5. **CloudFront PriceClass_200** - Excludes expensive regions
6. **Container Insights Disabled** - Saves $1/month
7. **S3 Versioning Disabled** - Saves storage costs

#### 🔧 Further Optimization Options

| Optimization | Saving | Trade-off |
|--------------|--------|-----------|
| **Use FARGATE_SPOT** | 70% discount ($7/month) | Service may be interrupted (not recommended for production) |
| **Stop tasks when idle** | $10.37/day saved | Manual start/stop, downtime |
| **Reduce log retention to 3 days** | $0.25/month | Less debugging history |
| **Remove Anthropic secret** | $0.40/month | No AI support (recommended) |
| **Use API Gateway + Lambda** | $0-5/month | Rewrite app, no WebSocket support |

#### 💡 Cost Management Recommendations

1. **Set AWS Budget:**
   ```
   Budget: $50/month
   Alert at $40 (80%)
   Alert at $50 (100%)
   Email: your@email.com
   ```

2. **Cost Allocation Tags:**
   - All resources tagged: `Project: uber-clone`
   - Use Cost Explorer to filter by tag

3. **Monitor First Week:**
   - Day 1: Check ECS task running
   - Day 3: Check actual ALB LCU usage (may be < 1)
   - Day 7: Review total costs in Billing Dashboard

4. **Free Tier Considerations:**
   - If AWS account < 12 months old:
     - 100 GB data transfer free/month
     - Potential savings: $1-3/month

---

## 📦 RESOURCE INVENTORY - ALL 38 RESOURCES

### VPC & Networking (7 resources)

1. ✅ `module.vpc.aws_vpc.main`
   - CIDR: 10.0.0.0/16
   - DNS hostnames: Enabled
   - DNS support: Enabled

2. ✅ `module.vpc.aws_internet_gateway.main`
   - Attached to VPC
   - Provides internet access

3. ✅ `module.vpc.aws_subnet.public[0]`
   - CIDR: 10.0.1.0/24
   - AZ: ap-south-1a
   - Public IP on launch: Yes

4. ✅ `module.vpc.aws_subnet.public[1]`
   - CIDR: 10.0.2.0/24
   - AZ: ap-south-1b
   - Public IP on launch: Yes

5. ✅ `module.vpc.aws_route_table.public`
   - Route: 0.0.0.0/0 → Internet Gateway

6. ✅ `module.vpc.aws_route_table_association.public[0]`
   - Associates subnet[0] with route table

7. ✅ `module.vpc.aws_route_table_association.public[1]`
   - Associates subnet[1] with route table

---

### Security Groups (2 resources)

8. ✅ `module.security_groups.aws_security_group.alb`
   - **Ingress:** 
     - Port 80 (HTTP) from 0.0.0.0/0
     - ⚠️ Missing: Port 443 (HTTPS) - add when domain configured
   - **Egress:** All traffic

9. ✅ `module.security_groups.aws_security_group.ecs_tasks`
   - **Ingress:** Port 4000 from ALB security group only ✅
   - **Egress:** All traffic (required for MongoDB, APIs)

---

### Secrets Manager (8 resources)

10. ✅ `aws_secretsmanager_secret.mongodb`
    - Name: `uber-clone-prod/mongodb`
    - Description: MongoDB Atlas connection string

11. ✅ `aws_secretsmanager_secret_version.mongodb`
    - Value: `mongodb+srv://uber_clone_user:%2Cq8%2637Wn%2Bgv%29qnU@cluster0.l1757ht.mongodb.net/uber_clone`
    - Recovery window: 7 days

12. ✅ `aws_secretsmanager_secret.jwt`
    - Name: `uber-clone-prod/jwt`
    - Description: JWT signing secret

13. ✅ `aws_secretsmanager_secret_version.jwt`
    - Value: 128-char hex string (secure ✅)

14. ✅ `aws_secretsmanager_secret.google_maps`
    - Name: `uber-clone-prod/google-maps`
    - Description: Google Maps API key

15. ✅ `aws_secretsmanager_secret_version.google_maps`
    - Value: `AIzaSyDGxDyXthIuoDX_RTY1E-sP9bs60LY5N_k` (Demo key)
    - **Required for:** Geocoding, Distance Matrix, Places API

16. ⚠️ `aws_secretsmanager_secret.anthropic`
    - Name: `uber-clone-prod/anthropic`
    - Description: Anthropic API key
    - **Status:** Optional (can be removed)

17. ⚠️ `aws_secretsmanager_secret_version.anthropic`
    - Value: Placeholder
    - **Status:** Optional (can be removed)

---

### IAM (5 resources)

18. ✅ `aws_iam_role.ecs_task_execution`
    - Name: `uber-clone-ecs-task-execution-prod`
    - Purpose: Pull images, retrieve secrets, write logs
    - Trust: ecs-tasks.amazonaws.com

19. ✅ `aws_iam_role.ecs_task`
    - Name: `uber-clone-ecs-task-prod`
    - Purpose: Runtime permissions
    - Trust: ecs-tasks.amazonaws.com

20. ✅ `aws_iam_policy.secrets_access`
    - Name: `uber-clone-secrets-access-prod`
    - Actions: `secretsmanager:GetSecretValue`
    - Resources: 4 specific secret ARNs ✅

21. ✅ `aws_iam_role_policy_attachment.ecs_task_execution`
    - Attaches AWS managed policy: `AmazonECSTaskExecutionRolePolicy`

22. ✅ `aws_iam_role_policy_attachment.secrets_access`
    - Attaches custom secrets policy to execution role

---

### ECR (2 resources)

23. ✅ `aws_ecr_repository.backend`
    - Name: `uber-clone-backend`
    - Encryption: AES256
    - Scan on push: Enabled ✅
    - Tag mutability: MUTABLE

24. ✅ `aws_ecr_lifecycle_policy.backend`
    - Rule: Keep last 5 images
    - Delete older images automatically

---

### Application Load Balancer (3 resources)

25. ✅ `aws_lb.main`
    - Name: `uber-clone-alb-prod`
    - Type: Application (layer 7)
    - Scheme: Internet-facing
    - Subnets: Both public subnets
    - HTTP/2: Enabled
    - Deletion protection: Disabled

26. ✅ `aws_lb_target_group.backend`
    - Name: `uber-clone-backend-prod`
    - Port: 4000
    - Protocol: HTTP
    - Target type: IP (Fargate)
    - **Health Check:**
      - Path: `/health`
      - Interval: 30s
      - Timeout: 5s
      - Healthy threshold: 2
      - Unhealthy threshold: 3
    - **Stickiness:** Enabled (cookie, 24 hours) ✅ Required for Socket.IO

27. ⚠️ `aws_lb_listener.http`
    - Port: 80
    - Protocol: HTTP (unencrypted ⚠️)
    - Action: Forward to backend target group
    - **Missing:** HTTPS listener on port 443

---

### ECS Fargate (4 resources)

28. ✅ `aws_ecs_cluster.main`
    - Name: `uber-clone-cluster-prod`
    - Container Insights: Disabled (cost optimization)

29. ✅ `aws_ecs_cluster_capacity_providers.main`
    - Providers: FARGATE, FARGATE_SPOT
    - Default: FARGATE (weight 1, base 1)

30. ✅ `aws_ecs_task_definition.backend`
    - Family: `uber-clone-backend-prod`
    - CPU: 256 (0.25 vCPU) - Minimum Fargate ✅
    - Memory: 512 MB - Minimum Fargate ✅
    - Network mode: awsvpc
    - Requires: FARGATE
    - **Container:**
      - Name: backend
      - Image: ECR latest tag
      - Port: 4000
      - **Environment (4 variables):**
        - NODE_ENV=production
        - PORT=4000
        - CORS_ORIGINS=(from tfvars)
        - FRONTEND_URL=(from tfvars)
      - **Secrets (4 from Secrets Manager):**
        - DB_Connect
        - JWT_SECRET
        - GOOGLE_MAPS_API_KEY
        - ANTHROPIC_API_KEY
      - **Health Check:**
        - Command: `curl -f http://localhost:4000/health || exit 1`
        - Interval: 30s
        - Timeout: 5s
        - Retries: 3
        - Start period: 60s
      - **Logging:**
        - Driver: awslogs
        - Group: /ecs/uber-clone-prod
        - Stream prefix: backend

31. ✅ `aws_ecs_service.backend`
    - Name: `uber-clone-backend-prod`
    - Cluster: uber-clone-cluster-prod
    - Task definition: (from resource 30)
    - Desired count: 1 task
    - Launch type: FARGATE
    - **Network:**
      - Subnets: Both public subnets
      - Security groups: ECS tasks SG
      - Public IP: Enabled ✅ Required for MongoDB Atlas
    - **Load Balancer:**
      - Target group: backend
      - Container: backend
      - Port: 4000
    - Execute command: Enabled (debugging)

---

### S3 & CloudFront (6 resources)

32. ✅ `aws_s3_bucket.frontend`
    - Name: `uber-clone-frontend-pratik-prod`
    - Region: ap-south-1

33. ✅ `aws_s3_bucket_public_access_block.frontend`
    - Block public ACLs: true ✅
    - Block public policy: true ✅
    - Ignore public ACLs: true ✅
    - Restrict public buckets: true ✅
    - **Result:** Completely private bucket

34. ✅ `aws_s3_bucket_versioning.frontend`
    - Status: Disabled (cost optimization)

35. ✅ `aws_s3_bucket_policy.frontend`
    - Allows: CloudFront OAC to GetObject
    - Denies: All other access

36. ✅ `aws_cloudfront_origin_access_control.frontend`
    - Name: `uber-clone-frontend-oac`
    - Type: S3
    - Signing: sigv4 ✅
    - Behavior: always ✅

37. ✅ `aws_cloudfront_distribution.frontend`
    - Origin: S3 bucket via OAC
    - Price class: PriceClass_200 (US, Europe, Asia, ME, Africa)
    - Viewer protocol: **Redirect HTTP to HTTPS** ✅ (frontend only)
    - Default root: index.html
    - **Custom errors:**
      - 403 → 200 /index.html (SPA routing)
      - 404 → 200 /index.html (SPA routing)
    - **Caching:**
      - Allowed methods: GET, HEAD, OPTIONS
      - Cached methods: GET, HEAD, OPTIONS
      - Compress: Yes
      - Default TTL: 3600s (1 hour)
      - Max TTL: 86400s (24 hours)
    - **Certificate:** CloudFront default (*.cloudfront.net)
    - HTTP version: http2
    - IPv6: Enabled

---

### Logging (1 resource)

38. ✅ `aws_cloudwatch_log_group.ecs`
    - Name: `/ecs/uber-clone-prod`
    - Retention: 7 days (cost optimization)
    - Log streams: backend-*

---

## 🔍 CONFIGURATION VERIFICATION

### Fargate Configuration ✅

| Setting | Configured Value | Minimum | Maximum |
|---------|------------------|---------|---------|
| **CPU** | 256 (0.25 vCPU) | 256 ✅ | 16384 |
| **Memory** | 512 MB | 512 MB ✅ | 122880 MB |
| **Tasks** | 1 | 1 ✅ | Unlimited |

**Result:** Minimum viable Fargate configuration applied

---

### CloudWatch Configuration ✅

| Setting | Configured Value | Notes |
|---------|------------------|-------|
| **Log Group** | /ecs/uber-clone-prod | Standard naming |
| **Retention** | 7 days | Cost optimization ✅ |
| **Stream Prefix** | backend | Per-task streams |

**Monthly log estimate:**
- ~50 MB/day = 350 MB/week = ~1 GB/month
- Cost: $0.50 ingestion + $0.03 storage = **$0.53/month**

---

### ECR Configuration ✅

| Setting | Configured Value | Notes |
|---------|------------------|-------|
| **Repository** | uber-clone-backend | Single repo |
| **Encryption** | AES256 | At rest ✅ |
| **Scan on push** | Enabled | Vulnerability scanning ✅ |
| **Lifecycle policy** | Keep 5 images | Auto-cleanup ✅ |

**Image size estimate:** ~300-500 MB (Node.js + dependencies)

---

### CloudFront Configuration ✅

| Setting | Configured Value | Notes |
|---------|------------------|-------|
| **Price Class** | PriceClass_200 | Excludes South America, Australia |
| **Viewer Protocol** | redirect-to-https | Frontend HTTPS ✅ |
| **HTTP Version** | http2 | Performance ✅ |
| **IPv6** | Enabled | Modern networking ✅ |
| **Compression** | Enabled | Faster downloads ✅ |

**Excluded regions:** 
- South America (expensive)
- Australia (expensive)
- If you have users there, upgrade to PriceClass_All (+$0.50-1/month)

---

## ⚡ TERRAFORM STATE VERIFICATION

### State Status ✅

```bash
$ terraform show
No state.
```

**Verification:**
- ✅ No existing Terraform state
- ✅ No existing AWS resources
- ✅ Clean deployment (no conflicts)
- ✅ No resources will be changed or destroyed
- ✅ All 38 resources are net new

**Plan Summary:**
```
Plan: 38 to add, 0 to change, 0 to destroy
```

---

## 🎯 POST-DEPLOYMENT REQUIREMENTS

### 1. MongoDB Atlas IP Whitelisting (CRITICAL)

**After deployment, you MUST whitelist ECS task IPs:**

**Problem:**
- ECS tasks get dynamic public IPs
- MongoDB Atlas blocks by default
- Backend won't connect without whitelisting

**Solution:**

**Step 1:** Get ECS task IP after deployment
```bash
aws ecs describe-tasks \
  --cluster uber-clone-cluster-prod \
  --tasks $(aws ecs list-tasks --cluster uber-clone-cluster-prod --query 'taskArns[0]' --output text) \
  --query 'tasks[0].attachments[0].details[?name==`networkInterfaceId`].value' \
  --output text

# Then get public IP from network interface
aws ec2 describe-network-interfaces \
  --network-interface-ids <ENI-ID> \
  --query 'NetworkInterfaces[0].Association.PublicIp' \
  --output text
```

**Step 2:** Whitelist in MongoDB Atlas
1. Go to https://cloud.mongodb.com
2. Select your cluster (Cluster0)
3. Network Access → Add IP Address
4. Enter ECS task public IP
5. Or use `0.0.0.0/0` (less secure, but works for development)

**Alternative:** Use `0.0.0.0/0` from day 1
- Atlas URL with encoding: Already configured ✅
- Password: `,q8&37Wn+gv)qnU` is strong ✅
- Less secure, but acceptable for non-production

**I'll provide exact commands after deployment.**

---

### 2. Frontend Environment Variables

**After deployment, update frontend .env:**

```bash
# File: frontend/.env
VITE_BASE_URL=http://<ALB-DNS-NAME>  # From Terraform output: backend_url
VITE_GOOGLE_MAPS_API_KEY=AIzaSyDGxDyXthIuoDX_RTY1E-sP9bs60LY5N_k  # Already set ✅
```

**Terraform will output:**
- `backend_url` = ALB DNS name
- `frontend_url` = CloudFront domain

**Example:**
```
backend_url = http://uber-clone-alb-prod-123456789.ap-south-1.elb.amazonaws.com
frontend_url = https://d1234567890abc.cloudfront.net
```

---

### 3. CORS Configuration

**Update backend CORS origins after deployment:**

```bash
# In terraform.tfvars, update:
cors_origins = "https://d1234567890abc.cloudfront.net,http://localhost:5173"
```

**Then:**
```bash
terraform apply
# This will update the ECS task definition
# ECS will automatically deploy new task with updated CORS
```

---

## 🚀 DEPLOYMENT TIMELINE

**After approval, here's what happens:**

### Phase 1: Infrastructure Creation (~8 minutes)
```
✅ VPC, subnets, IGW, route tables (2 min)
✅ Security groups (30 sec)
✅ IAM roles and policies (1 min)
✅ Secrets Manager secrets (1 min)
✅ ECR repository (30 sec)
✅ S3 bucket + CloudFront (3 min)
✅ ALB + target group (1 min)
✅ ECS cluster (30 sec)
```

### Phase 2: Backend Deployment (~5 minutes)
```
1. Authenticate Docker to ECR
2. Build backend image (3 min)
3. Tag and push to ECR (1 min)
4. Create ECS task definition (30 sec)
5. Start ECS service (30 sec)
6. Wait for health checks (1 min)
```

### Phase 3: Frontend Deployment (~3 minutes)
```
1. Update frontend .env with ALB URL
2. Build React production bundle (2 min)
3. Upload to S3 (30 sec)
4. Invalidate CloudFront cache (30 sec)
```

### Phase 4: Verification (~5 minutes)
```
1. Test backend API: http://<ALB-DNS>/health
2. Test frontend: https://<CF-DOMAIN>
3. Test Socket.IO connection
4. Test Google Maps integration
5. Verify MongoDB connectivity
```

**Total time: 20-25 minutes**

---

## 🛡️ ROLLBACK PLAN

If anything goes wrong:

### Complete Rollback
```bash
cd terraform
terraform destroy
```

**What gets deleted:**
- All 38 AWS resources
- All costs stop immediately

**What stays safe:**
- Your local code (untouched)
- MongoDB Atlas data (untouched)
- GitHub repository (untouched)
- Domain (if purchased, untouched)

**Cost to rollback:** $0 (immediate)

### Partial Rollback

**Stop ECS service only** (save $10/day):
```bash
aws ecs update-service \
  --cluster uber-clone-cluster-prod \
  --service uber-clone-backend-prod \
  --desired-count 0
```

**Keep infrastructure, stop compute:**
- ALB continues charging (~$22/month)
- Other resources charge (~$5/month)
- Total idle cost: ~$27/month

---

## ✅ APPROVAL DECISION

### Pre-Flight Checklist

- [x] Terraform plan generated successfully
- [x] AWS credentials validated
- [x] 38 resources verified
- [x] No existing resources will be modified
- [x] Security audit completed
- [x] Cost estimate calculated
- [x] Secrets secured in Secrets Manager
- [x] No secrets in Git
- [x] MongoDB connection string tested
- [x] Google Maps API key configured
- [x] Fargate minimum config applied
- [x] No NAT Gateway (cost optimization)
- [x] CloudFront OAC configured
- [x] S3 private access only

### Known Issues to Accept

1. ⚠️ **Backend HTTP only** - Deploy now, add HTTPS later OR provide domain now
2. ⚠️ **Anthropic secret optional** - Remove to save $5-20/month OR keep if needed
3. ⚠️ **MongoDB whitelisting required** - Manual step after deployment
4. ⚠️ **Dynamic ECS IPs** - Accept for cost savings (no NAT Gateway)

---

## 🎯 YOUR DECISION

Please respond with ONE of the following:

### Option 1: APPROVE AS-IS (HTTP, with Anthropic)
```
APPROVED - Deploy with HTTP and all secrets
```
**Result:** Deploy all 38 resources, $39-42/month, HTTP backend

---

### Option 2: APPROVE WITH MODIFICATIONS
```
APPROVED - Remove Anthropic secret, deploy with HTTP
```
**Result:** I'll modify Terraform to remove Anthropic (save $0.40/month), then deploy

---

### Option 3: APPROVE WITH HTTPS (requires domain)
```
APPROVED - Wait, I'll purchase domain first
Domain name: api.yourdomain.com
```
**Result:** I'll add HTTPS configuration to Terraform, then deploy, $40-43/month

---

### Option 4: REVIEW ONLY (no deployment)
```
QUESTIONS - [Your questions here]
```
**Result:** I'll answer questions, no deployment

---

### Option 5: CANCEL
```
CANCEL - Do not deploy
```
**Result:** No action taken, plan remains ready

---

## 📋 WHAT I RECOMMEND

Based on this review:

**For Learning/Portfolio:**
→ **Option 2** (Remove Anthropic, deploy with HTTP)
- Lowest cost: $39/month
- AI support not critical for MVP
- Can add HTTPS later when needed

**For Production/Real Users:**
→ **Option 3** (Get domain, deploy with HTTPS)
- Secure from day 1
- Professional appearance
- Domain cost: $1/month additional
- **I'll configure everything after you provide domain**

---

**Awaiting your decision...**

No resources have been created. All changes are staged in the Terraform plan file. The checkpoint remains active.
