# 🎯 Uber Clone - Interview Demo Deployment Guide

**Purpose:** Deploy temporarily for interview demonstrations, then destroy to avoid ongoing costs  
**Architecture:** Netlify (Frontend) + Cloudflare Tunnel + AWS ECS (Backend)  
**Monthly Cost (Destroyed):** ~$1.25/month  
**Demo Cost (8 hours):** ~$0.30-0.50  

---

## 📊 Cost Analysis

### Per-Demo Cost (Interview Duration)

| Duration | ECS Fargate | Public IPv4 | CloudWatch | Total |
|----------|-------------|-------------|------------|-------|
| **4 hours** | $0.14 | $0.015 | $0.01 | **~$0.17** |
| **8 hours** | $0.28 | $0.03 | $0.01 | **~$0.32** |

**Calculation:**
- ECS Fargate (256 CPU, 512 MB): $0.0141/hour × 2 containers = $0.035/hour
- Public IPv4 address: $0.005/hour (new AWS pricing)
- CloudWatch Logs: ~$0.01 per session
- Data transfer: Negligible for demos

### Monthly Costs (Backend Destroyed)

| Resource | Cost | Purpose |
|----------|------|---------|
| ECR storage (~500 MB) | $0.05 | Store backend Docker image |
| Secrets Manager (3 secrets) | $1.20 | MongoDB, JWT, Google Maps keys |
| **Total** | **$1.25/month** | **Fixed cost with no active backend** |

**vs. Continuous Deployment:** Previous architecture was $35-38/month
- **Savings:** $33-37/month (96% reduction)
- **Cost for 10 interviews/year:** ~$3-5 total vs. $420/year continuous

---

## 🏗️ Architecture

```
┌──────────────────┐
│  Netlify CDN     │  Frontend (React + Vite)
│  FREE HTTPS      │  https://uber-clone-pratik.netlify.app
└────────┬─────────┘
         │ API Calls
         ▼
┌──────────────────────────────────┐
│ Cloudflare Quick Tunnel          │
│ FREE HTTPS (temporary)            │
│ https://xyz.trycloudflare.com    │
└────────┬─────────────────────────┘
         │ Secure tunnel
         ▼
┌───────────────────────────────────────────┐
│ ECS Fargate Task (AWS)                    │
│ ┌───────────────┬─────────────────┐       │
│ │ cloudflared   │ backend         │       │
│ │ (sidecar)     │ (Node.js)       │       │
│ │               │ localhost:4000  │       │
│ └───────────────┴─────────────────┘       │
│ ✅ No public port exposure                │
│ ✅ No ALB needed ($22/month savings)      │
└───────────────────┬───────────────────────┘
                    │
         ┌──────────┴─────────┐
         ▼                    ▼
   MongoDB Atlas      Google Maps API
   (Free M0)          (Free tier)
```

**Key Benefits:**
1. **No ALB:** Saves $22/month
2. **No public backend port:** More secure
3. **Free HTTPS:** Via Cloudflare tunnel
4. **On-demand:** Deploy only for interviews

---

## 🚀 Quick Start

### Prerequisites (One-Time Setup)

```powershell
# 1. AWS CLI configured
aws configure
# Region: ap-south-1
# Access key: (your credentials)

# 2. Docker Desktop running
docker --version

# 3. Netlify CLI installed
npm install -g netlify-cli
netlify login

# 4. Terraform available
# Already at: C:\Users\Pratik das\terraform\terraform.exe
```

---

## 📝 Deployment Workflow

### Step 1: Deploy Backend to AWS

```powershell
cd "C:\Users\Pratik das\Desktop\Uber project\Uber-Clone"

# Run deployment script
.\scripts\deploy.ps1
```

**What it does:**
1. ✅ Validates AWS credentials and Terraform
2. ✅ Shows infrastructure plan (26 resources)
3. ⏸️ **Asks for approval**
4. ✅ Creates VPC, ECS cluster, secrets
5. ✅ Builds and pushes Docker image to ECR
6. ✅ Starts ECS task with backend + cloudflared
7. ✅ Retrieves Cloudflare tunnel URL from logs
8. ✅ Saves tunnel URL for next steps

**Duration:** 8-10 minutes

**Output:**
```
Backend API URL: https://xyz-abc-123.trycloudflare.com
```

---

### Step 2: Deploy Frontend to Netlify

**Option A: Netlify CLI (Recommended)**

```powershell
cd frontend

# Create production environment file
echo "VITE_BASE_URL=https://xyz-abc-123.trycloudflare.com" > .env.production
echo "VITE_GOOGLE_MAPS_API_KEY=AIzaSyDGxDyXthIuoDX_RTY1E-sP9bs60LY5N_k" >> .env.production

# Build
npm run build

# Deploy
netlify deploy --prod --dir=dist
```

**Duration:** 2-3 minutes

---

**Option B: Netlify Dashboard**

1. Go to https://app.netlify.com
2. Connect GitHub repository
3. Configure:
   - Base directory: `frontend`
   - Build command: `npm run build`
   - Publish directory: `frontend/dist`
4. Add environment variables:
   - `VITE_BASE_URL`: `https://xyz-abc-123.trycloudflare.com`
   - `VITE_GOOGLE_MAPS_API_KEY`: `AIzaSyDGxDyXthIuoDX_RTY1E-sP9bs60LY5N_k`
5. Deploy

---

### Step 3: Update CORS

```powershell
# Edit terraform/terraform.tfvars
# Change:
cors_origins = "https://your-app-name.netlify.app,http://localhost:5173"

# Apply change
cd terraform
terraform plan -out=tfplan
terraform apply tfplan
```

**Duration:** 2 minutes (ECS updates automatically)

---

### Step 4: Verify Deployment

```powershell
.\scripts\verify.ps1
```

**Tests:**
- ✅ Backend health endpoint
- ✅ HTTPS connection
- ✅ CORS configuration
- ✅ ECS task status
- ✅ MongoDB connectivity
- ✅ Secrets Manager access

---

### Step 5: Demonstrate

**Your URLs:**
- Frontend: `https://your-app-name.netlify.app`
- Backend: `https://xyz-abc-123.trycloudflare.com`

**Features to demo:**
1. User registration/login
2. Captain registration
3. Real-time ride booking
4. Google Maps integration
5. Socket.IO location updates
6. JWT authentication

---

### Step 6: Destroy After Interview

```powershell
.\scripts\destroy.ps1
```

**Confirmation required:** Type `destroy` to confirm

**What it destroys:**
- ✅ ECS cluster, service, tasks
- ✅ VPC, subnets, security groups
- ✅ IAM roles

**What it preserves:**
- ✅ Source code
- ✅ Terraform files
- ✅ MongoDB database
- ✅ ECR images (optional: use `-DeleteECR` to remove)
- ✅ Secrets Manager secrets

**Duration:** 3-5 minutes

**Result:** Billing drops to ~$1.25/month

---

## 🔄 Redeploy Before Next Interview

```powershell
# Same as first deployment
.\scripts\deploy.ps1

# Get new tunnel URL from output
# Update Netlify environment variable
# Redeploy frontend
```

**Note:** Cloudflare tunnel URL changes each time. Update Netlify accordingly.

---

## 📦 Resource Inventory

### AWS Resources Created (26 total)

**VPC & Networking (7)**
1. VPC (10.0.0.0/16)
2. Internet Gateway
3. Public Subnet 1 (ap-south-1a)
4. Public Subnet 2 (ap-south-1b)
5. Route Table
6. Route Association 1
7. Route Association 2

**Security (1)**
8. ECS Tasks Security Group (no inbound rules, outbound only)

**Secrets (6)**
9-11. MongoDB secret + version
12-14. JWT secret + version
15-17. Google Maps secret + version

**IAM (5)**
18. ECS Task Execution Role
19. ECS Task Role
20. Secrets Access Policy
21. Task Execution Policy Attachment
22. Secrets Policy Attachment

**Container Registry (2)**
23. ECR Repository
24. Lifecycle Policy (keep 5 images)

**Compute (4)**
25. ECS Cluster
26. Capacity Providers
27. Task Definition (backend + cloudflared sidec ar)
28. ECS Service

**Logging (1)**
29. CloudWatch Log Group (7-day retention)

**Removed (vs. previous architecture):**
- ❌ Application Load Balancer (saves $22/month)
- ❌ ALB Target Group
- ❌ ALB Listeners
- ❌ S3 Bucket (using Netlify)
- ❌ CloudFront Distribution (using Netlify)

---

## 🔐 Security Notes

### ✅ Secure

1. **Backend port 4000 NOT exposed publicly**
   - Security group has NO inbound rules
   - Only accessible via Cloudflare tunnel

2. **HTTPS everywhere**
   - Netlify: Free Let's Encrypt SSL
   - Cloudflare tunnel: TLS encrypted

3. **Secrets management**
   - All credentials in AWS Secrets Manager
   - Never in environment variables
   - Never in Git

4. **Network isolation**
   - Backend on private container network
   - Only outbound access to:
     - MongoDB Atlas (TLS)
     - Google Maps API (HTTPS)
     - Cloudflare (HTTPS)
     - ECR (HTTPS)

### ⚠️ Limitations

1. **Cloudflare tunnel URL is temporary**
   - Changes on each deployment
   - Only suitable for demos
   - Not for production use

2. **MongoDB Atlas IP whitelisting**
   - Add ECS task public IP to Atlas whitelist
   - Or use `0.0.0.0/0` (less secure but acceptable for demos)
   - Get IP: `aws ec2 describe-network-interfaces --region ap-south-1`

3. **Frontend environment updates**
   - Must manually update Netlify env var after each backend deployment
   - Automate with Netlify API if deploying frequently

---

## 🐛 Troubleshooting

### Backend not starting

```powershell
# Check ECS logs
aws logs tail /ecs/uber-clone-prod --follow --region ap-south-1

# Check task status
aws ecs describe-services --cluster uber-clone-cluster-prod --services uber-clone-backend-prod --region ap-south-1
```

### Cannot find tunnel URL

```powershell
# Manual log search
aws logs filter-log-events `
  --log-group-name /ecs/uber-clone-prod `
  --filter-pattern "trycloudflare.com" `
  --region ap-south-1

# Wait 1-2 minutes for cloudflared to establish tunnel
```

### MongoDB connection refused

```powershell
# 1. Get ECS task public IP
aws ecs list-tasks --cluster uber-clone-cluster-prod --region ap-south-1
aws ecs describe-tasks --cluster uber-clone-cluster-prod --tasks <TASK-ARN> --region ap-south-1

# 2. Add IP to MongoDB Atlas Network Access
# Go to: https://cloud.mongodb.com
# Network Access → Add IP Address
```

### CORS errors in browser

```powershell
# Update terraform.tfvars with actual Netlify URL
cors_origins = "https://your-actual-netlify-url.netlify.app,http://localhost:5173"

# Apply
cd terraform
terraform plan -out=tfplan
terraform apply tfplan
```

### Socket.IO not connecting

- Check CORS configuration includes Netlify URL
- Verify backend logs show Socket.IO initialization
- Test with browser dev tools → Network → WS tab

---

## 💡 Tips for Interview

### Before Demo

1. **Deploy 30 minutes early**
   - Allows time for troubleshooting
   - Verify all features working

2. **Test critical flows**
   ```powershell
   .\scripts\verify.ps1
   ```

3. **Have backup plan**
   - Keep local development running
   - Record demo video as backup

### During Demo

1. **Start with architecture**
   - Show Terraform code
   - Explain cost optimization
   - Mention on-demand deployment strategy

2. **Demonstrate features**
   - User/Captain registration
   - Real-time ride booking
   - Google Maps integration
   - WebSocket updates

3. **Show DevOps skills**
   - GitHub Actions CI/CD
   - Docker containerization
   - Terraform IaC
   - AWS ECS/Fargate
   - Automated deployment scripts

### After Demo

```powershell
# Destroy immediately to stop billing
.\scripts\destroy.ps1
```

---

## 📊 Cost Comparison

| Scenario | Monthly Cost | Use Case |
|----------|--------------|----------|
| **Previous (always-on)** | $35-38 | Continuous availability |
| **On-demand (10 demos/year)** | $1.25 + $3 demos = **$4.25/year** | Portfolio/interviews |
| **Savings** | **$416/year (99%)** | Perfect for job search |

---

## 📞 Quick Reference

### Deploy
```powershell
.\scripts\deploy.ps1
```

### Verify
```powershell
.\scripts\verify.ps1
```

### Destroy
```powershell
.\scripts\destroy.ps1
```

### Get tunnel URL
```powershell
aws logs tail /ecs/uber-clone-prod --follow --filter-pattern "trycloudflare.com" --region ap-south-1
```

### Check costs
```powershell
# AWS Cost Explorer
aws ce get-cost-and-usage `
  --time-period Start=2024-12-01,End=2024-12-11 `
  --granularity DAILY `
  --metrics UnblendedCost `
  --region ap-south-1
```

---

## ✅ Deployment Checklist

**Before Interview:**
- [ ] AWS CLI configured (ap-south-1)
- [ ] Docker Desktop running
- [ ] Netlify CLI installed
- [ ] MongoDB Atlas cluster active
- [ ] Run `.\scripts\deploy.ps1`
- [ ] Update Netlify environment variable
- [ ] Redeploy frontend
- [ ] Run `.\scripts\verify.ps1`
- [ ] Test all features manually

**After Interview:**
- [ ] Run `.\scripts\destroy.ps1`
- [ ] Verify no running ECS tasks
- [ ] Check AWS billing dashboard
- [ ] Document any issues for next time

---

## 🎓 What This Demonstrates

**To Interviewers:**

1. **Cost Optimization**
   - 99% cost reduction through on-demand deployment
   - Understanding of AWS pricing models
   - Strategic use of free tiers (Netlify, Cloudflare)

2. **DevOps Skills**
   - Infrastructure as Code (Terraform)
   - Containerization (Docker, ECS)
   - CI/CD automation (PowerShell scripts)
   - Multi-cloud architecture

3. **Security Best Practices**
   - No public backend exposure
   - Secrets management
   - HTTPS everywhere
   - Principle of least privilege

4. **Full-Stack Architecture**
   - React frontend (Vite, Tailwind)
   - Node.js backend (Express, Socket.IO)
   - Real-time features (WebSockets)
   - MongoDB Atlas database
   - Google Maps integration

---

**Ready to deploy!** 🚀

