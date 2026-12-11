# Uber Clone - Interview Demo Deployment Script
# Deploys infrastructure to AWS for temporary demonstrations
# Usage: .\scripts\deploy.ps1

param(
    [switch]$SkipApproval = $false
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$TerraformDir = Join-Path $ProjectRoot "terraform"
$BackendDir = Join-Path $ProjectRoot "backend"

# Set AWS CLI path (handle case where PATH not updated in this session)
$awsCli = "aws"
$awsCliFullPath = "C:\Users\Pratik das\AppData\Local\Programs\Amazon\AWSCLIV2\aws.exe"
if (Test-Path $awsCliFullPath) {
    Set-Alias -Name aws -Value $awsCliFullPath -Scope Script
}

Write-Host "===============================================" -ForegroundColor Cyan
Write-Host "  Uber Clone - Interview Demo Deployment" -ForegroundColor Cyan
Write-Host "===============================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Check prerequisites
Write-Host "[1/9] Checking prerequisites..." -ForegroundColor Yellow

# Check AWS CLI
try {
    $awsIdentity = aws sts get-caller-identity --output json 2>&1 | ConvertFrom-Json
    Write-Host "OK AWS CLI authenticated as: $($awsIdentity.Arn)" -ForegroundColor Green
} catch {
    Write-Host "ERROR AWS CLI not configured. Run 'aws configure' first." -ForegroundColor Red
    exit 1
}

# Check Terraform
if (!(Test-Path "C:\Users\Pratik das\terraform\terraform.exe")) {
    Write-Host "ERROR Terraform not found at expected path" -ForegroundColor Red
    exit 1
}
Write-Host "OK Terraform found" -ForegroundColor Green

# Check Docker
try {
    docker --version | Out-Null
    Write-Host "OK Docker available" -ForegroundColor Green
} catch {
    Write-Host "ERROR Docker not running. Start Docker Desktop first." -ForegroundColor Red
    exit 1
}

# Check Netlify CLI
try {
    netlify --version | Out-Null
    Write-Host "OK Netlify CLI available" -ForegroundColor Green
} catch {
    Write-Host "WARN Netlify CLI not found. Install with: npm install -g netlify-cli" -ForegroundColor Yellow
    Write-Host "  You'll need this later to deploy the frontend." -ForegroundColor Yellow
}

Write-Host ""

# Step 2: Validate Terraform
Write-Host "[2/9] Validating Terraform configuration..." -ForegroundColor Yellow
Push-Location $TerraformDir
try {
    $env:AWS_DEFAULT_REGION = "ap-south-1"
    & "C:\Users\Pratik das\terraform\terraform.exe" validate
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform validation failed"
    }
    Write-Host "OK Terraform configuration valid" -ForegroundColor Green
} finally {
    Pop-Location
}
Write-Host ""

# Step 3: Show Terraform plan
Write-Host "[3/9] Generating Terraform plan..." -ForegroundColor Yellow
Push-Location $TerraformDir
try {
    $env:AWS_DEFAULT_REGION = "ap-south-1"
    & "C:\Users\Pratik das\terraform\terraform.exe" plan -out=tfplan
    
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform plan failed"
    }
    
    Write-Host ""
    Write-Host "OK Terraform plan generated" -ForegroundColor Green
    Write-Host ""
    
    # Show summary
    $planOutput = & "C:\Users\Pratik das\terraform\terraform.exe" show tfplan | Out-String
    if ($planOutput -match "Plan: (\d+) to add") {
        Write-Host "Resources to create: $($Matches[1])" -ForegroundColor Cyan
    }
    
    Write-Host ""
    Write-Host "ESTIMATED COST FOR 8-HOUR DEMO: ~`$0.30-0.50" -ForegroundColor Yellow
    Write-Host "  - ECS Fargate (8 hours): ~`$0.28"
    Write-Host "  - Public IPv4 (8 hours): ~`$0.03"
    Write-Host "  - CloudWatch Logs: ~`$0.01"
    Write-Host "  - ECR Storage (persistent): ~`$0.05/month"
    Write-Host "  - Secrets Manager (persistent): ~`$1.20/month"
    Write-Host ""
    Write-Host "PERSISTENT MONTHLY COST (backend destroyed): ~`$1.25/month" -ForegroundColor Cyan
    Write-Host ""
} finally {
    Pop-Location
}

# Step 4: Approval checkpoint
if (!$SkipApproval) {
    Write-Host "===========================================" -ForegroundColor Yellow
    Write-Host " APPROVAL REQUIRED" -ForegroundColor Yellow
    Write-Host "===========================================" -ForegroundColor Yellow
    Write-Host ""
    $response = Read-Host "Deploy infrastructure to AWS? (yes/no)"
    if ($response -ne "yes") {
        Write-Host "Deployment cancelled" -ForegroundColor Red
        exit 0
    }
}

Write-Host ""

# Step 5: Apply Terraform
Write-Host "[4/9] Creating AWS infrastructure..." -ForegroundColor Yellow
Push-Location $TerraformDir
try {
    $env:AWS_DEFAULT_REGION = "ap-south-1"
    & "C:\Users\Pratik das\terraform\terraform.exe" apply tfplan
    
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform apply failed"
    }
    
    Write-Host "OK Infrastructure created" -ForegroundColor Green
} finally {
    Pop-Location
}
Write-Host ""

# Step 6: Get ECR repository URL
Write-Host "[5/9] Getting ECR repository URL..." -ForegroundColor Yellow
Push-Location $TerraformDir
try {
    $ecrUrl = & "C:\Users\Pratik das\terraform\terraform.exe" output -raw ecr_repository_url
    Write-Host "OK ECR URL: $ecrUrl" -ForegroundColor Green
} finally {
    Pop-Location
}
Write-Host ""

# Step 7: Build and push Docker image
Write-Host "[6/9] Building and pushing backend Docker image..." -ForegroundColor Yellow
Push-Location $BackendDir
try {
    # Authenticate Docker to ECR
    Write-Host "  Authenticating to ECR..."
    $region = "ap-south-1"
    aws ecr get-login-password --region $region | docker login --username AWS --password-stdin $ecrUrl.Split('/')[0]
    
    # Build image
    Write-Host "  Building Docker image..."
    docker build -t uber-clone-backend:latest .
    
    if ($LASTEXITCODE -ne 0) {
        throw "Docker build failed"
    }
    
    # Tag image
    Write-Host "  Tagging image..."
    docker tag uber-clone-backend:latest "${ecrUrl}:latest"
    
    # Push image
    Write-Host "  Pushing to ECR..."
    docker push "${ecrUrl}:latest"
    
    if ($LASTEXITCODE -ne 0) {
        throw "Docker push failed"
    }
    
    Write-Host "OK Backend image pushed to ECR" -ForegroundColor Green
} finally {
    Pop-Location
}
Write-Host ""

# Step 8: Wait for ECS task to start
Write-Host "[7/9] Waiting for ECS task to start..." -ForegroundColor Yellow
$clusterName = "uber-clone-cluster-prod"
$serviceName = "uber-clone-backend-prod"

Start-Sleep -Seconds 10

try {
    # Force new deployment to pull latest image
    Write-Host "  Forcing ECS service update..."
    aws ecs update-service --cluster $clusterName --service $serviceName --force-new-deployment --region ap-south-1 | Out-Null

    Write-Host "  Waiting for task to be running (this may take 2-3 minutes)..."
    $maxWait = 180
    $waited = 0
    $taskRunning = $false

    while ($waited -lt $maxWait) {
        $tasks = aws ecs list-tasks --cluster $clusterName --service-name $serviceName --region ap-south-1 | ConvertFrom-Json
        
        if ($tasks.taskArns.Count -gt 0) {
            $taskArn = $tasks.taskArns[0]
            $taskDetails = aws ecs describe-tasks --cluster $clusterName --tasks $taskArn --region ap-south-1 | ConvertFrom-Json
            $taskStatus = $taskDetails.tasks[0].lastStatus
            
            if ($taskStatus -eq "RUNNING") {
                $taskRunning = $true
                Write-Host "OK ECS task is running" -ForegroundColor Green
                break
            }
            
            Write-Host "  Task status: $taskStatus" -ForegroundColor Gray
        }
        
        Start-Sleep -Seconds 10
        $waited += 10
    }

    if (!$taskRunning) {
        Write-Host "WARN Task did not start within timeout. Check ECS console." -ForegroundColor Yellow
    }
} catch {
    Write-Host "WARN Error waiting for task: $_" -ForegroundColor Yellow
}
Write-Host ""

# Step 9: Get Cloudflare tunnel URL and configure MongoDB whitelist
Write-Host "[8/9] Retrieving Cloudflare tunnel URL and ECS task IP..." -ForegroundColor Yellow
Write-Host "  Waiting for cloudflared to establish tunnel (30 seconds)..." -ForegroundColor Gray
Start-Sleep -Seconds 30

# Get ECS task public IP for MongoDB whitelisting
Write-Host "  Getting ECS task public IP for MongoDB Atlas..."

try {
    $tasks = aws ecs list-tasks --cluster $clusterName --service-name $serviceName --region ap-south-1 | ConvertFrom-Json
    
    if ($tasks.taskArns.Count -gt 0) {
        $taskArn = $tasks.taskArns[0]
        $taskDetails = aws ecs describe-tasks --cluster $clusterName --tasks $taskArn --region ap-south-1 | ConvertFrom-Json
        
        # Get ENI ID from task
        $eniId = $taskDetails.tasks[0].attachments[0].details | Where-Object { $_.name -eq "networkInterfaceId" } | Select-Object -ExpandProperty value
        
        if ($eniId) {
            # Get public IP from ENI
            $eniDetails = aws ec2 describe-network-interfaces --network-interface-ids $eniId --region ap-south-1 | ConvertFrom-Json
            $publicIp = $eniDetails.NetworkInterfaces[0].Association.PublicIp
            
            if ($publicIp) {
                Write-Host "OK ECS Task Public IP: $publicIp" -ForegroundColor Green
                Write-Host ""
                Write-Host "IMPORTANT: MongoDB Atlas IP Whitelisting Required" -ForegroundColor Yellow
                Write-Host "=================================================" -ForegroundColor Yellow
                Write-Host "1. Go to: https://cloud.mongodb.com" -ForegroundColor Cyan
                Write-Host "2. Select your cluster (Cluster0)" -ForegroundColor Cyan
                Write-Host "3. Network Access -> Add IP Address" -ForegroundColor Cyan
                Write-Host "4. Add this IP: $publicIp" -ForegroundColor Yellow
                Write-Host "5. Comment: 'ECS Task - Interview Demo (Temporary)'" -ForegroundColor Cyan
                Write-Host ""
                Write-Host "This IP is temporary and specific to this deployment." -ForegroundColor Gray
                Write-Host "Remove it from MongoDB Atlas after running destroy.ps1" -ForegroundColor Gray
                Write-Host ""
                
                # Save IP for cleanup script
                $publicIp | Out-File -FilePath (Join-Path $ProjectRoot "scripts\.ecs-task-ip.txt") -Encoding UTF8
            }
        }
    }
} catch {
    Write-Host "WARN Could not retrieve task IP: $_" -ForegroundColor Yellow
}

Write-Host "  Fetching logs from CloudWatch..."

try {
    # Get logs from last 5 minutes
    $endTime = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $startTime = $endTime - (5 * 60 * 1000)
    
    $logGroup = "/ecs/uber-clone-prod"
    $logs = aws logs filter-log-events --log-group-name $logGroup --start-time $startTime --end-time $endTime --filter-pattern "trycloudflare.com" --region ap-south-1 | ConvertFrom-Json
    
    $tunnelUrl = $null
    foreach ($event in $logs.events) {
        if ($event.message -match "https://[a-zA-Z0-9-]+\.trycloudflare\.com") {
            $tunnelUrl = $Matches[0]
            break
        }
    }
    
    if ($tunnelUrl) {
        Write-Host "OK Cloudflare tunnel URL: $tunnelUrl" -ForegroundColor Green
        Write-Host ""
        Write-Host "===============================================" -ForegroundColor Cyan
        Write-Host " DEPLOYMENT SUCCESSFUL!" -ForegroundColor Green
        Write-Host "===============================================" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Backend API URL: $tunnelUrl" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "NEXT STEPS:" -ForegroundColor Cyan
        Write-Host "1. Test backend: curl $tunnelUrl/health"
        Write-Host "2. Update Netlify environment variable:"
        Write-Host "   - Go to Netlify dashboard -> Site settings -> Environment variables"
        Write-Host "   - Set VITE_BASE_URL = $tunnelUrl"
        Write-Host "   - Trigger a new deployment"
        Write-Host ""
        Write-Host "3. Or redeploy with Netlify CLI:"
        Write-Host "   cd frontend"
        Write-Host "   npm run build"
        Write-Host "   netlify deploy --prod --dir=dist"
        Write-Host ""
        Write-Host "IMPORTANT: This tunnel URL is temporary and changes on each deployment!" -ForegroundColor Yellow
        Write-Host ""
        
        # Save tunnel URL to file for scripts
        $tunnelUrl | Out-File -FilePath (Join-Path $ProjectRoot "scripts\.tunnel-url.txt") -Encoding UTF8
        
    } else {
        Write-Host "WARN Could not find tunnel URL in logs yet." -ForegroundColor Yellow
        Write-Host "  Run this command manually:" -ForegroundColor Yellow
        Write-Host "  aws logs tail /ecs/uber-clone-prod --follow --filter-pattern 'trycloudflare.com'" -ForegroundColor Gray
        Write-Host ""
    }
    
} catch {
    Write-Host "WARN Error retrieving tunnel URL: $_" -ForegroundColor Yellow
    Write-Host "  Check CloudWatch logs manually" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "[9/9] Deployment complete!" -ForegroundColor Green
Write-Host ""
Write-Host "To destroy infrastructure after demo:" -ForegroundColor Cyan
Write-Host "  .\scripts\destroy.ps1" -ForegroundColor Gray
Write-Host ""
