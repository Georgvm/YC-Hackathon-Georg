# Deploy Convex to Cloud (Best Solution for Real iPad)

## The Problem

Physical iPads can't easily access localhost services on your Mac, even over USB. Network isolation prevents local IP access too.

## The Solution: Cloud Dev Deployment

Convex's cloud dev deployment is:
- ✅ **Free** for development
- ✅ **Fast** (< 1 minute setup)
- ✅ **Accessible from anywhere** (iPad, phone, web)
- ✅ **Still your private dev environment**
- ✅ **Perfect for demos**

## Setup (One Time)

### Step 1: Login to Convex

```bash
cd /Users/kesku/Documents/YC-Hackathon-Georg
npx convex login
```

This will:
1. Open a browser
2. Ask you to sign up/login (free account)
3. Authenticate your CLI

### Step 2: Initialize Project

```bash
npx convex dev
```

This will:
1. Ask to create a new project (say yes)
2. Create a dev deployment
3. Give you a deployment URL like: `https://impressive-greyhound-224.convex.cloud`
4. Start syncing your functions

### Step 3: Copy Your Deployment URL

From the console output, copy the URL (something like `https://happy-animal-123.convex.cloud`)

### Step 4: Update iPad App

In `ConvexClient.swift`, change:

```swift
init(baseURL: String = "https://happy-animal-123.convex.cloud",  // ← Your actual URL
     websocketURL: String = "ws://localhost:3001") {
```

### Step 5: Update Web App

In `webapp/index.html`, change the default URL:

```html
<input type="text" id="convexUrl" value="https://happy-animal-123.convex.cloud" ...>
```

### Step 6: Rebuild and Test

1. **Rebuild iPad app** (⌘R)
2. **Tap "API Mode"**
3. **Should connect!** ✅

## Benefits for YC Hackathon

1. **Works from any device** - iPad, phone, laptop
2. **No network issues** - Cloud-based, always accessible
3. **Better for demos** - No "localhost" or IP address hassles
4. **Looks more professional** - Real deployment URL
5. **Free tier is generous** - More than enough for hackathon

## After Cloud Setup

Your START_BACKEND.sh won't be needed anymore! Just run:

```bash
npx convex dev
```

And everything works from anywhere! 🌐

## Quick Command

```bash
cd /Users/kesku/Documents/YC-Hackathon-Georg
npx convex login  # One-time
npx convex dev    # Start dev with cloud deployment
```

The cloud deployment is actually the **standard way** to use Convex. The local deployment was causing issues anyway with the GitHub rate limit! 🚀
