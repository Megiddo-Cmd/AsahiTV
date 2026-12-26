# QR 페어링 프로토콜

QR payload (장기 비밀정보 포함 금지):

```
asahitv://pair?host=<TV LAN IP>&port=<8765>&code=<6자리>&nonce=<일회성 토큰>
```

흐름:

1. Shell → Remote Server (Unix socket): `request_pairing_payload`
2. Server → Shell: `pairing_payload` (QR 문자열 + 만료 시간, 기본 120초)
3. Phone → Server (WebSocket): `{type:"pair", code, nonce, device}`
4. Server → Shell: `pairing_request {device}` — TV 화면에서 승인/거부
5. Shell → Server: `approve_pairing` / `deny_pairing`
6. Server → Phone: `{type:"paired", session}` / `{type:"pairing_denied"}`
7. 이후 키/포인터/텍스트/볼륨 메시지는 세션 토큰 확인 후 Shell로 전달

코드는 단일 사용(single-use)이며 만료 후 재사용할 수 없습니다.
운영 환경에서는 TLS 뒤에 두거나 신뢰할 수 있는 홈 네트워크에서 사용하세요.
