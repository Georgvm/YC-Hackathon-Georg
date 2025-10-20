# 🎤 Voice Control Setup Guide

## Overview

The voice control system allows users to control the rocket landing simulation using natural voice commands via the **Pipecat Cloud** hosted service with Gemini Live API.

## Architecture Flow

```
iPad Microphone → Daily.co WebRTC → Pipecat Cloud Bot → Gemini Live API → Tools → Convex DB → APIMode → Rocket Control
```

## ✅ No Local Server Needed!

The Pipecat bot is **already deployed and running** on Pipecat Cloud! You don't need to run anything locally.

## Current Implementation Status

### ✅ Working Now:
- Pipecat Cloud API integration
- Bot session creation
- Daily.co room creation
- Hardcoded session ID: `rocket_12345`
- Command processing via Convex

### ⏳ Needs Daily iOS SDK:
- Actual WebRTC audio streaming
- Real-time voice communication
- Audio playback of AI responses

## Setup Steps

### 1. Configure Info.plist (REQUIRED) [[memory:10110953]]

**⚠️ CRITICAL**: Add microphone permission to your `Info.plist`:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>We need microphone access to enable voice control of the rocket landing simulation.</string>
```

**This is REQUIRED** or the app will crash when trying to access the microphone!

### 2. Test the Connection

1. Open the Control Room view in the app
2. Click the **Microphone** button
3. Grant microphone permissions when prompted
4. The app will:
   - Call Pipecat Cloud API
   - Create a Daily.co room
   - Start the AI bot
   - Show "Bot Ready" status

Check Xcode console for:
```
🚀 Calling Pipecat Cloud API...
✅ Bot session created!
🔗 Room URL: https://xxx.daily.co/xxxxx
```

### 3. Next Step: Daily iOS SDK Integration

To enable actual voice streaming, add the Daily iOS SDK:

**Via Swift Package Manager:**
1. In Xcode: File → Add Package Dependencies
2. Enter: `https://github.com/daily-co/daily-ios`
3. Add to your app target

**Update VoiceControlManager.swift:**
```swift
import DailySystemBroadcast

// In connect() method, after startPipecatBot():
let callClient = Daily.CallClient()
try await callClient.join(url: dailyRoomURL, token: dailyToken)
```

See: https://docs.daily.co/guides/products/mobile/ios

## Pipecat Cloud Configuration

### API Details:
- **Endpoint**: `https://api.pipecat.daily.co/v1/public/hackathon/start`
- **API Key**: `pk_cb28dc75-f05d-42a7-b7b9-83a276c9674b`
- **Session ID**: `rocket_12345` (hardcoded in Pipecat tools.py)

### Bot Configuration:
- **Profile**: `voice2voice`
- **Model**: Gemini 2.5 Flash with native audio
- **Voice**: Charon
- **Tools**: Rocket control functions (start, abort, reset, set_parameters, etc.)

## Voice Commands

### Basic Commands
- **"Start landing"** - Begin autonomous landing sequence
- **"Abort!"** - Emergency stop all engines
- **"Reset simulation"** - Reset to initial state

### Parameter Adjustments
- **"Set stability to 75%"** - Adjust stability assist
- **"Make it easier"** - Increase stability
- **"Set hover height to 5 meters"**
- **"Increase thrust"** / **"Set thrust to 10000"**

### Status Queries
- **"What's the altitude?"**
- **"How high are we?"**
- **"Status check"**
- **"How are the engines?"**

### Engine Control
- **"Disable left engine"** - Simulate engine failure
- **"Set right engine to 2500 newtons"**
- **"Enable all engines"**

## How It Works

1. **User clicks Microphone button**
   - App requests microphone permission
   - Calls Pipecat Cloud API

2. **Pipecat Cloud creates session**
   - Spins up Daily.co room
   - Starts Gemini Live bot
   - Returns room URL and token

3. **Bot joins room** (on Pipecat Cloud)
   - Listens for voice commands
   - Processes with Gemini Live API
   - Executes rocket control tools

4. **Tools update Convex DB**
   - Commands written to database
   - `ConvexClient.swift` polls for commands
   - `APIMode.swift` processes and executes

5. **Rocket responds**
   - Parameters updated
   - Actions executed
   - Bot speaks confirmation

## Command Processing Flow

```
Voice → Gemini Live → extract_command() → 
write_to_convex(rocket_12345) → 
ConvexClient.pollCommands() → 
APIController.processCommand() → 
RocketController.execute()
```

## Troubleshooting

### "Permission Denied"
- Check Settings → Privacy & Security → Microphone
- Ensure Info.plist has microphone usage description

### "Connection Failed"
- Check internet connectivity
- Verify Pipecat Cloud is accessible
- Check Xcode console for detailed error

### Commands Not Executing
- Verify Convex database is accessible
- Check session ID matches: `rocket_12345`
- Review ConvexClient polling logs
- Ensure APIController is initialized

### "Bot Ready (Daily SDK needed)"
- This is expected! Daily SDK integration is the next step
- Bot session is created successfully
- WebRTC connection needs Daily iOS SDK

## Daily iOS SDK Integration Guide

### 1. Add Package Dependency
```
https://github.com/daily-co/daily-ios
```

### 2. Update VoiceControlManager
```swift
import DailySystemBroadcast

private var callClient: CallClient?

func connect() async {
    // ... existing code ...
    try await startPipecatBot()
    
    // NEW: Join Daily room
    callClient = Daily.CallClient()
    let joinData = Daily.MeetingJoinData(url: dailyRoomURL!, token: dailyToken)
    try await callClient?.join(with: joinData)
    
    connectionStatus = "Connected - Listening"
}

func disconnect() {
    callClient?.leave()
    callClient = nil
}
```

### 3. Handle Audio Permissions
Daily SDK will automatically request microphone access and handle audio streaming.

### 4. Optional: Add UI callbacks
```swift
callClient?.delegate = self

extension VoiceControlManager: CallClientDelegate {
    func callClient(_ callClient: CallClient, participantJoined participant: Participant) {
        print("Participant joined: \(participant.id)")
    }
}
```

## Resources

- **Pipecat Docs**: https://docs.pipecat.ai/
- **Daily iOS SDK**: https://github.com/daily-co/daily-ios
- **Daily iOS Guide**: https://docs.daily.co/guides/products/mobile/ios
- **Gemini Live API**: https://ai.google.dev/gemini-api/docs/audio

## Testing Without Daily SDK

You can test the bot session creation and command flow without Daily SDK:

1. Click Microphone button
2. Check Xcode console for room URL
3. Open that URL in a web browser
4. Speak commands in browser
5. Watch rocket respond in iPad app!

This proves the entire command pipeline works - you just need Daily SDK for native iOS audio.
