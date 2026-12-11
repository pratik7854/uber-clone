# Uber Clone - Verification Script
# Tests deployed infrastructure and application
# Author: Automated deployment system
# Usage: .\scripts\verify.ps1

$ErrorActionPreference = "Continue"  # Continue on errors to test everything
$ProjectRoot = Split-Path -Parent $PSScriptRoot

Write-Host "===============================================" -ForegroundColor Cyan
Write-Host "  Uber Clone - Deployment Verification" -ForegroundColor Cyan
Write-Host "===============================================" -ForegroundColor Cyan
Write-Host ""

$testsPassed = 0
$testsFailed = 0

# Get tunnel URL
$tunnelFile = Join-Path $ProjectRoot "scripts\.tunnel-url.txt"
if (Test-Path $tunnelFile) {
    $tunnelUrl = Get-Content $tunnelFile -Raw | ForEach-Object { $_.Trim() }
} else {
    Write-Host "⚠ Tunnel URL not found. Run deploy.ps1 first." -ForegroundColor Yellow
    $tunnelUrl = Read-Host "Enter backend tunnel URL (https://xxx.trycloudflare.com)"
}

Write-Host "Testing backend: $tunnelUrl" -ForegroundColor Cyan
Write-Host ""

# Test 1: Backend health endpoint
Write-Host "[Test 1/8] Backend health check..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "$tunnelUrl/health" -TimeoutSec 10 -UseBasicParsing
    if ($response.StatusCode -eq 200) {
        $health = $response.Content | ConvertFrom-Json
        Write-Host "✓ Backend is healthy" -ForegroundColor Green
        Write-Host "  Status: $($health.status)" -ForegroundColor Gray
        Write-Host "  Uptime: $([math]::Round($health.uptime, 2))s" -ForegroundColor Gray
        $testsPassed++
    } else {
        Write-Host "✗ Health check failed: HTTP $($response.StatusCode)" -ForegroundColor Red
        $testsFailed++
    }
} catch {
    Write-Host "✗ Could not reach backend: $_" -ForegroundColor Red
    $testsFailed++
}
Write-Host ""

# Test 2: Root endpoint
Write-Host "[Test 2/8] Root API endpoint..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "$tunnelUrl/" -TimeoutSec 10 -UseBasicParsing
    if ($response.StatusCode -eq 200) {
        Write-Host "✓ Root endpoint responding" -ForegroundColor Green
        $testsPassed++
    } else {
        Write-Host "✗ Root endpoint failed" -ForegroundColor Red
        $testsFailed++
    }
} catch {
    Write-Host "✗ Root endpoint error: $_" -ForegroundColor Red
    $testsFailed++
}
Write-Host ""

# Test 3: HTTPS connection
Write-Host "[Test 3/8] HTTPS/SSL verification..." -ForegroundColor Yellow
if ($tunnelUrl -match "^https://") {
    Write-Host "✓ Using HTTPS (Cloudflare tunnel)" -ForegroundColor Green
    $testsPassed++
} else {
    Write-Host "✗ Not using HTTPS" -ForegroundColor Red
    $testsFailed++
}
Write-Host ""

# Test 4: CORS headers
Write-Host "[Test 4/8] CORS configuration..." -ForegroundColor Yellow
try {
    $headers = @{
        "Origin" = "https://uber-clone-demo.netlify.app"
    }
    $response = Invoke-WebRequest -Uri "$tunnelUrl/health" -Headers $headers -TimeoutSec 10 -UseBasicParsing
    
    $corsHeader = $response.Headers["Access-Control-Allow-Origin"]
    if ($corsHeader) {
        Write-Host "✓ CORS headers present" -ForegroundColor Green
        Write-Host "  Allow-Origin: $corsHeader" -ForegroundColor Gray
        $testsPassed++
    } else {
        Write-Host "⚠ CORS headers not found (may need configuration)" -ForegroundColor Yellow
        $testsFailed++
    }
} catch {
    Write-Host "⚠ Could not test CORS: $_" -ForegroundColor Yellow
    $testsFailed++
}
Write-Host ""

# Test 5: ECS task status
Write-Host "[Test 5/8] ECS task status..." -ForegroundColor Yellow
try {
    $clusterName = "uber-clone-cluster-prod"
    $serviceName = "uber-clone-backend-prod"
    
    $tasks = aws ecs list-tasks --cluster $clusterName --service-name $serviceName --region ap-south-1 | ConvertFrom-Json
    
    if ($tasks.taskArns.Count -gt 0) {
        $taskArn = $tasks.taskArns[0]
        $taskDetails = aws ecs describe-tasks --cluster $clusterName --tasks $taskArn --region ap-south-1 | ConvertFrom-Json
        $task = $taskDetails.tasks[0]
        
        Write-Host "✓ ECS task running" -ForegroundColor Green
        Write-Host "  Status: $($task.lastStatus)" -ForegroundColor Gray
        Write-Host "  Health: $($task.healthStatus)" -ForegroundColor Gray
        
        # Check containers
        foreach ($container in $task.containers) {
            $status = if ($container.lastStatus -eq "RUNNING") { "✓" } else { "✗" }
            Write-Host "  Container $($container.name): $status $($container.lastStatus)" -ForegroundColor Gray
        }
        
        $testsPassed++
    } else {
        Write-Host "✗ No tasks running" -ForegroundColor Red
        $testsFailed++
    }
} catch {
    Write-Host "✗ Could not check ECS: $_" -ForegroundColor Red
    $testsFailed++
}
Write-Host ""

# Test 6: CloudWatch logs
Write-Host "[Test 6/8] CloudWatch logs..." -ForegroundColor Yellow
try {
    $logGroup = "/ecs/uber-clone-prod"
    $endTime = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $startTime = $endTime - (5 * 60 * 1000)  # Last 5 minutes
    
    $logs = aws logs filter-log-events `
        --log-group-name $logGroup `
        --start-time $startTime `
        --end-time $endTime `
        --limit 5 `
        --region ap-south-1 | ConvertFrom-Json
    
    if ($logs.events.Count -gt 0) {
        Write-Host "✓ CloudWatch logs available" -ForegroundColor Green
        Write-Host "  Recent log entries: $($logs.events.Count)" -ForegroundColor Gray
        $testsPassed++
    } else {
        Write-Host "⚠ No recent logs found" -ForegroundColor Yellow
        $testsFailed++
    }
} catch {
    Write-Host "✗ Could not access logs: $_" -ForegroundColor Red
    $testsFailed++
}
Write-Host ""

# Test 7: MongoDB connectivity (from backend)
Write-Host "[Test 7/8] MongoDB Atlas connectivity..." -ForegroundColor Yellow
try {
    # Check logs for MongoDB connection
    $logGroup = "/ecs/uber-clone-prod"
    $endTime = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $startTime = $endTime - (10 * 60 * 1000)  # Last 10 minutes
    
    $logs = aws logs filter-log-events `
        --log-group-name $logGroup `
        --start-time $startTime `
        --end-time $endTime `
        --filter-pattern "MongoDB" `
        --region ap-south-1 | ConvertFrom-Json
    
    $connected = $false
    foreach ($event in $logs.events) {
        if ($event.message -match "connected|Connected") {
            $connected = $true
            break
        }
    }
    
    if ($connected) {
        Write-Host "✓ MongoDB connection detected in logs" -ForegroundColor Green
        $testsPassed++
    } else {
        Write-Host "⚠ MongoDB connection not confirmed in logs" -ForegroundColor Yellow
        Write-Host "  Check logs manually: aws logs tail /ecs/uber-clone-prod --follow" -ForegroundColor Gray
        $testsFailed++
    }
} catch {
    Write-Host "⚠ Could not verify MongoDB: $_" -ForegroundColor Yellow
    $testsFailed++
}
Write-Host ""

# Test 8: Secrets Manager
Write-Host "[Test 8/8] Secrets Manager access..." -ForegroundColor Yellow
try {
    $secrets = aws secretsmanager list-secrets --region ap-south-1 | ConvertFrom-Json
    $uberSecrets = $secrets.SecretList | Where-Object { $_.Name -like "uber-clone-*-prod" }
    
    if ($uberSecrets.Count -ge 3) {
        Write-Host "✓ All secrets available ($($uberSecrets.Count) found)" -ForegroundColor Green
        foreach ($secret in $uberSecrets) {
            Write-Host "  - $($secret.Name)" -ForegroundColor Gray
        }
        $testsPassed++
    } else {
        Write-Host "⚠ Expected 3 secrets, found $($uberSecrets.Count)" -ForegroundColor Yellow
        $testsFailed++
    }
} catch {
    Write-Host "✗ Could not access Secrets Manager: $_" -ForegroundColor Red
    $testsFailed++
}
Write-Host ""

# Summary
Write-Host "═══════════════════════════════════════════" -ForegroundColor Cyan
Write-Host " VERIFICATION SUMMARY" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "Tests passed: $testsPassed/8" -ForegroundColor $(if ($testsPassed -eq 8) { "Green" } else { "Yellow" })
Write-Host "Tests failed: $testsFailed/8" -ForegroundColor $(if ($testsFailed -eq 0) { "Green" } else { "Red" })
Write-Host ""

if ($testsFailed -eq 0) {
    Write-Host "✓ All tests passed! Deployment is healthy." -ForegroundColor Green
    Write-Host ""
    Write-Host "Backend URL: $tunnelUrl" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Ready for interview demonstration!" -ForegroundColor Green
} else {
    Write-Host "⚠ Some tests failed. Review errors above." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Common issues:" -ForegroundColor Cyan
    Write-Host "  - Backend not fully started (wait 1-2 minutes)" -ForegroundColor Gray
    Write-Host "  - MongoDB IP not whitelisted in Atlas" -ForegroundColor Gray
    Write-Host "  - CORS origins not updated for Netlify URL" -ForegroundColor Gray
}
Write-Host ""

# Save results
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$results = @{
    timestamp = $timestamp
    passed = $testsPassed
    failed = $testsFailed
    tunnelUrl = $tunnelUrl
}

$results | ConvertTo-Json | Out-File -FilePath (Join-Path $ProjectRoot "scripts\.verify-results.json") -Encoding UTF8
