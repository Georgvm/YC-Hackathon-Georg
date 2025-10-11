#!/bin/bash

echo "🚀 Starting YC Hackathon Rocket Backend Services"
echo "================================================"
echo ""

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Check if Convex is installed
if [ ! -d "node_modules" ]; then
    echo "📦 Installing Convex dependencies..."
    npm install
fi

# Function to cleanup on exit
cleanup() {
    echo ""
    echo "🛑 Shutting down services..."
    kill 0
    exit 0
}

trap cleanup SIGINT SIGTERM

# Start Convex
echo -e "${BLUE}Starting Convex backend...${NC}"
npx convex dev &
CONVEX_PID=$!

# Wait a bit for Convex to start
sleep 3

# Start WebSocket server (optional)
echo ""
echo -e "${BLUE}Starting WebSocket server...${NC}"
cd websocket-server
npm install 2>/dev/null
node websocket-server.js &
WEBSOCKET_PID=$!
cd ..

# Start Web App
echo ""
echo -e "${BLUE}Starting Web App...${NC}"
cd webapp
node server.js &
WEBAPP_PID=$!
cd ..

echo ""
echo -e "${GREEN}✅ All services started!${NC}"
echo ""
echo "🌐 Web App: http://localhost:3000"
echo "📊 Convex Dashboard: http://127.0.0.1:6790/?d=anonymous-convex"
echo "🔗 Convex API: http://127.0.0.1:3210"
echo "🔌 WebSocket: ws://localhost:3001"
echo ""
echo "Open http://localhost:3000 to control the rocket!"
echo "Press Ctrl+C to stop all services"

# Wait for processes
wait
