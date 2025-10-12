#!/usr/bin/env python
"""
Rocket Control Bot - Gemini Live Integration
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
from pipecat.frames.frames import TTSStoppedFrame
from pipecat.pipeline.pipeline import Pipeline
from pipecat.pipeline.runner import PipelineRunner
from pipecat.pipeline.task import PipelineParams, PipelineTask
from pipecat.processors.aggregators.openai_llm_context import OpenAILLMContext
from pipecat.processors.frame_processor import FrameDirection
from pipecat.services.google.gemini_live import GeminiLiveLLMService
from pipecat.transports.daily.transport import DailyTransport, DailyParams
from pipecat.audio.vad.vad_analyzer import VADParams

# Import RTVI (using what's available in 0.0.90)
try:
    from pipecat.processors.frameworks.rtvi import (
        RTVIProcessor,
    )
    RTVI_AVAILABLE = True
except ImportError:
    RTVI_AVAILABLE = False
    print("⚠️ RTVI not available, running without RTVI support")

load_dotenv(override=True)

logger.remove(0)
logger.add(sys.stderr, level="DEBUG")

# Convex API configuration
CONVEX_URL = os.getenv("CONVEX_URL", "https://impressive-greyhound-224.convex.cloud")
session_id = None


class RocketControlFunctions:
    """Rocket control function implementations"""

    def __init__(self, convex_url: str, session_id: str):
        self.convex_url = convex_url
        self.session_id = session_id

    async def _api_call(self, path: str, args: dict) -> Any:
        """Make API call to Convex backend"""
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
                logger.error(f"API call failed: {e}")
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

    async def start_landing_sequence(self) -> str:
        """Start the autonomous rocket landing sequence"""
        logger.info("🚀 Starting landing sequence")
        await self._send_command("preset", "start_landing")
        return "Landing sequence initiated. The rocket is now descending automatically."

    async def abort_mission(self) -> str:
        """Emergency abort the current mission"""
        logger.info("🚨 Emergency abort triggered")
        await self._send_command("preset", "abort_mission")
        return "Mission aborted! Engines shut down immediately."

    async def reset_simulation(self) -> str:
        """Reset the simulation to initial state"""
        logger.info("🔄 Resetting simulation")
        await self._send_command("preset", "reset_simulation")
        return "Simulation reset. Rocket returned to 15 meters altitude."

    async def set_stability_assist(self, level: int) -> str:
        """Set stability assist level (0-100%)"""
        level = max(0, min(100, level))  # Clamp to valid range
        logger.info(f"🛡️ Setting stability assist to {level}%")
        await self._send_command(
            "parameter_adjustment", "set_stability_assist", {"level": level}
        )
        return f"Stability assist set to {level}%. {'Easy mode activated!' if level > 80 else 'Expert mode - be careful!' if level < 20 else 'Balanced mode.'}"

    async def set_hover_height(self, height: float) -> str:
        """Set target hover height in meters (2-8m)"""
        height = max(2.0, min(8.0, height))  # Clamp to valid range
        logger.info(f"📏 Setting hover height to {height}m")
        await self._send_command(
            "parameter_adjustment", "set_hover_height", {"height": height}
        )
        return f"Hover height set to {height} meters."

    async def set_max_thrust(self, thrust: int) -> str:
        """Set maximum engine thrust (5000-12000N)"""
        thrust = max(5000, min(12000, thrust))  # Clamp to valid range
        logger.info(f"🔥 Setting max thrust to {thrust}N")
        await self._send_command(
            "parameter_adjustment", "set_max_thrust", {"thrust": thrust}
        )
        return f"Maximum thrust set to {thrust} Newtons."

    async def toggle_wind_effects(self, enabled: bool) -> str:
        """Enable or disable wind effects"""
        logger.info(f"💨 Wind effects {'enabled' if enabled else 'disabled'}")
        await self._send_command(
            "parameter_adjustment", "toggle_wind", {"enabled": enabled}
        )
        return f"Wind effects {'enabled' if enabled else 'disabled'}. {'Landing will be more challenging!' if enabled else 'Smooth conditions.'}"

    async def switch_to_manual_control(self) -> str:
        """Switch rocket to manual control mode"""
        logger.info("🔧 Switching to manual control")
        await self._send_command("preset", "switch_to_manual")
        return "Switched to manual control mode. You can now directly control thrust."

    async def switch_to_auto_control(self) -> str:
        """Switch rocket to automatic control mode"""
        logger.info("🤖 Switching to auto control")
        await self._send_command("preset", "switch_to_auto")
        return "Switched to automatic control mode. Autonomous guidance system active."

    async def get_telemetry(self) -> str:
        """Get current rocket telemetry data"""
        async with aiohttp.ClientSession() as session:
            try:
                async with session.post(
                    f"{self.convex_url}/api/query",
                    json={
                        "path": "rocket:getLatestTelemetry",
                        "args": {"sessionId": self.session_id},
                    },
                    headers={"Content-Type": "application/json"},
                ) as response:
                    data = await response.json()
                    if data.get("status") == "error":
                        return "Unable to retrieve telemetry data."

                    telemetry = data.get("value")
                    if not telemetry:
                        return "No telemetry data available yet."

                    # Format telemetry for speech
                    altitude = telemetry.get("altitude", 0)
                    speed = telemetry.get("verticalSpeed", 0)
                    phase = telemetry.get("phase", "unknown")
                    fuel = telemetry.get("fuelPercentage", 0)
                    tilt = telemetry.get("tiltAngle", 0)

                    return (
                        f"Current status: Altitude {altitude:.1f} meters, "
                        f"descending at {abs(speed):.1f} meters per second. "
                        f"Flight phase: {phase}. "
                        f"Fuel remaining: {fuel:.0f} percent. "
                        f"Tilt angle: {tilt:.1f} degrees."
                    )
            except Exception as e:
                logger.error(f"Failed to get telemetry: {e}")
                return "Unable to retrieve telemetry data at this time."


# Define function schemas for Gemini
def get_rocket_function_declarations(rocket_functions: RocketControlFunctions):
    """Return function declarations for Gemini"""
    return [
        {
            "name": "start_landing_sequence",
            "description": "Start the autonomous rocket landing sequence. The rocket will automatically descend and attempt to land on the pad.",
            "parameters": {"type": "object", "properties": {}, "required": []},
        },
        {
            "name": "abort_mission",
            "description": "Emergency abort the current mission. Immediately shuts down engines and stops the landing sequence.",
            "parameters": {"type": "object", "properties": {}, "required": []},
        },
        {
            "name": "reset_simulation",
            "description": "Reset the simulation to initial state. Rocket returns to 15m altitude, all parameters reset.",
            "parameters": {"type": "object", "properties": {}, "required": []},
        },
        {
            "name": "set_stability_assist",
            "description": "Adjust the stability assist level. 0% = expert mode (realistic physics), 100% = easy mode (maximum stabilization). Recommended: 50-75% for demos.",
            "parameters": {
                "type": "object",
                "properties": {
                    "level": {
                        "type": "integer",
                        "description": "Stability assist percentage (0-100)",
                    }
                },
                "required": ["level"],
            },
        },
        {
            "name": "set_hover_height",
            "description": "Set the target hover height for landing approach. Lower values result in faster landing. Typical range: 3-5 meters.",
            "parameters": {
                "type": "object",
                "properties": {
                    "height": {
                        "type": "number",
                        "description": "Target hover height in meters (2-8)",
                    }
                },
                "required": ["height"],
            },
        },
        {
            "name": "set_max_thrust",
            "description": "Set maximum engine thrust. Higher values give more power but harder control. Default: 9000N.",
            "parameters": {
                "type": "object",
                "properties": {
                    "thrust": {
                        "type": "integer",
                        "description": "Maximum thrust in Newtons (5000-12000)",
                    }
                },
                "required": ["thrust"],
            },
        },
        {
            "name": "toggle_wind_effects",
            "description": "Enable or disable wind effects in the simulation. Wind makes landing more challenging.",
            "parameters": {
                "type": "object",
                "properties": {
                    "enabled": {
                        "type": "boolean",
                        "description": "True to enable wind, false to disable",
                    }
                },
                "required": ["enabled"],
            },
        },
        {
            "name": "switch_to_manual_control",
            "description": "Switch rocket to manual control mode. User/AI can directly control thrust.",
            "parameters": {"type": "object", "properties": {}, "required": []},
        },
        {
            "name": "switch_to_auto_control",
            "description": "Switch rocket to automatic control mode. Rocket uses autonomous guidance system.",
            "parameters": {"type": "object", "properties": {}, "required": []},
        },
        {
            "name": "get_telemetry",
            "description": "Get current rocket telemetry data including altitude, speed, tilt, thrust, phase, and fuel level.",
            "parameters": {"type": "object", "properties": {}, "required": []},
        },
    ]


async def main(room_url: str, token: str):
    """Main bot function"""
    global session_id

    # HARDCODED SESSION - Connect to existing iPad session
    session_id = "rocket_1760226871686_doxdicucp"
    
    print(f"\n{'='*80}")
    print(f"🔗 HARDCODED SESSION: {session_id}")
    print(f"{'='*80}")
    print("✅ Connected to iPad session!")
    print("   Voice commands will control the iPad rocket")
    print(f"{'='*80}\n")
    
    logger.info(f"🔗 Using hardcoded session: {session_id}")

    # Initialize rocket functions
    rocket_functions = RocketControlFunctions(CONVEX_URL, session_id)

    # Set up Daily transport
    transport = DailyTransport(
        room_url,
        token,
        "Rocket Control Bot",
        DailyParams(
            audio_in_enabled=True,
            audio_out_enabled=True,
            video_out_enabled=True,
            vad_analyzer=SileroVADAnalyzer(params=VADParams(stop_secs=0.5)),
            vad_enabled=True,
        ),
    )

    # Create Python functions that wrap our rocket functions
    # Pipecat can pass these directly to Gemini for automatic function calling
    
    async def start_landing_sequence():
        """Start the autonomous rocket landing sequence. The rocket will automatically descend and attempt to land on the pad."""
        logger.info("🚀 Executing: start_landing_sequence")
        return await rocket_functions.start_landing_sequence()
    
    async def abort_mission():
        """Emergency abort the current mission. Immediately shuts down engines and stops the landing sequence."""
        logger.info("🚨 Executing: abort_mission")
        return await rocket_functions.abort_mission()
    
    async def reset_simulation():
        """Reset the simulation to initial state. Rocket returns to 15m altitude, all parameters reset."""
        logger.info("🔄 Executing: reset_simulation")
        print("🔄 RESET SIMULATION CALLED!")  # Extra visible log
        result = await rocket_functions.reset_simulation()
        print(f"🔄 Reset result: {result}")
        return result
    
    async def set_stability_assist(level: int):
        """Adjust the stability assist level. 0% = expert mode (realistic physics), 100% = easy mode (maximum stabilization). Recommended: 50-75% for demos."""
        logger.info(f"🛡️ Executing: set_stability_assist(level={level})")
        return await rocket_functions.set_stability_assist(level)
    
    async def set_hover_height(height: float):
        """Set the target hover height for landing approach. Lower values result in faster landing. Typical range: 3-5 meters."""
        logger.info(f"📏 Executing: set_hover_height(height={height})")
        return await rocket_functions.set_hover_height(height)
    
    async def set_max_thrust(thrust: int):
        """Set maximum engine thrust. Higher values give more power but harder control. Default: 9000N."""
        logger.info(f"🔥 Executing: set_max_thrust(thrust={thrust})")
        return await rocket_functions.set_max_thrust(thrust)
    
    async def toggle_wind_effects(enabled: bool):
        """Enable or disable wind effects in the simulation. Wind makes landing more challenging."""
        logger.info(f"💨 Executing: toggle_wind_effects(enabled={enabled})")
        return await rocket_functions.toggle_wind_effects(enabled)
    
    async def switch_to_manual_control():
        """Switch rocket to manual control mode. User/AI can directly control thrust."""
        logger.info("🔧 Executing: switch_to_manual_control")
        return await rocket_functions.switch_to_manual_control()
    
    async def switch_to_auto_control():
        """Switch rocket to automatic control mode. Rocket uses autonomous guidance system."""
        logger.info("🤖 Executing: switch_to_auto_control")
        return await rocket_functions.switch_to_auto_control()
    
    async def get_telemetry():
        """Get current rocket telemetry data including altitude, speed, tilt, thrust, phase, and fuel level."""
        logger.info("📊 Executing: get_telemetry")
        return await rocket_functions.get_telemetry()
    
    # Pass Python functions directly - Pipecat handles the rest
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
    ]
    
    # Initialize Gemini with function calling
    llm = GeminiLiveLLMService(
        api_key=os.getenv("GEMINI_API_KEY"),
        voice_id="Puck",
        tools=tools,
    )

    # Bot personality and instructions
    messages = [
        {
            "role": "user",
            "content": """You are Rocket Control AI, an expert SpaceX-style rocket landing assistant.

Your job is to help users control a rocket landing simulation using voice commands.

Available controls:
- Start/abort landing sequences
- Adjust stability assist (0-100%, where 100% is easiest)
- Set hover height (2-8 meters)
- Adjust max thrust (5000-12000 Newtons)
- Toggle wind effects
- Switch between manual and automatic control
- Get telemetry data

When users ask questions, check telemetry first to give accurate status updates.
Be enthusiastic about space and rockets! Use appropriate emojis in your responses.
Keep responses brief and conversational - this is voice-based interaction.
Always confirm actions and explain what they mean in simple terms.

Examples:
User: "Start landing"
You: "🚀 Roger that! Starting the landing sequence now. The rocket will descend automatically."

User: "How high are we?"
You: *checks telemetry* "We're currently at 12.5 meters altitude, descending at 1.2 meters per second."

User: "Make it easier"
You: "Setting stability assist to 100%! Easy mode activated - the rocket will be much more stable now."
""",
        }
    ]

    context = OpenAILLMContext(messages)
    context_aggregator = llm.create_context_aggregator(context)

    # Create a custom processor to handle function calls AND text responses
    from pipecat.processors.frame_processor import FrameProcessor
    from pipecat.frames.frames import Frame, FunctionCallInProgressFrame, FunctionCallResultFrame, TextFrame
    import re
    
    class FunctionCallHandler(FrameProcessor):
        """Handles function call frames from Gemini AND parses text for commands"""
        
        def __init__(self):
            super().__init__()
            self._last_text = ""
            self._frame_count = 0
        
        async def process_frame(self, frame: Frame, direction):
            await super().process_frame(frame, direction)
            
            # DEBUG: Log ALL frames for first 50
            self._frame_count += 1
            if self._frame_count <= 50:
                print(f"🔍 Frame #{self._frame_count}: {type(frame).__name__} - Direction: {direction}")
            
            # Check if this is a function call frame
            if isinstance(frame, FunctionCallInProgressFrame):
                print(f"\n🔔 FUNCTION CALL DETECTED: {frame.function_name}")
                print(f"   Arguments: {frame.arguments}")
                logger.info(f"📞 Function call in progress: {frame.function_name}")
                
            elif isinstance(frame, FunctionCallResultFrame):
                print(f"\n✅ FUNCTION RESULT: {frame.function_name}")
                print(f"   Result: {frame.result}")
                logger.info(f"✅ Function result: {frame.function_name} -> {frame.result}")
            
            # WORKAROUND: Parse bot text for command intents
            elif isinstance(frame, TextFrame):
                text = frame.text.lower()
                self._last_text += " " + text
                
                # Execute command when we detect intent
                if "reset" in text and "simulation" in text:
                    print("\n🎯 Detected RESET intent in text - executing!")
                    result = await reset_simulation()
                    print(f"   Result: {result}")
                
                elif "start" in text and "landing" in text:
                    print("\n🎯 Detected START LANDING intent - executing!")
                    result = await start_landing_sequence()
                    print(f"   Result: {result}")
                
                elif "abort" in text:
                    print("\n🎯 Detected ABORT intent - executing!")
                    result = await abort_mission()
                    print(f"   Result: {result}")
                
                elif "stability" in text:
                    # Try to extract number
                    match = re.search(r'(\d+)\s*(?:percent|%)', text)
                    if match:
                        level = int(match.group(1))
                        print(f"\n🎯 Detected STABILITY intent - setting to {level}%!")
                        result = await set_stability_assist(level)
                        print(f"   Result: {result}")
                
                elif "telemetry" in text or "status" in text or "how high" in text:
                    print("\n🎯 Detected TELEMETRY request - fetching!")
                    result = await get_telemetry()
                    print(f"   Result: {result}")
                
                # Reset accumulated text periodically
                if len(self._last_text) > 200:
                    self._last_text = ""
            
            # Always pass the frame through
            await self.push_frame(frame, direction)
    
    function_handler = FunctionCallHandler()
    
    # Build pipeline with function call handler
    pipeline = Pipeline(
        [
            transport.input(),
            context_aggregator.user(),
            llm,
            function_handler,  # Add our debug handler
            transport.output(),
            context_aggregator.assistant(),
        ]
    )

    task = PipelineTask(
        pipeline,
        params=PipelineParams(
            allow_interruptions=True,
            enable_metrics=True,
            enable_usage_metrics=True,
        ),
    )

    @transport.event_handler("on_first_participant_joined")
    async def on_first_participant_joined(transport, participant):
        logger.info(f"🎉 First participant joined: {participant['id']}")
        # Greet the user
        await task.queue_frames(
            [
                context_aggregator.user().get_context_frame(),
            ]
        )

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

    # Cleanup
    logger.info("🧹 Cleaning up...")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Rocket Control Bot")
    parser.add_argument("-u", type=str, help="Room URL")
    parser.add_argument("-t", type=str, help="Token")
    config = parser.parse_args()

    asyncio.run(main(config.u, config.t))

