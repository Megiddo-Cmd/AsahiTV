"""End-to-end pairing flow over the Unix socket + WebSocket transports."""
import asyncio
import json
import os
import socket
import tempfile

import pytest

websockets = pytest.importorskip("websockets")
from websockets.asyncio.client import connect as ws_connect

from asahitv_remote.server import RemoteServer, pairing_payload


async def _read_json(reader, timeout=3):
    line = await asyncio.wait_for(reader.readline(), timeout)
    return json.loads(line.decode())


@pytest.mark.asyncio
async def test_pairing_flow():
    tmp = tempfile.mkdtemp()
    sock_path = os.path.join(tmp, "remote.sock")
    # grab a free port
    s = socket.socket(); s.bind(("127.0.0.1", 0)); port = s.getsockname()[1]; s.close()

    server = RemoteServer(ws_port=port, unix_socket=sock_path, pairing_ttl=60, backend_kind="null")
    await server.start()
    try:
        # shell connects over unix socket
        s_reader, s_writer = await asyncio.open_unix_connection(sock_path)
        s_writer.write((json.dumps({"type": "hello", "role": "shell"}) + "\n").encode())
        await s_writer.drain()
        s_writer.write((json.dumps({"type": "request_pairing_payload"}) + "\n").encode())
        await s_writer.drain()
        payload_msg = await _read_json(s_reader)
        assert payload_msg["type"] == "pairing_payload"
        payload = payload_msg["payload"]
        assert payload.startswith("asahitv://pair?")
        code = payload_msg["code"]

        # phone connects over websocket and pairs
        async with ws_connect(f"ws://127.0.0.1:{port}") as ws:
            # parse nonce out of the QR payload like the app does
            from urllib.parse import urlparse, parse_qs
            q = parse_qs(urlparse(payload).query)
            await ws.send(json.dumps({"type": "pair", "code": q["code"][0],
                                      "nonce": q["nonce"][0], "device": "Test Phone"}))
            assert json.loads(await ws.recv())["type"] == "pairing_pending"

            req = await _read_json(s_reader)
            assert req["type"] == "pairing_request" and req["device"] == "Test Phone"

            # approve on the TV
            s_writer.write((json.dumps({"type": "approve_pairing"}) + "\n").encode())
            await s_writer.drain()
            paired = json.loads(await ws.recv())
            assert paired["type"] == "paired"
            result = await _read_json(s_reader)
            assert result["type"] == "pairing_result" and result["success"] is True

            # send a key, shell should receive it
            await ws.send(json.dumps({"type": "key", "key": "down"}))
            key_msg = await _read_json(s_reader)
            assert key_msg == {"type": "remote_key", "key": "down"}

            # touchpad + text
            await ws.send(json.dumps({"type": "pointer", "dx": 0.5, "dy": -0.25}))
            pmsg = await _read_json(s_reader)
            assert pmsg["type"] == "remote_pointer"
            await ws.send(json.dumps({"type": "text", "text": "안녕"}))
            tmsg = await _read_json(s_reader)
            assert tmsg == {"type": "remote_text", "text": "안녕"}
        s_writer.close()
    finally:
        await server.stop()
