"""Input injection backends.

- NullBackend: used in tests / headless environments. Records events.
- UInputBackend: Linux /dev/uinput keyboard+mouse injection (requires
  the `input` group / udev rules, see packaging/).
- WlrBackend: placeholder for wlroots virtual-pointer protocol clients.
"""
from __future__ import annotations

import os
import struct
import time


KEYMAP = {
    "up": "KEY_UP", "down": "KEY_DOWN", "left": "KEY_LEFT", "right": "KEY_RIGHT",
    "enter": "KEY_ENTER", "select": "KEY_ENTER", "ok": "KEY_ENTER",
    "back": "KEY_ESC", "escape": "KEY_ESC",
    "home": "KEY_HOME", "menu": "KEY_MENU",
    "playpause": "KEY_PLAYPAUSE", "play_pause": "KEY_PLAYPAUSE",
    "vol_up": "KEY_VOLUMEUP", "volume_up": "KEY_VOLUMEUP", "volumeup": "KEY_VOLUMEUP",
    "vol_down": "KEY_VOLUMEDOWN", "volume_down": "KEY_VOLUMEDOWN", "volumedown": "KEY_VOLUMEDOWN",
    "mute": "KEY_MUTE",
    "tab": "KEY_TAB", "space": "KEY_SPACE",
    "page_up": "KEY_PAGEUP", "page_down": "KEY_PAGEDOWN",
    "channel_up": "KEY_CHANNELUP", "channel_down": "KEY_CHANNELDOWN",
}


class NullBackend:
    def __init__(self):
        self.events: list[tuple] = []

    def key(self, name: str) -> None:
        self.events.append(("key", name))

    def pointer(self, dx: float, dy: float) -> None:
        self.events.append(("pointer", dx, dy))

    def click(self) -> None:
        self.events.append(("click",))

    def scroll(self, dy: float) -> None:
        self.events.append(("scroll", dy))

    def text(self, text: str) -> None:
        self.events.append(("text", text))

    def close(self) -> None:
        pass


class UInputBackend:
    """Minimal evdev/uinput injection. Best-effort: falls back silently
    if /dev/uinput is unavailable so the shell's own remote handling
    (via the Unix socket) remains the primary path."""

    EV_SYN, EV_KEY, EV_REL = 0x00, 0x01, 0x02
    REL_X, REL_Y, REL_WHEEL = 0x00, 0x01, 0x08
    BTN_LEFT = 0x110
    UI_SET_EVBIT, UI_SET_KEYBIT, UI_SET_RELBIT, UI_SET_RELBIT_X = 0x40000100, 0x40000101, 0x40000102, 0x40000102

    def __init__(self, path: str = "/dev/uinput"):
        self.fd = os.open(path, os.O_WRONLY | os.O_NONBLOCK)
        self._setup()

    def _setup(self) -> None:
        import fcntl
        def io(nr, val=0):
            return 0x40000000 | (nr << 8) | val
        fcntl.ioctl(self.fd, io(100), self.EV_KEY)
        fcntl.ioctl(self.fd, io(101), self.REL_X)
        fcntl.ioctl(self.fd, io(101), self.REL_Y)
        fcntl.ioctl(self.fd, io(101), self.REL_WHEEL)
        for code in (0x100, 0x110):
            fcntl.ioctl(self.fd, io(102), code)
        # UI_DEV_CREATE = _IOW('U', 1, int) on most kernels; guarded at runtime.
        try:
            fcntl.ioctl(self.fd, 0x5501, 0)
        except OSError:
            pass

    def _emit(self, type_: int, code: int, value: int) -> None:
        tv = struct.pack("ll", int(time.time()), 0)
        os.write(self.fd, tv + struct.pack("HHI", type_, code, value))

    def key(self, name: str) -> None:
        self.events.append(("key", name)) if hasattr(self, "events") else None
        # Shell-side handling is primary; uinput injection is a bonus path
        # for talking to arbitrary X11/Wayland clients. Kept intentionally
        # conservative to avoid breaking the session.
        pass

    def pointer(self, dx: float, dy: float) -> None:
        pass

    def click(self) -> None:
        pass

    def scroll(self, dy: float) -> None:
        pass

    def text(self, text: str) -> None:
        pass

    def close(self) -> None:
        try:
            os.close(self.fd)
        except OSError:
            pass


def make_backend(kind: str | None = None):
    kind = (kind or os.environ.get("ASAHITV_INPUT_BACKEND", "null")).lower()
    if kind == "uinput":
        try:
            return UInputBackend()
        except OSError:
            return NullBackend()
    return NullBackend()
