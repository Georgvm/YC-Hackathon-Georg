// WebSocket server for real-time communication
// Run this alongside your Convex backend for WebSocket support

const express = require('express');
const http = require('http');
const socketIo = require('socket.io');
const cors = require('cors');

const app = express();
const server = http.createServer(app);
const io = socketIo(server, {
  cors: {
    origin: "*",
    methods: ["GET", "POST"]
  }
});

app.use(cors());
app.use(express.json());

const PORT = process.env.PORT || 3001;
const CONVEX_URL = process.env.CONVEX_URL || "http://127.0.0.1:3210";

// Store active sessions and their socket connections
const activeSessions = new Map();
const sessionSockets = new Map();

// WebSocket connection handling
io.on('connection', (socket) => {
  console.log(`🔌 Client connected: ${socket.id}`);
  
  // Join session room
  socket.on('join-session', (sessionId) => {
    socket.join(sessionId);
    sessionSockets.set(socket.id, sessionId);
    console.log(`📱 Client ${socket.id} joined session: ${sessionId}`);
    
    // Send current session status
    socket.emit('session-joined', {
      sessionId,
      timestamp: Date.now(),
      message: 'Connected to rocket simulation'
    });
  });
  
  // Handle commands from web app
  socket.on('send-command', async (data) => {
    const { sessionId, commandType, command, parameters } = data;
    
    try {
      // Send command to Convex
      const response = await fetch(`${CONVEX_URL}/api/mutation`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          path: "rocket:sendCommand",
          args: {
            sessionId,
            commandType,
            command,
            parameters
          }
        })
      });
      
      if (response.ok) {
        // Broadcast command to all clients in session
        io.to(sessionId).emit('command-sent', {
          command,
          parameters,
          timestamp: Date.now(),
          success: true
        });
        
        console.log(`📤 Command sent to session ${sessionId}: ${command}`);
      } else {
        socket.emit('command-error', {
          error: 'Failed to send command',
          command,
          timestamp: Date.now()
        });
      }
    } catch (error) {
      console.error('❌ Error sending command:', error);
      socket.emit('command-error', {
        error: error.message,
        command,
        timestamp: Date.now()
      });
    }
  });
  
  // Handle telemetry streaming from iPad
  socket.on('stream-telemetry', (data) => {
    const { sessionId, telemetry } = data;
    
    // Broadcast telemetry to all web clients in session
    socket.to(sessionId).emit('telemetry-update', {
      telemetry,
      timestamp: Date.now(),
      sessionId
    });
  });
  
  // Handle disconnection
  socket.on('disconnect', () => {
    const sessionId = sessionSockets.get(socket.id);
    if (sessionId) {
      sessionSockets.delete(socket.id);
      console.log(`📱 Client ${socket.id} left session: ${sessionId}`);
    }
    console.log(`🔌 Client disconnected: ${socket.id}`);
  });
});

// REST API endpoints for integration
app.get('/api/sessions', async (req, res) => {
  try {
    const response = await fetch(`${CONVEX_URL}/api/query`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        path: "rocket:getActiveSessions",
        args: {}
      })
    });
    
    const data = await response.json();
    res.json(data.result || []);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.post('/api/sessions', async (req, res) => {
  const { mode = "api_controlled" } = req.body;
  
  try {
    const response = await fetch(`${CONVEX_URL}/api/mutation`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        path: "rocket:createSession",
        args: { mode }
      })
    });
    
    const data = await response.json();
    if (data.result) {
      activeSessions.set(data.result, {
        sessionId: data.result,
        mode,
        createdAt: Date.now(),
        connectedClients: 0
      });
      
      res.json({
        sessionId: data.result,
        websocketUrl: `ws://localhost:${PORT}`,
        success: true
      });
    } else {
      res.status(500).json({ error: 'Failed to create session' });
    }
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.post('/api/sessions/:sessionId/commands', async (req, res) => {
  const { sessionId } = req.params;
  const { commandType, command, parameters } = req.body;
  
  try {
    const response = await fetch(`${CONVEX_URL}/api/mutation`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        path: "rocket:sendCommand",
        args: {
          sessionId,
          commandType,
          command,
          parameters
        }
      })
    });
    
    if (response.ok) {
      // Broadcast via WebSocket
      io.to(sessionId).emit('command-sent', {
        command,
        parameters,
        timestamp: Date.now(),
        success: true
      });
      
      res.json({ success: true, message: 'Command sent' });
    } else {
      res.status(500).json({ error: 'Failed to send command' });
    }
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/sessions/:sessionId/telemetry', async (req, res) => {
  const { sessionId } = req.params;
  
  try {
    const response = await fetch(`${CONVEX_URL}/api/query`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        path: "rocket:getLatestTelemetry",
        args: { sessionId }
      })
    });
    
    const data = await response.json();
    res.json(data.result);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({
    status: 'healthy',
    timestamp: Date.now(),
    activeSessions: activeSessions.size,
    connectedClients: sessionSockets.size
  });
});

server.listen(PORT, () => {
  console.log(`🚀 WebSocket server running on port ${PORT}`);
  console.log(`📡 Convex backend: ${CONVEX_URL}`);
  console.log(`🔗 WebSocket endpoint: ws://localhost:${PORT}`);
});

module.exports = { app, server, io };
