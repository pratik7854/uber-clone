# Quick Start Guide - Phase 0

## Prerequisites Check

- [x] Node.js 24+ installed (you have v26.8.1 ✓)
- [ ] Docker Desktop installed and **running**
- [ ] MongoDB Atlas connection string ready
- [ ] Google Maps API key
- [ ] Anthropic API key

---

## 5-Minute Setup

### Step 1: Configure Backend Environment (2 min)

```bash
# Navigate to backend
cd backend

# Copy environment template
cp .env.example .env

# Edit .env with your actual values
notepad .env
```

**Required values in .env:**
```bash
NODE_ENV=development
PORT=4000
DB_Connect=mongodb+srv://YOUR_ACTUAL_CONNECTION_STRING
JWT_SECRET=generate-a-32-character-secret-key-here
GOOGLE_MAPS_API_KEY=your_actual_google_maps_key
ANTHROPIC_API_KEY=your_actual_anthropic_key
CORS_ORIGINS=http://localhost:5173,http://localhost:3000
FRONTEND_URL=http://localhost:5173
```

### Step 2: Test Backend Locally (1 min)

```bash
# Install dependencies (first time only)
npm install

# Start development server
npm run dev
```

**Expected output:**
```
==================================================
🚀 Server started successfully
   Port: 4000
   Environment: development
==================================================
✓ Connected to MongoDB Atlas
```

**Test health endpoint:**
```bash
# In another terminal
curl http://localhost:4000/health
```

**Expected response:**
```json
{
  "status": "healthy",
  "timestamp": "...",
  "uptime": 5.123,
  "environment": "development"
}
```

### Step 3: Test Frontend (1 min)

```bash
# Navigate to frontend
cd ../frontend

# Install dependencies (first time only)
npm install

# Build production version
npm run build
```

**Expected output:**
```
✓ built in 2.12s
dist/index.html                   0.80 kB
dist/assets/react-vendor-*.js   379.96 kB
...
```

**Start development server:**
```bash
npm run dev
```

**Access:** http://localhost:5173

### Step 4: Test Docker (1 min)

**Start Docker Desktop first!**

```powershell
# From project root
.\test-docker.ps1
```

**Or manually:**
```bash
cd backend
docker build -t uber-backend:test .
docker run -p 4000:4000 --env-file .env uber-backend:test
```

**Test:**
```bash
curl http://localhost:4000/health
```

**Stop with Ctrl+C** - should see graceful shutdown logs.

---

## Common Issues

### Docker Desktop Not Running
```
Error: failed to connect to the docker API
```
**Fix:** Start Docker Desktop, wait for "running" status.

### MongoDB Connection Failed
```
✗ MongoDB connection error: ...
```
**Fix:** 
1. Verify `DB_Connect` in `.env` is correct
2. Check MongoDB Atlas network access (allow your IP)
3. Test connection string in MongoDB Compass

### Port 4000 Already in Use
```
Error: listen EADDRINUSE :::4000
```
**Fix:**
```powershell
netstat -ano | findstr :4000
taskkill /PID <PID> /F
```

### CORS Error in Frontend
```
Not allowed by CORS
```
**Fix:**
1. Check `CORS_ORIGINS` in backend `.env`
2. Ensure `http://localhost:5173` is in the list
3. Restart backend server

---

## Verification Checklist

Before proceeding to Phase 1:

- [ ] Backend starts without errors (`npm run dev`)
- [ ] MongoDB connection successful
- [ ] Health endpoint returns 200 (`curl http://localhost:4000/health`)
- [ ] Frontend builds without errors (`npm run build`)
- [ ] Docker image builds successfully (`docker build ...`)
- [ ] Docker container runs and responds to health checks
- [ ] Graceful shutdown works (Ctrl+C shows cleanup logs)

---

## Next Steps

Once all tests pass:

1. **Commit changes to Git**
   ```bash
   git add .
   git status  # Verify .env files are NOT listed
   git commit -m "feat: Phase 0 - Production-ready Docker and configurations"
   git push origin main
   ```

2. **Review Documentation**
   - `PHASE0-SUMMARY.md` - Complete overview
   - `PHASE0-TESTING.md` - Detailed testing guide
   - `PHASE0-IMPLEMENTATION-REPORT.md` - Implementation details

3. **Prepare for Phase 1**
   - Install Terraform: `winget install Hashicorp.Terraform`
   - Configure AWS CLI: `aws configure`
   - Set up GitHub OIDC for Actions

---

## Need Help?

Refer to detailed documentation:
- **Testing Issues:** See `PHASE0-TESTING.md` → Troubleshooting section
- **Code Changes:** See `PHASE0-IMPLEMENTATION-REPORT.md` → Files Modified
- **Architecture:** See `PHASE0-SUMMARY.md` → AWS Deployment Preparation

---

**Phase 0 Status:** ✅ Implementation Complete  
**Next Phase:** Phase 1 - Terraform AWS Infrastructure (VPC, IAM, ECR)
