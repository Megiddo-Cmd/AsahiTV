# AsahiTV Remote Server

QR 페어링 + WebSocket 리모컨 서버. 자세한 내용은 상위 `docs/QR-PAIRING.md`를 참고하세요.

## 실행

```bash
pip install -r requirements.txt
python3 -m asahitv_remote --port 8765 --unix-socket /run/asahitv/remote.sock
```

환경변수: `ASAHITV_WS_PORT`, `ASAHITV_UNIX_SOCKET`, `ASAHITV_PAIRING_TTL`(초, 기본 120),
`ASAHITV_INPUT_BACKEND`(`null` 기본 | `uinput`).

## 테스트

```bash
pip install pytest pytest-asyncio
python3 -m pytest tests/ -q
```

## 메시지 프로토콜 (JSON)

폰 → 서버: `pair{code,nonce,device}`, `key{key}`, `pointer{dx,dy}`, `click`,
`scroll{dy}`, `text{text}`, `volume{delta}`, `ping`

서버 → 폰: `pairing_pending`, `paired{device,session}`, `pairing_denied`,
`pairing_failed{message}`, `pong`, `error{message}`

셸 ↔ 서버 (Unix socket, 줄 단위 JSON): `hello`, `request_pairing_payload`,
`approve_pairing`, `deny_pairing` / `pairing_payload`, `pairing_request`,
`pairing_result`, `remote_key`, `remote_pointer`, `remote_click`,
`remote_scroll`, `remote_text`, `remote_volume`, `peer_disconnected`
