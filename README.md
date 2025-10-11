# YC Hackathon - Rocket Landing Simulator

SpaceX-inspired rocket landing simulation with AI voice control for iPad.

## 🚀 Quick Start (4 Steps)

### 1. Start Backend Services
```bash
./START_BACKEND.sh
```

This starts:
- Convex backend at http://127.0.0.1:3210
- WebSocket server at ws://localhost:3001
- **Web app at http://localhost:3000** ← Open this!

### 2. Open Web Interface
Visit: **http://localhost:3000**
- Click "Connect to Rocket"
- Note the Session ID displayed

### 3. Run iPad App
1. Open `YC-Hackathon-Georg.xcodeproj` in Xcode
2. Build and run (⌘R)
3. **Tap "API Mode" button** at the top of the control panel
4. Look for green "✓ Connected to web app" message

### 4. Control from Web
- Click buttons to send commands
- Adjust sliders and apply settings
- Watch iPad respond in real-time!
- Monitor live telemetry

## 📱 Using the App

### Control Panel (Right Side)
At the very top, you'll see:
```
┌────────────────────────────┐
│ 📱 Control Mode            │
│ ┌──────┐  ┌──────────┐    │
│ │Local │  │ API Mode │    │  ← Tap this!
│ └──────┘  └──────────┘    │
└────────────────────────────┘
```

**Local Mode** (Default):
- Full manual control with UI
- No external connections
- Perfect for testing the simulation

**API Mode**:
- Connects to Convex backend
- Ready for voice commands
- Telemetry streams in real-time
- Commands come from web app

### Telemetry Panel (Left Side)
Shows real-time data:
- Altitude, velocity, tilt angle
- Thrust, fuel percentage
- Flight phase (approach/descend/touchdown/landed)
- **Control Mode status** - shows if connected to API

## 🎮 Sending Commands

### Via curl
```bash
# Create session first
SESSION_ID="rocket_xxx"

# Send commands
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

### Supported Commands

**Preset Commands:**
- `start_landing` - Start autonomous landing
- `abort_mission` - Emergency abort
- `reset_simulation` - Reset to initial state
- `switch_to_manual` - Enable manual control
- `switch_to_auto` - Enable automatic control

**Parameter Adjustments:**
- `set_stability_assist` - `{level: 0-100}`
- `set_hover_height` - `{height: 2-8}`
- `set_max_thrust` - `{thrust: 5000-12000}`
- `toggle_wind` - `{enabled: true/false}`

## 📊 Monitoring

### Convex Dashboard
http://127.0.0.1:6790/?d=anonymous-convex

- View real-time function calls
- Browse database tables
- See telemetry data streaming
- Monitor active sessions

### Xcode Console
Filter by:
- `API` - API-related logs
- `✅` - Success messages
- `❌` - Errors
- `📨` - Commands received

## 🐛 Troubleshooting

### Can't see "API Mode" button?
- ✅ **FIXED!** Rebuild the app (⌘B then ⌘R)
- Button should be at the top of the control panel

### Connection fails?
```bash
# 1. Check Convex is running
curl http://127.0.0.1:3210
# Should return JSON, not error

# 2. Check URL in ConvexClient.swift (line 129)
# Should be: http://127.0.0.1:3210

# 3. Restart everything
# Stop Convex (Ctrl+C)
# Clean Xcode build (⌘⇧K)
# Restart: ./START_BACKEND.sh
# Rebuild app (⌘B then ⌘R)
```

### Commands not processing?
- Verify app is in API mode (not Local)
- Check session was created (look in Xcode console)
- Run `./TEST_API.sh` to verify backend

See `TROUBLESHOOTING.md` for detailed solutions.

## 📁 Project Structure

```
YC-Hackathon-Georg/
├── START_BACKEND.sh          # Start all services
├── TEST_API.sh               # Test API connection
├── QUICK_START.md            # Detailed guide
├── TROUBLESHOOTING.md        # Problem solutions
├── convex/                   # Convex backend
│   ├── schema.ts            # Database schema
│   └── rocket.ts            # API functions
├── websocket-server/         # WebSocket server
│   ├── websocket-server.js  # Socket.io server
│   └── example-client.js    # Test client
└── YC-Hackathon-Georg/       # iPad app
    ├── ConvexClient.swift   # API client
    ├── APIMode.swift        # Mode management
    ├── RocketView.swift     # UI with API toggle
    └── RocketController.swift # Physics & control
```

## 🎯 Next Steps for YC Hackathon

Ready for voice AI integration:

1. **Voice Commands** → Connect Google Realtime API
2. **Web Interface** → Build with Gemini Live API
3. **Function Calling** → Map voice to rocket commands
4. **Visual Enhancement** → Add chopsticks mechanism

The backend is ready to receive commands from any source!

## 🤝 Technical Details

- **Language**: Swift (iPad), TypeScript (Backend)
- **Backend**: Convex (serverless database)
- **Real-time**: WebSocket + HTTP polling
- **Physics**: SceneKit with custom PID controllers
- **Telemetry**: 10Hz streaming when in API mode
- **Commands**: REST API with Convex functions

## 📚 Documentation

- `README.md` ← You are here
- `QUICK_START.md` - Step-by-step setup
- `TROUBLESHOOTING.md` - Solutions to common issues
- `API_SETUP_GUIDE.md` - Complete API documentation
- `IMPLEMENTATION_SUMMARY.md` - Technical overview

## ✨ Features

- ✅ Realistic rocket physics simulation
- ✅ PID-based attitude and position control
- ✅ API mode for remote control
- ✅ Real-time telemetry streaming
- ✅ Command processing system
- ✅ Stability assist (0-100%)
- ✅ Mass tracking with fuel consumption
- ✅ Multiple flight phases
- ✅ Visual particle effects
- ✅ WebSocket support

Built for the YC Hackathon 2025 🚀
