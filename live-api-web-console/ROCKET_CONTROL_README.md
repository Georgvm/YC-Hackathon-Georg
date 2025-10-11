# 🚀 Rocket Landing Assistant

A voice-controlled SpaceX-style rocket landing simulation powered by Gemini Live API with real-time tool calling.

## Overview

This application transforms the Gemini Live API Web Console into an interactive rocket landing assistant. Users can control a rocket simulation through voice commands, with the AI assistant automatically executing the appropriate function calls.

## Features

- **Voice-Controlled Rocket Operations**: Control landing sequences, abort missions, and adjust parameters with natural language
- **Real-Time Telemetry Display**: Live updates of altitude, speed, tilt, thrust, fuel, and flight phase
- **Function Calling Integration**: Gemini automatically executes tool calls based on user voice commands
- **Session Management**: Create or join sessions to control rocket simulations
- **Full Parameter Control**: Adjust stability assist, hover height, max thrust, and wind effects

## Architecture

### Components

1. **RocketAPI** (`src/lib/rocket-api.ts`)
   - Client library for Convex backend communication
   - Handles all rocket control commands and telemetry queries
   - Supports session management

2. **Rocket Tools** (`src/lib/rocket-tools.ts`)
   - Function declarations for Gemini Live API
   - Tool execution handlers
   - System instructions for the AI assistant

3. **GenAILiveClient Extension** (`src/lib/genai-live-client.ts`)
   - Automatic tool call handling
   - Bidirectional function call/response flow
   - Event-based architecture

4. **RocketControl UI** (`src/components/rocket-control/RocketControl.tsx`)
   - Session creation and management
   - Live telemetry display at 10Hz
   - Visual status indicators

## Available Voice Commands

### Flight Control
- "Start landing sequence"
- "Abort mission" / "Emergency stop"
- "Reset simulation"
- "Switch to manual control"
- "Switch to automatic control"

### Parameter Adjustments
- "Set stability to [0-100]%"
- "Set hover height to [2-8] meters"
- "Set max thrust to [5000-12000] Newtons"
- "Enable wind" / "Disable wind"

### Information
- "Get telemetry" / "What's our status?" / "How high are we?"

## Function Declarations

All 10 rocket control functions are available to Gemini:

| Function | Parameters | Description |
|----------|-----------|-------------|
| `start_landing_sequence` | None | Start autonomous landing |
| `abort_mission` | None | Emergency abort |
| `reset_simulation` | None | Reset to initial state |
| `set_stability_assist` | level: 0-100 | Adjust stability |
| `set_hover_height` | height: 2-8m | Set hover altitude |
| `set_max_thrust` | thrust: 5000-12000N | Set max engine power |
| `toggle_wind_effects` | enabled: boolean | Enable/disable wind |
| `switch_to_manual_control` | None | Manual thrust control |
| `switch_to_auto_control` | None | Autonomous guidance |
| `get_telemetry` | None | Get current data |

## Setup

### Prerequisites
- Node.js 16+ or Bun
- Gemini API key
- Convex backend running (default: `https://impressive-greyhound-224.convex.cloud`)

### Installation

1. Install dependencies:
```bash
npm install
# or
bun install
```

2. Set up environment variables:
```bash
# .env
REACT_APP_GEMINI_API_KEY=your_gemini_api_key
```

3. Start the application:
```bash
npm start
# or
bun start
```

## Usage Flow

1. **Create or Join Session**
   - Click "Create New Session" to start a new rocket simulation
   - Or enter an existing Session ID to join a shared session
   - Session ID is displayed and can be copied for sharing

2. **Connect to Gemini**
   - Click the connect button in the Control Tray
   - Grant microphone permissions when prompted
   - Wait for "Connected" status

3. **Voice Control**
   - Speak naturally to the AI assistant
   - Examples:
     - "Start the landing sequence"
     - "What's our current altitude?"
     - "Make it easier, set stability to 100"
     - "Emergency abort!"

4. **Monitor Telemetry**
   - View real-time data in the Rocket Control panel
   - Telemetry updates at 10Hz
   - Color-coded flight phases

## System Instructions

The AI assistant is configured with specialized instructions for rocket control:

```
You are Rocket Control AI, an expert SpaceX-style rocket landing assistant.

Your job is to help users control a rocket landing simulation using voice commands.

When users ask questions, check telemetry first to give accurate status updates.
Be enthusiastic about space and rockets! Keep responses brief and conversational.
Always confirm actions and explain what they mean in simple terms.
```

## Backend Integration

The application connects to a Convex backend with the following mutations/queries:

### Mutations
- `rocket:createSession` - Create a new rocket session
- `rocket:sendCommand` - Send control commands
- `rocket:endSession` - End a session

### Queries
- `rocket:getLatestTelemetry` - Get current telemetry data

### Command Types

**Preset Commands** (no parameters):
- `start_landing`
- `abort_mission`
- `reset_simulation`
- `switch_to_manual`
- `switch_to_auto`

**Parameter Adjustments** (with parameters):
- `set_stability_assist` - { level: number }
- `set_hover_height` - { height: number }
- `set_max_thrust` - { thrust: number }
- `toggle_wind` - { enabled: boolean }

## Development

### File Structure

```
src/
├── lib/
│   ├── rocket-api.ts           # API client
│   ├── rocket-tools.ts         # Tool declarations
│   └── genai-live-client.ts    # Extended client
├── components/
│   └── rocket-control/
│       ├── RocketControl.tsx   # UI component
│       └── rocket-control.scss # Styles
└── App.tsx                     # Main integration

tests/
├── agent-tools.json            # Original tool spec
├── bot-rocket-gemini.py        # Python reference
├── rocket-control.js           # JS API reference
└── server.js                   # Test server
```

### Extending Functionality

To add new rocket control functions:

1. Add the function to `RocketAPI` class
2. Add the declaration to `getRocketToolDeclarations()`
3. Add the case to `executeRocketFunction()`
4. Update the system instructions if needed

## Testing

### With Test Server

The `tests/` directory includes a standalone web interface:

```bash
cd tests
node server.js
# Open http://localhost:3000
```

This provides a visual control panel for testing the Convex backend integration.

### With Python Bot

The `bot-rocket-gemini.py` provides a reference implementation using Pipecat:

```bash
cd tests
python bot-rocket-gemini.py -u <daily_room_url> -t <token>
```

## Troubleshooting

### Connection Issues
- Verify Gemini API key is set correctly
- Check Convex backend is accessible
- Ensure microphone permissions are granted

### Tool Calls Not Working
- Check browser console for errors
- Verify tool declarations match function signatures
- Confirm tool call handler is registered

### Telemetry Not Updating
- Verify session ID is valid
- Check network requests to Convex
- Ensure backend is returning telemetry data

## API Reference

### RocketAPI Methods

```typescript
// Session Management
await rocketAPI.createSession(mode?: string): Promise<string>
await rocketAPI.endSession(finalStatus?: string): Promise<void>
rocketAPI.setSessionId(sessionId: string): void
rocketAPI.getSessionId(): string | null

// Flight Control
await rocketAPI.startLandingSequence(): Promise<string>
await rocketAPI.abortMission(): Promise<string>
await rocketAPI.resetSimulation(): Promise<string>
await rocketAPI.switchToManualControl(): Promise<string>
await rocketAPI.switchToAutoControl(): Promise<string>

// Parameter Adjustments
await rocketAPI.setStabilityAssist(level: number): Promise<string>
await rocketAPI.setHoverHeight(height: number): Promise<string>
await rocketAPI.setMaxThrust(thrust: number): Promise<string>
await rocketAPI.toggleWindEffects(enabled: boolean): Promise<string>

// Telemetry
await rocketAPI.getTelemetry(): Promise<string>
await rocketAPI.getTelemetryRaw(): Promise<RocketTelemetry | null>
```

### Telemetry Data Structure

```typescript
interface RocketTelemetry {
  altitude: number;           // meters
  verticalSpeed: number;      // m/s (negative = descending)
  tiltAngle: number;          // degrees
  thrust: number;             // Newtons
  phase: string;              // 'approach' | 'descend' | 'hover' | 'touchdown' | 'landed' | 'crashed'
  fuelPercentage: number;     // 0-100
  currentMass: number;        // kg
  coordinates: {
    x: number;
    y: number;
    z: number;
  };
}
```

## Performance

- **Telemetry Update Rate**: 10Hz (100ms intervals)
- **Tool Call Latency**: Typically 200-500ms for simple commands
- **Voice-to-Action Time**: ~1-2 seconds including speech recognition and function execution

## License

Copyright 2024 Google LLC

Licensed under the Apache License, Version 2.0

