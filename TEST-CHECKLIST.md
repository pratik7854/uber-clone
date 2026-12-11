# Phase 0 - Testing Checklist

**Use this checklist to verify all Phase 0 implementations work correctly.**

---

## Prerequisites

- [ ] Docker Desktop installed and **running** (check system tray)
- [ ] Node.js 24+ installed (you have v26.8.1 ✓)
- [ ] MongoDB Atlas cluster accessible
- [ ] Google Maps API key available
- [ ] Anthropic API key available

---

## Setup Tasks

### 1. Configure Backend Environment

- [ ] Navigate to `backend` directory
- [ ] Copy `.env.example` to `.env`
  ```bash
  cd backend
  cp .env.example .env
  ```
- [ ] Edit `.env` with actual values:
  - [ ] `DB_Connect` - MongoDB Atlas connection string
  - [ ] `JWT_SECRET` - 32+ character secret key
  - [ ] `GOOGLE_MAPS_API_KEY` - Your actual key
  - [ ] `ANTHROPIC_API_KEY` - Your actual key
  - [ ] `CORS_ORIGINS` - Keep default for local testing
  - [ ] `FRONTEND_URL` - Keep default for local testing
- [ ] Save and close `.env`

### 2. Verify Frontend Environment

- [ ] Check `frontend/.env` exists (should be auto-created)
- [ ] Contains: `VITE_BASE_URL=http://localhost:4000`

---

## Local Testing (Without Docker)

### Backend Tests

#### Test 1: Backend Starts Successfully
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
   Time: 2024-XX-XX...
==================================================
CORS allowed origins: [ 'http://localhost:5173', 'http://localhost:3000' ]
Socket.IO CORS allowed origins: [ 'http://localhost:5173', 'http://localhost:3000' ]
✓ Connected to MongoDB Atlas
  Database: uber-clone
  Host: cluster0...mongodb.net
```

- [ ] Server starts without errors
- [ ] MongoDB connection successful
- [ ] CORS origins displayed
- [ ] Socket.IO CORS configured

#### Test 2: Health Endpoint
```bash
# In another terminal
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

- [ ] Health endpoint returns 200
- [ ] Response includes status, timestamp, uptime, environment

#### Test 3: Root Endpoint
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

- [ ] Root endpoint returns 200
- [ ] Response is correct

#### Test 4: 404 Handler
```bash
curl http://localhost:4000/nonexistent-route
```

**Expected Response:**
```json
{
  "status": "error",
  "message": "Route not found",
  "path": "/nonexistent-route"
}
```

- [ ] 404 handler works
- [ ] Returns proper error format

#### Test 5: Graceful Shutdown
- [ ] Press `Ctrl+C` in backend terminal

**Expected Output:**
```
SIGINT received. Starting graceful shutdown...
✓ HTTP server closed
✓ Socket.IO closed
✓ Database connection closed
✓ Graceful shutdown complete
```

- [ ] Graceful shutdown messages appear
- [ ] All connections closed properly

### Frontend Tests

#### Test 6: Frontend Build
```bash
cd frontend
npm install
npm run build
```

**Expected Output:**
```
✓ built in 2.12s
dist/index.html                   0.80 kB
dist/assets/index-*.css          16.68 kB
dist/assets/react-vendor-*.js   379.96 kB
dist/assets/socket-vendor-*.js   41.17 kB
dist/assets/vendor-*.js          49.95 kB
```

- [ ] Build completes successfully
- [ ] Vendor chunks created (react-vendor, socket-vendor, vendor)
- [ ] No errors or warnings

#### Test 7: Frontend Development Server
```bash
npm run dev
```

**Expected Output:**
```
VITE v8.2.2  ready in XXX ms

➜  Local:   http://localhost:5173/
➜  Network: use --host to expose
```

- [ ] Dev server starts
- [ ] Accessible at http://localhost:5173
- [ ] Can navigate to pages (requires backend running)

---

## Docker Testing

### Docker Prerequisites

- [ ] Docker Desktop is **running** (check system tray icon)
- [ ] Run `docker info` - should not error

### Docker Tests

#### Test 8: Backend Docker Build
```bash
cd backend
docker build -t uber-backend:test .
```

**Expected:**
- [ ] Build completes in 2-5 minutes
- [ ] No errors during build
- [ ] bcrypt compiles successfully
- [ ] Final message: `Successfully tagged uber-backend:test`

**Check image:**
```bash
docker images uber-backend:test
```

**Expected:**
```
REPOSITORY      TAG     IMAGE ID       CREATED          SIZE
uber-backend    test    abc123...      1 minute ago     ~180-200MB
```

- [ ] Image created
- [ ] Size approximately 180-200 MB

#### Test 9: Run Docker Container
```bash
docker run -p 4000:4000 --env-file .env uber-backend:test
```

**Expected Output:**
```
==================================================
🚀 Server started successfully
   Port: 4000
   Environment: production
   Time: 2024-XX-XX...
==================================================
CORS allowed origins: [...]
Socket.IO CORS allowed origins: [...]
✓ Connected to MongoDB Atlas
  Database: uber-clone
  Host: ...
```

- [ ] Container starts successfully
- [ ] Environment: **production** (not development)
- [ ] MongoDB connection successful
- [ ] All initialization logs present

**Test health check in another terminal:**
```bash
curl http://localhost:4000/health
```

- [ ] Health endpoint responds
- [ ] Returns 200 status

**Stop container:**
- [ ] Press `Ctrl+C`
- [ ] Observe graceful shutdown logs

**Expected Shutdown:**
```
SIGTERM received. Starting graceful shutdown...
✓ HTTP server closed
✓ Socket.IO closed
✓ Database connection closed
✓ Graceful shutdown complete
```

- [ ] All shutdown steps complete

#### Test 10: Docker Compose
```bash
# From project root
docker-compose up --build
```

**Expected:**
```
Creating network "uber-clone_uber-network" with driver "bridge"
Building backend
...
Creating uber-backend ... done
Attaching to uber-backend
uber-backend | ==================================================
uber-backend | 🚀 Server started successfully
...
```

- [ ] Network created
- [ ] Backend container built
- [ ] Backend container started
- [ ] Logs streaming

**Test in another terminal:**
```bash
curl http://localhost:4000/health
```

- [ ] Health check works through compose

**Stop compose:**
```bash
docker-compose down
```

**Expected:**
```
Stopping uber-backend ... done
Removing uber-backend ... done
Removing network uber-clone_uber-network
```

- [ ] Clean shutdown
- [ ] Network removed

#### Test 11: Automated Test Script
```powershell
# From project root
.\test-docker.ps1
```

**Expected:**
- [ ] Docker status check passes
- [ ] Environment file check passes
- [ ] Image builds successfully
- [ ] Script completes with success message

---

## Security Verification

### Git Security

```bash
git status
```

**Verify:**
- [ ] `.env` files are **NOT** listed
- [ ] Only `.env.example` files should be trackable
- [ ] `.gitignore` is protecting secrets

```bash
cat .gitignore
```

**Verify contains:**
- [ ] `.env`
- [ ] `.env.*`
- [ ] `!.env.example` (exception to track examples)

### Docker Security

```bash
cat backend/.dockerignore
```

**Verify contains:**
- [ ] `.env`
- [ ] `.env.*`
- [ ] `!.env.example`
- [ ] `node_modules`

---

## Functional Testing (Optional)

### API Endpoint Testing

With backend running (local or Docker):

#### User Registration
```bash
curl -X POST http://localhost:4000/user/register \
  -H "Content-Type: application/json" \
  -d '{
    "fullname": {"firstname": "Test", "lastname": "User"},
    "email": "test@example.com",
    "password": "password123"
  }'
```

- [ ] Returns token and user object
- [ ] Status 201

#### User Login
```bash
curl -X POST http://localhost:4000/user/login \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "password123"
  }'
```

- [ ] Returns token
- [ ] Status 200

---

## Documentation Review

- [ ] Read `QUICKSTART.md` - 5-minute setup guide
- [ ] Review `PHASE0-SUMMARY.md` - Complete overview
- [ ] Check `PHASE0-TESTING.md` - Detailed testing guide
- [ ] Review `PHASE0-IMPLEMENTATION-REPORT.md` - Full report
- [ ] View `PHASE0-CHANGES-VISUAL.txt` - Visual diagrams

---

## Final Verification

### All Tests Passed?

- [ ] Backend starts locally ✓
- [ ] MongoDB connection works ✓
- [ ] Health endpoint responds ✓
- [ ] 404 handler works ✓
- [ ] Graceful shutdown works ✓
- [ ] Frontend builds successfully ✓
- [ ] Docker image builds ✓
- [ ] Docker container runs ✓
- [ ] Docker Compose works ✓
- [ ] Secrets protected in Git ✓
- [ ] Secrets protected in Docker ✓

### Ready for Git Commit?

```bash
# Check status
git status

# Should NOT see:
# - backend/.env
# - frontend/.env

# Should see:
# - All new files (Dockerfile, .dockerignore, .env.example, etc.)
# - Modified files (app.js, socket.js, server.js, etc.)

# Add all Phase 0 changes
git add .

# Verify one more time
git status

# Commit
git commit -m "feat: Phase 0 - Production-ready Docker configuration

- Add multi-stage Dockerfile with Node 24 LTS Alpine
- Implement health check endpoint (/health)
- Add graceful shutdown (SIGTERM/SIGINT handlers)
- Fix CORS security (remove wildcards, use env whitelist)
- Improve error handling (global handler, 404 handler)
- Add database connection pooling and auto-reconnect
- Optimize frontend build (React plugin, code splitting)
- Add comprehensive documentation and testing guides
- Secure secrets (.env excluded from Git and Docker)
- Add Docker Compose for local testing"

# Push to remote
git push origin main
```

- [ ] Committed successfully
- [ ] No secrets in commit
- [ ] Pushed to remote

---

## Next Steps

After all tests pass:

1. **Phase 1 Prerequisites:**
   - [ ] Install Terraform: `winget install Hashicorp.Terraform`
   - [ ] Configure AWS CLI: `aws configure`
   - [ ] Prepare GitHub repository for OIDC
   - [ ] Review AWS region: ap-south-1 (Mumbai)

2. **Phase 1 Scope:**
   - Terraform infrastructure as code
   - VPC with public/private subnets
   - Security groups
   - ECR repository
   - IAM roles for ECS
   - AWS Secrets Manager setup

---

## Troubleshooting

If any test fails, refer to:
- `PHASE0-TESTING.md` → Troubleshooting section
- `PHASE0-IMPLEMENTATION-REPORT.md` → Known issues

Common issues:
- **Docker not running**: Start Docker Desktop
- **MongoDB connection failed**: Check connection string, network access
- **Port 4000 in use**: Kill existing process
- **CORS errors**: Check `CORS_ORIGINS` in `.env`

---

**Phase 0 Testing Complete:** _____ / _____ / _____  
**Tested By:** _____________________  
**Ready for Phase 1:** ☐ Yes  ☐ No  
**Notes:** _____________________________________
