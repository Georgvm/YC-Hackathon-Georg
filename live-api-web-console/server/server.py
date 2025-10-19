#!/usr/bin/env python
"""
FastAPI Server for Rocket Control Bot
Creates Daily rooms and manages bot instances
"""

import argparse
import os
import subprocess
from contextlib import asynccontextmanager

import aiohttp
from dotenv import load_dotenv
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from pipecat.transports.daily.utils import DailyRESTHelper, DailyRoomParams

load_dotenv(override=True)

# Global state
bot_procs = {}
daily_helpers = {}
aiohttp_session = None


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Lifecycle manager for FastAPI app"""
    global aiohttp_session
    
    # Startup - create aiohttp session
    aiohttp_session = aiohttp.ClientSession()
    
    daily_helpers["rest"] = DailyRESTHelper(
        daily_api_key=os.getenv("DAILY_API_KEY", ""),
        daily_api_url=os.getenv("DAILY_API_URL", "https://api.daily.co/v1"),
        aiohttp_session=aiohttp_session,
    )
    
    yield
    
    # Shutdown - cleanup
    for proc, _ in bot_procs.values():
        proc.terminate()
        proc.wait()
    
    await aiohttp_session.close()


app = FastAPI(lifespan=lifespan)

# Add CORS middleware for React frontend
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # In production, restrict to your domain
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.post("/connect")
async def connect(request: Request):
    """
    Create a Daily room, start a bot, and return connection credentials.
    Used by Pipecat React client.
    """
    try:
        # Get session_id from query params or request body
        session_id = request.query_params.get("session_id")
        
        # Also try to parse request data if it has a body
        try:
            data = await request.json()
            if not session_id and data.get("session_id"):
                session_id = data.get("session_id")
        except:
            pass  # No JSON body is fine
        
        # Create Daily room
        room = await daily_helpers["rest"].create_room(DailyRoomParams())
        token = await daily_helpers["rest"].get_token(room.url)
        
        print(f"🚀 Created room: {room.url}")
        print(f"🔑 Token: {token[:20]}...")
        if session_id:
            print(f"🎯 Session ID: {session_id}")
        
        # Start bot process
        bot_args = [
            "python3", "-m", "bot_rocket_gemini",
            "-u", room.url,
            "-t", token,
        ]
        
        # Pass session ID to bot if provided
        if session_id:
            bot_args.extend(["-s", session_id])
        
        proc = subprocess.Popen(bot_args)
        bot_procs[proc.pid] = (proc, room.url)
        
        print(f"✅ Bot started with PID {proc.pid}")
        
        # Return format expected by Pipecat/Daily client (RTVI protocol)
        response = {
            "room_url": room.url,
            "token": token,
            "config": [
                {
                    "service": "daily",
                    "options": [
                        {"name": "room_url", "value": room.url},
                        {"name": "token", "value": token},
                    ]
                }
            ],
        }
        
        # Also include session_id for server tracking
        if session_id:
            response["session_id"] = session_id
        
        print(f"📤 Returning response: {response}")
        return response
        
    except Exception as e:
        print(f"❌ Error creating room: {e}")
        return {"error": str(e)}, 500


@app.get("/")
async def root():
    """Health check endpoint"""
    return {
        "status": "ok",
        "message": "Rocket Control PipeCat Server",
        "bots_running": len(bot_procs),
    }


if __name__ == "__main__":
    import uvicorn
    
    parser = argparse.ArgumentParser(description="Rocket Control Server")
    parser.add_argument("--host", type=str, default="0.0.0.0", help="Host address")
    parser.add_argument("--port", type=int, default=7860, help="Port number")
    parser.add_argument("--reload", action="store_true", help="Enable auto-reload")
    
    args = parser.parse_args()
    
    uvicorn.run(
        "server:app",
        host=args.host,
        port=args.port,
        reload=args.reload,
    )

