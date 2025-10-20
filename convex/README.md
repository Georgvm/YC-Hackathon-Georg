# Rocket Simulation Convex Backend

This directory contains the Convex backend for the YC Hackathon rocket simulation project.

## Setup

1. Install Convex CLI:
```bash
npm install -g convex
```

2. Install dependencies:
```bash
cd convex
npm install
```

3. Initialize Convex project:
```bash
convex dev
```

4. Follow the prompts to create a new Convex project or connect to an existing one.

## Database Schema

The database includes the following tables:

- **rocket_sessions**: Track active simulation sessions
- **telemetry_data**: Real-time flight data streaming with mass tracking
- **commands**: Command queue from webapp to iPad
- **flight_logs**: Historical flight data for analysis

## API Functions

### Session Management
- `createSession(mode)` - Create new rocket session
- `endSession(sessionId, finalStatus)` - End session and update logs
- `updateHeartbeat(sessionId)` - Keep session alive

### Command Processing
- `sendCommand(sessionId, commandType, command, parameters)` - Send command to rocket
- `getPendingCommands(sessionId)` - Get unprocessed commands
- `markCommandExecuted(commandId, success, errorMessage)` - Mark command as processed

### Telemetry Management
- `streamTelemetry(sessionId, telemetryData)` - Stream real-time telemetry
- `getLatestTelemetry(sessionId)` - Get most recent telemetry
- `getTelemetryHistory(sessionId, limit)` - Get historical data

### Queries
- `getSession(sessionId)` - Get session details
- `getActiveSessions()` - List all active sessions
- `getFlightLog(sessionId)` - Get flight log for session
- `getRecentFlights(limit)` - Get recent flight history

## Usage

The iPad app connects to this backend when in API-controlled mode:

1. Creates a session with `createSession("api_controlled")`
2. Streams telemetry data at 10Hz using `streamTelemetry()`
3. Polls for commands every second with `getPendingCommands()`
4. Processes commands and marks them executed
5. Maintains heartbeat every 5 seconds

The web app can:
- Send commands using `sendCommand()`
- Monitor telemetry in real-time
- View session status and history

## Configuration

Update the `baseURL` in `ConvexClient.swift` to point to your deployed Convex instance:

```swift
private let baseURL = "https://your-deployment-name.convex.cloud"
```
