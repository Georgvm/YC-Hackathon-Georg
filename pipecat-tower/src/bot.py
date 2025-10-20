#
# Copyright (c) 2024–2025, Daily
#
# SPDX-License-Identifier: BSD 2-Clause License
#

"""Gemini Bot Implementation.

This module implements a chatbot using Google's Gemini Multimodal Live model.
It includes:

- Real-time audio/video interaction
- Screen sharing analysis for location guessing
- Speech-to-speech model with visual reasoning

The bot runs as part of a pipeline that processes audio/video frames and manages
the conversation flow using Gemini's streaming capabilities.
"""

import os

from dotenv import load_dotenv
from google.genai.types import ThinkingConfig
from loguru import logger
from pipecat.audio.turn.smart_turn.local_smart_turn_v3 import LocalSmartTurnAnalyzerV3
from pipecat.audio.vad.silero import SileroVADAnalyzer
from pipecat.audio.vad.vad_analyzer import VADParams
from pipecat.frames.frames import (
    LLMRunFrame,
)
from pipecat.pipeline.pipeline import Pipeline
from pipecat.pipeline.runner import PipelineRunner
from pipecat.pipeline.task import PipelineParams, PipelineTask
from pipecat.processors.aggregators.openai_llm_context import OpenAILLMContext
from pipecat.processors.frameworks.rtvi import RTVIConfig, RTVIObserver, RTVIProcessor
from pipecat.runner.types import RunnerArguments
from pipecat.runner.utils import create_transport
from pipecat.services.google.gemini_live.llm import GeminiLiveLLMService, InputParams
from pipecat.transports.base_transport import BaseTransport
from pipecat.transports.daily.transport import DailyParams

from tools import get_all_tools, handle_tool_call, HARDCODED_SESSION_ID
from db import create_database

load_dotenv(override=True)

# System instruction matching live-api-web-console/src/lib/rocket-tools.ts
SYSTEM_INSTRUCTION = """You are Rocket Control AI, an expert SpaceX-style rocket landing assistant.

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

IMPORTANT RESPONSE BEHAVIOR:
- ALWAYS respond with a brief confirmation after executing ANY tool call
- Never execute a tool silently - always acknowledge what you did
- Keep confirmations short and enthusiastic (1-2 sentences max)
- This is voice-based interaction, so users need to hear feedback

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
You: Call set_engine_thrust(2, 2500) → "Right engine thrust set to 2500N."
"""


async def run_bot(transport: BaseTransport, runner_args: RunnerArguments):
    """Main bot execution function.

    Sets up and runs the bot pipeline including:
    - Gemini Live multimodal model integration
    - Voice activity detection
    - RTVI event handling
    - Custom rocket control tools
    """

    # Initialize database with hardcoded session ID
    db = create_database()
    session_id = HARDCODED_SESSION_ID

    logger.info(f"Using rocket session: {session_id}")

    # Get custom tools for rocket control
    tools = get_all_tools()

    # Initialize the Gemini Multimodal Live model
    llm = GeminiLiveLLMService(
        api_key=os.getenv("GOOGLE_API_KEY"),
        model="gemini-2.5-flash-native-audio-preview-09-2025",
        voice_id="Charon",  # Aoede, Charon, Fenrir, Kore, Puck
        system_instruction=SYSTEM_INSTRUCTION,
        tools=tools,
        params=InputParams(thinking=ThinkingConfig(thinking_budget=0)),
    )

    # Register tool handler for all tools
    async def tool_handler(params):
        """Wrapper to handle all tool calls."""
        function_name = params.function_name if hasattr(params, 'function_name') else params.get('function_name')
        return await handle_tool_call(function_name, params, db)

    # Register all tool functions
    for tool in tools.standard_tools:
        llm.register_function(tool.name, tool_handler)

    messages = [
        {
            "role": "user",
            "content": "Introduce yourself as Rocket Control AI and let the user know you're ready to help them control the rocket landing simulation.",
        },
    ]

    # Set up conversation context and management
    # The context aggregator will automatically collect conversation context
    context = OpenAILLMContext(messages)
    context_aggregator = llm.create_context_aggregator(context)

    # RTVI events for Pipecat client UI
    rtvi = RTVIProcessor(config=RTVIConfig(config=[]))

    pipeline = Pipeline(
        [
            transport.input(),
            rtvi,
            context_aggregator.user(),
            llm,
            transport.output(),
            context_aggregator.assistant(),
        ]
    )

    task = PipelineTask(
        pipeline,
        params=PipelineParams(
            enable_metrics=True,
            enable_usage_metrics=True,
        ),
        observers=[RTVIObserver(rtvi)],
    )

    @rtvi.event_handler("on_client_ready")
    async def on_client_ready(rtvi):
        await rtvi.set_bot_ready()
        # Start the conversation with initial message
        await task.queue_frames([LLMRunFrame()])

    @transport.event_handler("on_client_connected")
    async def on_client_connected(transport, participant):
        logger.info(f"Client connected")
        await transport.capture_participant_video(participant["id"], 1, "camera")
        await transport.capture_participant_video(participant["id"], 1, "screenVideo")

    @transport.event_handler("on_client_disconnected")
    async def on_client_disconnected(transport, client):
        logger.info(f"Client disconnected")
        await task.cancel()

    runner = PipelineRunner(handle_sigint=runner_args.handle_sigint)

    await runner.run(task)


async def bot(runner_args: RunnerArguments):
    """Main bot entry point for the bot starter."""

    # Krisp is available when deployed to Pipecat Cloud
    if os.environ.get("ENV") != "local":
        from pipecat.audio.filters.krisp_filter import KrispFilter

        krisp_filter = KrispFilter()
    else:
        krisp_filter = None

    transport_params = {
        "daily": lambda: DailyParams(
            audio_in_enabled=True,
            audio_in_filter=krisp_filter,
            audio_out_enabled=True,
            video_in_enabled=True,
            vad_analyzer=SileroVADAnalyzer(params=VADParams(stop_secs=0.2)),
            turn_analyzer=LocalSmartTurnAnalyzerV3(),
        )
    }

    transport = await create_transport(runner_args, transport_params)

    await run_bot(transport, runner_args)


if __name__ == "__main__":
    from pipecat.runner.run import main

    main()
