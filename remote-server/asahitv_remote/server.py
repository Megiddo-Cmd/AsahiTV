"""AsahiTV Remote Server.

Architecture
------------
Two transports, one state machine:

1. WebSocket (default port 8765) — phones (React Native app / web client).
   JSON messages: pair / approve / keys / pointer / text / media.
2. Unix stream socket (/run/asahitv/remote.sock) — the AsahiTV Shell
   (RemoteBridge in C++). Line-delimited JSON, same vocabulary.

Pairing flow:
  shell  -> request_pairing_payload
  server -> pairing_payload {payload: "asahitv://pair?host=..&port=..&code=..&nonce=.."}
  phone  -> {type:"pair", code, nonce, device}
  server -> shell: pairing_request {device}
  shell  -> approve_pairing | deny_pairing
  server -> phone: {type:"paired", session} | {type:"pairing_denied"}
  phone  -> keys/pointer/text ...  (forwarded to shell + input backend)

The server binds the LAN interface by default but only accepts input
from paired sessions; unpaired sockets can only complete pairing.
For production, run behind TLS (see docs/QR-PAIRING.md) or on a
trusted home network — pairing codes are short-lived and single-use.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import logging
import os
import socket
import sys
import time
from dataclasses import dataclass, field

try:
    import websockets
    from websockets.asyncio.server import serve as ws_serve
except ImportError:  # pragma: no cover
    websockets = None  # type: ignore

from .pairing import PairingManager
from .input_backend import make_backend, KEYMAP

log = logging.getLogger("asahitv-remote")

DEFAULT_WS_PORT = 8765
DEFAULT_UNIX_SOCKET = "/run/asahitv/remote.sock"
PAIRING_TTL = 120.0


def lan_addresses() -> list[str]:
    addrs = []
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            ip = info[4][0]
            if ip not in addrs and not ip.startswith("127."):
                addrs.append(ip)
    except OSError:
        pass
    # UDP probe to find the primary outbound IPv4
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        if ip not in addrs:
            addrs.insert(0, ip)
    except OSError:
        pass
    return addrs or ["127.0.0.1"]


def pairing_payload(host: str, port: int, code: str, nonce: str) -> str:
    return f"asahitv://pair?host={host}&port={port}&code={code}&nonce={nonce}"


@dataclass
class Session:
    device: str
    ws: object | None = None
    created_at: float = field(default_factory=time.time)
    token: str = ""


class RemoteServer:
    def __init__(self, ws_port: int = DEFAULT_WS_PORT,
                 unix_socket: str = DEFAULT_UNIX_SOCKET,
                 pairing_ttl: float = PAIRING_TTL,
                 backend_kind: str | None = None):
        self.ws_port = ws_port
        self.unix_socket = unix_socket
        self.pairing = PairingManager(ttl=pairing_ttl)
        self.backend = make_backend(backend_kind)
        self.shell_writer: asyncio.StreamWriter | None = None
        self.shell_reader: asyncio.StreamReader | None = None
        self.sessions: dict[str, Session] = {}
        self._phone_ws = None
        self._phone_device = ""
        self._server_task = None

    # ---------- shell link (Unix socket) ----------
    async def _shell_send(self, obj: dict) -> None:
        if self.shell_writer is None:
            return
        try:
            self.shell_writer.write((json.dumps(obj, ensure_ascii=False) + "\n").encode())
            await self.shell_writer.drain()
        except (ConnectionError, OSError) as exc:
            log.debug("shell send failed: %s", exc)

    async def _handle_shell(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        self.shell_reader, self.shell_writer = reader, writer
        log.info("shell connected")
        try:
            while True:
                line = await reader.readline()
                if not line:
                    break
                try:
                    msg = json.loads(line.decode().strip())
                except (json.JSONDecodeError, UnicodeDecodeError):
                    continue
                await self._on_shell_message(msg)
        except (ConnectionError, asyncio.CancelledError):
            pass
        finally:
            if self.shell_writer is writer:
                self.shell_writer = None
                self.shell_reader = None
            log.info("shell disconnected")

    async def _on_shell_message(self, msg: dict) -> None:
        t = msg.get("type", "")
        if t == "hello":
            log.info("shell hello: %s", msg)
        elif t == "request_pairing_payload":
            await self.issue_and_send_payload()
        elif t == "approve_pairing":
            await self._resolve_pending(approved=True)
        elif t == "deny_pairing":
            await self._resolve_pending(approved=False)
        elif t == "shell_command":
            cmd = msg.get("command", "")
            if cmd == "home":
                await self._forward_key("home")
            elif cmd == "back":
                await self._forward_key("back")

    async def issue_and_send_payload(self) -> str:
        code = self.pairing.issue()
        host = lan_addresses()[0]
        payload = pairing_payload(host, self.ws_port, code.code, code.nonce)
        await self._shell_send({
            "type": "pairing_payload",
            "payload": payload,
            "code": code.code,
            "host": host,
            "port": self.ws_port,
            "expires_in": int(self.pairing.ttl),
        })
        log.info("pairing payload issued for %s:%s (code %s)", host, self.ws_port, code.code)
        return payload

    async def _resolve_pending(self, approved: bool) -> None:
        pending = self.pairing.pending()
        if pending is None:
            return
        device = pending.device_name
        if approved:
            self.pairing.consume()
            sess = Session(device=device, ws=self._phone_ws, token=pending.session_id)
            self.sessions[pending.session_id] = sess
            self._phone_device = device
            await self._phone_send({"type": "paired", "device": device, "session": pending.session_id})
            await self._shell_send({"type": "pairing_result", "success": True,
                                    "device": device, "message": f"{device} 연결됨"})
        else:
            await self._phone_send({"type": "pairing_denied", "device": device})
            await self._shell_send({"type": "pairing_result", "success": False,
                                    "device": device, "message": "연결이 거부되었습니다"})
        self.pairing.clear_pending()

    # ---------- phone link (WebSocket) ----------
    async def _phone_send(self, obj: dict) -> None:
        ws = self._phone_ws
        if ws is None:
            return
        try:
            await ws.send(json.dumps(obj, ensure_ascii=False))
        except Exception as exc:  # websockets closed etc.
            log.debug("phone send failed: %s", exc)

    async def _handle_phone(self, ws) -> None:
        self._phone_ws = ws
        try:
            async for raw in ws:
                try:
                    msg = json.loads(raw)
                except (json.JSONDecodeError, TypeError):
                    continue
                await self._on_phone_message(msg)
        except Exception as exc:
            log.debug("phone disconnected: %s", exc)
        finally:
            if self._phone_ws is ws:
                self._phone_ws = None
                if self._phone_device:
                    await self._shell_send({"type": "peer_disconnected", "device": self._phone_device})
                self._phone_device = ""

    async def _on_phone_message(self, msg: dict) -> None:
        t = msg.get("type", "")
        if t == "pair":
            code = str(msg.get("code", ""))
            nonce = str(msg.get("nonce", ""))
            device = str(msg.get("device") or msg.get("deviceName") or "스마트폰")
            if not self.pairing.verify(code, nonce):
                await self._phone_send({"type": "pairing_failed", "message": "코드가 만료되었거나 올바르지 않습니다. 새 QR을 스캔하세요."})
                return
            self.pairing.set_pending(device)
            await self._phone_send({"type": "pairing_pending", "device": device})
            await self._shell_send({"type": "pairing_request", "device": device})
            log.info("pairing requested by %s", device)
            return

        # everything below requires an approved session
        if self.pairing.pending() is not None or not self._phone_device:
            # allow already-paired replays: session token check
            token = str(msg.get("session", ""))
            if token not in self.sessions:
                await self._phone_send({"type": "error", "message": "먼저 TV에서 연결을 허용하세요."})
                return

        if t == "key":
            await self._forward_key(str(msg.get("key", "")).lower())
        elif t == "pointer":
            dx = float(msg.get("dx", 0) or 0); dy = float(msg.get("dy", 0) or 0)
            self.backend.pointer(dx, dy)
            await self._shell_send({"type": "remote_pointer", "dx": dx, "dy": dy})
        elif t == "click":
            self.backend.click()
            await self._shell_send({"type": "remote_click"})
        elif t == "scroll":
            dy = float(msg.get("dy", 0) or 0)
            self.backend.scroll(dy)
            await self._shell_send({"type": "remote_scroll", "dy": dy})
        elif t == "text":
            text = str(msg.get("text", ""))
            self.backend.text(text)
            await self._shell_send({"type": "remote_text", "text": text})
        elif t == "volume":
            delta = float(msg.get("delta", 0) or 0)
            await self._shell_send({"type": "remote_volume", "delta": delta})
        elif t == "ping":
            await self._phone_send({"type": "pong", "ts": time.time()})

    async def _forward_key(self, key: str) -> None:
        if not key:
            return
        self.backend.key(KEYMAP.get(key, key))
        await self._shell_send({"type": "remote_key", "key": key})

    # ---------- lifecycle ----------
    async def start(self) -> None:
        # Unix socket for the shell
        sock_dir = os.path.dirname(self.unix_socket)
        if sock_dir:
            os.makedirs(sock_dir, exist_ok=True)
        if os.path.exists(self.unix_socket):
            os.unlink(self.unix_socket)
        self._unix_server = await asyncio.start_unix_server(
            self._handle_shell, path=self.unix_socket)
        log.info("shell unix socket: %s", self.unix_socket)

        if websockets is not None:
            self._ws_server = await ws_serve(self._handle_phone, "0.0.0.0", self.ws_port)
            log.info("phone websocket: ws://0.0.0.0:%s", self.ws_port)
        else:
            log.warning("websockets not installed — phone transport disabled")

        # issue an initial payload so the shell can show a QR immediately
        asyncio.create_task(self._delayed_issue())

    async def _delayed_issue(self) -> None:
        for _ in range(20):
            if self.shell_writer is not None:
                await self.issue_and_send_payload()
                return
            await asyncio.sleep(0.5)

    async def serve_forever(self) -> None:
        await self.start()
        try:
            await asyncio.Future()  # run forever
        finally:
            await self.stop()

    async def stop(self) -> None:
        for attr in ("_ws_server", "_unix_server"):
            srv = getattr(self, attr, None)
            if srv is not None:
                srv.close()
                try:
                    await srv.wait_closed()
                except Exception:
                    pass
        self.backend.close()
        if os.path.exists(self.unix_socket):
            try:
                os.unlink(self.unix_socket)
            except OSError:
                pass


async def _amain(argv=None) -> int:
    ap = argparse.ArgumentParser(description="AsahiTV Remote Server")
    ap.add_argument("--port", type=int, default=int(os.environ.get("ASAHITV_WS_PORT", DEFAULT_WS_PORT)))
    ap.add_argument("--unix-socket", default=os.environ.get("ASAHITV_UNIX_SOCKET", DEFAULT_UNIX_SOCKET))
    ap.add_argument("--ttl", type=float, default=float(os.environ.get("ASAHITV_PAIRING_TTL", PAIRING_TTL)))
    ap.add_argument("--backend", default=os.environ.get("ASAHITV_INPUT_BACKEND", "null"))
    ap.add_argument("--verbose", "-v", action="store_true")
    args = ap.parse_args(argv)
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.INFO,
                        format="%(asctime)s %(name)s %(levelname)s %(message)s")
    server = RemoteServer(ws_port=args.port, unix_socket=args.unix_socket,
                          pairing_ttl=args.ttl, backend_kind=args.backend)
    try:
        await server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


def main() -> None:
    sys.exit(asyncio.run(_amain()))


if __name__ == "__main__":
    main()
