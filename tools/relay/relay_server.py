#!/usr/bin/env python3
"""Room-code relay for STC Zombies online co-op (production/multiplayer-plan.md, stage 6).

Phones on different networks can't reach each other directly, so every device opens a WebSocket
to this server and the server passes the game's packets between the members of a room. The game
still decides everything on the host (scripts/net.gd); this server only forwards bytes. It never
looks inside a game packet.

Standard library only (Python 3.10+): no packages to install. Run locally:
    python tools/relay/relay_server.py --port 8090          # game: --relay=ws://127.0.0.1:8090
Deployed on Fly.io: see tools/relay/fly.toml.

Protocol (one WebSocket per device):
  text frames, JSON, for the room itself
    device -> server  {"op": "create", "max": 4}          host makes a room
                      {"op": "join", "code": "BCDF"}       joiner enters a room
                      {"op": "kick", "id": 3}              host drops a member
    server -> device  {"op": "created", "code": "BCDF", "id": 1}
                      {"op": "joined", "code": "BCDF", "id": 3}
                      {"op": "peer_joined", "id": 3}       (to the host)
                      {"op": "peer_left", "id": 3}         (to the host)
                      {"op": "error", "reason": "..."}     then the server closes the socket
  binary frames, the game's packets
    device -> server  [int32 target][u8 channel][u8 mode] payload     (little-endian, as Godot writes)
                      target as Godot's MultiplayerPeer: 1 the host, N one member, 0 everyone else,
                      -N everyone else except N
    server -> device  [int32 source][u8 channel][u8 mode] payload

The host is always id 1; joiners get 2, 3, ... A room closes when its host leaves.
"""
from __future__ import annotations

import argparse
import asyncio
import base64
import hashlib
import json
import os
import secrets
import struct
import time

# Codes use consonants only: easy to type on a phone, can't spell words, no 0/O or 1/I mix-ups.
CODE_LETTERS = "BCDFGHJKLMNPQRSTVWXZ"
CODE_LENGTH = 4
MAX_MEMBERS = 4            # the game's co-op cap (data/coop_tuning.json max_players); a room can ask for fewer
MAX_ROOMS = 2000
MAX_PACKET = 256 * 1024    # bigger frames are refused (a world snapshot is a few KB)
HELLO_SECONDS = 15         # a socket must create or join a room within this time
PING_SECONDS = 20          # keeps idle lobbies open through proxies
WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


class Member:
    def __init__(self, writer: asyncio.StreamWriter):
        self.writer = writer
        self.room: Room | None = None
        self.id = 0
        self.closing = False  # close() called: nothing more is read from this device
        self.closed = False   # close frame sent: nothing more is sent to it

    def send_frame(self, opcode: int, data: bytes) -> None:
        if self.closed:
            return
        n = len(data)
        if n < 126:
            head = struct.pack("!BB", 0x80 | opcode, n)
        elif n < 65536:
            head = struct.pack("!BBH", 0x80 | opcode, 126, n)
        else:
            head = struct.pack("!BBQ", 0x80 | opcode, 127, n)
        try:
            self.writer.write(head + data)
        except (ConnectionError, RuntimeError):
            self.closed = True

    def send_json(self, msg: dict) -> None:
        self.send_frame(0x1, json.dumps(msg).encode())

    def close(self) -> None:
        """Ends the connection gently. Godot drops messages it hasn't read yet once a close frame
        arrives, and closing the socket at once can reset it, so the last message (such as why a
        join was refused) could be lost: the close frame waits half a second and the socket two more."""
        if self.closing:
            return
        self.closing = True
        asyncio.get_running_loop().call_later(0.5, self._send_close)

    def _send_close(self) -> None:
        self.send_frame(0x8, struct.pack("!H", 1000))
        self.closed = True
        asyncio.get_running_loop().call_later(2.0, self._close_socket)

    def _close_socket(self) -> None:
        try:
            self.writer.close()
        except (ConnectionError, RuntimeError):
            pass


class Room:
    def __init__(self, code: str, host: Member, cap: int):
        self.code = code
        self.cap = cap
        self.members: dict[int, Member] = {1: host}
        self.next_id = 2
        self.created = time.time()


class Relay:
    def __init__(self) -> None:
        self.rooms: dict[str, Room] = {}

    def new_code(self) -> str:
        while True:
            code = "".join(secrets.choice(CODE_LETTERS) for _ in range(CODE_LENGTH))
            if code not in self.rooms:
                return code

    # ------------------------------------------------------------ control messages
    def on_text(self, m: Member, text: str) -> None:
        try:
            msg = json.loads(text)
            op = msg.get("op")
        except (ValueError, AttributeError):
            return self.refuse(m, "Bad message")
        if op == "create" and m.room is None:
            if len(self.rooms) >= MAX_ROOMS:
                return self.refuse(m, "The server is full, try again soon")
            try:
                cap = max(2, min(MAX_MEMBERS, int(msg.get("max", MAX_MEMBERS))))
            except (TypeError, ValueError):
                cap = MAX_MEMBERS
            room = Room(self.new_code(), m, cap)
            self.rooms[room.code] = room
            m.room, m.id = room, 1
            m.send_json({"op": "created", "code": room.code, "id": 1})
            log(f"room {room.code} created ({len(self.rooms)} open)")
        elif op == "join" and m.room is None:
            code = str(msg.get("code", "")).strip().upper()
            room = self.rooms.get(code)
            if room is None:
                return self.refuse(m, f"No game with the code {code}")
            if len(room.members) >= room.cap:
                return self.refuse(m, "That game is full")
            m.room, m.id = room, room.next_id
            room.next_id += 1
            room.members[m.id] = m
            m.send_json({"op": "joined", "code": room.code, "id": m.id})
            room.members[1].send_json({"op": "peer_joined", "id": m.id})
            log(f"room {room.code}: member {m.id} joined ({len(room.members)} in)")
        elif op == "kick" and m.room is not None and m.id == 1:
            other = m.room.members.get(int(msg.get("id", 0)))
            if other is not None and other is not m:
                self.leave(other)
                other.close()

    def refuse(self, m: Member, reason: str) -> None:
        m.send_json({"op": "error", "reason": reason})
        m.close()

    # ------------------------------------------------------------ game packets
    def on_binary(self, m: Member, data: bytes) -> None:
        room = m.room
        if room is None or len(data) < 6:
            return
        target = struct.unpack_from("<i", data)[0]
        out = struct.pack("<i", m.id) + data[4:]
        if target > 0:
            dest = room.members.get(target)
            if dest is not None and dest is not m:
                dest.send_frame(0x2, out)
            return
        skip = -target
        for mid, dest in list(room.members.items()):
            if dest is not m and mid != skip:
                dest.send_frame(0x2, out)

    def leave(self, m: Member) -> None:
        room = m.room
        if room is None:
            return
        m.room = None
        room.members.pop(m.id, None)
        if m.id == 1:
            # The host left: the game is over for everyone in it.
            self.rooms.pop(room.code, None)
            for other in list(room.members.values()):
                other.room = None
                other.send_json({"op": "error", "reason": "The host left the game"})
                other.close()
            log(f"room {room.code} closed ({len(self.rooms)} open)")
        else:
            host = room.members.get(1)
            if host is not None:
                host.send_json({"op": "peer_left", "id": m.id})
            log(f"room {room.code}: member {m.id} left")


def log(text: str) -> None:
    print(time.strftime("%H:%M:%S"), text, flush=True)


# ---------------------------------------------------------------- WebSocket plumbing
async def read_frame(reader: asyncio.StreamReader) -> tuple[bool, int, bytes]:
    b1, b2 = await reader.readexactly(2)
    n = b2 & 0x7F
    if n == 126:
        n = struct.unpack("!H", await reader.readexactly(2))[0]
    elif n == 127:
        n = struct.unpack("!Q", await reader.readexactly(8))[0]
    if n > MAX_PACKET:
        raise ValueError("frame too big")
    mask = await reader.readexactly(4) if b2 & 0x80 else b""
    data = await reader.readexactly(n)
    if mask:
        data = bytes(b ^ mask[i % 4] for i, b in enumerate(data)) if n < 64 else _unmask(data, mask)
    return bool(b1 & 0x80), b1 & 0x0F, data


def _unmask(data: bytes, mask: bytes) -> bytes:
    n = len(data)
    key = int.from_bytes((mask * (n // 4 + 1))[:n], "big")
    return (int.from_bytes(data, "big") ^ key).to_bytes(n, "big")


async def handshake(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> bool:
    raw = await reader.readuntil(b"\r\n\r\n")
    lines = raw.decode("latin-1").split("\r\n")
    path = lines[0].split(" ")[1] if len(lines[0].split(" ")) > 1 else "/"
    headers = {}
    for line in lines[1:]:
        if ":" in line:
            k, v = line.split(":", 1)
            headers[k.strip().lower()] = v.strip()
    if headers.get("upgrade", "").lower() != "websocket" or "sec-websocket-key" not in headers:
        # Plain HTTP: the health check.
        body = b"ok\n" if path in ("/", "/health") else b"not found\n"
        status = "200 OK" if path in ("/", "/health") else "404 Not Found"
        writer.write(f"HTTP/1.1 {status}\r\nContent-Type: text/plain\r\nContent-Length: {len(body)}\r\n"
                     f"Connection: close\r\n\r\n".encode() + body)
        await writer.drain()
        return False
    accept = base64.b64encode(hashlib.sha1((headers["sec-websocket-key"] + WS_GUID).encode()).digest()).decode()
    writer.write(("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                  f"Sec-WebSocket-Accept: {accept}\r\n\r\n").encode())
    await writer.drain()
    return True


async def pinger(m: Member) -> None:
    while not m.closed:
        await asyncio.sleep(PING_SECONDS)
        m.send_frame(0x9, b"")


async def serve(relay: Relay, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    m = Member(writer)
    ping = None
    try:
        if not await asyncio.wait_for(handshake(reader, writer), HELLO_SECONDS):
            m.closing = m.closed = True
            writer.close()
            return
        ping = asyncio.create_task(pinger(m))
        parts: list[bytes] = []
        part_op = 0
        while not m.closing:
            timeout = HELLO_SECONDS if m.room is None else None
            fin, op, data = await asyncio.wait_for(read_frame(reader), timeout)
            if op == 0x8:
                break
            if op == 0x9:
                m.send_frame(0xA, data)
                continue
            if op == 0xA:
                continue
            if op in (0x1, 0x2):
                parts, part_op = [data], op
            elif op == 0x0:
                parts.append(data)
            if not fin:
                if sum(len(p) for p in parts) > MAX_PACKET:
                    break
                continue
            msg = b"".join(parts)
            parts = []
            if part_op == 0x1:
                relay.on_text(m, msg.decode("utf-8", "replace"))
            elif part_op == 0x2:
                relay.on_binary(m, msg)
            await writer.drain()
    except (asyncio.IncompleteReadError, asyncio.TimeoutError, asyncio.LimitOverrunError,
            ConnectionError, ValueError, OSError):
        pass
    except Exception as e:  # a bug here must not take the server down, but should be seen
        log(f"error: {e!r}")
    finally:
        relay.leave(m)
        m.close()
        if ping:
            ping.cancel()


async def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=int(os.environ.get("PORT", "8090")))
    args = ap.parse_args()
    relay = Relay()
    server = await asyncio.start_server(lambda r, w: serve(relay, r, w), args.host, args.port)
    log(f"relay listening on {args.host}:{args.port}")
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
