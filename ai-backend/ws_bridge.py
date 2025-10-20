import asyncio
import json
import os
from typing import Set, Optional

import websockets
from websockets.server import WebSocketServerProtocol

HOST = os.getenv("SWIFT_WS_HOST", "127.0.0.1")
PORT = int(os.getenv("SWIFT_WS_PORT", "8765"))

clients: Set[WebSocketServerProtocol] = set()

async def handler(websocket: WebSocketServerProtocol):
    clients.add(websocket)
    try:
        async for message in websocket:
            # Broadcast engineCommand messages to all peers
            try:
                data = json.loads(message)
            except Exception:
                continue
            if data.get("type") == "engineCommand":
                await asyncio.gather(*[c.send(message) for c in list(clients) if c is not websocket], return_exceptions=True)
    finally:
        clients.discard(websocket)

async def broadcast_engine_command(engine_id: int, on: bool, source: Optional[str] = None):
    if not clients:
        return
    payload = {
        "type": "engineCommand",
        "engineId": int(engine_id),
        "on": bool(on),
        "source": source or "unknown",
        "ts": int(asyncio.get_event_loop().time()),
    }
    data = json.dumps(payload)
    await asyncio.gather(*[c.send(data) for c in list(clients)], return_exceptions=True)

async def main():
    print(f"[WS-BRIDGE] listening on ws://{HOST}:{PORT}")
    async with websockets.serve(handler, HOST, PORT):
        await asyncio.Future()  # run forever

if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
