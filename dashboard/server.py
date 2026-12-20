#!/usr/bin/env python3
"""
Newsoyes Hub v3.0 | Local WebSocket Companion Dashboard Server
Team: Newsoyes
Zero external dependencies (pure Python 3 standard library asyncio HTTP + RFC 6455 WebSocket).

Run:
    python dashboard/server.py
Open in browser or phone (same Wi-Fi):
    http://localhost:8765
"""

import asyncio
import base64
from collections import deque
from datetime import datetime
import hashlib
import json
from pathlib import Path
import socket
import struct

HOST = "0.0.0.0"
PORT = 8765
WS_MAGIC = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
HTML_PATH = Path(__file__).resolve().parent / "index.html"
ROOT_DIR = Path(__file__).resolve().parent.parent
BUNDLE_PATH = ROOT_DIR / "dist" / "NewsoyesHub.luau"
MANIFEST_PATH = ROOT_DIR / "manifest.json"


class HubState:
    def __init__(self) -> None:
        self.roblox_clients: set["WSClient"] = set()
        self.web_clients: set["WSClient"] = set()
        self.latest_telemetry: dict | None = None
        self.history: deque[dict] = deque(maxlen=120)
        self.events: deque[dict] = deque(maxlen=60)
        self.last_roblox_seen: float = 0.0

    def add_event(self, kind: str, detail: str) -> dict:
        ev = {
            "kind": kind,
            "detail": detail,
            "time": datetime.now().strftime("%H:%M:%S"),
        }
        self.events.appendleft(ev)
        return ev


STATE = HubState()


class WSClient:
    def __init__(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        self.reader = reader
        self.writer = writer
        self.role = "unknown"  # "roblox" or "web"
        self.closed = False

    async def send_text(self, text: str) -> None:
        if self.closed:
            return
        data = text.encode("utf-8")
        frame = encode_ws_frame(0x1, data)
        try:
            self.writer.write(frame)
            await self.writer.drain()
        except Exception:
            self.closed = True

    async def send_json(self, obj: dict) -> None:
        await self.send_text(json.dumps(obj, ensure_ascii=False))

    async def send_pong(self, payload: bytes) -> None:
        if self.closed:
            return
        try:
            self.writer.write(encode_ws_frame(0xA, payload))
            await self.writer.drain()
        except Exception:
            self.closed = True


def encode_ws_frame(opcode: int, payload: bytes) -> bytes:
    header = bytearray([0x80 | (opcode & 0x0F)])
    n = len(payload)
    if n < 126:
        header.append(n)
    elif n < 65536:
        header.append(126)
        header.extend(struct.pack("!H", n))
    else:
        header.append(127)
        header.extend(struct.pack("!Q", n))
    return bytes(header) + payload


async def read_ws_frame(reader: asyncio.StreamReader) -> tuple[int, bytes] | None:
    try:
        head = await reader.readexactly(2)
    except (asyncio.IncompleteReadError, ConnectionError, OSError):
        return None

    opcode = head[0] & 0x0F
    masked = (head[1] & 0x80) != 0
    length = head[1] & 0x7F

    try:
        if length == 126:
            length = struct.unpack("!H", await reader.readexactly(2))[0]
        elif length == 127:
            length = struct.unpack("!Q", await reader.readexactly(8))[0]
        mask_key = await reader.readexactly(4) if masked else b""
        payload = bytearray(await reader.readexactly(length))
    except (asyncio.IncompleteReadError, ConnectionError, OSError):
        return None

    if masked:
        for i in range(length):
            payload[i] ^= mask_key[i & 3]
    return opcode, bytes(payload)


async def broadcast_web(obj: dict) -> None:
    if not STATE.web_clients:
        return
    raw = json.dumps(obj, ensure_ascii=False)
    dead: list[WSClient] = []
    for client in list(STATE.web_clients):
        await client.send_text(raw)
        if client.closed:
            dead.append(client)
    for d in dead:
        STATE.web_clients.discard(d)


async def broadcast_roblox(obj: dict) -> int:
    raw = json.dumps(obj, ensure_ascii=False)
    sent = 0
    dead: list[WSClient] = []
    for client in list(STATE.roblox_clients):
        await client.send_text(raw)
        if client.closed:
            dead.append(client)
        else:
            sent += 1
    for d in dead:
        STATE.roblox_clients.discard(d)
    return sent


async def handle_ws_message(client: WSClient, text: str) -> None:
    try:
        msg = json.loads(text)
    except json.JSONDecodeError:
        return
    if not isinstance(msg, dict):
        return

    mtype = msg.get("type")

    if mtype == "web_hello":
        client.role = "web"
        STATE.web_clients.add(client)
        await client.send_json(
            {
                "type": "snapshot",
                "robloxConnected": len(STATE.roblox_clients) > 0,
                "telemetry": STATE.latest_telemetry,
                "history": list(STATE.history),
                "events": list(STATE.events),
            }
        )
        return

    if mtype == "hello":
        client.role = "roblox"
        STATE.roblox_clients.add(client)
        ev = STATE.add_event("connect", f"Roblox เชื่อมต่อแล้ว: {msg.get('player', 'Player')} (v{msg.get('version', '3.0')})")
        await broadcast_web({"type": "status", "robloxConnected": True, "event": ev})
        return

    if mtype == "telemetry":
        if client.role != "roblox":
            client.role = "roblox"
            STATE.roblox_clients.add(client)
        STATE.latest_telemetry = msg
        stats = msg.get("stats") or {}
        STATE.history.append(
            {
                "t": datetime.now().strftime("%H:%M:%S"),
                "strength": stats.get("strength", 0),
                "level": stats.get("strengthLevel", 0),
                "cps": stats.get("curlsPerSec", 0),
                "fps": msg.get("fps", 0),
            }
        )
        await broadcast_web(
            {
                "type": "telemetry",
                "robloxConnected": True,
                "telemetry": msg,
                "point": STATE.history[-1],
            }
        )
        return

    if mtype == "event":
        ev = STATE.add_event(str(msg.get("event", "info")), str(msg.get("detail", "")))
        await broadcast_web({"type": "event", "event": ev})
        return

    if mtype == "cmd":
        # Forward remote control command from Web Dashboard -> Roblox
        sent = await broadcast_roblox(msg)
        ev = STATE.add_event(
            "cmd",
            f"ส่งคำสั่ง {msg.get('action')} ({msg.get('key', '')}={msg.get('value', '')}) -> {sent} client",
        )
        await broadcast_web({"type": "event", "event": ev})


async def handle_client(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        raw_req = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), timeout=10.0)
    except Exception:
        writer.close()
        return

    req_text = raw_req.decode("utf-8", errors="ignore")
    lines = req_text.split("\r\n")
    if not lines:
        writer.close()
        return

    parts = lines[0].split(" ")
    method = parts[0] if len(parts) > 0 else "GET"
    path = parts[1] if len(parts) > 1 else "/"

    headers: dict[str, str] = {}
    for line in lines[1:]:
        if ":" in line:
            k, v = line.split(":", 1)
            headers[k.strip().lower()] = v.strip()

    # Check for WebSocket Upgrade
    if headers.get("upgrade", "").lower() == "websocket" and "sec-websocket-key" in headers:
        ws_key = headers["sec-websocket-key"]
        accept = base64.b64encode(hashlib.sha1((ws_key + WS_MAGIC).encode("utf-8")).digest()).decode("ascii")
        resp = (
            "HTTP/1.1 101 Switching Protocols\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
        )
        writer.write(resp.encode("ascii"))
        await writer.drain()

        client = WSClient(reader, writer)
        try:
            while not client.closed:
                frame = await read_ws_frame(reader)
                if frame is None:
                    break
                opcode, payload = frame
                if opcode == 0x8:  # Close
                    break
                elif opcode == 0x9:  # Ping
                    await client.send_pong(payload)
                elif opcode == 0x1:  # Text
                    await handle_ws_message(client, payload.decode("utf-8", errors="ignore"))
        finally:
            client.closed = True
            was_roblox = client in STATE.roblox_clients
            STATE.roblox_clients.discard(client)
            STATE.web_clients.discard(client)
            if was_roblox and len(STATE.roblox_clients) == 0:
                ev = STATE.add_event("disconnect", "Roblox client ตัดการเชื่อมต่อแล้ว")
                await broadcast_web({"type": "status", "robloxConnected": False, "event": ev})
            try:
                writer.close()
            except Exception:
                pass
        return

    # Plain HTTP requests: serve /loader, /NewsoyesHub.luau, /manifest.json, /api/status, or index.html
    clean_path = path.split("?", 1)[0]
    if method == "GET" and clean_path in ("/loader", "/loader.luau", "/NewsoyesHub.luau", "/dist/NewsoyesHub.luau"):
        body = (
            BUNDLE_PATH.read_bytes()
            if BUNDLE_PATH.is_file()
            else b'error("[Newsoyes Local Loader] Missing dist/NewsoyesHub.luau - run python build.py")'
        )
        resp = (
            "HTTP/1.1 200 OK\r\n"
            "Content-Type: text/plain; charset=utf-8\r\n"
            f"Content-Length: {len(body)}\r\n"
            "Cache-Control: no-store, no-cache, must-revalidate\r\n"
            "Connection: close\r\n\r\n"
        ).encode("ascii") + body
        writer.write(resp)
        await writer.drain()
        writer.close()
        return

    if method == "GET" and clean_path == "/manifest.json":
        body = MANIFEST_PATH.read_bytes() if MANIFEST_PATH.is_file() else b'{"error":"missing manifest.json"}'
        resp = (
            "HTTP/1.1 200 OK\r\n"
            "Content-Type: application/json; charset=utf-8\r\n"
            f"Content-Length: {len(body)}\r\n"
            "Cache-Control: no-store, no-cache, must-revalidate\r\n"
            "Connection: close\r\n\r\n"
        ).encode("ascii") + body
        writer.write(resp)
        await writer.drain()
        writer.close()
        return

    if method == "GET" and clean_path.startswith("/api/status"):
        body = json.dumps(
            {
                "ok": True,
                "team": "Team Newsoyes",
                "version": "3.10.0",
                "robloxConnected": len(STATE.roblox_clients) > 0,
                "telemetry": STATE.latest_telemetry,
                "eventsCount": len(STATE.events),
            },
            ensure_ascii=False,
        ).encode("utf-8")
        resp = (
            "HTTP/1.1 200 OK\r\n"
            "Content-Type: application/json; charset=utf-8\r\n"
            f"Content-Length: {len(body)}\r\n"
            "Connection: close\r\n\r\n"
        ).encode("ascii") + body
        writer.write(resp)
        await writer.drain()
        writer.close()
        return

    html_bytes = HTML_PATH.read_bytes() if HTML_PATH.is_file() else b"<h1>Missing index.html</h1>"
    resp = (
        "HTTP/1.1 200 OK\r\n"
        "Content-Type: text/html; charset=utf-8\r\n"
        f"Content-Length: {len(html_bytes)}\r\n"
        "Cache-Control: no-cache\r\n"
        "Connection: close\r\n\r\n"
    ).encode("ascii") + html_bytes
    writer.write(resp)
    await writer.drain()
    writer.close()


def get_lan_ip() -> str:
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        return "127.0.0.1"


async def main() -> None:
    server = await asyncio.start_server(handle_client, HOST, PORT)
    lan_ip = get_lan_ip()
    print("=" * 60)
    print("  Newsoyes Hub v3.10.0 — Web Companion Dashboard Server")
    print("  Team Newsoyes")
    print(f"  PC Browser : http://localhost:{PORT}")
    print(f"  Phone/WiFi : http://{lan_ip}:{PORT}")
    print(f"  WebSocket  : ws://127.0.0.1:{PORT}")
    print(f'  1-Line Hub : loadstring(game:HttpGet("http://127.0.0.1:{PORT}/loader"))()')
    print("=" * 60, flush=True)
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\n[Newsoyes Companion] Server stopped.")
