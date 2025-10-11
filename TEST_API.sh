#!/bin/bash

echo "🧪 Testing Rocket API Connection"
echo "================================="
echo ""

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

# Test Convex is running
echo -e "${BLUE}1. Testing Convex backend...${NC}"
RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:3210)
if [ "$RESPONSE" = "000" ]; then
    echo -e "${RED}✗ Convex not running!${NC}"
    echo "  Run: cd convex && npx convex dev"
    exit 1
else
    echo -e "${GREEN}✓ Convex backend is running${NC}"
fi

# Create a session
echo ""
echo -e "${BLUE}2. Creating API session...${NC}"
SESSION_RESPONSE=$(curl -s -X POST http://127.0.0.1:3210/api/mutation \
  -H "Content-Type: application/json" \
  -d '{
    "path": "rocket:createSession",
    "args": {"mode": "api_controlled"}
  }')

# Check if session was created
if echo "$SESSION_RESPONSE" | grep -q "error"; then
    echo -e "${RED}✗ Failed to create session${NC}"
    echo "  Response: $SESSION_RESPONSE"
    echo ""
    echo "  Make sure Convex is fully started:"
    echo "    cd convex && npx convex dev"
    exit 1
fi

SESSION_ID=$(echo "$SESSION_RESPONSE" | grep -o '"result":"[^"]*"' | cut -d'"' -f4)
echo -e "${GREEN}✓ Session created: $SESSION_ID${NC}"

# Send a test command
echo ""
echo -e "${BLUE}3. Sending test command...${NC}"
COMMAND_RESPONSE=$(curl -s -X POST http://127.0.0.1:3210/api/mutation \
  -H "Content-Type: application/json" \
  -d '{
    "path": "rocket:sendCommand",
    "args": {
      "sessionId": "'$SESSION_ID'",
      "commandType": "preset",
      "command": "start_landing",
      "parameters": {}
    }
  }')

if echo "$COMMAND_RESPONSE" | grep -q "error"; then
    echo -e "${RED}✗ Failed to send command${NC}"
    echo "  Response: $COMMAND_RESPONSE"
    exit 1
fi

echo -e "${GREEN}✓ Command sent successfully${NC}"

# Check pending commands
echo ""
echo -e "${BLUE}4. Checking pending commands...${NC}"
PENDING_RESPONSE=$(curl -s -X POST http://127.0.0.1:3210/api/query \
  -H "Content-Type: application/json" \
  -d '{
    "path": "rocket:getPendingCommands",
    "args": {"sessionId": "'$SESSION_ID'"}
  }')

if echo "$PENDING_RESPONSE" | grep -q "start_landing"; then
    echo -e "${GREEN}✓ Command is in queue${NC}"
else
    echo -e "${RED}⚠ Command not found in queue (might have been processed)${NC}"
fi

# Success summary
echo ""
echo -e "${GREEN}=================================${NC}"
echo -e "${GREEN}✅ API is working correctly!${NC}"
echo -e "${GREEN}=================================${NC}"
echo ""
echo "Next steps:"
echo "  1. Run the iPad app in Xcode"
echo "  2. Tap 'API Mode' button in the control panel"
echo "  3. The app should connect to session: $SESSION_ID"
echo "  4. Commands will be processed automatically"
echo ""
echo "View dashboard: http://127.0.0.1:6790/?d=anonymous-convex"
