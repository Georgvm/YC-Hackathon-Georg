// Rocket Control JavaScript
// API client for controlling the rocket simulation

let convexUrl = 'https://impressive-greyhound-224.convex.cloud';
let sessionId = null;
let telemetryInterval = null;

// Initialize on page load
document.addEventListener('DOMContentLoaded', () => {
    // Force correct URL
    convexUrl = 'https://impressive-greyhound-224.convex.cloud';
    document.getElementById('convexUrl').value = convexUrl;
    localStorage.setItem('convexUrl', convexUrl);
    
    const savedSessionId = localStorage.getItem('sessionId');
    if (savedSessionId) {
        sessionId = savedSessionId;
        document.getElementById('sessionId').value = savedSessionId;
        updateConnectionStatus(true);
    }
});

// Update slider values
function updateSliderValue(type, value) {
    if (type === 'stability') {
        document.getElementById('stabilityValue').textContent = `${value}%`;
    } else if (type === 'hover') {
        document.getElementById('hoverValue').textContent = `${parseFloat(value).toFixed(1)}m`;
    } else if (type === 'thrust') {
        document.getElementById('thrustValue').textContent = `${value}N`;
    }
}

// Update connection status UI
function updateConnectionStatus(connected) {
    const statusDiv = document.getElementById('statusIndicator');
    const sessionInfo = document.getElementById('sessionInfo');
    
    if (connected) {
        statusDiv.className = 'status connected';
        statusDiv.innerHTML = `<strong>Status:</strong> Connected to Session: ${sessionId}`;
        sessionInfo.style.display = 'block';
    } else {
        statusDiv.className = 'status disconnected';
        statusDiv.innerHTML = '<strong>Status:</strong> Disconnected';
        sessionInfo.style.display = 'none';
    }
}

// Copy session ID to clipboard
function copySessionId() {
    if (!sessionId) {
        log('No session ID to copy', 'error');
        return;
    }
    
    navigator.clipboard.writeText(sessionId).then(() => {
        log('✅ Session ID copied to clipboard!', 'success');
    }).catch(err => {
        log('Failed to copy: ' + err.message, 'error');
    });
}

// Logging functions
function log(message, type = 'info') {
    const logDiv = document.getElementById('activityLog');
    const timestamp = new Date().toLocaleTimeString();
    const entry = document.createElement('div');
    entry.className = `log-entry ${type}`;
    entry.textContent = `[${timestamp}] ${message}`;
    logDiv.insertBefore(entry, logDiv.firstChild);
    
    // Keep only last 50 entries
    while (logDiv.children.length > 50) {
        logDiv.removeChild(logDiv.lastChild);
    }
}

function clearLog() {
    document.getElementById('activityLog').innerHTML = '<div class="log-entry info">Log cleared</div>';
}

// API Functions
async function apiCall(path, args) {
    try {
        const response = await fetch(`${convexUrl}/api/mutation`, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                path: path,
                args: args
            })
        });

        const data = await response.json();
        
        if (data.status === 'error') {
            throw new Error(data.errorMessage);
        }
        
        return data.value;
    } catch (error) {
        log(`API Error: ${error.message}`, 'error');
        throw error;
    }
}

async function apiQuery(path, args) {
    try {
        const response = await fetch(`${convexUrl}/api/query`, {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                path: path,
                args: args
            })
        });

        const data = await response.json();
        
        if (data.status === 'error') {
            throw new Error(data.errorMessage);
        }
        
        return data.value;
    } catch (error) {
        log(`Query Error: ${error.message}`, 'error');
        throw error;
    }
}

// Connection Management
async function createSession() {
    try {
        convexUrl = document.getElementById('convexUrl').value;
        localStorage.setItem('convexUrl', convexUrl);
        
        // Check if user provided a session ID (from iPad)
        const providedSessionId = document.getElementById('sessionId').value.trim();
        
        if (providedSessionId) {
            // Join existing session from iPad
            log(`Joining existing session: ${providedSessionId}`, 'info');
            sessionId = providedSessionId;
            localStorage.setItem('sessionId', sessionId);
            updateConnectionStatus(true);
            log(`✅ Connected to iPad session: ${sessionId}`, 'success');
        } else {
            // Create new session
            log('Creating new session...', 'info');
            
            const newSessionId = await apiCall('rocket:createSession', {
                mode: 'api_controlled'
            });
            
            sessionId = newSessionId;
            document.getElementById('sessionId').value = sessionId;
            localStorage.setItem('sessionId', sessionId);
            
            updateConnectionStatus(true);
            log(`✅ Created session: ${sessionId}`, 'success');
            log(`📱 Copy this ID to connect iPad to same session`, 'info');
        }
        
        // Auto-start telemetry
        startTelemetry();
        
    } catch (error) {
        log(`Failed to connect: ${error.message}`, 'error');
        updateConnectionStatus(false);
    }
}

async function disconnect() {
    if (!sessionId) return;
    
    try {
        stopTelemetry();
        
        await apiCall('rocket:endSession', {
            sessionId: sessionId,
            finalStatus: 'user_disconnected'
        });
        
        log('Disconnected from session', 'info');
        
        sessionId = null;
        document.getElementById('sessionId').value = '';
        localStorage.removeItem('sessionId');
        updateConnectionStatus(false);
        
    } catch (error) {
        log(`Error disconnecting: ${error.message}`, 'error');
    }
}

// Command Functions
async function sendPresetCommand(command) {
    if (!sessionId) {
        log('❌ Not connected! Create a session first.', 'error');
        return;
    }
    
    try {
        log(`Sending command: ${command}`, 'info');
        
        await apiCall('rocket:sendCommand', {
            sessionId: sessionId,
            commandType: 'preset',
            command: command,
            parameters: {}
        });
        
        log(`✅ Command sent: ${command}`, 'success');
        
    } catch (error) {
        log(`Failed to send command: ${error.message}`, 'error');
    }
}

async function sendParameterCommand(command, parameters) {
    if (!sessionId) {
        log('❌ Not connected! Create a session first.', 'error');
        return;
    }
    
    try {
        log(`Setting ${command}: ${JSON.stringify(parameters)}`, 'info');
        
        await apiCall('rocket:sendCommand', {
            sessionId: sessionId,
            commandType: 'parameter_adjustment',
            command: command,
            parameters: parameters
        });
        
        log(`✅ Parameter updated: ${command}`, 'success');
        
    } catch (error) {
        log(`Failed to update parameter: ${error.message}`, 'error');
    }
}

// Parameter Commands
async function setStabilityAssist() {
    const level = parseInt(document.getElementById('stabilitySlider').value);
    await sendParameterCommand('set_stability_assist', { level });
}

async function setHoverHeight() {
    const height = parseFloat(document.getElementById('hoverSlider').value);
    await sendParameterCommand('set_hover_height', { height });
}

async function setMaxThrust() {
    const thrust = parseInt(document.getElementById('thrustSlider').value);
    await sendParameterCommand('set_max_thrust', { thrust });
}

async function toggleWind(enabled) {
    await sendParameterCommand('toggle_wind', { enabled });
}

// Telemetry Functions
async function fetchTelemetry() {
    if (!sessionId) return;
    
    try {
        const telemetry = await apiQuery('rocket:getLatestTelemetry', {
            sessionId: sessionId
        });
        
        if (telemetry) {
            document.getElementById('telemetry-altitude').textContent = 
                `${telemetry.altitude.toFixed(2)}m`;
            document.getElementById('telemetry-speed').textContent = 
                `${telemetry.verticalSpeed.toFixed(2)}m/s`;
            document.getElementById('telemetry-tilt').textContent = 
                `${telemetry.tiltAngle.toFixed(1)}°`;
            document.getElementById('telemetry-thrust').textContent = 
                `${telemetry.thrust.toFixed(0)}N`;
            document.getElementById('telemetry-phase').textContent = 
                telemetry.phase.toUpperCase();
            document.getElementById('telemetry-fuel').textContent = 
                `${telemetry.fuelPercentage.toFixed(1)}%`;
        }
    } catch (error) {
        // Silently fail telemetry updates
        console.error('Telemetry error:', error);
    }
}

function startTelemetry() {
    if (telemetryInterval) return;
    
    telemetryInterval = setInterval(fetchTelemetry, 100); // 10Hz
    document.getElementById('telemetryBtnText').textContent = 'Stop Telemetry Stream';
    log('📡 Telemetry streaming started (10Hz)', 'success');
}

function stopTelemetry() {
    if (telemetryInterval) {
        clearInterval(telemetryInterval);
        telemetryInterval = null;
        document.getElementById('telemetryBtnText').textContent = 'Start Telemetry Stream';
        log('📡 Telemetry streaming stopped', 'info');
    }
}

function toggleTelemetry() {
    if (telemetryInterval) {
        stopTelemetry();
    } else {
        startTelemetry();
    }
}

// Voice Agent Helper Functions (for future AI integration)
const VOICE_COMMAND_MAP = {
    // Preset commands
    'start landing': () => sendPresetCommand('start_landing'),
    'start landing sequence': () => sendPresetCommand('start_landing'),
    'begin landing': () => sendPresetCommand('start_landing'),
    'abort': () => sendPresetCommand('abort_mission'),
    'abort mission': () => sendPresetCommand('abort_mission'),
    'emergency abort': () => sendPresetCommand('abort_mission'),
    'reset': () => sendPresetCommand('reset_simulation'),
    'reset simulation': () => sendPresetCommand('reset_simulation'),
    'switch to manual': () => sendPresetCommand('switch_to_manual'),
    'manual control': () => sendPresetCommand('switch_to_manual'),
    'switch to auto': () => sendPresetCommand('switch_to_auto'),
    'automatic control': () => sendPresetCommand('switch_to_auto'),
    
    // Parameter commands with common phrases
    'maximum stability': () => sendParameterCommand('set_stability_assist', { level: 100 }),
    'full stability': () => sendParameterCommand('set_stability_assist', { level: 100 }),
    'no stability': () => sendParameterCommand('set_stability_assist', { level: 0 }),
    'expert mode': () => sendParameterCommand('set_stability_assist', { level: 0 }),
    'easy mode': () => sendParameterCommand('set_stability_assist', { level: 100 }),
    'enable wind': () => sendParameterCommand('toggle_wind', { enabled: true }),
    'disable wind': () => sendParameterCommand('toggle_wind', { enabled: false }),
    'maximum thrust': () => sendParameterCommand('set_max_thrust', { thrust: 12000 }),
    'minimum thrust': () => sendParameterCommand('set_max_thrust', { thrust: 5000 }),
};

// Process voice command (for AI agent integration)
async function processVoiceCommand(text) {
    const normalized = text.toLowerCase().trim();
    
    // Check direct matches
    if (VOICE_COMMAND_MAP[normalized]) {
        log(`🎤 Voice: "${text}"`, 'info');
        await VOICE_COMMAND_MAP[normalized]();
        return true;
    }
    
    // Check for numeric stability values
    const stabilityMatch = normalized.match(/(?:set |)stability (?:to |)(\d+)/);
    if (stabilityMatch) {
        const level = parseInt(stabilityMatch[1]);
        log(`🎤 Voice: "${text}" → Stability ${level}%`, 'info');
        await sendParameterCommand('set_stability_assist', { level });
        return true;
    }
    
    // Check for hover height
    const hoverMatch = normalized.match(/(?:set |)hover (?:height |)(?:to |)(\d+(?:\.\d+)?)/);
    if (hoverMatch) {
        const height = parseFloat(hoverMatch[1]);
        log(`🎤 Voice: "${text}" → Hover ${height}m`, 'info');
        await sendParameterCommand('set_hover_height', { height });
        return true;
    }
    
    log(`❓ Unknown voice command: "${text}"`, 'error');
    return false;
}

// Export for AI agent tools
window.rocketAPI = {
    createSession,
    disconnect,
    sendPresetCommand,
    sendParameterCommand,
    setStabilityAssist,
    setHoverHeight,
    setMaxThrust,
    toggleWind,
    processVoiceCommand,
    getSessionId: () => sessionId,
    getTelemetry: fetchTelemetry,
};

// Console helper
console.log('🚀 Rocket Control API loaded');
console.log('Available commands:', Object.keys(VOICE_COMMAND_MAP));
console.log('Access API via: window.rocketAPI');
