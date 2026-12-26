"""One-time QR pairing tokens.

Security model:
- The QR payload contains only: host address, port, a short one-time
  pairing code and a random nonce. No passwords or long-lived keys.
- Codes expire quickly (default 120 s) and are single-use.
- After the phone connects, the TV user must approve the device name
  on screen before a session token is issued.
"""
from __future__ import annotations

import secrets
import time
from dataclasses import dataclass, field


@dataclass
class PairingCode:
    code: str            # 6-digit human/typeable code shown under the QR
    nonce: str           # random per-code nonce embedded in the QR payload
    created_at: float
    ttl: float = 120.0
    used: bool = False

    def expired(self, now: float | None = None) -> bool:
        return (now or time.time()) - self.created_at > self.ttl


@dataclass
class PendingDevice:
    device_name: str
    session_id: str
    created_at: float = field(default_factory=time.time)


class PairingManager:
    """Holds the currently advertised pairing code and pending approvals."""

    def __init__(self, ttl: float = 120.0):
        self.ttl = ttl
        self._current: PairingCode | None = None
        self._pending: PendingDevice | None = None

    def issue(self) -> PairingCode:
        code = PairingCode(
            code=f"{secrets.randbelow(1_000_000):06d}",
            nonce=secrets.token_urlsafe(18),
            created_at=time.time(),
            ttl=self.ttl,
        )
        self._current = code
        self._pending = None
        return code

    def current(self) -> PairingCode | None:
        if self._current is None or self._current.used or self._current.expired():
            return None
        return self._current

    def verify(self, code: str, nonce: str) -> bool:
        cur = self.current()
        if cur is None:
            return False
        if not secrets.compare_digest(code or "", cur.code):
            return False
        if nonce and not secrets.compare_digest(nonce, cur.nonce):
            return False
        return True

    def consume(self) -> None:
        if self._current is not None:
            self._current.used = True

    def set_pending(self, device_name: str) -> PendingDevice:
        self._pending = PendingDevice(
            device_name=device_name or "스마트폰",
            session_id=secrets.token_urlsafe(24),
        )
        return self._pending

    def pending(self) -> PendingDevice | None:
        return self._pending

    def clear_pending(self) -> None:
        self._pending = None
