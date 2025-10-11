# Mac Firewall Fix for iPad Connection

## Problem

iPad can't connect to your Mac at `10.112.42.251:3210` - getting "Connection refused (error 61)".

This is because macOS firewall is blocking incoming connections.

## Solution 1: Allow Node.js in Firewall (Recommended)

### Via System Settings

1. **Open System Settings** (or System Preferences)
2. **Go to**: Network → Firewall
3. **If Firewall is ON**:
   - Click **"Firewall Options..."**
   - Click **"+"** button
   - Navigate to: `/usr/local/bin/node` (or wherever node is installed)
   - Add it to the list
   - Set to **"Allow incoming connections"**
   - Click **OK**

### Via Terminal

```bash
# Find where node is installed
which node

# Allow incoming connections for node
# (You'll need to run this in a real terminal, not through Cursor)
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --add $(which node)
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --unblockapp $(which node)
```

## Solution 2: Temporarily Disable Firewall (Quick Test)

**For testing only:**

1. **System Settings** → **Network** → **Firewall**
2. **Turn Firewall OFF**
3. Test iPad connection
4. **Turn Firewall back ON** when done

## Solution 3: Check if Firewall is the Issue

In your **real terminal** (not Cursor), run:

```bash
# Check firewall status
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate

# If it says "enabled", that's likely your problem
```

## Solution 4: Allow Specific Port

If you want to be more specific, you can use `pf` (packet filter):

```bash
# In terminal, create a rule to allow port 3210
echo "pass in proto tcp from any to any port 3210" | sudo pfctl -ef -
```

## Quick Verification

After making firewall changes:

**On iPad Safari**, visit:
```
http://10.112.42.251:3210
```

If it shows "This Convex deployment is running", the firewall is fixed!

Then rebuild the app and tap "API Mode" - should connect! ✅

## Most Likely Solution

The simplest fix for your YC Hackathon demo:

1. **System Settings** → **Network** → **Firewall** → **OFF** (temporarily)
2. **Rebuild iPad app** (⌘R)
3. **Tap "API Mode"**
4. **Should connect!**

Then you can turn firewall back on and specifically allow Node.js afterward.

The error "Connection refused" specifically means the firewall is actively blocking it - once you allow it, everything will work! 🔓🚀
