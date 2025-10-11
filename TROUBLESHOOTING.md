# Troubleshooting Guide

## Issue: API Button Not Showing in UI

### ✅ FIXED - The API mode toggle is now visible at the top of the control panel

**What was wrong:**
- The API mode toggle was only in the `apiControlPanel` which only shows when already in API mode
- This created a chicken-and-egg problem

**What was fixed:**
- Added API mode toggle buttons to the main control panel
- Now you'll see "Local" and "API Mode" buttons at the top of the controls
- You can switch between modes at any time

### How to Use API Mode

1. **Build and Run** the iPad app in Xcode
2. **Look at the Control Panel** on the right side
3. **Find "Control Mode"** section at the top (should be first thing after "CONTROLS" header)
4. **Tap "API Mode"** button
5. **Watch for connection status** - it should say "✓ Connected to web app"

## Setup Checklist

### Before Running the App

- [ ] **Convex Backend Running**
  ```bash
  cd convex
  npm install
  npx convex dev
  ```
  Should see: "✔ Started running a deployment locally at http://127.0.0.1:3210"

- [ ] **Correct URL in ConvexClient.swift** (Line 129)
  ```swift
  init(baseURL: String = "http://127.0.0.1:3210", ...)
  ```

- [ ] **App Built Successfully** in Xcode (⌘B)

### Visual Guide - What You Should See

#### Control Panel (Right Side)
```
┌─────────────────────────────────────┐
│ CONTROLS                            │
├─────────────────────────────────────┤
│ 📱 Control Mode    [Standalone]     │
│ ┌──────┐  ┌──────────┐             │
│ │Local │  │ API Mode │             │
│ └──────┘  └──────────┘             │
│ Tap 'API Mode' to enable voice...  │
├─────────────────────────────────────┤
│ 🛡️ Stability Assist           100% │
│ ━━━━━━━━━━━━━━━━━━━━●             │
└─────────────────────────────────────┘
```

#### When Connected (API Mode Active)
```
┌─────────────────────────────────────┐
│ 📱 Control Mode    [API Controlled] │
│ ┌──────┐  ┌──────────┐             │
│ │Local │  │ API Mode │ ← (green)   │
│ └──────┘  └──────────┘             │
│ ✓ Connected to web app - Voice...  │
└─────────────────────────────────────┘
```

## Common Issues

### 1. "API Mode" button is grayed out or disabled

**Cause**: Already in API mode
**Solution**: This is normal! The button shows which mode you're in

### 2. Tapping "API Mode" does nothing

**Possible causes:**
- Convex backend not running
- Wrong URL in ConvexClient.swift
- Network permissions

**Debug steps:**
```swift
// Check Xcode console for these messages:
"🔄 Switching to API controlled mode..."
"✅ API mode activated"
// OR error messages:
"❌ Failed to switch to API mode"
"❌ Failed to create session: ..."
```

**Solutions:**
1. Verify Convex is running:
   ```bash
   curl http://127.0.0.1:3210/api/query
   # Should return JSON, not error
   ```

2. Check iOS simulator network access:
   - Simulator can access `localhost` or `127.0.0.1`
   - If using device, use your computer's IP address instead

3. Update URL for physical device:
   ```swift
   // Find your Mac's IP: System Settings > Network
   init(baseURL: String = "http://192.168.1.XXX:3210", ...)
   ```

### 3. Connected but commands not working

**Check Convex console:**
```bash
# In terminal where convex dev is running
# You should see function calls logged
```

**Test manually:**
```bash
# Get session ID from app logs in Xcode console
SESSION_ID="rocket_..."

# Send test command
curl -X POST http://127.0.0.1:3210/api/mutation \
  -H "Content-Type: application/json" \
  -d '{
    "path": "rocket:sendCommand",
    "args": {
      "sessionId": "'$SESSION_ID'",
      "commandType": "preset",
      "command": "start_landing",
      "parameters": {}
    }
  }'
```

**Check app console for:**
```
🔄 Started command polling
📨 Processing command: start_landing
🚀 Starting landing sequence via API
```

### 4. Telemetry not showing in Convex

**Verify streaming is active:**
- Open Convex dashboard: http://127.0.0.1:6790/?d=anonymous-convex
- Go to "Data" tab
- Look for `telemetry_data` table
- Should see new entries every 100ms (10Hz)

**If no data:**
1. Check app is in API mode (not standalone)
2. Verify session was created
3. Look for errors in Xcode console:
   ```
   ⚠️ Telemetry upload failed: 500
   ❌ Failed to send telemetry: ...
   ```

### 5. App crashes when switching modes

**Most likely cause**: MainActor isolation issues

**Check for errors about:**
- "actor-isolated"
- "synchronous nonisolated context"

**Solution**: Already fixed in the codebase, rebuild app (⌘B)

## Debugging Tips

### Enable Detailed Logging

In `ConvexClient.swift`, uncomment debug prints:
```swift
func sendTelemetry(_ data: TelemetryData) async {
    print("📤 Sending telemetry: altitude=\(data.altitude)")
    // ...
}
```

### Monitor Network Traffic

Use Charles Proxy or similar to see HTTP requests:
- Should see POST to `http://127.0.0.1:3210/api/mutation`
- Check request/response bodies
- Verify correct JSON format

### Check Convex Dashboard

Visit: http://127.0.0.1:6790/?d=anonymous-convex

**What to check:**
1. **Functions tab**: See function calls in real-time
2. **Data tab**: Browse tables and data
3. **Logs tab**: See any errors or warnings

### Xcode Console Commands

Filter console output:
- Search for "API" to see API-related logs
- Search for "Convex" to see backend logs
- Search for "❌" to see errors only
- Search for "✅" to see successes only

## Still Having Issues?

### Reset Everything

1. **Stop Convex**: Ctrl+C in terminal
2. **Clean Xcode**: Product > Clean Build Folder (⌘⇧K)
3. **Delete Derived Data**: 
   - Xcode > Settings > Locations
   - Click arrow next to Derived Data path
   - Delete YC-Hackathon-Georg folder
4. **Restart Convex**: `cd convex && npx convex dev`
5. **Rebuild App**: ⌘B then ⌘R

### Check File Contents

Verify these key files have correct content:

**ConvexClient.swift (Line 129)**:
```swift
init(baseURL: String = "http://127.0.0.1:3210",
```

**APIMode.swift (Line 39)**:
```swift
@MainActor
class APIController: ObservableObject {
```

**RocketView.swift (Line 179-240)**:
Should have "API Mode Toggle" section

### Contact Info

If still stuck:
1. Check `IMPLEMENTATION_SUMMARY.md` for architecture overview
2. Check `API_SETUP_GUIDE.md` for detailed setup
3. Check `QUICK_START.md` for quick commands

### Known Working Configuration

**macOS**: Ventura 13.0+
**Xcode**: 15.0+
**iOS Simulator**: iPad Pro 12.9"
**Convex**: Latest version
**Node**: v18.0+

The system has been tested and works with this configuration! 🎉
