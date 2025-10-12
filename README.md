# YC Hackathon - Rocket Landing Simulator

Voice-controlled SpaceX-style rocket landing simulation with trajectory-based guidance system.

## Project Structure

```
/
├── YC-Hackathon-Georg/              # iOS Swift Application
│   ├── TrajectoryLibrary.swift      # NEW: Trajectory planning system
│   ├── RocketController.swift       # Main guidance & control logic
│   ├── RocketConfig.swift           # Configuration & runtime state
│   ├── APIMode.swift                # API command processing
│   ├── ConvexClient.swift           # Backend communication
│   ├── RocketScene.swift            # 3D scene & physics
│   ├── RocketView.swift             # SwiftUI view
│   ├── ContentView.swift            # Main UI
│   └── ...other supporting files
│
├── convex/                          # Backend (Hosted on Convex Cloud)
│   ├── schema.ts                    # Database schema
│   └── rocket.ts                    # API mutations & queries
│
└── YC-Hackathon-Georg.xcodeproj/    # Xcode project

External Workspace:
├── live-api-web-console/            # React Web Interface
    ├── src/lib/rocket-api.ts        # API client
    ├── src/lib/rocket-tools.ts      # Gemini function declarations
    └── src/components/rocket-control/  # UI components
```

## 🚀 New Feature: Trajectory Library System

### What's New

The rocket now uses a **trajectory library-based guidance system** that continuously replans the landing approach:

**4 Pre-computed Landing Profiles:**
- **Conservative**: Slow descent (-0.3 to -1.0 m/s), high hover (5m), safest option
- **Balanced**: Medium descent (-0.5 to -1.8 m/s), standard hover (4m), default
- **Aggressive**: Fast descent (-0.8 to -2.5 m/s), low hover (3m), expert mode
- **Fuel-Efficient**: Optimized thrust usage, minimal hover time

**Aggressiveness Tuning (0-100%):**
- Dynamically adjusts descent speed within selected profile
- 0% = 70% speed (gentle), 50% = normal, 100% = 130% speed (fast)
- Allows fine-tuning without changing entire profile

### Voice Commands

**Select Profile:**
- "Use conservative landing"
- "Switch to aggressive mode"
- "Land fuel efficiently"

**Adjust Speed:**
- "Land faster" → increases aggressiveness
- "Go slower" → decreases aggressiveness
- "Set landing speed to 75 percent"

## Setup

### 1. iOS App (Swift)

**IMPORTANT:** Add `TrajectoryLibrary.swift` to Xcode project:
1. Open `YC-Hackathon-Georg.xcodeproj` in Xcode
2. Right-click on the `YC-Hackathon-Georg` folder in the project navigator
3. Select "Add Files to YC-Hackathon-Georg..."
4. Navigate to and select `YC-Hackathon-Georg/TrajectoryLibrary.swift`
5. Ensure "Add to targets: YC-Hackathon-Georg" is checked
6. Click "Add"

Then build and run:
```bash
# Open in Xcode
open YC-Hackathon-Georg.xcodeproj

# Or build from command line
xcodebuild -project YC-Hackathon-Georg.xcodeproj -scheme YC-Hackathon-Georg
```

### 2. Convex Backend

Already hosted at: `https://impressive-greyhound-224.convex.cloud`

To develop locally:
```bash
cd convex
npm install
npx convex dev
```

### 3. React Web Interface

Located in separate workspace: `/Users/kesku/Documents/Kesku/Development/live-api-web-console`

```bash
cd /Users/kesku/Documents/Kesku/Development/live-api-web-console
npm install
npm start
```

Set your Gemini API key:
```bash
# Create .env file
echo "REACT_APP_GEMINI_API_KEY=your_key_here" > .env
```

## API Reference

### New Trajectory Commands

**Set Landing Profile**
```typescript
rocketAPI.setLandingProfile('conservative' | 'balanced' | 'aggressive' | 'fuel_efficient')
```

**Set Landing Aggressiveness**
```typescript
rocketAPI.setLandingAggressiveness(0-100)  // Percentage
```

### Existing Commands

**Flight Control:**
- `startLandingSequence()` - Begin autonomous landing
- `abortMission()` - Emergency abort
- `resetSimulation()` - Reset to initial state

**Parameters:**
- `setStabilityAssist(0-100)` - Stability control strength
- `setHoverHeight(2-8)` - Target hover altitude (meters)
- `setMaxThrust(5000-12000)` - Maximum engine power (Newtons)
- `toggleWindEffects(true/false)` - Enable/disable wind

**Control Modes:**
- `switchToManualControl()` - Manual thrust control
- `switchToAutoControl()` - Autonomous guidance

**Telemetry:**
- `getTelemetry()` - Get current rocket state

## How It Works

### Trajectory Selection

Every frame (~60Hz), the system:
1. Calculates current state (altitude, velocity, tilt, fuel, position error)
2. Queries active profile for target vertical velocity
3. Applies safety constraints (tilt limits, fuel level, wind)
4. Modulates lateral corrections based on profile characteristics
5. Feeds targets to PID controller for execution

### Continuous Replanning

The trajectory selector runs every frame, allowing the rocket to:
- Adapt to changing conditions (wind gusts, position errors)
- Respond to mid-flight parameter changes
- Maintain optimal descent profile for current state
- Blend smoothly between different targets

## Testing

Run the iOS simulator and use voice commands:

```
"Start landing sequence"
"Use aggressive landing"
"Land 80 percent faster"
"What's our status?"
"Switch to conservative mode"
"Reset simulation"
```

Or use the React web interface with Gemini Live API for voice control.

## Architecture Highlights

- **No database changes required** - All trajectory logic in iOS app
- **Fast execution** - Simple interpolation, no optimization solvers
- **Voice-friendly** - Natural language profile selection
- **Backward compatible** - Existing API commands still work
- **Real-time adaptation** - Continuous replanning every frame

## License

[Your license here]
