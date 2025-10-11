# 🌐 Web App Control Interface

## Quick Start

### 1. Start All Services
```bash
./START_BACKEND.sh
```

This starts:
- ✅ Convex backend (http://127.0.0.1:3210)
- ✅ WebSocket server (ws://localhost:3001)
- ✅ Web app (http://localhost:3000)

### 2. Open Web Interface

Visit: **http://localhost:3000**

### 3. Launch iPad App

1. Open Xcode and run the app
2. Tap **"API Mode"** button
3. Wait for "✓ Connected to web app"

### 4. Control from Web

Click **"Connect to Rocket"** in the web interface. It will:
- Create a new session
- Display the session ID
- Enable all control buttons
- Start live telemetry streaming

## 🎮 Using the Interface

### Preset Commands
- **Start Landing** - Begins autonomous landing
- **Emergency Abort** - Stops everything immediately
- **Reset Simulation** - Returns rocket to starting position
- **Manual/Auto Mode** - Switch control modes

### Parameter Controls (Sliders)
1. **Adjust slider** to desired value
2. **Click "Apply" button** to send to rocket
3. Watch iPad app respond within 1 second!

### Live Telemetry
- Click "Start Telemetry Stream" to see real-time data
- Updates 10 times per second
- Shows: altitude, speed, tilt, thrust, phase, fuel

### Activity Log
- Shows all commands sent
- Displays success/error status
- Timestamped entries

## 🤖 AI Agent Integration

The web app is designed to work as function calling tools for AI agents.

### Function Tools Available

```javascript
// Import the tools definition
const tools = require('./agent-tools.json');

// Each tool maps to a rocket command:
1. start_landing_sequence()
2. abort_mission()
3. reset_simulation()
4. set_stability_assist(level: 0-100)
5. set_hover_height(height: 2-8)
6. set_max_thrust(thrust: 5000-12000)
7. toggle_wind_effects(enabled: true/false)
8. switch_to_manual_control()
9. switch_to_auto_control()
10. get_telemetry()
```

### Example: Gemini Live API Integration

```javascript
// 1. User speaks: "Start landing and set stability to 75"

// 2. Gemini processes and returns function calls:
const functionCalls = [
  { name: "set_stability_assist", arguments: { level: 75 } },
  { name: "start_landing_sequence", arguments: {} }
];

// 3. Execute via webapp API:
for (const call of functionCalls) {
  if (call.name === "set_stability_assist") {
    await window.rocketAPI.sendParameterCommand(
      'set_stability_assist', 
      call.arguments
    );
  } else if (call.name === "start_landing_sequence") {
    await window.rocketAPI.sendPresetCommand('start_landing');
  }
}

// 4. Get feedback:
const telemetry = await window.rocketAPI.getTelemetry();

// 5. Gemini speaks back:
// "I've set stability assist to 75% and started the landing sequence. 
//  The rocket is currently at 15.2 meters altitude."
```

### Example: Pipecat Integration

```python
# In your Pipecat pipeline:

from pipecat.processors.frameworks.gemini import GeminiProcessor
from pipecat.transports.daily import DailyTransport

# Define tools for Gemini
tools = [
    {
        "function_declarations": [
            {
                "name": "start_landing_sequence",
                "description": "Start rocket landing",
                "parameters": {"type": "object", "properties": {}}
            },
            {
                "name": "set_stability_assist",
                "description": "Set stability level 0-100%",
                "parameters": {
                    "type": "object",
                    "properties": {
                        "level": {"type": "number", "minimum": 0, "maximum": 100}
                    },
                    "required": ["level"]
                }
            }
        ]
    }
]

# When function is called:
async def handle_function_call(function_name, arguments):
    if function_name == "start_landing_sequence":
        # Call your webapp API
        await send_command("preset", "start_landing", {})
        return "Landing sequence started"
    
    elif function_name == "set_stability_assist":
        level = arguments["level"]
        await send_command("parameter_adjustment", "set_stability_assist", {"level": level})
        return f"Stability set to {level}%"
```

## 🎯 Voice Command Examples

Users can say:
- "Start landing"
- "Set stability to maximum"
- "Make it easier" → sets stability to 100%
- "How high is the rocket?" → calls get_telemetry()
- "Emergency stop" → abort_mission()
- "Reset everything" → reset_simulation()
- "Enable wind effects"
- "Set hover height to 5 meters"

## 🔧 Developer Console

Open browser console (F12) to use JavaScript API directly:

```javascript
// Connect
await window.rocketAPI.createSession();

// Send commands
await window.rocketAPI.sendPresetCommand('start_landing');
await window.rocketAPI.setStabilityAssist(); // Uses slider value

// Process voice text
await window.rocketAPI.processVoiceCommand('set stability to 50');

// Get telemetry
const data = await window.rocketAPI.getTelemetry();
console.log(data);

// Get session ID for external use
const sessionId = window.rocketAPI.getSessionId();
```

## 📊 System Architecture

```
Voice Input (User speaks)
    ↓
Google Realtime API (Speech-to-Text)
    ↓
Gemini Live API (Intent + Function Calling)
    ↓
Web App (Execute function calls)
    ↓
Convex Database (Command queue)
    ↓
iPad App (Polls and executes)
    ↓
Rocket Simulation (Visual response)
    ↓
Telemetry Stream Back to Web
    ↓
Gemini (Generate response)
    ↓
Text-to-Speech (Speak to user)
```

## 🚀 Next Steps for YC Hackathon

1. **Add Gemini Live API** - Voice input/output
2. **Add Pipecat** - Voice pipeline framework
3. **Test voice commands** - "Start landing", "Set stability to 75"
4. **Add visual feedback** - Speak back telemetry data
5. **Demo script** - Prepare impressive demo scenarios

The webapp is ready to be the control center for your voice-controlled rocket! 🎉
