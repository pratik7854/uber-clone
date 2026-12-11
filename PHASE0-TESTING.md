# Phase 0 - Testing Guide

This document explains how to test all Phase 0 implementations.

## Prerequisites

1. **Docker Desktop** must be installed and running
2. **Node.js 24+** (you have v26.8.1 installed)
3. **MongoDB Atlas** connection string ready
4. **API Keys** (Google Maps, Anthropic)

## Setup Steps

### 1. Configure Environment Variables

**Backend** (`backend/.env`):
```bash
# Copy the example file
cd backend
cp .env.example .env

# Edit .env with your actual values:
NODE_ENV=development
PORT=4000
DB_Connect=mongodb+srv://your-actual-connection-string
JWT_SECRET=your-actual-jwt-secret-min-32-characters
GOOGLE_MAPS_API_KEY=your-actual-google-maps-key
ANTHROPIC_API_KEY=your-actual-anthropic-key
CORS_ORIGINS=http://localhost:5173,http://localhost:3000
FRONTEND_URL=http://localhost:5173
```

**Frontend** (`frontend/.env`):
```bash
# Already created, verify content:
VITE_BASE_URL=http://localhost:4000
```

### 2. Local Testing (Without Docker)

#### Backend
```bash
cd backend
npm install
npm run dev
```

**Expected Output:**
```
==================================================
🚀 Server started successfully
   Port: 4000
   Environment: development
   Time: 2024-01-XX...
==================================================
CORS allowed origins: [ 'http://localhost:5173', 'http://localhost:3000' ]
Socket.IO CORS allowed origins: [ 'http://localhost:5173', 'http://localhost:3000' ]
✓ Connected to MongoDB Atlas
  Database: uber-clone
  Host: cluster0...mongodb.net
```

**Test Health Endpoint:**
```bash
curl http://localhost:4000/health
```

**Expected Response:**
```json
{
  "status": "healthy",
  "timestamp": "2024-01-XX...",
  "uptime": 5.123,
  "environment": "development"
}
```

**Test Root Endpoint:**
```bash
curl http://localhost:4000
```

**Expected Response:**
```json
{
  "message": "Uber Clone API is running",
  "status": "OK"
}
```

**Test 404 Handler:**
```bash
curl http://localhost:4000/nonexistent
```

**Expected Response:**
```json
{
  "status": "error",
  "message": "Route not found",
  "path": "/nonexistent"
}
```

#### Frontend
```bash
cd frontend
npm install
npm run dev
```

**Expected Output:**
```
VITE v8.2.2  ready in XXX ms

➜  Local:   http://localhost:5173/
➜  Network: use --host to expose
```

**Test Production Build:**
```bash
npm run build
```

**Expected Output:**
```
✓ built in X.XXs
dist/index.html                   0.80 kB
dist/assets/index-*.css          16.68 kB
dist/assets/react-vendor-*.js   379.96 kB
...
```

### 3. Docker Testing

#### Prerequisites Check
```powershell
# Check Docker is running
docker info

# Check Docker version
docker --version
```

#### Build Backend Image
```powershell
cd backend
docker build -t uber-backend:test .
```

**Expected Output:**
```
[+] Building 45.2s (12/12) FINISHED
...
=> exporting to image
=> => naming to docker.io/library/uber-backend:test
```

**Verify Image:**
```powershell
docker images uber-backend:test
```

**Expected:**
```
REPOSITORY      TAG     IMAGE ID       CREATED          SIZE
uber-backend    test    abc123...      1 minute ago     ~180MB
```

#### Run Backend Container
```powershell
docker run -p 4000:4000 --env-file .env uber-backend:test
```

**Expected Output:**
```
==================================================
🚀 Server started successfully
   Port: 4000
   Environment: production
   Time: 2024-01-XX...
==================================================
...
```

**Test Health Check (in another terminal):**
```powershell
curl http://localhost:4000/health
```

**Stop Container:**
```powershell
# Press Ctrl+C
# Should see graceful shutdown:
```
```
SIGINT received. Starting graceful shutdown...
✓ HTTP server closed
✓ Socket.IO closed
✓ Database connection closed
✓ Graceful shutdown complete
```

#### Using Docker Compose
```powershell
# From project root
docker-compose up --build
```

**Expected Output:**
```
Creating network "uber-clone_uber-network" with driver "bridge"
Building backend
...
Creating uber-backend ... done
Attaching to uber-backend
uber-backend    | ==================================================
uber-backend    | 🚀 Server started successfully
...
```

**Test in Another Terminal:**
```powershell
# Health check
curl http://localhost:4000/health

# API test
curl http://localhost:4000
```

**Stop Docker Compose:**
```powershell
docker-compose down
```

**Expected Output:**
```
Stopping uber-backend ... done
Removing uber-backend ... done
Removing network uber-clone_uber-network
```

### 4. Automated Test Script

**Run PowerShell Test Script:**
```powershell
# From project root
.\test-docker.ps1
```

This script will:
1. Check Docker status
2. Verify environment files exist
3. Build backend Docker image
4. Show image details
5. Provide next steps

## Verification Checklist

### Files Created ✅
- [ ] `backend/Dockerfile` - Multi-stage Node 24 Alpine
- [ ] `backend/.dockerignore` - Excludes unnecessary files
- [ ] `backend/.env.example` - Environment variable template
- [ ] `frontend/.env.example` - Frontend config template
- [ ] `frontend/.env` - Local development config
- [ ] `frontend/.dockerignore` - Build optimization
- [ ] `docker-compose.yml` - Local orchestration
- [ ] `test-docker.ps1` - Automated test script

### Files Modified ✅
- [ ] `backend/app.js` - Health endpoint + CORS + error handlers
- [ ] `backend/socket.js` - Environment-based CORS
- [ ] `backend/server.js` - Graceful shutdown
- [ ] `backend/db/db.js` - Improved connection handling
- [ ] `backend/package.json` - Docker scripts
- [ ] `frontend/vite.config.js` - React plugin + optimizations

### Functionality Tests ✅
- [ ] Backend starts without errors
- [ ] MongoDB connection successful
- [ ] Health endpoint returns 200
- [ ] Root endpoint works
- [ ] 404 handler works
- [ ] CORS configuration loaded
- [ ] Socket.IO CORS configured
- [ ] Frontend builds successfully
- [ ] Docker image builds successfully
- [ ] Container runs and responds
- [ ] Graceful shutdown works (Ctrl+C)
- [ ] Health check in Docker works

### Security Checks ✅
- [ ] `.env` files in `.gitignore`
- [ ] `.env` files in `.dockerignore`
- [ ] No wildcard CORS (`*` removed)
- [ ] Environment-based CORS origins
- [ ] Non-root user in Docker
- [ ] Secrets not committed to Git
- [ ] Error messages hide stack trace in production

### Production Readiness ✅
- [ ] Node.js 24 LTS Alpine used
- [ ] Multi-stage Docker build
- [ ] bcrypt compiles correctly
- [ ] Health check endpoint exists
- [ ] Graceful shutdown implemented
- [ ] Database reconnection handling
- [ ] Global error handler
- [ ] Structured logging
- [ ] Production environment variable support

## Troubleshooting

### Docker Desktop Not Running
```
Error: failed to connect to the docker API
```
**Solution:** Start Docker Desktop and wait for it to fully initialize.

### bcrypt Installation Fails
```
Error: Module did not self-register
```
**Solution:** Already handled in Dockerfile with build tools (python3, make, g++).

### MongoDB Connection Fails
```
✗ MongoDB connection error: ...
```
**Solution:** 
1. Verify `DB_Connect` in `.env` is correct
2. Check MongoDB Atlas network access (allow your IP)
3. Verify database user credentials

### CORS Errors
```
Not allowed by CORS
```
**Solution:**
1. Check `CORS_ORIGINS` in backend `.env`
2. Ensure frontend origin is in the list
3. Restart backend server

### Port Already in Use
```
Error: listen EADDRINUSE: address already in use :::4000
```
**Solution:**
```powershell
# Find process using port 4000
netstat -ano | findstr :4000

# Kill process (replace PID)
taskkill /PID <PID> /F
```

### Frontend Build Fails
```
Error: manualChunks is not a function
```
**Solution:** Already fixed in `vite.config.js` (manualChunks as function).

## Next Steps After Phase 0

Once all tests pass:
1. **Commit changes** to Git (excluding `.env` files)
2. **Push to GitHub** repository
3. **Prepare for Phase 1**: AWS IAM & networking setup
4. **Review Terraform** infrastructure code (coming in Phase 1)

## Questions?

If any test fails:
1. Check the error message carefully
2. Verify environment variables are set
3. Ensure all dependencies are installed
4. Check Docker Desktop is running
5. Review logs for specific errors

Report issues with:
- Error message
- Command that failed
- Environment (Windows, Node version, Docker version)
- Logs from backend/frontend
