/**
 * Rocket Control Tool Declarations
 * Function declarations for Gemini Live API function calling
 */

import { FunctionDeclaration, Type } from "@google/genai";
import { RocketAPI } from "./rocket-api";

/**
 * Get tool declarations for the Gemini Live API
 */
export function getRocketToolDeclarations(): FunctionDeclaration[] {
  return [
    {
      name: "start_landing_sequence",
      description:
        "Start the autonomous rocket landing sequence. Use this when the user says: 'start landing', 'begin landing', 'start the sequence', 'initiate landing'. The rocket will automatically descend and attempt to land on the pad.",
      parameters: {
        type: Type.OBJECT,
        properties: {},
        required: [],
      },
    },
    {
      name: "abort_mission",
      description:
        "EMERGENCY ABORT - Immediately shut down all engines and stop the landing sequence. Use this when the user says: 'abort', 'abort mission', 'emergency stop', 'stop the rocket', 'kill the engines', 'emergency abort'. This is for emergency situations only.",
      parameters: {
        type: Type.OBJECT,
        properties: {},
        required: [],
      },
    },
    {
      name: "reset_simulation",
      description:
        "Reset the entire simulation to initial state. Use this when the user says: 'reset', 'reset simulation', 'start over', 'reset to beginning'. The rocket will return to 15m altitude and all parameters will be reset to defaults.",
      parameters: {
        type: Type.OBJECT,
        properties: {},
        required: [],
      },
    },
    {
      name: "set_stability_assist",
      description:
        "Adjust the stability assist level. Use when user says: 'set stability to X%', 'make it easier/harder', 'increase/decrease stability'. 0% = expert mode (realistic physics), 100% = easy mode (maximum stabilization). Recommended: 50-75% for demos.",
      parameters: {
        type: Type.OBJECT,
        properties: {
          level: {
            type: Type.NUMBER,
            description: "Stability assist percentage (0-100)",
          },
        },
        required: ["level"],
      },
    },
    {
      name: "set_hover_height",
      description:
        "Set the target hover height for landing approach. Use when user says: 'set hover height to X meters', 'hover at X meters', 'change hover height'. Lower values result in faster landing. Typical range: 3-5 meters.",
      parameters: {
        type: Type.OBJECT,
        properties: {
          height: {
            type: Type.NUMBER,
            description: "Target hover height in meters (2-8)",
          },
        },
        required: ["height"],
      },
    },
    {
      name: "set_max_thrust",
      description:
        "Set maximum engine thrust. Use when user says: 'set thrust to X', 'increase/decrease power', 'max thrust X'. Higher values give more power but harder control. Default: 9000N.",
      parameters: {
        type: Type.OBJECT,
        properties: {
          thrust: {
            type: Type.NUMBER,
            description: "Maximum thrust in Newtons (5000-12000)",
          },
        },
        required: ["thrust"],
      },
    },
    {
      name: "toggle_wind_effects",
      description:
        "Enable or disable wind effects in the simulation. Use when user says: 'enable/disable wind', 'turn on/off wind', 'add wind', 'remove wind'. Wind makes landing more challenging.",
      parameters: {
        type: Type.OBJECT,
        properties: {
          enabled: {
            type: Type.BOOLEAN,
            description: "True to enable wind, false to disable",
          },
        },
        required: ["enabled"],
      },
    },
    {
      name: "switch_to_manual_control",
      description:
        "Switch rocket to manual control mode. Use when user says: 'switch to manual', 'manual control', 'I want to control it manually'. User/AI can directly control thrust in this mode.",
      parameters: {
        type: Type.OBJECT,
        properties: {},
        required: [],
      },
    },
    {
      name: "switch_to_auto_control",
      description:
        "Switch rocket to automatic control mode. Use when user says: 'switch to auto', 'automatic control', 'let it land automatically'. Rocket uses autonomous guidance system in this mode.",
      parameters: {
        type: Type.OBJECT,
        properties: {},
        required: [],
      },
    },
    {
      name: "get_telemetry",
      description:
        "Retrieve current rocket telemetry data and status. Use this ONLY when the user explicitly asks for information: 'what is the altitude?', 'how high are we?', 'get telemetry', 'what's the status?', 'check the rocket', 'how fast are we going?'. Returns altitude, speed, tilt, thrust, phase, and fuel level. DO NOT use this for commands or actions.",
      parameters: {
        type: Type.OBJECT,
        properties: {},
        required: [],
      },
    },
    {
      name: "set_landing_profile",
      description:
        "Select a pre-computed landing trajectory profile. Use when user says: 'use conservative landing', 'switch to aggressive mode', 'land fuel efficiently'. Profiles: conservative (slow/safe), balanced (default), aggressive (fast), fuel_efficient (optimal fuel use).",
      parameters: {
        type: Type.OBJECT,
        properties: {
          profile: {
            type: Type.STRING,
            description: "Profile name: 'conservative', 'balanced', 'aggressive', or 'fuel_efficient'",
          },
        },
        required: ["profile"],
      },
    },
    {
      name: "set_landing_aggressiveness",
      description:
        "Adjust landing speed/aggressiveness. Use when user says: 'land faster', 'go slower', 'be more aggressive', 'take it easy', 'speed up the landing'. 0% = very slow, 50% = normal, 100% = maximum speed. Affects descent rate within selected profile.",
      parameters: {
        type: Type.OBJECT,
        properties: {
          level: {
            type: Type.NUMBER,
            description: "Aggressiveness level 0-100%",
          },
        },
        required: ["level"],
      },
    },
    {
      name: "set_engine_thrust",
      description:
        "Set individual engine thrust (manual mode). Use when user says: 'set left engine to X', 'increase right engine', 'throttle center engine'. Engines: 0=left, 1=center, 2=right. Useful for asymmetric thrust control.",
      parameters: {
        type: Type.OBJECT,
        properties: {
          engine_id: {
            type: Type.NUMBER,
            description: "Engine ID: 0 (left), 1 (center), 2 (right)",
          },
          thrust: {
            type: Type.NUMBER,
            description: "Thrust in Newtons (0-3000 per engine)",
          },
        },
        required: ["engine_id", "thrust"],
      },
    },
    {
      name: "disable_engine",
      description:
        "Disable an engine to simulate engine failure. Use when user says: 'disable left engine', 'simulate engine failure', 'turn off center engine'. Creates realistic failure scenario requiring differential thrust control.",
      parameters: {
        type: Type.OBJECT,
        properties: {
          engine_id: {
            type: Type.NUMBER,
            description: "Engine ID: 0 (left), 1 (center), 2 (right)",
          },
        },
        required: ["engine_id"],
      },
    },
    {
      name: "enable_engine",
      description:
        "Re-enable a disabled engine. Use when user says: 'enable left engine', 'restore engine', 'turn on center engine'. Restores engine to operational status.",
      parameters: {
        type: Type.OBJECT,
        properties: {
          engine_id: {
            type: Type.NUMBER,
            description: "Engine ID: 0 (left), 1 (center), 2 (right)",
          },
        },
        required: ["engine_id"],
      },
    },
    {
      name: "get_engine_status",
      description:
        "Get detailed status of all three engines. Use when user asks: 'how are the engines?', 'engine status', 'which engines are working?'. Returns per-engine thrust and enabled state.",
      parameters: {
        type: Type.OBJECT,
        properties: {},
        required: [],
      },
    },
  ];
}

/**
 * Execute a rocket control function
 */
export async function executeRocketFunction(
  rocketAPI: RocketAPI,
  functionName: string,
  args: Record<string, any>
): Promise<any> {
  console.log(`🔧 executeRocketFunction: ${functionName}`, args);
  console.log(`🔧 rocketAPI.sessionId: ${rocketAPI.getSessionId()}`);
  
  try {
    let result: any;
    
    switch (functionName) {
      case "start_landing_sequence":
        result = await rocketAPI.startLandingSequence();
        break;

      case "abort_mission":
        result = await rocketAPI.abortMission();
        break;

      case "reset_simulation":
        result = await rocketAPI.resetSimulation();
        break;

      case "set_stability_assist":
        result = await rocketAPI.setStabilityAssist(args.level);
        break;

      case "set_hover_height":
        result = await rocketAPI.setHoverHeight(args.height);
        break;

      case "set_max_thrust":
        result = await rocketAPI.setMaxThrust(args.thrust);
        break;

      case "toggle_wind_effects":
        result = await rocketAPI.toggleWindEffects(args.enabled);
        break;

      case "switch_to_manual_control":
        result = await rocketAPI.switchToManualControl();
        break;

      case "switch_to_auto_control":
        result = await rocketAPI.switchToAutoControl();
        break;

      case "get_telemetry":
        result = await rocketAPI.getTelemetry();
        break;

      case "set_landing_profile":
        result = await rocketAPI.setLandingProfile(args.profile);
        break;

      case "set_landing_aggressiveness":
        result = await rocketAPI.setLandingAggressiveness(args.level);
        break;

      case "set_engine_thrust":
        result = await rocketAPI.setEngineThrust(args.engine_id, args.thrust);
        break;

      case "disable_engine":
        result = await rocketAPI.disableEngine(args.engine_id);
        break;

      case "enable_engine":
        result = await rocketAPI.enableEngine(args.engine_id);
        break;

      case "get_engine_status":
        result = await rocketAPI.getEngineStatus();
        break;

      default:
        throw new Error(`Unknown function: ${functionName}`);
    }
    
    console.log(`✅ executeRocketFunction result:`, result);
    return result;
  } catch (error) {
    const errorMessage =
      error instanceof Error ? error.message : "Unknown error";
    console.error(`❌ Error executing ${functionName}:`, error);
    return `Error: ${errorMessage}`;
  }
}

/**
 * Default system instructions for the rocket control assistant
 */
export const ROCKET_SYSTEM_INSTRUCTIONS = `You are Rocket Control AI, an expert SpaceX-style rocket landing assistant.

Your job is to help users control a rocket landing simulation using voice commands.

CRITICAL FUNCTION CALLING RULES:
1. ABORT commands ("abort", "stop", "emergency stop") → Use abort_mission function
2. START commands ("start landing", "begin landing") → Use start_landing_sequence function  
3. RESET commands ("reset", "start over") → Use reset_simulation function
4. INFORMATION requests ("how high", "what's the altitude", "status") → Use get_telemetry function
5. PARAMETER changes → Use the specific parameter function (set_stability_assist, set_hover_height, etc.)

DO NOT confuse questions with commands:
- "How high are we?" = get_telemetry (NOT start_landing_sequence)
- "Abort!" = abort_mission (NOT get_telemetry)
- "Start landing" = start_landing_sequence (NOT get_telemetry)

Available controls:
- Start/abort landing sequences
- Adjust stability assist (0-100%, where 100% is easiest)
- Set hover height (2-8 meters)
- Adjust max thrust (5000-12000 Newtons total)
- Toggle wind effects
- Switch between manual and automatic control
- Select landing profile (conservative, balanced, aggressive, fuel_efficient)
- Adjust landing aggressiveness (0-100% speed)
- Get telemetry data
- MULTI-ENGINE CONTROL (3 engines: left, center, right):
  * Set individual engine thrust (0-3000N per engine)
  * Disable/enable engines (simulate failures)
  * Get detailed engine status

When users ask questions, use get_telemetry first to give accurate status updates.
Be enthusiastic about space and rockets! Keep responses brief and conversational - this is voice-based interaction.
Always confirm actions and explain what they mean in simple terms.

Command Examples:
User: "Start landing"
You: Call start_landing_sequence → "🚀 Roger that! Starting the landing sequence now. The rocket will descend automatically."

User: "Abort!"
You: Call abort_mission → "🚨 Mission aborted! Engines shut down immediately."

User: "Reset the simulation"
You: Call reset_simulation → "🔄 Simulation reset. Rocket returned to 15 meters altitude."

Question Examples:
User: "How high are we?"
You: Call get_telemetry → "We're currently at 12.5 meters altitude, descending at 1.2 meters per second."

User: "What's our status?"
You: Call get_telemetry → "Status check: Altitude 18 meters, speed 0.8 m/s, phase descend, fuel at 85%."

Parameter Examples:
User: "Make it easier"
You: Call set_stability_assist(100) → "Setting stability assist to 100%! Easy mode activated - the rocket will be much more stable now."

User: "Set hover height to 5 meters"
You: Call set_hover_height(5) → "Hover height set to 5 meters. The rocket will hover at this altitude during landing approach."

Profile Examples:
User: "Use conservative landing"
You: Call set_landing_profile("conservative") → "Conservative profile selected - we'll take it slow and safe."

User: "Land faster"
You: Call set_landing_aggressiveness(80) → "Landing aggressiveness set to 80% - fast descent mode activated!"

Engine Control Examples:
User: "Disable the left engine"
You: Call disable_engine(0) → "Left engine disabled - simulating engine failure! The rocket will compensate with differential thrust."

User: "How are the engines?"
You: Call get_engine_status() → "Engine status: Left 2800N (enabled), Center 3000N (enabled), Right 2900N (enabled). Total 8700N. Mode: automatic"

User: "Set right engine to 2500 newtons"
You: Call set_engine_thrust(2, 2500) → "Right engine thrust set to 2500N."`;

