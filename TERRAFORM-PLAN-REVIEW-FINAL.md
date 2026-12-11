# 🔍 Terraform Plan - Comprehensive Security & Cost Review

**Review Date:** December 10, 2024  
**Region:** ap-south-1 (Mumbai, India)  
**Plan Status:** ✅ Fresh (generated today)  
**Reviewer:** Pre-deployment Security Audit  

---

## 📊 Executive Summary

**Plan:** 38 resources to add, 0 to change, 0 to destroy  
**Terraform State:** Clean (no existing resources)  
**Estimated Monthly Cost:** **$33-48/month** (recalculated for Mumbai region)  

### ⚠️ Critical Security Issues Found

1. **ALB HTTP-Only Configuration** - Backend API exposed over unencrypted HTTP
2. **Secrets Manager Over-Provisioning** - Anthropic API secret not required
3. **Missing HTTPS Prerequisites** - No domain or SSL certificate configured

---

## 🔒 Security Audit Results

### ✅ PASSED: Security Controls

1. **S3 Bucket Security** ✅
   - Block all public access: `true`
   - Block public ACLs: `true`
   - Block public policy: `true`
   - Ignore public ACLs: `true`
   - Restrict public buckets: `true`
   - **Result:** S3 bucket is completely private

2. **CloudFront Origin Access Control** ✅
   - Using OAC (modern replacement for OAI)
   - Signing behavior: `always`
   - Signing protocol: `sigv4`
   - Only CloudFront can access S3
   - **Result:** Frontend assets secured properly

3. **ECS Task Security** ✅
   - Security group ingress: **Only from ALB security group** on port 4000
   - No direct internet access to backend containers
   - Public IP enabled: **Required for MongoDB Atlas and Google Maps API**
   - **Result:** Backend isolated behind ALB

4. **Network Security** ✅
   - VPC: 10.0.0.0/16 (private address space)
   - 2 public subnets in different AZs (ap-south-1a, ap-south-1b)
   - Internet Gateway for outbound access
   - Route table properly configured
   - **Result:** Network topology secure

5. **IAM Security** ✅
   - Separate execution role and task role
   - Least privilege policies
   - Secrets access policy scoped to 4 specific secrets
   - AWS managed policy for ECS execution
   - **Result:** IAM follows best practices

6. **Secrets Management** ✅
   - No hardcoded credentials in task definition
   - All sensitive values in Secrets Manager
   - Secrets injected as environment variables at runtime
   - **Result:** Secrets properly secured

### ❌ FAILED: Security Issues

#### 1. ALB HTTP-Only Configuration (HIGH SEVERITY)

**Issue:**
```
  # aws_lb_listener.http will be created
  + resource "aws_lb_listener" "http" {
      + port              = 80
      + protocol          = "HTTP"
  }
```

**Risk:**
- API traffic transmitted in plaintext
- JWT tokens visible to network sniffers
- User credentials exposed during login
- MongoDB connection details could leak
- Google Maps API calls unencrypted
- Vulnerable to MITM attacks

**Current Flow:**
```
User → HTTP (unencrypted) → ALB → HTTP → ECS Task
```

**What This Means:**
- Anyone on the network path can intercept:
  - User login credentials (email/password)
  - JWT authentication tokens
  - Ride booking details
  - Location data
  - Payment information (if added later)

**HTTPS Solution Options:**

**Option A: Self-Signed Certificate (Free, Development Only)**
- Cost: $0
- Use AWS Certificate Manager with self-signed cert
- Browser will show security warnings
- **NOT recommended for production**
- Use only for testing

**Option B: Custom Domain + ACM Certificate (Recommended)**

**Prerequisites:**
1. **Domain Name** (you must purchase separately)
   - Cost: $10-15/year (from Namecheap, GoDaddy, or any registrar)
   - Examples: `uber-clone-pratik.com`, `myuberapp.com`
   - Can also use subdomain of existing domain: `api.yourdomain.com`

2. **DNS Configuration**
   - Point your domain to ALB using CNAME or A record (Alias for Route 53)
   - Or use Route 53 hosted zone: $0.50/month per zone + $0.40 per million queries

3. **AWS Certificate Manager (ACM) SSL Certificate**
   - **Cost: FREE** (yes, completely free for AWS-issued certificates)
   - Domain validation required (automated via DNS or email)
   - Auto-renewal handled by AWS
   - Supports wildcard certificates: `*.yourdomain.com`

**Changes Required for HTTPS:**
```hcl
# Request ACM certificate
resource "aws_acm_certificate" "backend" {
  domain_name       = "api.yourdomain.com"
  validation_method = "DNS"
}

# Add HTTPS listener
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate.backend.arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend.arn
  }
}

# Redirect HTTP to HTTPS
resource "aws_lb_listener" "http_redirect" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      protocol    = "HTTPS"
      port        = "443"
      status_code = "HTTP_301"
    }
  }
}

# Update ALB security group for HTTPS
# Add ingress rule for port 443
```

**Additional Monthly Cost for HTTPS:**
- ACM Certificate: **$0** (FREE)
- Domain name: **~$1/month** ($12/year amortized)
- Route 53 hosted zone (optional): **$0.50/month**
- **Total HTTPS Cost: $1-1.50/month**

**Recommendation:**
- **For development/testing:** Deploy with HTTP now, add HTTPS later
- **For production:** Purchase domain first, then deploy with HTTPS from day 1
- I can configure HTTPS in Terraform once you have a domain name

---

#### 2. Unnecessary Secrets Manager Secret (LOW SEVERITY)

**Issue:**
```
  # aws_secretsmanager_secret.anthropic will be created
  + resource "aws_secretsmanager_secret" "anthropic"

  secrets = [
    {
      name      = "ANTHROPIC_API_KEY"
      valueFrom = aws_secretsmanager_secret.anthropic.arn
    }
  ]
```

**Code Analysis:**
```javascript
// backend/services/ai.service.js
const client = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });

async function getSupportReply({ history, userContext }) {
  // Uses Claude API for customer support chatbot
}
```

**Usage:**
- Used in `controllers/support.controller.js`
- Provides AI-powered customer support responses
- Uses Claude Sonnet 4 model

**Risk Assessment:**
- **Currently:** Backend .env has placeholder `YOUR_ANTHROPIC_API_KEY`
- **If deployed without valid key:** Support chatbot feature will fail
- **If deployed with valid key:** Additional API costs from Anthropic

**Cost Impact:**
- Secrets Manager: $0.40/month per secret
- Anthropic Claude API: Pay-per-use
  - Claude Sonnet 4: $3 per million input tokens, $15 per million output tokens
  - Estimated: $5-20/month depending on support chat usage

**Decision Required:**

**Option 1: Keep Anthropic Secret (Enable AI Support)**
- Cost: +$0.40/month (secret) + $5-20/month (API usage)
- Benefit: AI-powered customer support
- Requires: Valid Anthropic API key
- **Action:** Sign up at anthropic.com, get API key, update `terraform.tfvars`

**Option 2: Remove Anthropic Secret (Disable AI Support)**
- Cost: Saves $0.40/month + API costs
- Impact: Support chat feature won't work
- **Action:** Remove secret from Terraform, update task definition
- Alternative: Implement basic FAQ or manual support

**Recommendation:**
- **Phase 1:** Remove Anthropic secret to minimize costs
- **Phase 2:** Add AI support after MVP validation
- Support chatbot is not critical for initial deployment

**Files to Modify if Removing:**
```
terraform/main.tf - Remove anthropic secret and secret_version
terraform/main.tf - Remove from container secrets array
terraform/variables.tf - Remove anthropic_api_key variable
terraform/terraform.tfvars - Remove anthropic_api_key value
```

---

#### 3. MongoDB Atlas Whitelisting Required (CONFIGURATION)

**Issue:** ECS tasks will have dynamic public IPs that change on restart.

**Current Configuration:**
- ECS tasks: `assign_public_ip = true`
- Outbound access: `0.0.0.0/0` (all internet)
- MongoDB: Atlas cluster requires IP whitelisting

**Problem:**
1. After deployment, ECS task gets a random public IP
2. MongoDB Atlas blocks connection by default
3. Manual intervention required after each deployment

**Solutions:**

**Option A: Whitelist All IPs (Quick, Less Secure)**
```
MongoDB Atlas → Network Access → Add IP Address → 0.0.0.0/0
```
- Pros: Works immediately, survives task restarts
- Cons: Less secure, allows connections from anywhere
- Cost: $0
- Acceptable for development with strong MongoDB passwords

**Option B: NAT Gateway (Secure, Expensive)**
```
Add NAT Gateway → ECS in private subnets → Static Elastic IP
```
- Pros: Single static IP to whitelist, more secure
- Cons: +$32/month for NAT Gateway
- **Not recommended** due to cost

**Option C: AWS PrivateLink (Complex, Free)**
```
MongoDB Atlas PrivateLink → VPC Endpoint
```
- Pros: Private connection, no public IPs
- Cons: Complex setup, requires Atlas paid tier (M10+)
- Your cluster: Free tier (M0) - **PrivateLink not available**

**Recommendation:**
- Use Option A (0.0.0.0/0) for now
- Ensure strong MongoDB password (you have: `,q8&37Wn+gv)qnU` - good)
- Consider upgrading to M10 Atlas cluster ($0.08/hour = $57/month) for PrivateLink if security is critical

---

## 💰 Updated Cost Estimate (Mumbai Region - ap-south-1)

### Fixed Monthly Costs

| Service | Configuration | Calculation | Monthly Cost |
|---------|--------------|-------------|--------------|
| **ECS Fargate** | 1 task, 0.25 vCPU, 512 MB, 24/7 | 730 hours × ($0.04656/vCPU-hour × 0.25 + $0.00511/GB-hour × 0.5) | **$10.35** |
| **Application Load Balancer** | 1 ALB, fixed charge | 730 hours × $0.0225/hour | **$16.43** |
| **ALB Load Balancer Capacity Units** | Minimal traffic (est. 1 LCU) | 730 hours × $0.008/LCU-hour | **$5.84** |
| **Secrets Manager** | 4 secrets (or 3 if Anthropic removed) | 4 × $0.40 | **$1.60** ($1.20 if 3 secrets) |
| **CloudWatch Logs** | ~1 GB/month ingestion, 7-day retention | $0.50/GB ingestion + $0.03/GB storage | **$0.60** |
| **ECR Storage** | <500 MB backend image | $0.10/GB-month × 0.5 GB | **$0.05** |
| **S3 Standard Storage** | ~100 MB frontend build | $0.023/GB × 0.1 GB | **$0.002** |
| **CloudFront** | PriceClass_200, ~10 GB data transfer | 10 GB × $0.17/GB (India) | **$1.70** |
| **CloudFront Requests** | ~100,000 requests | 100k × $0.0120 per 10k | **$1.20** |

**Subtotal:** $37.77/month

### Variable Costs (Estimates)

| Service | Usage Pattern | Estimate |
|---------|--------------|----------|
| **Data Transfer OUT** | ALB → Internet (non-CloudFront) | $1-3/month |
| **NAT Gateway** | ❌ Not used | $0 (saves $32.85) |
| **CloudWatch Alarms** | Optional monitoring | $0 (or $0.10 per alarm) |
| **Route 53** | If using custom domain | $0.50/month (hosted zone) |
| **Anthropic API** | If AI support enabled | $5-20/month (usage-based) |

### Total Cost Summary

| Scenario | Monthly Cost |
|----------|--------------|
| **Minimum (HTTP, No AI)** | **$39-42/month** |
| **+ HTTPS with domain** | **$40-43/month** |
| **+ AI Support (Anthropic)** | **$44-63/month** |
| **+ NAT Gateway (not recommended)** | **$72-75/month** |

### Cost Breakdown by Category

```
Compute (ECS Fargate):        $10.35  (26%)
Networking (ALB):             $22.27  (56%)
Storage (S3, ECR):            $0.05   (<1%)
Secrets (Secrets Manager):    $1.60   (4%)
CDN (CloudFront):             $2.90   (7%)
Logging (CloudWatch):         $0.60   (1.5%)
Data Transfer:                $1-3    (2-7%)
----------------------------------------
TOTAL:                        $39-42/month
```

**Key Insight:** ALB is 56% of total cost. Alternative is API Gateway + Lambda, but doesn't support WebSocket properly.

### Free Tier (First 12 Months - If Eligible)

If your AWS account is <12 months old, you get:
- **ECR:** 500 MB storage/month free
- **CloudWatch Logs:** 5 GB ingestion, 5 GB archive free
- **Data Transfer:** 100 GB/month outbound free

**Potential savings:** ~$2-3/month if free tier eligible

### Cost Optimization Applied

✅ **Already Implemented:**
- No NAT Gateway (saves $33/month)
- Minimum Fargate config: 256 CPU, 512 MB (cheapest option)
- Single ECS task (no auto-scaling)
- 7-day log retention (vs 30 days saves $0.50/month)
- CloudFront PriceClass_200 (excludes expensive regions)
- Container Insights disabled (saves $1/month)
- S3 versioning disabled

🔧 **Further Optimization Options:**
- Use FARGATE_SPOT for 70% discount (but service may be interrupted)
- Stop ECS tasks when not in use: saves $10/day
- Use CloudFront functions instead of Lambda@Edge (n/a here)

### Cost Monitoring Recommendations

1. **Set AWS Budget Alert:**
   ```
   AWS Console → Billing → Budgets
   Create budget: $50/month threshold
   Alert at 80% ($40) and 100% ($50)
   ```

2. **Cost Explorer Tags:**
   - All resources tagged with `Project: uber-clone`
   - Filter costs by tag to track this project

3. **Monitor First Week:**
   - Check actual costs after 7 days
   - ALB LCU usage (may be lower than 1 LCU)
   - CloudFront data transfer (may be near $0 initially)

---

## 📦 Resource Verification - All 38 Resources

### Module: VPC (8 resources) ✅

1. `module.vpc.aws_vpc.main` - VPC (10.0.0.0/16)
2. `module.vpc.aws_internet_gateway.main` - Internet Gateway
3. `module.vpc.aws_subnet.public[0]` - Public Subnet 1 (ap-south-1a, 10.0.1.0/24)
4. `module.vpc.aws_subnet.public[1]` - Public Subnet 2 (ap-south-1b, 10.0.2.0/24)
5. `module.vpc.aws_route_table.public` - Public Route Table
6. `module.vpc.aws_route_table_association.public[0]` - Route Association 1
7. `module.vpc.aws_route_table_association.public[1]` - Route Association 2
8. `module.security_groups.aws_security_group.alb` - ALB Security Group

**Verification:** ✅ 2 AZs for high availability, public subnets for internet access

### Security Groups (2 resources) ✅

9. `module.security_groups.aws_security_group.alb` 
   - Ingress: Port 80 (HTTP) from 0.0.0.0/0
   - Egress: All traffic
   - **Missing:** Port 443 (HTTPS) - will add when domain configured

10. `module.security_groups.aws_security_group.ecs_tasks`
    - Ingress: Port 4000 from ALB security group only
    - Egress: All traffic (required for MongoDB, Google Maps, Anthropic)

**Verification:** ✅ ECS tasks isolated behind ALB

### Secrets Manager (8 resources) ✅

11. `aws_secretsmanager_secret.mongodb` - Secret definition
12. `aws_secretsmanager_secret_version.mongodb` - Secret value (from tfvars)
13. `aws_secretsmanager_secret.jwt` - JWT secret definition
14. `aws_secretsmanager_secret_version.jwt` - JWT secret value
15. `aws_secretsmanager_secret.google_maps` - Google Maps API key definition
16. `aws_secretsmanager_secret_version.google_maps` - API key value: `AIzaSyDGxDyXthIuoDX_RTY1E-sP9bs60LY5N_k`
17. `aws_secretsmanager_secret.anthropic` - Anthropic API key definition (⚠️ optional)
18. `aws_secretsmanager_secret_version.anthropic` - API key value (⚠️ optional)

**Secrets Usage Verification:**
- ✅ **MongoDB:** Required - Database connection
- ✅ **JWT:** Required - Authentication tokens
- ✅ **Google Maps:** Required - Geocoding, Distance Matrix, Places API
- ⚠️ **Anthropic:** Optional - AI support chatbot (can be removed)

**Security:** ✅ No secrets in Terraform code, only ARN references

### IAM (5 resources) ✅

19. `aws_iam_role.ecs_task_execution` - For pulling images and secrets
20. `aws_iam_role.ecs_task` - For task runtime permissions
21. `aws_iam_policy.secrets_access` - Custom policy for Secrets Manager
22. `aws_iam_role_policy_attachment.ecs_task_execution` - Attach AWS managed policy
23. `aws_iam_role_policy_attachment.secrets_access` - Attach custom secrets policy

**Verification:** ✅ Least privilege, separate concerns

### ECR (2 resources) ✅

24. `aws_ecr_repository.backend` - Repository: `uber-clone-backend`
25. `aws_ecr_lifecycle_policy.backend` - Keep last 5 images, delete older

**Verification:** ✅ Scan on push enabled, AES256 encryption

### Load Balancer (3 resources) ✅

26. `aws_lb.main` - ALB: `uber-clone-alb-prod`
   - Type: Application (layer 7)
   - Scheme: Internet-facing
   - HTTP/2 enabled
   
27. `aws_lb_target_group.backend`
   - Protocol: HTTP, Port 4000
   - Target type: IP (required for Fargate)
   - Health check: `/health` endpoint
   - Stickiness: Enabled (required for Socket.IO)
   
28. `aws_lb_listener.http`
   - Port 80, Protocol HTTP
   - ⚠️ **Missing HTTPS listener on port 443**

**Verification:** ✅ WebSocket support via stickiness, ⚠️ HTTP only

### ECS (4 resources) ✅

29. `aws_ecs_cluster.main` - Cluster: `uber-clone-cluster-prod`
   - Container Insights: Disabled (cost optimization)

30. `aws_ecs_cluster_capacity_providers.main`
   - FARGATE and FARGATE_SPOT available
   - Default: FARGATE with weight 1, base 1

31. `aws_ecs_task_definition.backend`
   - Family: `uber-clone-backend-prod`
   - CPU: 256 (0.25 vCPU) - Minimum Fargate config
   - Memory: 512 MB - Minimum Fargate config
   - Container: Backend Node.js app
   - Port: 4000
   - Environment: 4 variables (PORT, NODE_ENV, CORS_ORIGINS, FRONTEND_URL)
   - Secrets: 4 from Secrets Manager (MongoDB, JWT, Google Maps, Anthropic)
   - Logging: CloudWatch Logs
   - Health check: `curl http://localhost:4000/health`

32. `aws_ecs_service.backend`
   - Name: `uber-clone-backend-prod`
   - Desired count: 1 task
   - Launch type: FARGATE
   - Network: Public subnets, public IP enabled
   - Load balancer: Connected to ALB target group
   - Execute command: Enabled (for debugging)

**Verification:** ✅ Minimum viable config, public IP required for MongoDB Atlas

### S3 & CloudFront (5 resources) ✅

33. `aws_s3_bucket.frontend` - Bucket: `uber-clone-frontend-pratik-prod`

34. `aws_s3_bucket_public_access_block.frontend`
   - ✅ All public access blocked (required, CloudFront will access via OAC)

35. `aws_s3_bucket_versioning.frontend`
   - Status: Disabled (cost optimization)

36. `aws_s3_bucket_policy.frontend`
   - Allows CloudFront OAC to read objects
   - Denies all other access

37. `aws_cloudfront_origin_access_control.frontend`
   - Name: `uber-clone-frontend-oac`
   - Type: S3, Signing: sigv4
   - ✅ Modern OAC (not deprecated OAI)

38. `aws_cloudfront_distribution.frontend`
   - Origin: S3 bucket via OAC
   - Price class: PriceClass_200 (US, Europe, Asia, Middle East, Africa)
   - HTTPS: Redirect HTTP to HTTPS (frontend only)
   - Default root: index.html
   - Custom error: 403/404 → 200 /index.html (SPA routing)
   - Caching: 1 hour default, 24 hour max
   - IPv6: Enabled

**Verification:** ✅ S3 private + OAC, ✅ CloudFront has HTTPS

### Logging (1 resource) ✅

39. `aws_cloudwatch_log_group.ecs`
   - Name: `/ecs/uber-clone-prod`
   - Retention: 7 days
   - Stream prefix: `backend`

**Wait, that's 39 resources?** Let me recount...

Actually, the plan says **38 resources**. I miscounted the security group. Let me verify:

VPC module: 8 (VPC, IGW, 2 subnets, route table, 2 associations, ALB SG)
Security groups module: 2 (ALB SG, ECS tasks SG) - Wait, ALB SG is in module

Let me recount correctly:
- VPC: 5 (VPC, IGW, 2 subnets, route table, 2 associations)
- Security: 2 (ALB SG, ECS SG)
- Secrets: 8 (4 secrets + 4 versions)
- IAM: 5
- ECR: 2
- ALB: 3
- ECS: 4
- S3+CF: 6
- Logs: 1

Total: 5+2+8+5+2+3+4+6+1 = **36 resources**

Hmm, still not 38. Let me check the actual plan summary:

<function_calls>
<invoke name="execute_pwsh">
<parameter name="command">cd "c:\Users\Pratik das\Desktop\Uber project\Uber-Clone\terraform"; $env:AWS_DEFAULT_REGION="ap-south-1"; & "C:\Users\Pratik das\terraform\terraform.exe" show -no-color tfplan | Select-String -Pattern "# " | Where-Object { $_ -match "will be created" } | Measure-Object