# iOS Network Configuration for Real iPad

## Problem

iOS blocks HTTP connections (not HTTPS) by default for security. Since we're using `http://10.112.42.251:3210`, we need to allow this.

## Solution: Allow Local Network Access

### Step 1: Add App Transport Security Exception

1. **Open Xcode**
2. **Click on the project** (YC-Hackathon-Georg) in the navigator
3. **Select the target** (YC-Hackathon-Georg under TARGETS)
4. **Go to "Info" tab**
5. **Right-click in the list** and select "Add Row"
6. **Type**: `App Transport Security Settings`
7. **Expand it**, then add a row under it:
   - **Key**: `Allow Arbitrary Loads`
   - **Type**: Boolean
   - **Value**: YES

### Step 2: Add Local Network Permission

1. **Still in Info tab**
2. **Add a new row**:
   - **Key**: `Privacy - Local Network Usage Description`
   - **Type**: String
   - **Value**: `This app needs to connect to the rocket control server on your local network`

3. **Add another row**:
   - **Key**: `NSLocalNetworkUsageDescription`
   - **Type**: String  
   - **Value**: `Required to control rocket simulation via API`

### Step 3: Add Bonjour Services (If Needed)

1. **Add a new row**:
   - **Key**: `Bonjour services`
   - **Type**: Array
   - **Add item**: `_http._tcp`

### Step 4: Rebuild and Run

1. **Clean build** (⌘⇧K)
2. **Build** (⌘B)
3. **Run on iPad** (⌘R)
4. **Grant local network permission** when prompted
5. **Tap "API Mode"**

Should now connect successfully!

## Alternative: Manual Info.plist

If the above doesn't work, create this file:

**YC-Hackathon-Georg/Info.plist**:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsArbitraryLoads</key>
        <true/>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
    <key>NSLocalNetworkUsageDescription</key>
    <string>This app needs to connect to the rocket control server on your local network</string>
    <key>NSBonjourServices</key>
    <array>
        <string>_http._tcp</string>
    </array>
</dict>
</plist>
```

Then in Xcode:
1. File → Add Files to "YC-Hackathon-Georg"
2. Select Info.plist
3. Rebuild

## Quick Test

From your Mac, test if the iPad can reach the server:

```bash
# On iPad, open Safari and visit:
http://10.112.42.251:3210
```

If it loads and shows "This Convex deployment is running", then the network is fine and it's just an app permission issue.

If it doesn't load in Safari either, then it's a firewall issue on your Mac:

```bash
# On Mac, allow incoming connections:
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --add /path/to/node
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --unblockapp /path/to/node
```

Or temporarily disable the firewall:
- System Settings → Network → Firewall → Off (for testing only!)

The most likely issue is **App Transport Security** blocking HTTP connections. Adding the Info.plist configuration should fix it! 🔓
