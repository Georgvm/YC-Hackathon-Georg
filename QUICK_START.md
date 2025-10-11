# Quick Start Guide

## Running the Complete System

### 1. Start Convex Backend

```bash
cd convex
npm install
npx convex dev
```

This will:
- Start local Convex backend at `http://127.0.0.1:3210`
- Open dashboard at `http://127.0.0.1:6790/?d=anonymous-convex`
- Watch for changes to your functions

**Note**: Keep this terminal running!

### 2. Start WebSocket Server (Optional for Real-time)

In a **new terminal**:

```bash
cd websocket-server
npm install
node websocket-server.js
```

This will start the WebSocket server at `ws://localhost:3001`

### 3. Run iPad App

1. Open `YC-Hackathon-Georg.xcodeproj` in Xcode
2. Update the Convex URL in `ConvexClient.swift`:
   ```swift
   init(baseURL: String = "http://127.0.0.1:3210")
   ```
3. Build and run on iPad simulator or device

### 4. Test the System

#### Standalone Mode (Default)
- App runs independently with local controls
- Full manual control available
- No external dependencies

#### API Mode
1. Tap "API" button in control panel
2. App connects to Convex backend
3. Ready to receive commands from web app

### 5. Send Test Commands

Using the example client:

```bash
cd websocket-server
node example-client.js
```

Or manually via curl:

```bash
# Create a session
curl -X POST http://127.0.0.1:3210/api/mutation \
  -H "Content-Type: application/json" \
  -d '{
    "path": "rocket:createSession",
    "args": {"mode": "api_controlled"}
  }'

# Send a command (replace SESSION_ID)
curl -X POST http://127.0.0.1:3210/api/mutation \
  -H "Content-Type: application/json" \
  -d '{
    "path": "rocket:sendCommand",
    "args": {
      "sessionId": "SESSION_ID",
      "commandType": "preset",
      "command": "start_landing",
      "parameters": {}
    }
  }'
```

## Project Structure

```
YC-Hackathon-Georg/
├── convex/                    # Convex backend
│   ├── schema.ts             # Database schema
│   ├── rocket.ts             # API functions
│   └── package.json          # Convex dependencies
├── websocket-server/         # WebSocket server (optional)
│   ├── websocket-server.js   # Socket.io server
│   ├── example-client.js     # Test client
│   └── package.json          # Server dependencies
└── YC-Hackathon-Georg/       # iPad app
    ├── ConvexClient.swift    # Convex API client
    ├── APIMode.swift         # API mode management
    ├── RocketView.swift      # UI with API controls
    └── [other rocket files]

## Common Commands

### Convex
- `npx convex dev` - Start local development
- `npx convex deploy` - Deploy to production
- `npx convex login` - Link to Convex account
- `npx convex dashboard` - Open dashboard

### iPad App
- `⌘R` in Xcode - Build and run
- Switch modes via UI toggle button
- Monitor console for API logs

## Troubleshooting

### Convex won't start
- Make sure you're in the `convex/` directory
- Run `npm install` to install dependencies
- Check that port 3210 isn't already in use

### iPad app can't connect
- Verify Convex is running at `http://127.0.0.1:3210`
- Check the URL in `ConvexClient.swift`
- Ensure you're in API mode (not standalone)
- Look for connection errors in Xcode console

### Commands not processing
- Check that session was created successfully
- Verify app is in API mode
- Look for pending commands in Convex dashboard
- Check command polling is active (every 1 second)

### No telemetry data
- Ensure app is in API mode
- Verify session is active
- Check Convex dashboard for `telemetry_data` table
- Telemetry streams at 10Hz when active

## Next Steps

1. **Voice Integration**: Connect Google Realtime API
2. **Web App**: Build frontend with Gemini Live API
3. **Production Deploy**: Use `npx convex deploy`
4. **Add Auth**: Implement Auth0 authentication

## Support

- Convex Docs: https://docs.convex.dev
- Convex Discord: https://convex.dev/community
- Project Issues: Check IMPLEMENTATION_SUMMARY.md
