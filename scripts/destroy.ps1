# Uber Clone - Cleanup Script
# Destroys AWS infrastructure to stop billing
# Preserves: Source code, Terraform files, MongoDB data, ECR images (optional)
# Author: Automated deployment system
# Usage: .\scripts\destroy.ps1

param(
    [switch]$SkipConfirmation = $false,
    [switch]$DeleteECR = $false
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$TerraformDir = Join-Path $ProjectRoot "terraform"

Write-Host "===============================================" -ForegroundColor Red
Write-Host "  Uber Clone - Infrastructure Cleanup" -ForegroundColor Red
Write-Host "===============================================" -ForegroundColor Red
Write-Host ""

# Warning
Write-Host "This will DESTROY the following AWS resources:" -ForegroundColor Yellow
Write-Host "  - ECS Cluster, Service, and Tasks" -ForegroundColor Yellow
Write-Host "  - VPC, Subnets, Internet Gateway" -ForegroundColor Yellow
Write-Host "  - Security Groups" -ForegroundColor Yellow
Write-Host "  - IAM Roles and Policies" -ForegroundColor Yellow
Write-Host ""
Write-Host "This will PRESERVE:" -ForegroundColor Green
Write-Host "  - Source code and Terraform files" -ForegroundColor Green
Write-Host "  - MongoDB Atlas database" -ForegroundColor Green
Write-Host "  - ECR repository and images (unless -DeleteECR specified)" -ForegroundColor Green
Write-Host "  - Secrets Manager secrets" -ForegroundColor Green
Write-Host "  - CloudWatch log groups (logs will expire after 7 days)" -ForegroundColor Green
Write-Host ""

if (!$SkipConfirmation) {
    Write-Host "═══════════════════════════════════════════" -ForegroundColor Red
    Write-Host " CONFIRMATION REQUIRED" -ForegroundColor Red
    Write-Host "═══════════════════════════════════════════" -ForegroundColor Red
    Write-Host ""
    Write-Host "Type 'destroy' to confirm: " -NoNewline -ForegroundColor Yellow
    $confirmation = Read-Host
    
    if ($confirmation -ne "destroy") {
        Write-Host "Cleanup cancelled" -ForegroundColor Green
        exit 0
    }
}

Write-Host ""

# Step 1: Stop ECS tasks
Write-Host "[1/5] Stopping ECS tasks..." -ForegroundColor Yellow
$clusterName = "uber-clone-cluster-prod"
$serviceName = "uber-clone-backend-prod"

try {
    # Set desired count to 0
    Write-Host "  Setting ECS service desired count to 0..."
    aws ecs update-service `
        --cluster $clusterName `
        --service $serviceName `
        --desired-count 0 `
        --region ap-south-1 | Out-Null
    
    Write-Host "✓ ECS tasks stopping" -ForegroundColor Green
    
    # Wait for tasks to stop
    Write-Host "  Waiting for tasks to stop (up to 60 seconds)..."
    $maxWait = 60
    $waited = 0
    
    while ($waited -lt $maxWait) {
        $tasks = aws ecs list-tasks --cluster $clusterName --service-name $serviceName --region ap-south-1 | ConvertFrom-Json
        
        if ($tasks.taskArns.Count -eq 0) {
            Write-Host "✓ All tasks stopped" -ForegroundColor Green
            break
        }
        
        Start-Sleep -Seconds 5
        $waited += 5
    }
    
} catch {
    Write-Host "⚠ Could not stop ECS tasks (may not exist): $_" -ForegroundColor Yellow
}

Write-Host ""

# Step 2: Terraform destroy
Write-Host "[2/5] Destroying AWS infrastructure..." -ForegroundColor Yellow
Push-Location $TerraformDir
try {
    $env:AWS_DEFAULT_REGION = "ap-south-1"
    & "C:\Users\Pratik das\terraform\terraform.exe" destroy -auto-approve
    
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform destroy encountered errors"
    }
    
    Write-Host "✓ Infrastructure destroyed" -ForegroundColor Green
} catch {
    Write-Host "⚠ Terraform destroy had errors: $_" -ForegroundColor Yellow
    Write-Host "  Some resources may remain. Check AWS console." -ForegroundColor Yellow
} finally {
    Pop-Location
}

Write-Host ""

# Step 3: Optionally delete ECR repository
if ($DeleteECR) {
    Write-Host "[3/5] Deleting ECR repository..." -ForegroundColor Yellow
    try {
        $repoName = "uber-clone-backend"
        aws ecr delete-repository `
            --repository-name $repoName `
            --force `
            --region ap-south-1 | Out-Null
        
        Write-Host "✓ ECR repository deleted" -ForegroundColor Green
    } catch {
        Write-Host "⚠ Could not delete ECR repository: $_" -ForegroundColor Yellow
    }
} else {
    Write-Host "[3/5] Keeping ECR repository (use -DeleteECR to remove)" -ForegroundColor Gray
}

Write-Host ""

# Step 4: Check for remaining resources
Write-Host "[4/5] Checking for remaining billable resources..." -ForegroundColor Yellow

$remainingCosts = @()

try {
    # Check for running ECS tasks
    $tasks = aws ecs list-tasks --cluster $clusterName --region ap-south-1 2>&1
    if ($tasks -notmatch "ResourceNotFoundException") {
        Write-Host "⚠ ECS cluster still exists (may have tasks)" -ForegroundColor Yellow
        $remainingCosts += "ECS cluster (should be deleted)"
    }
    
    # Check for ECR repositories
    $repos = aws ecr describe-repositories --region ap-south-1 2>&1 | ConvertFrom-Json
    if ($repos.repositories) {
        $uberRepo = $repos.repositories | Where-Object { $_.repositoryName -eq "uber-clone-backend" }
        if ($uberRepo) {
            $repoSize = [math]::Round($uberRepo.repositorySize / 1MB, 2)
            Write-Host "  ✓ ECR repository: uber-clone-backend ($repoSize MB)" -ForegroundColor Cyan
            $ecrCost = [math]::Round(($repoSize / 1024) * 0.10, 2)
            Write-Host "    Cost: ~`$$ecrCost/month" -ForegroundColor Gray
            $remainingCosts += "ECR storage: `$$ecrCost/month"
        }
    }
    
    # Check for Secrets Manager
    $secrets = aws secretsmanager list-secrets --region ap-south-1 2>&1 | ConvertFrom-Json
    if ($secrets.SecretList) {
        $uberSecrets = $secrets.SecretList | Where-Object { $_.Name -like "uber-clone-*-prod" }
        if ($uberSecrets) {
            $secretCount = ($uberSecrets | Measure-Object).Count
            $secretCost = $secretCount * 0.40
            Write-Host "  ✓ Secrets Manager: $secretCount secrets" -ForegroundColor Cyan
            Write-Host "    - $($uberSecrets[0].Name)" -ForegroundColor Gray
            Write-Host "    - $($uberSecrets[1].Name)" -ForegroundColor Gray
            Write-Host "    - $($uberSecrets[2].Name)" -ForegroundColor Gray
            Write-Host "    Cost: ~`$$secretCost/month" -ForegroundColor Gray
            $remainingCosts += "Secrets Manager: `$$secretCost/month"
        }
    }
    
    # Check for CloudWatch Log Groups
    $logGroups = aws logs describe-log-groups --log-group-name-prefix "/ecs/uber-clone" --region ap-south-1 2>&1 | ConvertFrom-Json
    if ($logGroups.logGroups) {
        foreach ($logGroup in $logGroups.logGroups) {
            $storedBytes = $logGroup.storedBytes
            if ($storedBytes -gt 0) {
                $storedMB = [math]::Round($storedBytes / 1MB, 2)
                Write-Host "  ✓ CloudWatch Logs: $($logGroup.logGroupName) ($storedMB MB)" -ForegroundColor Cyan
                Write-Host "    Will auto-delete after 7-day retention" -ForegroundColor Gray
                $remainingCosts += "CloudWatch Logs: Minimal (7-day retention, auto-delete)"
            }
        }
    }
    
    # Check for VPC resources (should be deleted)
    $vpcs = aws ec2 describe-vpcs --filters "Name=tag:Project,Values=uber-clone" --region ap-south-1 2>&1 | ConvertFrom-Json
    if ($vpcs.Vpcs -and $vpcs.Vpcs.Count -gt 0) {
        Write-Host "  ⚠ VPC still exists (should be deleted)" -ForegroundColor Yellow
        $remainingCosts += "⚠ VPC resources (investigate)"
    }
    
    # Check for Elastic IPs (should be deleted)
    $eips = aws ec2 describe-addresses --region ap-south-1 2>&1 | ConvertFrom-Json
    if ($eips.Addresses) {
        $uberEips = $eips.Addresses | Where-Object { $_.Tags.Key -eq "Project" -and $_.Tags.Value -eq "uber-clone" }
        if ($uberEips) {
            Write-Host "  ⚠ Elastic IPs found (should be released)" -ForegroundColor Yellow
            $remainingCosts += "⚠ Elastic IP: `$0.005/hour (~`$3.60/month)"
        }
    }
    
    Write-Host ""
    Write-Host "✓ Resource check complete" -ForegroundColor Green
    
    # Summary
    if ($remainingCosts.Count -gt 0) {
        Write-Host ""
        Write-Host "Persistent monthly charges:" -ForegroundColor Cyan
        foreach ($cost in $remainingCosts) {
            if ($cost -match "⚠") {
                Write-Host "  $cost" -ForegroundColor Yellow
            } else {
                Write-Host "  - $cost" -ForegroundColor Gray
            }
        }
    }
    
} catch {
    Write-Host "⚠ Could not check all resources: $_" -ForegroundColor Yellow
}

Write-Host ""

# Step 5: Backup state
Write-Host "[5/5] Backing up Terraform state..." -ForegroundColor Yellow
Push-Location $TerraformDir
try {
    if (Test-Path "terraform.tfstate") {
        $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
        $backupPath = "terraform.tfstate.backup.$timestamp"
        Copy-Item "terraform.tfstate" $backupPath
        Write-Host "✓ State backed up to: $backupPath" -ForegroundColor Green
    } else {
        Write-Host "  No state file to backup" -ForegroundColor Gray
    }
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "═══════════════════════════════════════════" -ForegroundColor Green
Write-Host " CLEANUP COMPLETE" -ForegroundColor Green
Write-Host "═══════════════════════════════════════════" -ForegroundColor Green
Write-Host ""
Write-Host "Remaining monthly costs:" -ForegroundColor Cyan
Write-Host "  - ECR storage: ~`$0.05/month (if images kept)" -ForegroundColor Gray
Write-Host "  - Secrets Manager: ~`$1.20/month (3 secrets)" -ForegroundColor Gray
Write-Host "  - Total: ~`$1.25/month" -ForegroundColor Gray
Write-Host ""

# MongoDB Atlas cleanup reminder
$ipFile = Join-Path $ProjectRoot "scripts\.ecs-task-ip.txt"
if (Test-Path $ipFile) {
    $ecsIp = Get-Content $ipFile -Raw | ForEach-Object { $_.Trim() }
    Write-Host "IMPORTANT: MongoDB Atlas Cleanup Required" -ForegroundColor Yellow
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
    Write-Host "Remove temporary IP from MongoDB Atlas whitelist:" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "1. Go to: https://cloud.mongodb.com" -ForegroundColor Cyan
    Write-Host "2. Select your cluster → Network Access" -ForegroundColor Cyan
    Write-Host "3. Find and DELETE this IP: $ecsIp" -ForegroundColor Yellow
    Write-Host "4. This IP is no longer needed (ECS task destroyed)" -ForegroundColor Gray
    Write-Host ""
    
    Remove-Item $ipFile -ErrorAction SilentlyContinue
}

Write-Host "To deploy again before your next interview:" -ForegroundColor Cyan
Write-Host "  .\scripts\deploy.ps1" -ForegroundColor Gray
Write-Host ""
Write-Host "MongoDB Atlas database preserved ✓" -ForegroundColor Green
Write-Host "Source code preserved ✓" -ForegroundColor Green
Write-Host "Terraform configuration preserved ✓" -ForegroundColor Green
Write-Host ""

# Clean up temporary files
$tunnelFile = Join-Path $ProjectRoot "scripts\.tunnel-url.txt"
if (Test-Path $tunnelFile) {
    Remove-Item $tunnelFile
}
