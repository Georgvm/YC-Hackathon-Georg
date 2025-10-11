# GitHub Rate Limit Fix

## Problem

Convex local deployment downloads binaries from GitHub, and you've hit the API rate limit:
```
✖ GitHub API returned 403: API rate limit exceeded
```

## Solutions

### Option 1: Use Cloud Dev Deployment (Recommended)

Instead of local deployment, use Convex's free cloud dev deployment:

```bash
# Login to Convex (one-time setup)
npx convex login

# This will open a browser to authenticate
# Create a free account if you don't have one

# Then run dev normally
npx convex dev
```

**Benefits:**
- No GitHub rate limits
- Faster startup
- Accessible from anywhere
- Free for development

### Option 2: Wait for Rate Limit Reset

GitHub rate limits reset every hour. Wait and try again:

```bash
# Check when your rate limit resets
curl -s https://api.github.com/rate_limit | jq .
```

### Option 3: Use Authenticated GitHub Access

Set a GitHub token to get higher rate limits:

```bash
export GITHUB_TOKEN="your_github_personal_access_token"
npx convex dev
```

## ✅ Recommended Quick Fix

**Just use cloud dev deployment:**

```bash
cd /Users/kesku/Documents/YC-Hackathon-Georg

# Login (one time only)
npx convex login

# Start dev
npx convex dev
```

This will:
1. Create a cloud dev deployment
2. Give you a deployment URL
3. Work without any rate limits
4. Still be free and fast!

Then update your iPad app URL to use the cloud deployment URL (you'll see it in the console output).

## After Cloud Setup

Your `ConvexClient.swift` will need the cloud URL instead of localhost:

```swift
// Find your deployment URL from convex dev output
init(baseURL: String = "https://your-name-123.convex.cloud", ...)
```

But for local development, you can keep using localhost once the rate limit resets.

## Current Workaround

If you need to demo RIGHT NOW:

1. **Use a different network** (different IP = different rate limit)
2. **Wait 1 hour** for rate limit to reset  
3. **Or just use cloud deployment** (easiest!)

The cloud deployment is actually better for demos anyway since it's accessible from anywhere! 🌐
