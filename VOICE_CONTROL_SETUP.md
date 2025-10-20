# 🎤 Voice Control Setup Guide

## Overview

The voice control system allows users to control the rocket landing simulation using natural voice commands via the Pipecat voice-to-voice AI backend.

## Architecture Flow

```
iPad Microphone → VoiceControlManager → Pipecat Server → Gemini Live API → Tools → Convex DB → APIMode → Rocket Control
```

## Setup Steps

### 1. Configure Info.plist (REQUIRED) [[memory:10110953]]

**⚠️ IMPORTANT**: You need to add microphone permission to your `Info.plist`:

1. Open `YC-Hackathon-Georg/Info.plist` in Xcode
2. Add the following key-value pairs:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>We need microphone access to enable voice control of the rocket landing simulation.</string>
```

**This is REQUIRED** or the app will crash when trying to access the microphone!

### 2. Start the Pipecat Server

```bash
cd pipecat-tower
uv run src/bot.py --transport daily
```

The server will:
- Start on `ws://localhost:7860` (default)
- Create Daily.co WebRTC rooms for voice streaming
- Connect to Gemini Live API for voice-to-voice interaction
- Execute rocket control commands via Convex

### 3. Configure Server URL (Optional)

By default, VoiceControlManager connects to `ws://localhost:7860`.

To change this, update the initialization in `ControlRoomView.swift`:

```swift
@StateObject private var voiceControl = VoiceControlManager(
    pipecatServerURL: "ws://your-server-url:port"
)
```

### 4. Using Voice Control

1. Open the Control Room view in the app
2. Click the **Microphone** button
3. Grant microphone permissions when prompted
4. Wait for "Connected - Listening" status
5. Start talking to control the rocket!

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

## Troubleshooting

### Microphone Permission Denied
- Check Settings → Privacy & Security → Microphone
- Ensure the app has permission enabled

### Connection Failed
- Make sure Pipecat server is running
- Check server URL is correct
- Verify network connectivity

### No Audio Response
- Check iPad speakers are working
- Verify Pipecat server is connected to Gemini API
- Check Pipecat server logs for errors

### Commands Not Working
- Speak clearly and naturally
- Check Convex database is accessible
- Verify APIController is connected in the app

## Technical Details

### Audio Format
- Sample Rate: 16kHz
- Channels: Mono (1)
- Format: PCM16 (signed 16-bit integer)

### Network Protocol
- WebSocket for real-time bidirectional audio streaming
- Binary frames for audio data
- Text frames for control messages

### Integration Points

1. **VoiceControlManager.swift**: Handles microphone capture and WebSocket streaming
2. **ControlRoomView.swift**: UI integration with connect/disconnect button
3. **Pipecat Server**: Voice-to-voice AI processing with Gemini
4. **ConvexClient.swift**: Command polling from database
5. **APIMode.swift**: Command execution on rocket

## Future Enhancements

- [ ] Integrate Daily iOS SDK for production-grade WebRTC
- [ ] Add visual feedback for voice activity detection
- [ ] Implement audio output playback for AI responses
- [ ] Add voice command history/transcript
- [ ] Support offline fallback mode
- [ ] Add push-to-talk mode option

