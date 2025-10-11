// Example client for testing the Convex API
// This demonstrates how the web app would interact with the rocket simulation

const CONVEX_URL = "https://your-deployment-name.convex.cloud";

class RocketAPIClient {
    constructor(baseURL = CONVEX_URL) {
        this.baseURL = baseURL;
        this.sessionId = null;
    }

    async createSession(mode = "api_controlled") {
        try {
            const response = await fetch(`${this.baseURL}/api/mutation`, {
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
                this.sessionId = data.result;
                console.log(`✅ Created session: ${this.sessionId}`);
                return this.sessionId;
            }
        } catch (error) {
            console.error('❌ Failed to create session:', error);
        }
        return null;
    }

    async sendCommand(commandType, command, parameters = {}) {
        if (!this.sessionId) {
            console.error('❌ No active session');
            return false;
        }

        try {
            const response = await fetch(`${this.baseURL}/api/mutation`, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify({
                    path: "rocket:sendCommand",
                    args: {
                        sessionId: this.sessionId,
                        commandType,
                        command,
                        parameters
                    }
                })
            });

            const data = await response.json();
            console.log(`📤 Sent command: ${command}`, parameters);
            return true;
        } catch (error) {
            console.error('❌ Failed to send command:', error);
            return false;
        }
    }

    async getLatestTelemetry() {
        if (!this.sessionId) {
            console.error('❌ No active session');
            return null;
        }

        try {
            const response = await fetch(`${this.baseURL}/api/query`, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify({
                    path: "rocket:getLatestTelemetry",
                    args: { sessionId: this.sessionId }
                })
            });

            const data = await response.json();
            return data.result;
        } catch (error) {
            console.error('❌ Failed to get telemetry:', error);
            return null;
        }
    }

    async endSession(finalStatus = "completed") {
        if (!this.sessionId) return;

        try {
            await fetch(`${this.baseURL}/api/mutation`, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify({
                    path: "rocket:endSession",
                    args: {
                        sessionId: this.sessionId,
                        finalStatus
                    }
                })
            });

            console.log(`✅ Session ended: ${this.sessionId}`);
            this.sessionId = null;
        } catch (error) {
            console.error('❌ Failed to end session:', error);
        }
    }
}

// Example usage and test functions
async function testRocketControl() {
    const client = new RocketAPIClient();
    
    // Create session
    await client.createSession("api_controlled");
    
    // Wait for rocket to be ready
    await new Promise(resolve => setTimeout(resolve, 2000));
    
    // Send some commands
    console.log("\n🚀 Starting landing sequence...");
    await client.sendCommand("preset", "start_landing");
    
    await new Promise(resolve => setTimeout(resolve, 3000));
    
    console.log("\n🛡️ Setting stability assist to 75%...");
    await client.sendCommand("parameter_adjustment", "set_stability_assist", { level: 75 });
    
    await new Promise(resolve => setTimeout(resolve, 2000));
    
    console.log("\n📏 Setting hover height to 3m...");
    await client.sendCommand("parameter_adjustment", "set_hover_height", { height: 3.0 });
    
    // Monitor telemetry for a bit
    console.log("\n📊 Monitoring telemetry...");
    for (let i = 0; i < 5; i++) {
        const telemetry = await client.getLatestTelemetry();
        if (telemetry) {
            console.log(`Altitude: ${telemetry.altitude.toFixed(2)}m, Phase: ${telemetry.phase}, Thrust: ${telemetry.thrust.toFixed(0)}N`);
        }
        await new Promise(resolve => setTimeout(resolve, 1000));
    }
    
    // End session
    await client.endSession("test_completed");
}

// Voice command examples
const VOICE_COMMANDS = {
    // Preset commands
    "start landing": () => ({ commandType: "preset", command: "start_landing" }),
    "abort mission": () => ({ commandType: "preset", command: "abort_mission" }),
    "reset simulation": () => ({ commandType: "preset", command: "reset_simulation" }),
    "switch to manual": () => ({ commandType: "preset", command: "switch_to_manual" }),
    "switch to auto": () => ({ commandType: "preset", command: "switch_to_auto" }),
    
    // Parameter adjustments
    "set stability to maximum": () => ({ 
        commandType: "parameter_adjustment", 
        command: "set_stability_assist", 
        parameters: { level: 100 } 
    }),
    "set stability to fifty percent": () => ({ 
        commandType: "parameter_adjustment", 
        command: "set_stability_assist", 
        parameters: { level: 50 } 
    }),
    "increase hover height": () => ({ 
        commandType: "parameter_adjustment", 
        command: "set_hover_height", 
        parameters: { height: 6.0 } 
    }),
    "enable wind effects": () => ({ 
        commandType: "parameter_adjustment", 
        command: "toggle_wind", 
        parameters: { enabled: true } 
    }),
    "set thrust to maximum": () => ({ 
        commandType: "parameter_adjustment", 
        command: "set_max_thrust", 
        parameters: { thrust: 12000 } 
    })
};

async function processVoiceCommand(client, voiceText) {
    const normalizedText = voiceText.toLowerCase().trim();
    
    if (VOICE_COMMANDS[normalizedText]) {
        const { commandType, command, parameters } = VOICE_COMMANDS[normalizedText]();
        await client.sendCommand(commandType, command, parameters);
        console.log(`🎤 Processed voice command: "${voiceText}"`);
        return true;
    }
    
    console.log(`❓ Unknown voice command: "${voiceText}"`);
    return false;
}

// Export for use in web app
if (typeof module !== 'undefined' && module.exports) {
    module.exports = { RocketAPIClient, processVoiceCommand, VOICE_COMMANDS };
}

// Run test if called directly
if (typeof window === 'undefined' && require.main === module) {
    console.log("🧪 Running rocket control test...");
    testRocketControl().catch(console.error);
}
