import os
import json
import asyncio
from dataclasses import dataclass
from typing import Callable, Dict, Any

from dotenv import load_dotenv

load_dotenv()

# --- Config ---
@dataclass
class CrewConfig:
    name: str
    replica_id: str
    port: int

CREW: Dict[str, CrewConfig] = {
    "nav": CrewConfig("Nav", os.getenv("TAVUS_REPLICA_ID_NAV", ""), int(os.getenv("RTVI_PORT_NAV", "8081"))),
    "eng": CrewConfig("Eng", os.getenv("TAVUS_REPLICA_ID_ENG", ""), int(os.getenv("RTVI_PORT_ENG", "8082"))),
    "ops": CrewConfig("Ops", os.getenv("TAVUS_REPLICA_ID_OPS", ""), int(os.getenv("RTVI_PORT_OPS", "8083"))),
}

SWIFT_WS_HOST = os.getenv("SWIFT_WS_HOST", "127.0.0.1")
SWIFT_WS_PORT = int(os.getenv("SWIFT_WS_PORT", "8765"))

# --- Minimal forwarder for engine tool ---
import websockets

async def forward_engine_command(engine_id: int, on: bool, source: str):
    uri = f"ws://{SWIFT_WS_HOST}:{SWIFT_WS_PORT}"
    payload = {
        "type": "engineCommand",
        "engineId": int(engine_id),
        "on": bool(on),
        "source": source,
    }
    try:
        async with websockets.connect(uri) as ws:
            await ws.send(json.dumps(payload))
    except Exception as e:
        print(f"[forward] failed to send to Swift WS: {e}")

# --- Tool definition (LLM-facing) ---

def set_engine_state(args: Dict[str, Any], source: str) -> Dict[str, Any]:
    try:
        engine_id = int(args.get("engineId"))
        on = bool(args.get("on"))
        if engine_id not in (0, 1, 2):
            return {"ok": False, "error": "invalid engineId"}
    except Exception:
        return {"ok": False, "error": "bad args"}

    asyncio.create_task(forward_engine_command(engine_id, on, source))
    return {"ok": True}

# --- Placeholder to show where Pipecat + Tavus would init ---
# For hackathon speed, you can run the official quickstart and call this tool
# from the LLM/function-calling layer. Here we just expose a tiny HTTP shim
# for manual testing.

from fastapi import FastAPI
from pydantic import BaseModel
import uvicorn

app = FastAPI()

class EngineReq(BaseModel):
    engineId: int
    on: bool
    source: str = "manual"

@app.get("/health")
async def health():
    return {"status": "ok"}

@app.post("/api/engine")
async def engine(req: EngineReq):
    await forward_engine_command(req.engineId, req.on, req.source)
    return {"ok": True}

if __name__ == "__main__":
    # This runs the shim API; your real run would start Pipecat RTVI servers on 8081-8083
    uvicorn.run(app, host="127.0.0.1", port=9000)
