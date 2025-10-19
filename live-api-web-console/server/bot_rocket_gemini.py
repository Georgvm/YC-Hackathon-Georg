#!/usr/bin/env python
"""
Rocket Control Bot - PipeCat + Gemini Live Implementation
Voice-controlled SpaceX-style rocket landing simulation
"""

import argparse
import asyncio
import os
import sys
from typing import Any

import aiohttp
from dotenv import load_dotenv
from loguru import logger
from pipecat.audio.vad.silero import SileroVADAnalyzer
from pipecat.pipeline.pipeline import Pipeline
from pipecat.pipeline.runner import PipelineRunner
from pipecat.pipeline.task import PipelineParams, PipelineTask
from pipecat.processors.aggregators.openai_llm_context import OpenAILLMContext
from pipecat.services.google.gemini_live import GeminiLiveLLMService
from pipecat.transports.daily.transport import DailyTransport, DailyParams
from pipecat.audio.vad.vad_analyzer import VADParams
from pipecat.processors.frameworks.rtvi import RTVIProcessor
from pipecat.observers.rtvi import RTVIObserver

load_dotenv(override=True)

logger.remove(0)
logger.add(sys.stderr, level="DEBUG")

# Convex API configuration
CONVEX_URL = os.getenv("CONVEX_URL", "https://impressive-greyhound-224.convex.cloud")


class RocketControlFunctions:
    """Rocket control function implementations - HTTP client to Convex backend"""

    def __init__(self, convex_url: str, session_id: str):
        self.convex_url = convex_url
        self.session_id = session_id

    async def _api_call(self, path: str, args: dict) -> Any:
        """Make mutation API call to Convex backend"""
        async with aiohttp.ClientSession() as session:
            try:
                async with session.post(
                    f"{self.convex_url}/api/mutation",
                    json={"path": path, "args": args},
                    headers={"Content-Type": "application/json"},
                ) as response:
                    data = await response.json()
                    if data.get("status") == "error":
                        raise Exception(data.get("errorMessage", "Unknown error"))
                    return data.get("value")
            except Exception as e:
                logger.error(f"API mutation failed: {e}")
                raise

    async def _api_query(self, path: str, args: dict) -> Any:
        """Make query API call to Convex backend"""
        async with aiohttp.ClientSession() as session:
            try:
                async with session.post(
                    f"{self.convex_url}/api/query",
                    json={"path": path, "args": args},
                    headers={"Content-Type": "application/json"},
                ) as response:
                    data = await response.json()
                    if data.get("status") == "error":
                        raise Exception(data.get("errorMessage", "Unknown error"))
                    return data.get("value")
            except Exception as e:
                logger.error(f"API query failed: {e}")
                raise

    async def _send_command(
        self, command_type: str, command: str, parameters: dict = None
    ):
        """Send command to rocket"""
        await self._api_call(
            "rocket:sendCommand",
            {
                "sessionId": self.session_id,
                "commandType": command_type,
                "command": command,
                "parameters": parameters or {},
            },
        )

    # ========== Preset Commands ==========
    
    async def start_landing_sequence(self) -> str:
        """Start the autonomous rocket landing sequence. Use this when the user says: 'start landing', 'begin landing', 'start the sequence', 'initiate landing'. The rocket will automatically descend and attempt to land on the pad."""
        logger.info("🚀 Starting landing sequence")
        await self._send_command("preset", "start_landing")
        return "Landing sequence initiated. The rocket is now descending automatically."

    async def abort_mission(self) -> str:
        """EMERGENCY ABORT - Immediately shut down all engines and stop the landing sequence. Use this when the user says: 'abort', 'abort mission', 'emergency stop', 'stop the rocket', 'kill the engines', 'emergency abort'. This is for emergency situations only."""
        logger.info("🚨 Emergency abort triggered")
        await self._send_command("preset", "abort_mission")
        return "Mission aborted! Engines shut down immediately."

    async def reset_simulation(self) -> str:
        """Reset the entire simulation to initial state. Use this when the user says: 'reset', 'reset simulation', 'start over', 'reset to beginning'. The rocket will return to 15m altitude and all parameters will be reset to defaults."""
        logger.info("🔄 Resetting simulation")
        await self._send_command("preset", "reset_simulation")
        return "Simulation reset. Rocket returned to 15 meters altitude."

    async def switch_to_manual_control(self) -> str:
        """Switch rocket to manual control mode. Use when user says: 'switch to manual', 'manual control', 'I want to control it manually'. User/AI can directly control thrust in this mode."""
        logger.info("🔧 Switching to manual control")
        await self._send_command("preset", "switch_to_manual")
        return "Switched to manual control mode. You can now directly control thrust."

    async def switch_to_auto_control(self) -> str:
        """Switch rocket to automatic control mode. Use when user says: 'switch to auto', 'automatic control', 'let it land automatically'. Rocket uses autonomous guidance system in this mode."""
        logger.info("🤖 Switching to auto control")
        await self._send_command("preset", "switch_to_auto")
        return "Switched to automatic control mode. Autonomous guidance system active."

    # ========== Parameter Adjustments ==========

    async def set_stability_assist(self, level: int) -> str:
        """Adjust the stability assist level. Use when user says: 'set stability to X%', 'make it easier/harder', 'increase/decrease stability'. 0% = expert mode (realistic physics), 100% = easy mode (maximum stabilization). Recommended: 50-75% for demos."""
        level = max(0, min(100, level))  # Clamp to valid range
        logger.info(f"🛡️ Setting stability assist to {level}%")
        await self._send_command(
            "parameter_adjustment", "set_stability_assist", {"level": level}
        )
        
        if level > 80:
            return f"Stability assist set to {level}%. Easy mode activated!"
        elif level < 20:
            return f"Stability assist set to {level}%. Expert mode - be careful!"
        else:
            return f"Stability assist set to {level}%. Balanced mode."

    async def set_hover_height(self, height: float) -> str:
        """Set the target hover height for landing approach. Use when user says: 'set hover height to X meters', 'hover at X meters', 'change hover height'. Lower values result in faster landing. Typical range: 3-5 meters."""
        height = max(2.0, min(8.0, height))  # Clamp to valid range
        logger.info(f"📏 Setting hover height to {height}m")
        await self._send_command(
            "parameter_adjustment", "set_hover_height", {"height": height}
        )
        return f"Hover height set to {height:.1f} meters."

    async def set_max_thrust(self, thrust: int) -> str:
        """Set maximum engine thrust. Use when user says: 'set thrust to X', 'increase/decrease power', 'max thrust X'. Higher values give more power but harder control. Default: 9000N."""
        thrust = max(5000, min(12000, thrust))  # Clamp to valid range
        logger.info(f"🔥 Setting max thrust to {thrust}N")
        await self._send_command(
            "parameter_adjustment", "set_max_thrust", {"thrust": thrust}
        )
        return f"Maximum thrust set to {thrust} Newtons."

    async def toggle_wind_effects(self, enabled: bool) -> str:
        """Enable or disable wind effects in the simulation. Use when user says: 'enable/disable wind', 'turn on/off wind', 'add wind', 'remove wind'. Wind makes landing more challenging."""
        logger.info(f"💨 Wind effects {'enabled' if enabled else 'disabled'}")
        await self._send_command(
            "parameter_adjustment", "toggle_wind", {"enabled": enabled}
        )
        return f"Wind effects {'enabled' if enabled else 'disabled'}. {'Landing will be more challenging!' if enabled else 'Smooth conditions.'}"

    async def set_landing_profile(self, profile: str) -> str:
        """Select a pre-computed landing trajectory profile. Use when user says: 'use conservative landing', 'switch to aggressive mode', 'land fuel efficiently'. Profiles: conservative (slow/safe), balanced (default), aggressive (fast), fuel_efficient (optimal fuel use)."""
        valid_profiles = ['conservative', 'balanced', 'aggressive', 'fuel_efficient']
        
        if profile not in valid_profiles:
            return f"Invalid profile. Choose from: {', '.join(valid_profiles)}"
        
        logger.info(f"📊 Setting landing profile to {profile}")
        await self._send_command(
            "parameter_adjustment", "set_landing_profile", {"profile": profile}
        )
        
        descriptions = {
            'conservative': 'Conservative profile selected - slow and safe landing.',
            'balanced': 'Balanced profile selected - good speed and stability.',
            'aggressive': 'Aggressive profile selected - fast landing, expert mode!',
            'fuel_efficient': 'Fuel-efficient profile selected - optimized for minimal fuel use.',
        }
        
        return descriptions.get(profile, f"Landing profile set to {profile}.")

    async def set_landing_aggressiveness(self, level: int) -> str:
        """Adjust landing speed/aggressiveness. Use when user says: 'land faster', 'go slower', 'be more aggressive', 'take it easy', 'speed up the landing'. 0% = very slow, 50% = normal, 100% = maximum speed. Affects descent rate within selected profile."""
        level = max(0, min(100, level))
        logger.info(f"⚡ Setting landing aggressiveness to {level}%")
        await self._send_command(
            "parameter_adjustment", "set_landing_aggressiveness", {"level": level}
        )
        
        if level < 30:
            return f"Landing aggressiveness set to {level}% - very gentle approach."
        elif level > 70:
            return f"Landing aggressiveness set to {level}% - fast descent mode!"
        else:
            return f"Landing aggressiveness set to {level}% - moderate speed."

    # ========== Multi-Engine Control ==========

    async def set_engine_thrust(self, engine_id: int, thrust: int) -> str:
        """Set individual engine thrust (manual mode). Use when user says: 'set left engine to X', 'increase right engine', 'throttle center engine'. Engines: 0=left, 1=center, 2=right. Useful for asymmetric thrust control."""
        if engine_id < 0 or engine_id > 2:
            return "Invalid engine ID. Valid range: 0 (left), 1 (center), 2 (right)"
        
        thrust = max(0, min(3000, thrust))
        logger.info(f"🔧 Setting engine {engine_id} thrust to {thrust}N")
        await self._send_command(
            "parameter_adjustment", "set_engine_thrust", 
            {"engine_id": engine_id, "thrust": thrust}
        )
        
        engine_names = ['left', 'center', 'right']
        return f"{engine_names[engine_id].capitalize()} engine thrust set to {thrust}N."

    async def disable_engine(self, engine_id: int) -> str:
        """Disable an engine to simulate engine failure. Use when user says: 'disable left engine', 'simulate engine failure', 'turn off center engine'. Creates realistic failure scenario requiring differential thrust control."""
        if engine_id < 0 or engine_id > 2:
            return "Invalid engine ID. Valid range: 0-2"
        
        logger.info(f"⚠️ Disabling engine {engine_id}")
        await self._send_command(
            "parameter_adjustment", "disable_engine", {"engine_id": engine_id}
        )
        
        engine_names = ['Left', 'Center', 'Right']
        return f"{engine_names[engine_id]} engine disabled - simulating engine failure! The rocket will compensate with differential thrust."

    async def enable_engine(self, engine_id: int) -> str:
        """Re-enable a disabled engine. Use when user says: 'enable left engine', 'restore engine', 'turn on center engine'. Restores engine to operational status."""
        if engine_id < 0 or engine_id > 2:
            return "Invalid engine ID. Valid range: 0-2"
        
        logger.info(f"✅ Enabling engine {engine_id}")
        await self._send_command(
            "parameter_adjustment", "enable_engine", {"engine_id": engine_id}
        )
        
        engine_names = ['Left', 'Center', 'Right']
        return f"{engine_names[engine_id]} engine re-enabled."

    # ========== Telemetry ==========

    async def get_telemetry(self) -> dict:
        """Retrieve current rocket telemetry data and status. Use this ONLY when the user explicitly asks for information: 'what is the altitude?', 'how high are we?', 'get telemetry', 'what's the status?', 'check the rocket', 'how fast are we going?'. Returns altitude, speed, tilt, thrust, phase, and fuel level. DO NOT use this for commands or actions."""
        logger.info("📊 Fetching telemetry")
        
        telemetry = await self._api_query(
            "rocket:getLatestTelemetry",
            {"sessionId": self.session_id}
        )
        
        if not telemetry:
            return {
                "status": "no_data",
                "message": "No telemetry data available yet."
            }
        
        # Format for Gemini consumption
        engines_active = len([e for e in telemetry.get("engines", []) if e.get("isEnabled")]) if telemetry.get("engines") else 3
        control_mode = telemetry.get("controlMode", "automatic")
        
        return {
            "altitude_meters": f"{telemetry['altitude']:.1f}",
            "vertical_speed_mps": f"{telemetry['verticalSpeed']:.1f}",
            "horizontal_speed_mps": f"{telemetry.get('horizontalSpeed', 0):.1f}",
            "horizontal_position_meters": f"{telemetry.get('horizontalPosition', 0):.1f}",
            "flight_phase": telemetry["phase"],
            "fuel_percent": f"{telemetry['fuelPercentage']:.0f}",
            "tilt_angle_degrees": f"{telemetry['tiltAngle']:.1f}",
            "thrust_newtons": f"{telemetry['thrust']:.0f}",
            "control_mode": control_mode,
            "engines_active": f"{engines_active}/3",
            "summary": f"Altitude {telemetry['altitude']:.1f}m, speed {abs(telemetry['verticalSpeed']):.1f}m/s, phase {telemetry['phase']}, fuel {telemetry['fuelPercentage']:.0f}%, {control_mode} mode, engines: {engines_active}/3 active"
        }

    async def get_engine_status(self) -> dict:
        """Get detailed status of all three engines. Use when user asks: 'how are the engines?', 'engine status', 'which engines are working?'. Returns per-engine thrust and enabled state."""
        logger.info("🔧 Fetching engine status")
        
        telemetry = await self._api_query(
            "rocket:getLatestTelemetry",
            {"sessionId": self.session_id}
        )
        
        if not telemetry:
            return {"status": "no_data", "message": "No telemetry data available."}
        
        # Handle legacy format without per-engine data
        if not telemetry.get("engines") or len(telemetry.get("engines", [])) == 0:
            return {
                "status": "legacy_data",
                "total_thrust": f"{telemetry['thrust']:.0f}N",
                "control_mode": telemetry.get("controlMode", "automatic"),
                "message": "Engine data not available from this session. Restart iOS app to get per-engine telemetry."
            }
        
        engine_names = ['left', 'center', 'right']
        engines_active = len([e for e in telemetry["engines"] if e["isEnabled"]])
        
        return {
            "engines": [
                {
                    "id": e["id"],
                    "name": engine_names[idx],
                    "current_thrust": f"{e['currentThrust']:.0f}N",
                    "target_thrust": f"{e['targetThrust']:.0f}N",
                    "enabled": e["isEnabled"],
                    "thrust_percent": f"{e['thrustPercent']:.1f}%"
                }
                for idx, e in enumerate(telemetry["engines"])
            ],
            "total_thrust": f"{telemetry['thrust']:.0f}N",
            "control_mode": telemetry.get("controlMode", "automatic"),
            "engines_active": f"{engines_active}/3",
            "summary": f"Engines: L={telemetry['engines'][0]['currentThrust']:.0f}N ({'ON' if telemetry['engines'][0]['isEnabled'] else 'OFF'}), C={telemetry['engines'][1]['currentThrust']:.0f}N ({'ON' if telemetry['engines'][1]['isEnabled'] else 'OFF'}), R={telemetry['engines'][2]['currentThrust']:.0f}N ({'ON' if telemetry['engines'][2]['isEnabled'] else 'OFF'}). Mode: {telemetry.get('controlMode', 'automatic')}"
        }


async def main(room_url: str, token: str, session_id: str = None):
    """Main bot function"""
    
    # Use provided session ID or hardcoded demo session
    if not session_id:
        session_id = "rocket_1760226871686_doxdicucp"
        logger.warning(f"⚠️  No session ID provided, using hardcoded demo: {session_id}")
    
    logger.info(f"🔗 Using session: {session_id}")
    
    # Initialize rocket functions with Convex backend
    rocket = RocketControlFunctions(CONVEX_URL, session_id)
    
    # Set up Daily transport with VAD
    transport = DailyTransport(
        room_url,
        token,
        "Rocket Control AI",
        DailyParams(
            audio_in_enabled=True,
            audio_out_enabled=True,
            video_out_enabled=False,  # No video needed for voice control
            vad_analyzer=SileroVADAnalyzer(params=VADParams(stop_secs=0.5)),
            vad_enabled=True,
        ),
    )
    
    # Create async wrapper functions for Gemini
    # PipeCat uses Python function docstrings as tool descriptions
    
    async def start_landing_sequence():
        """Start the autonomous rocket landing sequence. Use this when the user says: 'start landing', 'begin landing', 'start the sequence', 'initiate landing'. The rocket will automatically descend and attempt to land on the pad."""
        return await rocket.start_landing_sequence()
    
    async def abort_mission():
        """EMERGENCY ABORT - Immediately shut down all engines and stop the landing sequence. Use this when the user says: 'abort', 'abort mission', 'emergency stop', 'stop the rocket', 'kill the engines', 'emergency abort'. This is for emergency situations only."""
        return await rocket.abort_mission()
    
    async def reset_simulation():
        """Reset the entire simulation to initial state. Use this when the user says: 'reset', 'reset simulation', 'start over', 'reset to beginning'. The rocket will return to 15m altitude and all parameters will be reset to defaults."""
        return await rocket.reset_simulation()
    
    async def set_stability_assist(level: int):
        """Adjust the stability assist level. Use when user says: 'set stability to X%', 'make it easier/harder', 'increase/decrease stability'. 0% = expert mode (realistic physics), 100% = easy mode (maximum stabilization). Recommended: 50-75% for demos."""
        return await rocket.set_stability_assist(level)
    
    async def set_hover_height(height: float):
        """Set the target hover height for landing approach. Use when user says: 'set hover height to X meters', 'hover at X meters', 'change hover height'. Lower values result in faster landing. Typical range: 3-5 meters."""
        return await rocket.set_hover_height(height)
    
    async def set_max_thrust(thrust: int):
        """Set maximum engine thrust. Use when user says: 'set thrust to X', 'increase/decrease power', 'max thrust X'. Higher values give more power but harder control. Default: 9000N."""
        return await rocket.set_max_thrust(thrust)
    
    async def toggle_wind_effects(enabled: bool):
        """Enable or disable wind effects in the simulation. Use when user says: 'enable/disable wind', 'turn on/off wind', 'add wind', 'remove wind'. Wind makes landing more challenging."""
        return await rocket.toggle_wind_effects(enabled)
    
    async def switch_to_manual_control():
        """Switch rocket to manual control mode. Use when user says: 'switch to manual', 'manual control', 'I want to control it manually'. User/AI can directly control thrust in this mode."""
        return await rocket.switch_to_manual_control()
    
    async def switch_to_auto_control():
        """Switch rocket to automatic control mode. Use when user says: 'switch to auto', 'automatic control', 'let it land automatically'. Rocket uses autonomous guidance system in this mode."""
        return await rocket.switch_to_auto_control()
    
    async def get_telemetry():
        """Retrieve current rocket telemetry data and status. Use this ONLY when the user explicitly asks for information: 'what is the altitude?', 'how high are we?', 'get telemetry', 'what's the status?', 'check the rocket', 'how fast are we going?'. Returns altitude, speed, tilt, thrust, phase, and fuel level. DO NOT use this for commands or actions."""
        return await rocket.get_telemetry()
    
    async def set_landing_profile_func(profile: str):
        """Select a pre-computed landing trajectory profile. Use when user says: 'use conservative landing', 'switch to aggressive mode', 'land fuel efficiently'. Profiles: conservative (slow/safe), balanced (default), aggressive (fast), fuel_efficient (optimal fuel use)."""
        return await rocket.set_landing_profile(profile)
    
    async def set_landing_aggressiveness(level: int):
        """Adjust landing speed/aggressiveness. Use when user says: 'land faster', 'go slower', 'be more aggressive', 'take it easy', 'speed up the landing'. 0% = very slow, 50% = normal, 100% = maximum speed. Affects descent rate within selected profile."""
        return await rocket.set_landing_aggressiveness(level)
    
    async def set_engine_thrust(engine_id: int, thrust: int):
        """Set individual engine thrust (manual mode). Use when user says: 'set left engine to X', 'increase right engine', 'throttle center engine'. Engines: 0=left, 1=center, 2=right. Useful for asymmetric thrust control."""
        return await rocket.set_engine_thrust(engine_id, thrust)
    
    async def disable_engine(engine_id: int):
        """Disable an engine to simulate engine failure. Use when user says: 'disable left engine', 'simulate engine failure', 'turn off center engine'. Creates realistic failure scenario requiring differential thrust control."""
        return await rocket.disable_engine(engine_id)
    
    async def enable_engine(engine_id: int):
        """Re-enable a disabled engine. Use when user says: 'enable left engine', 'restore engine', 'turn on center engine'. Restores engine to operational status."""
        return await rocket.enable_engine(engine_id)
    
    async def get_engine_status():
        """Get detailed status of all three engines. Use when user asks: 'how are the engines?', 'engine status', 'which engines are working?'. Returns per-engine thrust and enabled state."""
        return await rocket.get_engine_status()
    
    # All tools for Gemini - PipeCat auto-generates tool schemas from docstrings
    tools = [
        start_landing_sequence,
        abort_mission,
        reset_simulation,
        set_stability_assist,
        set_hover_height,
        set_max_thrust,
        toggle_wind_effects,
        switch_to_manual_control,
        switch_to_auto_control,
        get_telemetry,
        set_landing_profile_func,
        set_landing_aggressiveness,
        set_engine_thrust,
        disable_engine,
        enable_engine,
        get_engine_status,
    ]
    
    # Initialize Gemini Live service with function calling
    llm = GeminiLiveLLMService(
        api_key=os.getenv("GEMINI_API_KEY"),
        voice_id="Puck",  # Choose voice: Puck, Charon, Kore, Fenrir, Aoede
        tools=tools,
    )
    
    # System instructions for Rocket Control AI
    system_instructions = """You are Rocket Control AI, an expert SpaceX-style rocket landing assistant.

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
You: Call start_landing_sequence → "Roger that! Starting the landing sequence now. The rocket will descend automatically."

User: "Abort!"
You: Call abort_mission → "Mission aborted! Engines shut down immediately."

User: "Reset the simulation"
You: Call reset_simulation → "Simulation reset. Rocket returned to 15 meters altitude."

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
You: Call get_engine_status() → Provide detailed engine status from the returned data.

User: "Set right engine to 2500 newtons"
You: Call set_engine_thrust(2, 2500) → "Right engine thrust set to 2500N."
"""
    
    messages = [{"role": "user", "content": system_instructions}]
    
    context = OpenAILLMContext(messages)
    context_aggregator = llm.create_context_aggregator(context)
    
    # RTVI processor for client events
    rtvi = RTVIProcessor()
    
    # Build pipeline
    pipeline = Pipeline([
        transport.input(),
        rtvi,
        context_aggregator.user(),
        llm,
        transport.output(),
        context_aggregator.assistant(),
    ])
    
    task = PipelineTask(
        pipeline,
        params=PipelineParams(
            allow_interruptions=True,
            enable_metrics=True,
            enable_usage_metrics=True,
        ),
        observers=[RTVIObserver(rtvi)],
    )
    
    @transport.event_handler("on_first_participant_joined")
    async def on_first_participant_joined(transport, participant):
        logger.info(f"🎉 First participant joined: {participant['id']}")
        logger.info(f"🚀 Rocket Control AI ready! Session: {session_id}")
        await task.queue_frames([context_aggregator.user().get_context_frame()])
    
    @transport.event_handler("on_participant_left")
    async def on_participant_left(transport, participant, reason):
        logger.info(f"👋 Participant left: {participant['id']}")
    
    @transport.event_handler("on_call_state_updated")
    async def on_call_state_updated(transport, state):
        logger.info(f"📞 Call state: {state}")
        if state == "left":
            await task.cancel()
    
    runner = PipelineRunner()
    await runner.run(task)
    
    logger.info("🧹 Bot cleanup complete")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Rocket Control Bot")
    parser.add_argument("-u", "--url", type=str, required=True, help="Daily room URL")
    parser.add_argument("-t", "--token", type=str, required=True, help="Daily token")
    parser.add_argument("-s", "--session", type=str, help="Rocket session ID")
    
    args = parser.parse_args()
    
    asyncio.run(main(args.url, args.token, args.session))

