# Rocket Control Web App

Simple web interface for controlling the YC Hackathon rocket simulation.

## Quick Start

```bash
cd webapp
node server.js
```

Then open: **http://localhost:3000**

## Features

### 🔌 Connection Management
- Connect to Convex backend
- Auto-generates session ID
- Persists connection in localStorage
- Real-time connection status

### ⚡ Preset Commands
- **Start Landing** - Begin autonomous landing sequence
- **Emergency Abort** - Immediate mission abort
- **Reset Simulation** - Reset to initial state
- **Manual/Auto Mode** - Switch control modes

### 🎛️ Parameter Controls
- **Stability Assist** (0-100%) - Adjustable difficulty
- **Hover Height** (2-8m) - Target landing approach altitude
- **Max Thrust** (5000-12000N) - Engine power limit
- **Wind Effects** - Enable/disable wind simulation

### 📊 Live Telemetry
- Altitude and vertical speed
- Tilt angle and thrust
- Flight phase
- Fuel remaining
- Updates at 10Hz when enabled

### 📝 Activity Log
- Real-time command logging
- Success/error tracking
- Timestamped entries

## API Integration

The webapp exposes a global `rocketAPI` object for easy integration:

```javascript
// Connect to rocket
await window.rocketAPI.createSession();

// Send commands
await window.rocketAPI.sendPresetCommand('start_landing');
await window.rocketAPI.setStabilityAssist(); // Uses slider value

// Get session info
const sessionId = window.rocketAPI.getSessionId();

// Process voice commands
await window.rocketAPI.processVoiceCommand('set stability to 75');
```

## Voice Command Processing

The webapp includes built-in voice command mapping:

```javascript
// Direct matches
"start landing" → start_landing
"abort mission" → abort_mission
"reset simulation" → reset_simulation

// Smart parsing
"set stability to 75" → set_stability_assist(level: 75)
"hover height to 5" → set_hover_height(height: 5.0)
"maximum stability" → set_stability_assist(level: 100)
"enable wind" → toggle_wind(enabled: true)
```

## AI Agent Integration

### Function Tools for Gemini/GPT

The webapp can be used as function calling tools:

```javascript
const tools = [
  {
    name: "start_landing",
    description: "Start the autonomous landing sequence",
    parameters: {}
  },
  {
    name: "set_stability_assist", 
    description: "Set stability assist level (0-100%). Higher = easier.",
    parameters: {
      type: "object",
      properties: {
        level: {
          type: "number",
          description: "Stability level 0-100",
          minimum: 0,
          maximum: 100
        }
      }
    }
  },
  {
    name: "abort_mission",
    description: "Emergency abort the landing",
    parameters: {}
  },
  {
    name: "set_hover_height",
    description: "Set target hover height in meters",
    parameters: {
      type: "object",
      properties: {
        height: {
          type: "number",
          description: "Height in meters (2-8)",
          minimum: 2,
          maximum: 8
        }
      }
    }
  }
];
```

### Example AI Integration

```javascript
// When AI agent calls a function:
async function handleAIFunctionCall(functionName, parameters) {
  switch(functionName) {
    case 'start_landing':
      await window.rocketAPI.sendPresetCommand('start_landing');
      return "Landing sequence initiated";
      
    case 'set_stability_assist':
      await window.rocketAPI.sendParameterCommand('set_stability_assist', parameters);
      return `Stability assist set to ${parameters.level}%`;
      
    case 'abort_mission':
      await window.rocketAPI.sendPresetCommand('abort_mission');
      return "Mission aborted";
      
    case 'set_hover_height':
      await window.rocketAPI.sendParameterCommand('set_hover_height', parameters);
      return `Hover height set to ${parameters.height}m`;
  }
}
```

## Integration with Pipecat/Gemini

### Step 1: Voice Input
User speaks: "Set stability to maximum and start landing"

### Step 2: AI Processing (Gemini Live API)
```javascript
const response = await gemini.processVoice(audioInput);
// Returns: function calls for set_stability_assist(100) and start_landing
```

### Step 3: Execute via Webapp
```javascript
for (const call of response.functionCalls) {
  await handleAIFunctionCall(call.name, call.parameters);
}
```

### Step 4: Feedback
```javascript
const telemetry = await window.rocketAPI.getTelemetry();
// Speak back: "Stability set to 100%, landing sequence started. 
//              Current altitude: 15.2 meters"
```

## Usage Example

```javascript
// In browser console:

// Connect
await window.rocketAPI.createSession();

// Test voice processing
await window.rocketAPI.processVoiceCommand("start landing");
await window.rocketAPI.processVoiceCommand("set stability to 75");
await window.rocketAPI.processVoiceCommand("enable wind");

// Get current telemetry
const telemetry = await window.rocketAPI.getTelemetry();
console.log(telemetry);
```

## File Structure

```
webapp/
├── index.html          # Main UI
├── rocket-control.js   # API client and logic
├── server.js           # Simple HTTP server
├── package.json        # Dependencies
└── README.md           # This file
```

## Next Steps

1. **Add Gemini Live API** - Voice input/output
2. **Add Pipecat** - Voice pipeline processing
3. **Function Calling** - Map voice to rocket controls
4. **Real-time Feedback** - Speak telemetry data back

The webapp is ready to be the bridge between voice AI and rocket control! 🚀
