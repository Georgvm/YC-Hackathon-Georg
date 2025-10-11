# YC Hackathon Rocket Simulation - API Setup Guide

## Overview

This guide walks you through setting up the complete API communication layer between the iPad rocket simulation and the web application for voice control integration.

## Architecture

```
Web App (Gemini Live API) ←→ Convex Database ←→ WebSocket Server ←→ iPad App
                                     ↓
                              Real-time Telemetry
                              Command Processing
                              Session Management
```

## Components Implemented

### 1. Convex Database Backend (`/convex/`)

**Files Created:**
- `schema.ts` - Database schema with mass tracking
- `rocket.ts` - API functions for sessions, commands, and telemetry
- `websocket.ts` - WebSocket endpoint placeholders
- `package.json` - Convex dependencies
- `convex.json` - Convex configuration

**Features:**
- Session management with heartbeat monitoring
- Real-time telemetry streaming with fuel mass tracking
- Command queue system
- Flight logging and analytics
- Comprehensive error handling

### 2. iPad App Integration

**Files Created:**
- `ConvexClient.swift` - HTTP client for Convex API
- `APIMode.swift` - Control mode management and command processing

**Files Modified:**
- `RocketView.swift` - Added API control panel and telemetry streaming

**Features:**
- Seamless mode switching (Standalone ↔ API Controlled)
- Real-time telemetry streaming at 10Hz
- Command polling and execution
- WebSocket support for bidirectional communication
- Visual status indicators and connection monitoring

### 3. WebSocket Server (`/convex/websocket-server.js`)

**Features:**
- Real-time bidirectional communication
- Session room management
- Command broadcasting
- REST API endpoints
- Health monitoring

## Setup Instructions

### Step 1: Deploy Convex Backend

```bash
# Navigate to convex directory
cd convex

# Install Convex CLI
npm install -g convex

# Install dependencies
npm install

# Initialize and deploy
convex dev
# Follow prompts to create/connect to Convex project
```

### Step 2: Start WebSocket Server

```bash
# In a new terminal, from convex directory
npm install -g nodemon
npm install --save express socket.io cors node-fetch

# Start WebSocket server
node websocket-server.js
# Server runs on http://localhost:3001
```

### Step 3: Configure iPad App

Update the Convex URL in `ConvexClient.swift`:

```swift
init(baseURL: String = "https://your-actual-deployment.convex.cloud", 
     websocketURL: String = "ws://localhost:3001") {
```

### Step 4: Test the Integration

1. **Run iPad App**: Launch in Xcode simulator or device
2. **Switch to API Mode**: Tap "API" button in control panel
3. **Verify Connection**: Check status shows "CONNECTED"
4. **Test Commands**: Use the example client or web interface

## API Endpoints

### Convex Functions

**Session Management:**
- `rocket:createSession(mode)` - Create new session
- `rocket:endSession(sessionId, finalStatus)` - End session
- `rocket:updateHeartbeat(sessionId)` - Keep session alive

**Command Processing:**
- `rocket:sendCommand(sessionId, commandType, command, parameters)` - Send command
- `rocket:getPendingCommands(sessionId)` - Get pending commands
- `rocket:markCommandExecuted(commandId, success, errorMessage)` - Mark executed

**Telemetry:**
- `rocket:streamTelemetry(sessionId, telemetryData)` - Stream telemetry
- `rocket:getLatestTelemetry(sessionId)` - Get latest data
- `rocket:getTelemetryHistory(sessionId, limit)` - Get history

### WebSocket Events

**Client → Server:**
- `join-session` - Join session room
- `send-command` - Send command to rocket
- `stream-telemetry` - Stream telemetry data

**Server → Client:**
- `session-joined` - Confirmation of session join
- `command-sent` - Command broadcast confirmation
- `telemetry-update` - Real-time telemetry updates
- `command-error` - Error handling

### REST API

**Sessions:**
- `GET /api/sessions` - List active sessions
- `POST /api/sessions` - Create new session
- `POST /api/sessions/:id/commands` - Send command
- `GET /api/sessions/:id/telemetry` - Get telemetry

## Command Types Supported

### Preset Commands
```javascript
{
  "commandType": "preset",
  "command": "start_landing" | "abort_mission" | "reset_simulation" | "switch_to_manual" | "switch_to_auto"
}
```

### Parameter Adjustments
```javascript
{
  "commandType": "parameter_adjustment",
  "command": "set_stability_assist",
  "parameters": { "level": 75 }
}

{
  "commandType": "parameter_adjustment", 
  "command": "set_hover_height",
  "parameters": { "height": 4.0 }
}

{
  "commandType": "parameter_adjustment",
  "command": "set_max_thrust", 
  "parameters": { "thrust": 9000 }
}

{
  "commandType": "parameter_adjustment",
  "command": "toggle_wind",
  "parameters": { "enabled": true }
}
```

## Telemetry Data Structure

```javascript
{
  "altitude": 15.2,
  "verticalSpeed": -2.1,
  "tiltAngle": 3.4,
  "lateralError": 0.8,
  "thrust": 7500,
  "windEffect": false,
  "targetHoverHeight": 4.0,
  "maxEnginePower": 9000,
  "coordinates": { "x": 0.1, "y": 15.2, "z": -0.3 },
  "phase": "descend",
  "currentMass": 298.5,
  "fuelMass": 78.5,
  "dryMass": 220.0,
  "fuelPercentage": 65.4
}
```

## Testing

### Using Example Client

```bash
cd convex
node example-client.js
```

### Manual Testing

```javascript
const client = new RocketAPIClient();
await client.createSession("api_controlled");
await client.sendCommand("preset", "start_landing");
await client.sendCommand("parameter_adjustment", "set_stability_assist", { level: 85 });
const telemetry = await client.getLatestTelemetry();
console.log(telemetry);
```

## Integration with Voice AI

The system is ready for integration with:

1. **Google Realtime API** - Process voice commands
2. **Pipecat Framework** - Handle voice pipeline
3. **Gemini Live API** - Natural language understanding

Voice commands can be mapped to API calls:
- "Start landing sequence" → `sendCommand("preset", "start_landing")`
- "Set stability to maximum" → `sendCommand("parameter_adjustment", "set_stability_assist", {level: 100})`
- "Emergency abort" → `sendCommand("preset", "abort_mission")`

## Monitoring and Debugging

### iPad App
- Check API status in telemetry panel
- Monitor command processing in console
- View connection status and command count

### WebSocket Server
- Monitor connections: `GET /health`
- View active sessions: `GET /api/sessions`
- Check server logs for command processing

### Convex Dashboard
- View database tables and data
- Monitor function calls and performance
- Check error logs and debugging info

## Next Steps

1. **Deploy to Production**: Use Convex production deployment
2. **Add Authentication**: Implement user authentication and authorization
3. **Scale WebSocket**: Use managed WebSocket service for production
4. **Add Monitoring**: Implement comprehensive logging and monitoring
5. **Voice Integration**: Connect to Google Realtime API and Pipecat

## Troubleshooting

**Common Issues:**

1. **Connection Failed**: Check Convex URL and deployment status
2. **Commands Not Processing**: Verify session is active and in API mode
3. **Telemetry Not Streaming**: Check network connectivity and session heartbeat
4. **WebSocket Errors**: Ensure WebSocket server is running on correct port

**Debug Steps:**

1. Check iPad app console logs
2. Monitor WebSocket server output
3. View Convex function logs in dashboard
4. Test API endpoints directly with curl/Postman

The system is now fully implemented and ready for voice AI integration!
