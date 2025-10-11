# 🔄 Session Synchronization Guide

## How Web App and iPad Share the Same Session

### ✅ Recommended Flow (Web First)

**Step 1: Start Backend**
```bash
./START_BACKEND.sh
```

**Step 2: Open Web App**
- Visit http://localhost:3000
- Click "Connect to Rocket"
- Note the session ID (e.g., `rocket_1760213838539_pltobmici`)

**Step 3: Launch iPad App**
- Run in Xcode
- Tap "API Mode"
- **iPad automatically finds and joins the web session!** 🎯

### How It Works

When you tap "API Mode" on iPad, it:

1. **Looks for active sessions** in the database
2. **Finds the web app session** (if exists)
3. **Joins that session** automatically
4. **Starts polling for commands** from that session

```
Web App creates session → iPad finds and joins it → Both use same session!
```

### Alternative Flow (iPad First)

If you start iPad first:
1. iPad creates a new session
2. Session ID shown in console logs
3. You'd need to manually copy/paste it to web app

**But the auto-join flow is much easier!** 👍

## 🎯 Usage Example

### Demo Scenario

**Terminal 1:**
```bash
./START_BACKEND.sh
```

**Browser:**
1. Open http://localhost:3000
2. Click "Connect to Rocket"
3. See: "Connected to Session: rocket_xxx"

**iPad (Xcode):**
1. Run app (⌘R)
2. Tap "API Mode" button
3. Console shows: "🔗 Joined active web session: rocket_xxx"

**Browser (Test Commands):**
1. Click "Set Stability to 50%"
2. Click "Apply Stability"
3. Watch iPad slider move to 50%! 🎉

**Voice Control (Future):**
1. Say: "Start landing sequence"
2. Gemini → Function call → Web API → Convex → iPad
3. Rocket begins autonomous landing!

## 🔍 Troubleshooting

### iPad creates new session instead of joining

**Cause**: No active sessions in database when iPad connects

**Solutions:**
1. Connect web app FIRST, then iPad
2. Or manually enter session ID in web app

### Commands not working between web and iPad

**Check session IDs match:**

**In iPad Console:**
```
✅ API mode activated - Session: rocket_xxx
```

**In Web App:**
Look at Session ID field - should match!

**If different:**
- Disconnect both
- Connect web app first
- Then connect iPad
- Should auto-join now

### How to verify they're connected to same session

**Check active sessions:**
```bash
curl -s -X POST http://127.0.0.1:3210/api/query \
  -H "Content-Type: application/json" \
  -d '{"path": "rocket:getActiveSessions"}' | jq .
```

Should show ONE active session if both connected.

## 💡 Best Practices

### For Demos
1. **Always start web app first**
2. Wait for session ID to appear
3. Then connect iPad
4. Verify session IDs match

### For Development
- Use web console: `window.rocketAPI.getSessionId()`
- Check iPad console for session confirmations
- Monitor Convex dashboard for active sessions

### For Voice AI
- Web app maintains the session
- AI sends commands to web session
- iPad automatically receives and executes
- Perfect for live demos!

## 🎬 Demo Script

**Presenter:**
1. "Let me connect to the rocket simulation..."
   - Click "Connect" in web app
   - Session ID appears

2. "Now the iPad app connects automatically..."
   - Tap "API Mode" on iPad
   - Shows "Joined active web session"

3. "Watch as I control the rocket from here..."
   - Click "Set Stability to 75%"
   - iPad slider moves in real-time!

4. "And when we add voice control..." (future)
   - Speak: "Start landing sequence"
   - Rocket begins autonomous descent
   - Live telemetry updates on screen

**The session synchronization is seamless!** ✨
