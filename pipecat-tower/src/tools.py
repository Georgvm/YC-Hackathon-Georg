"""
Custom tools for rocket engine control operations.
This module defines function declarations and handlers for Gemini Live API.
Aligned with live-api-web-console/src/lib/rocket-tools.ts
"""

import os
from typing import Dict, Any, Optional
from dotenv import load_dotenv
from pipecat.adapters.schemas.function_schema import FunctionSchema
from pipecat.adapters.schemas.tools_schema import ToolsSchema
from db import create_database, DatabaseWrapper
from config import DEBUG_LOGS

load_dotenv(".env.local")


# Function declarations for Gemini Live API (matching rocket-tools.ts)
def get_all_tools() -> ToolsSchema:
    """Get all available tools for Gemini Live API."""
    return ToolsSchema(standard_tools=[
        FunctionSchema(
            name="start_landing_sequence",
            description="Start the autonomous rocket landing sequence. Use this when the user says: 'start landing', 'begin landing', 'start the sequence', 'initiate landing'. The rocket will automatically descend and attempt to land on the pad.",
            properties={},
            required=[]
        ),
        FunctionSchema(
            name="abort_mission",
            description="EMERGENCY ABORT - Immediately shut down all engines and stop the landing sequence. Use this when the user says: 'abort', 'abort mission', 'emergency stop', 'stop the rocket', 'kill the engines', 'emergency abort'. This is for emergency situations only.",
            properties={},
            required=[]
        ),
        FunctionSchema(
            name="reset_simulation",
            description="Reset the entire simulation to initial state. Use this when the user says: 'reset', 'reset simulation', 'start over', 'reset to beginning'. The rocket will return to 15m altitude and all parameters will be reset to defaults.",
            properties={},
            required=[]
        ),
        FunctionSchema(
            name="set_stability_assist",
            description="Adjust the stability assist level. Use when user says: 'set stability to X%', 'make it easier/harder', 'increase/decrease stability'. 0% = expert mode (realistic physics), 100% = easy mode (maximum stabilization). Recommended: 50-75% for demos.",
            properties={
                "level": {
                    "type": "integer",
                    "description": "Stability assist percentage (0-100)",
                    "minimum": 0,
                    "maximum": 100
                }
            },
            required=["level"]
        ),
        FunctionSchema(
            name="set_hover_height",
            description="Set the target hover height for landing approach. Use when user says: 'set hover height to X meters', 'hover at X meters', 'change hover height'. Lower values result in faster landing. Typical range: 3-5 meters.",
            properties={
                "height": {
                    "type": "number",
                    "description": "Target hover height in meters (2-8)",
                    "minimum": 2,
                    "maximum": 8
                }
            },
            required=["height"]
        ),
        FunctionSchema(
            name="set_max_thrust",
            description="Set maximum engine thrust. Use when user says: 'set thrust to X', 'increase/decrease power', 'max thrust X'. Higher values give more power but harder control. Default: 9000N.",
            properties={
                "thrust": {
                    "type": "integer",
                    "description": "Maximum thrust in Newtons (5000-12000)",
                    "minimum": 5000,
                    "maximum": 12000
                }
            },
            required=["thrust"]
        ),
        FunctionSchema(
            name="toggle_wind_effects",
            description="Enable or disable wind effects in the simulation. Use when user says: 'enable/disable wind', 'turn on/off wind', 'add wind', 'remove wind'. Wind makes landing more challenging.",
            properties={
                "enabled": {
                    "type": "boolean",
                    "description": "True to enable wind, false to disable"
                }
            },
            required=["enabled"]
        ),
        FunctionSchema(
            name="switch_to_manual_control",
            description="Switch rocket to manual control mode. Use when user says: 'switch to manual', 'manual control', 'I want to control it manually'. User/AI can directly control thrust in this mode.",
            properties={},
            required=[]
        ),
        FunctionSchema(
            name="switch_to_auto_control",
            description="Switch rocket to automatic control mode. Use when user says: 'switch to auto', 'automatic control', 'let it land automatically'. Rocket uses autonomous guidance system in this mode.",
            properties={},
            required=[]
        ),
        FunctionSchema(
            name="get_telemetry",
            description="Retrieve current rocket telemetry data and status. Use this ONLY when the user explicitly asks for information: 'what is the altitude?', 'how high are we?', 'get telemetry', 'what's the status?', 'check the rocket', 'how fast are we going?'. Returns altitude, speed, tilt, thrust, phase, and fuel level. DO NOT use this for commands or actions.",
            properties={},
            required=[]
        ),
        FunctionSchema(
            name="set_landing_profile",
            description="Select a pre-computed landing trajectory profile. Use when user says: 'use conservative landing', 'switch to aggressive mode', 'land fuel efficiently'. Profiles: conservative (slow/safe), balanced (default), aggressive (fast), fuel_efficient (optimal fuel use).",
            properties={
                "profile": {
                    "type": "string",
                    "description": "Profile name: 'conservative', 'balanced', 'aggressive', or 'fuel_efficient'",
                    "enum": ["conservative", "balanced", "aggressive", "fuel_efficient"]
                }
            },
            required=["profile"]
        ),
        FunctionSchema(
            name="set_landing_aggressiveness",
            description="Adjust landing speed/aggressiveness. Use when user says: 'land faster', 'go slower', 'be more aggressive', 'take it easy', 'speed up the landing'. 0% = very slow, 50% = normal, 100% = maximum speed. Affects descent rate within selected profile.",
            properties={
                "level": {
                    "type": "integer",
                    "description": "Aggressiveness level 0-100%",
                    "minimum": 0,
                    "maximum": 100
                }
            },
            required=["level"]
        ),
        FunctionSchema(
            name="set_engine_thrust",
            description="Set individual engine thrust (manual mode). Use when user says: 'set left engine to X', 'increase right engine', 'throttle center engine'. Engines: 0=left, 1=center, 2=right. Useful for asymmetric thrust control.",
            properties={
                "engine_id": {
                    "type": "integer",
                    "description": "Engine ID: 0 (left), 1 (center), 2 (right)",
                    "minimum": 0,
                    "maximum": 2
                },
                "thrust": {
                    "type": "integer",
                    "description": "Thrust in Newtons (0-3000 per engine)",
                    "minimum": 0,
                    "maximum": 3000
                }
            },
            required=["engine_id", "thrust"]
        ),
        FunctionSchema(
            name="disable_engine",
            description="Disable an engine to simulate engine failure. Use when user says: 'disable left engine', 'simulate engine failure', 'turn off center engine'. Creates realistic failure scenario requiring differential thrust control.",
            properties={
                "engine_id": {
                    "type": "integer",
                    "description": "Engine ID: 0 (left), 1 (center), 2 (right)",
                    "minimum": 0,
                    "maximum": 2
                }
            },
            required=["engine_id"]
        ),
        FunctionSchema(
            name="enable_engine",
            description="Re-enable a disabled engine. Use when user says: 'enable left engine', 'restore engine', 'turn on center engine'. Restores engine to operational status.",
            properties={
                "engine_id": {
                    "type": "integer",
                    "description": "Engine ID: 0 (left), 1 (center), 2 (right)",
                    "minimum": 0,
                    "maximum": 2
                }
            },
            required=["engine_id"]
        ),
        FunctionSchema(
            name="get_engine_status",
            description="Get detailed status of all three engines. Use when user asks: 'how are the engines?', 'engine status', 'which engines are working?'. Returns per-engine thrust and enabled state.",
            properties={},
            required=[]
        ),
    ])


# Hardcoded session ID - matching live-api-web-console
HARDCODED_SESSION_ID = 'rocket_12345'


def get_session_id() -> str:
    """Get the hardcoded session ID."""
    return HARDCODED_SESSION_ID


# Tool handler functions
async def handle_tool_call(function_name: str, params: Any, db: DatabaseWrapper) -> str:
    """
    Handle tool calls from Gemini Live API.

    Args:
        function_name: Name of the function to call
        params: Function parameters
        db: Database wrapper instance

    Returns:
        Result message as string
    """
    try:
        session_id = get_session_id()
        arguments = params.arguments if hasattr(params, 'arguments') else params

        if DEBUG_LOGS:
            print(f"[TOOL-DEBUG] Tool call: {function_name}({arguments})")

        # Handle each tool based on function name
        if function_name == "start_landing_sequence":
            db.start_landing_sequence(session_id)
            return "Landing sequence started. The rocket will descend automatically."

        elif function_name == "abort_mission":
            db.abort_mission(session_id)
            return "Mission aborted! All engines shut down immediately."

        elif function_name == "reset_simulation":
            db.reset_simulation(session_id)
            return "Simulation reset. Rocket returned to 15 meters altitude."

        elif function_name == "set_stability_assist":
            level = arguments.get("level")
            db.set_stability_assist(session_id, level)
            return f"Stability assist set to {level}%. {'Easy mode activated!' if level > 75 else 'Expert mode!' if level < 25 else 'Balanced mode.'}"

        elif function_name == "set_hover_height":
            height = arguments.get("height")
            db.set_hover_height(session_id, height)
            return f"Hover height set to {height} meters."

        elif function_name == "set_max_thrust":
            thrust = arguments.get("thrust")
            db.set_max_thrust(session_id, thrust)
            return f"Maximum thrust set to {thrust}N."

        elif function_name == "toggle_wind_effects":
            enabled = arguments.get("enabled")
            db.toggle_wind_effects(session_id, enabled)
            return f"Wind effects {'enabled' if enabled else 'disabled'}."

        elif function_name == "switch_to_manual_control":
            db.switch_to_manual_control(session_id)
            return "Switched to manual control mode."

        elif function_name == "switch_to_auto_control":
            db.switch_to_auto_control(session_id)
            return "Switched to automatic control mode."

        elif function_name == "get_telemetry":
            telemetry = db.get_latest_telemetry(session_id)
            if telemetry:
                return f"Telemetry: Altitude {telemetry.get('altitude', 'N/A')}m, Speed {telemetry.get('verticalSpeed', 'N/A')}m/s, Phase {telemetry.get('phase', 'N/A')}, Fuel {telemetry.get('fuelPercentage', 'N/A')}%"
            return "No telemetry data available."

        elif function_name == "set_landing_profile":
            profile = arguments.get("profile")
            db.set_landing_profile(session_id, profile)
            return f"Landing profile set to {profile}."

        elif function_name == "set_landing_aggressiveness":
            level = arguments.get("level")
            db.set_landing_aggressiveness(session_id, level)
            return f"Landing aggressiveness set to {level}%."

        elif function_name == "set_engine_thrust":
            engine_id = arguments.get("engine_id")
            thrust = arguments.get("thrust")
            db.set_engine_thrust(session_id, engine_id, thrust)
            return f"Engine {engine_id} thrust set to {thrust}N."

        elif function_name == "disable_engine":
            engine_id = arguments.get("engine_id")
            db.disable_engine(session_id, engine_id)
            return f"Engine {engine_id} disabled - simulating engine failure!"

        elif function_name == "enable_engine":
            engine_id = arguments.get("engine_id")
            db.enable_engine(session_id, engine_id)
            return f"Engine {engine_id} enabled."

        elif function_name == "get_engine_status":
            telemetry = db.get_latest_telemetry(session_id)
            if telemetry and "engines" in telemetry:
                engines = telemetry["engines"]
                status_parts = [
                    f"Engine {i}: {e['currentThrust']}N ({'enabled' if e['isEnabled'] else 'disabled'})"
                    for i, e in enumerate(engines)
                ]
                return "Engine status: " + ", ".join(status_parts)
            return "Engine status not available."

        else:
            return f"Unknown function: {function_name}"

    except Exception as e:
        error_msg = f"Error executing {function_name}: {str(e)}"
        if DEBUG_LOGS:
            print(f"[TOOL-ERROR] {error_msg}")
        return error_msg