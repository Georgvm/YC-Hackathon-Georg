# Bug Fix Report - Parameter Commands Not Working

## Issue Summary
Commands like "reset" were working correctly, but parameter adjustment commands like "set_max_thrust", "set_stability_assist", and "set_hover_height" were failing silently.

## Root Cause
The bug was in `/YC-Hackathon-Georg/APIMode.swift` in the `processParameterAdjustment()` function.

### The Problem
The Swift code was attempting to cast JSON parameters as `Double`:
```swift
if let thrust = parameters["thrust"] as? Double {
    // ... process thrust
}
```

However, the JavaScript web app was sending integers:
```javascript
const thrust = parseInt(document.getElementById('thrustSlider').value);
await sendParameterCommand('set_max_thrust', { thrust });
```

When JSON is decoded in Swift, JavaScript numbers without decimal points are often parsed as `Int` rather than `Double`. This caused the type cast to fail silently, and the parameter updates were never applied.

### Why "Reset" Worked
The "reset_simulation" command is a **preset command** (not a parameter adjustment), which doesn't require any parameters. It was handled in `processPresetCommand()` which just calls `controller.reset()` directly - no parameter parsing needed.

## The Fix
Added a helper function `extractNumericValue()` that handles multiple numeric types:
- `Int`
- `Double`
- `Float`
- `NSNumber`

Updated all parameter extraction code to:
1. Check if the parameter exists
2. Extract it using the flexible numeric converter
3. Apply the value to the controller configuration
4. Log detailed error messages if parameters are missing

### Example of Fixed Code
**Before:**
```swift
case "set_max_thrust":
    if let thrust = parameters["thrust"] as? Double {
        let clampedThrust = Float(max(5000, min(12000, thrust)))
        controller.cfg.maxThrust = clampedThrust
        print("🔥 Max thrust set to \(clampedThrust)N via API")
    }
```

**After:**
```swift
case "set_max_thrust":
    if let thrustValue = parameters["thrust"] {
        let thrust = extractNumericValue(thrustValue)
        let clampedThrust = Float(max(5000, min(12000, thrust)))
        controller.cfg.maxThrust = clampedThrust
        print("🔥 Max thrust set to \(clampedThrust)N via API")
    } else {
        print("⚠️ Missing 'thrust' parameter")
    }
```

## Commands Fixed
The following parameter adjustment commands will now work correctly:
1. ✅ `set_max_thrust` - Adjust maximum engine thrust (5000-12000N)
2. ✅ `set_stability_assist` - Adjust stability assist level (0-100%)
3. ✅ `set_hover_height` - Adjust target hover height (2-8m)
4. ✅ `toggle_wind` - Enable/disable wind effects
5. ✅ `set_manual_thrust` - Set manual thrust when in manual mode

## Testing Instructions
1. Build and run the iPad app
2. Switch to "API Mode" in the app
3. Open the web app at your Convex URL
4. Connect to the session
5. Try adjusting parameters:
   - Change thrust slider and click "Apply Thrust"
   - Change stability assist and click "Apply Stability"
   - Change hover height and click "Apply Height"
   - Toggle wind on/off

You should now see:
- Console logs in the iPad app showing "🔥 Max thrust set to XXXXN via API"
- The rocket behavior changing in real-time
- Telemetry values updating to reflect the new settings

## Additional Improvements Made
- Added explicit error messages when parameters are missing
- Added better logging for debugging
- Improved type safety by handling all numeric JSON types

## Files Modified
- `/YC-Hackathon-Georg/APIMode.swift` - Fixed parameter parsing and added helper function

## No Breaking Changes
This fix is backward compatible and doesn't change any API contracts or data formats.

