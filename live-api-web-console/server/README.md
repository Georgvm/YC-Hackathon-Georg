# 🚀 Rocket Control PipeCat Server

PipeCat server for voice-controlled rocket landing simulation using Gemini Live API.

## Overview

This server replaces the direct WebSocket connection to Gemini with a PipeCat pipeline that:
- Handles WebRTC media streaming via Daily
- Connects to Gemini Live API for speech-to-speech
- Automatically executes rocket control function calls
- Manages conversation context and interruptions

## Architecture

```
React Frontend
    ↓ WebRTC (Daily)
FastAPI Server (server.py)
    ↓ Creates rooms
PipeCat Bot (bot_rocket_gemini.py)
    ↓ Pipeline
Gemini Live API
    ↓ Function Calls
Convex Backend → iOS Rocket Sim
```

## Setup

### 1. Install Dependencies

```bash
cd live-api-web-console/server
python3 -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
pip install -r requirements.txt
```

### 2. Configure Environment

Create `.env` file:

```bash
# Daily API - Get from https://dashboard.daily.co/u/signup
DAILY_API_KEY=your_daily_api_key_here

# Gemini API - Get from https://aistudio.google.com/apikey
GEMINI_API_KEY=your_gemini_api_key_here

# Convex Backend (default works for demo)
CONVEX_URL=https://impressive-greyhound-224.convex.cloud

# Default session (or pass from frontend)
DEFAULT_ROCKET_SESSION=rocket_1760226871686_doxdicucp
```

### 3. Run Server

```bash
python server.py
```

Server will start on `http://localhost:7860`

## API Endpoints

### POST `/connect`

Creates a Daily room and starts a rocket control bot.

**Request:**
```json
{
  "session_id": "rocket_1760226871686_doxdicucp"  // optional
}
```

**Response:**
```json
{
  "room_url": "https://your-domain.daily.co/room-name",
  "token": "eyJhbGc...",
  "session_id": "rocket_1760226871686_doxdicucp"
}
```

### GET `/`

Health check endpoint.

**Response:**
```json
{
  "status": "ok",
  "message": "Rocket Control PipeCat Server",
  "bots_running": 1
}
```

## Function Calling

The bot implements **15 rocket control functions** that are automatically registered with Gemini:

### Flight Control
- `start_landing_sequence()` - Start autonomous landing
- `abort_mission()` - Emergency abort
- `reset_simulation()` - Reset to initial state
- `switch_to_manual_control()` - Manual thrust control
- `switch_to_auto_control()` - Autonomous guidance

### Parameters
- `set_stability_assist(level: int)` - Stability 0-100%
- `set_hover_height(height: float)` - Hover altitude 2-8m
- `set_max_thrust(thrust: int)` - Max power 5000-12000N
- `toggle_wind_effects(enabled: bool)` - Wind on/off

### Landing Profiles
- `set_landing_profile(profile: str)` - conservative/balanced/aggressive/fuel_efficient
- `set_landing_aggressiveness(level: int)` - Speed 0-100%

### Multi-Engine Control
- `set_engine_thrust(engine_id: int, thrust: int)` - Per-engine thrust 0-3000N
- `disable_engine(engine_id: int)` - Simulate engine failure
- `enable_engine(engine_id: int)` - Restore engine

### Telemetry
- `get_telemetry()` - Get current status
- `get_engine_status()` - Detailed engine info

## How It Works

### 1. Client Connection
React frontend connects to `/connect` endpoint

### 2. Room Creation
Server creates Daily room and generates access token

### 3. Bot Spawns
Server starts `bot_rocket_gemini.py` subprocess with room credentials

### 4. Pipeline Execution
```python
Pipeline([
    transport.input(),         # Receive audio from user
    rtvi,                      # RTVI events
    context_aggregator.user(), # Conversation history
    llm,                       # Gemini Live processing
    transport.output(),        # Send audio to user
    context_aggregator.assistant(),
])
```

### 5. Function Calling
- User speaks: "Start landing"
- Gemini recognizes intent
- Calls `start_landing_sequence()`
- PipeCat executes function
- HTTP call to Convex backend
- Convex updates iOS app
- Bot responds with confirmation

## Development

### Run with Auto-Reload

```bash
python server.py --reload
```

### View Logs

```bash
# Server logs show room creation and bot management
[INFO] 🚀 Created room: https://...
[INFO] ✅ Bot started with PID 12345

# Bot logs show function calls and Gemini interactions
[DEBUG] 🚀 Starting landing sequence
[DEBUG] 📊 Fetching telemetry
```

### Debug Mode

Set log level in `bot_rocket_gemini.py`:

```python
logger.add(sys.stderr, level="DEBUG")  # Change to "INFO" for less verbose
```

## Frontend Integration

### Install PipeCat Client

```bash
cd live-api-web-console
npm install @pipecat-ai/client-js @pipecat-ai/daily-transport
```

### Use PipeCat Context

Replace `LiveAPIProvider` with `PipecatProvider`:

```tsx
// Old (Direct Gemini)
import { LiveAPIProvider } from "./contexts/LiveAPIContext";

// New (PipeCat)
import { PipecatProvider } from "./contexts/PipecatContext";

function App() {
  return (
    <PipecatProvider serverUrl="http://localhost:7860">
      <AppContent />
    </PipecatProvider>
  );
}
```

### Connect to Bot

```tsx
const { connect, disconnect, connected } = usePipecatContext();

// Connect button
<button onClick={connected ? disconnect : connect}>
  {connected ? "Disconnect" : "Connect"}
</button>
```

## Troubleshooting

### Bot doesn't start
- Check `DAILY_API_KEY` and `GEMINI_API_KEY` in `.env`
- Verify Python environment has all dependencies
- Check server logs for errors

### No audio
- Grant browser microphone permissions
- Check Daily dashboard for room activity
- Verify WebRTC ports aren't blocked

### Function calls not working
- Check Convex backend is accessible
- Verify session ID exists in Convex
- Check bot logs for function execution errors

### Connection fails
- Ensure server is running on port 7860
- Check CORS settings if frontend on different domain
- Verify Daily API key is valid

## Production Deployment

### Environment Variables

Set these in your production environment:
- `DAILY_API_KEY` - Daily API credentials
- `GEMINI_API_KEY` - Google AI API key
- `CONVEX_URL` - Your Convex deployment URL

### Scaling

For multiple concurrent users:
1. Use a process pool for bot management
2. Implement bot cleanup on timeout
3. Add rate limiting on `/connect` endpoint
4. Monitor Daily usage and quotas

### Security

1. **Restrict CORS origins** in production:
```python
allow_origins=["https://yourdomain.com"]
```

2. **Add authentication** for `/connect` endpoint
3. **Validate session IDs** before passing to bot
4. **Set Daily room expiration** policies

## Differences from Direct Gemini

### What Changed:
- ❌ No direct WebSocket to Gemini
- ✅ WebRTC via Daily (more reliable)
- ✅ Server-side function execution
- ✅ RTVI event framework

### What Stayed the Same:
- ✅ All 15 rocket control functions
- ✅ Convex backend integration
- ✅ Real-time telemetry display
- ✅ Voice-based interaction
- ✅ UI components

### Benefits:
- Better audio quality (Daily's WebRTC)
- More reliable connections
- Server-side secrets (API keys)
- Easier to scale
- Production-ready infrastructure

## License

Apache License 2.0 (same as original Google sample)

