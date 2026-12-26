"""Input injection backends.

- NullBackend: used in tests / headless environments. Records events.
- UInputBackend: Linux /dev/uinput keyboard+mouse injection (requires
  the `input` group / udev rules, see packaging/99-asahitv.rules).
"""
from __future__ import annotations

import os
import struct
import time

# Linux input event types
EV_SYN = 0x00
EV_KEY = 0x01
EV_REL = 0x02

SYN_REPORT = 0x00

REL_X = 0x00
REL_Y = 0x01
REL_WHEEL = 0x08

BTN_LEFT = 0x110
BTN_RIGHT = 0x111

# Linux ioctl encoding helpers (x86_64/arm64 standard asm-generic/ioctl.h)
_IOC_NRBITS = 8
_IOC_TYPEBITS = 8
_IOC_SIZEBITS = 14
_IOC_NRSHIFT = 0
_IOC_TYPESHIFT = _IOC_NRSHIFT + _IOC_NRBITS
_IOC_SIZESHIFT = _IOC_TYPESHIFT + _IOC_TYPEBITS
_IOC_DIRSHIFT = _IOC_SIZESHIFT + _IOC_SIZEBITS
_IOC_WRITE = 1


def _ioc(direction: int, ioc_type: str, nr: int, size: int) -> int:
    return (
        (direction << _IOC_DIRSHIFT)
        | (ord(ioc_type) << _IOC_TYPESHIFT)
        | (nr << _IOC_NRSHIFT)
        | (size << _IOC_SIZESHIFT)
    )


def _iow(ioc_type: str, nr: int, size: int) -> int:
    return _ioc(_IOC_WRITE, ioc_type, nr, size)


UI_DEV_CREATE = _ioc(0, "U", 1, 0)
UI_DEV_DESTROY = _ioc(0, "U", 2, 0)
UI_SET_EVBIT = _iow("U", 100, 4)
UI_SET_KEYBIT = _iow("U", 101, 4)
UI_SET_RELBIT = _iow("U", 102, 4)

# Linux evdev key codes (from linux/input-event-codes.h)
KEY_CODES: dict[str, int] = {
    "KEY_ESC": 1,
    "KEY_1": 2, "KEY_2": 3, "KEY_3": 4, "KEY_4": 5, "KEY_5": 6,
    "KEY_6": 7, "KEY_7": 8, "KEY_8": 9, "KEY_9": 10, "KEY_0": 11,
    "KEY_MINUS": 12, "KEY_EQUAL": 13, "KEY_BACKSPACE": 14, "KEY_TAB": 15,
    "KEY_Q": 16, "KEY_W": 17, "KEY_E": 18, "KEY_R": 19, "KEY_T": 20,
    "KEY_Y": 21, "KEY_U": 22, "KEY_I": 23, "KEY_O": 24, "KEY_P": 25,
    "KEY_LEFTBRACE": 26, "KEY_RIGHTBRACE": 27, "KEY_ENTER": 28,
    "KEY_A": 30, "KEY_S": 31, "KEY_D": 32, "KEY_F": 33, "KEY_G": 34,
    "KEY_H": 35, "KEY_J": 36, "KEY_K": 37, "KEY_L": 38,
    "KEY_SEMICOLON": 39, "KEY_APOSTROPHE": 40, "KEY_GRAVE": 41,
    "KEY_LEFTSHIFT": 42, "KEY_BACKSLASH": 43,
    "KEY_Z": 44, "KEY_X": 45, "KEY_C": 46, "KEY_V": 47, "KEY_B": 48,
    "KEY_N": 49, "KEY_M": 50, "KEY_COMMA": 51, "KEY_DOT": 52, "KEY_SLASH": 53,
    "KEY_SPACE": 57,
    "KEY_HOME": 102, "KEY_UP": 103, "KEY_PAGEUP": 104,
    "KEY_LEFT": 105, "KEY_RIGHT": 106, "KEY_DOWN": 108, "KEY_PAGEDOWN": 109,
    "KEY_MUTE": 113, "KEY_VOLUMEDOWN": 114, "KEY_VOLUMEUP": 115,
    "KEY_POWER": 116, "KEY_MENU": 139, "KEY_PLAYPAUSE": 164,
    "KEY_CHANNELUP": 402, "KEY_CHANNELDOWN": 403,
}

# Printable ASCII -> (key_name, needs_shift)
ASCII_KEYMAP: dict[str, tuple[str, bool]] = {
    " ": ("KEY_SPACE", False),
    "\n": ("KEY_ENTER", False),
    "\t": ("KEY_TAB", False),
    "-": ("KEY_MINUS", False), "_": ("KEY_MINUS", True),
    "=": ("KEY_EQUAL", False), "+": ("KEY_EQUAL", True),
    "[": ("KEY_LEFTBRACE", False), "{": ("KEY_LEFTBRACE", True),
    "]": ("KEY_RIGHTBRACE", False), "}": ("KEY_RIGHTBRACE", True),
    ";": ("KEY_SEMICOLON", False), ":": ("KEY_SEMICOLON", True),
    "'": ("KEY_APOSTROPHE", False), '"': ("KEY_APOSTROPHE", True),
    "`": ("KEY_GRAVE", False), "~": ("KEY_GRAVE", True),
    "\\": ("KEY_BACKSLASH", False), "|": ("KEY_BACKSLASH", True),
    ",": ("KEY_COMMA", False), "<": ("KEY_COMMA", True),
    ".": ("KEY_DOT", False), ">": ("KEY_DOT", True),
    "/": ("KEY_SLASH", False), "?": ("KEY_SLASH", True),
    "!": ("KEY_1", True), "@": ("KEY_2", True), "#": ("KEY_3", True),
    "$": ("KEY_4", True), "%": ("KEY_5", True), "^": ("KEY_6", True),
    "&": ("KEY_7", True), "*": ("KEY_8", True), "(": ("KEY_9", True),
    ")": ("KEY_0", True),
}
for _c in "abcdefghijklmnopqrstuvwxyz":
    ASCII_KEYMAP[_c] = (f"KEY_{_c.upper()}", False)
    ASCII_KEYMAP[_c.upper()] = (f"KEY_{_c.upper()}", True)
for _d in "0123456789":
    ASCII_KEYMAP[_d] = (f"KEY_{_d}", False)

KEYMAP = {
    "up": "KEY_UP", "down": "KEY_DOWN", "left": "KEY_LEFT", "right": "KEY_RIGHT",
    "enter": "KEY_ENTER", "select": "KEY_ENTER", "ok": "KEY_ENTER",
    "back": "KEY_ESC", "escape": "KEY_ESC",
    "home": "KEY_HOME", "menu": "KEY_MENU", "power": "KEY_POWER",
    "playpause": "KEY_PLAYPAUSE", "play_pause": "KEY_PLAYPAUSE",
    "vol_up": "KEY_VOLUMEUP", "volume_up": "KEY_VOLUMEUP", "volumeup": "KEY_VOLUMEUP",
    "vol_down": "KEY_VOLUMEDOWN", "volume_down": "KEY_VOLUMEDOWN", "volumedown": "KEY_VOLUMEDOWN",
    "mute": "KEY_MUTE",
    "tab": "KEY_TAB", "space": "KEY_SPACE",
    "backspace": "KEY_BACKSPACE",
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
    """Linux evdev/uinput keyboard + relative pointer injection.

    Emits standard input_event frames to /dev/uinput so X11 and Wayland
    clients receive remote commands alongside the shell's Unix socket link.
    """

    def __init__(self, path: str = "/dev/uinput", device_name: str = "AsahiTV Remote"):
        flags = os.O_WRONLY | getattr(os, "O_NONBLOCK", 0)
        self.fd = os.open(path, flags)
        self._closed = False
        self._device_name = device_name
        try:
            self._setup()
        except Exception:
            self.close()
            raise

    def _setup(self) -> None:
        import fcntl

        fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_KEY)
        fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_REL)
        fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_SYN)

        for code in KEY_CODES.values():
            fcntl.ioctl(self.fd, UI_SET_KEYBIT, code)
        fcntl.ioctl(self.fd, UI_SET_KEYBIT, BTN_LEFT)
        fcntl.ioctl(self.fd, UI_SET_KEYBIT, BTN_RIGHT)

        for rel in (REL_X, REL_Y, REL_WHEEL):
            fcntl.ioctl(self.fd, UI_SET_RELBIT, rel)

        # Legacy struct uinput_user_dev (widely supported across Linux kernels)
        name_bytes = self._device_name.encode("utf-8")[:80].ljust(80, b"\x00")
        dev_id = struct.pack("<HHHH", 0x0003, 0x1D6B, 0x0001, 0x0001)  # BUS_USB
        ff_effects_max = struct.pack("<I", 0)
        abs_arrays = b"\x00" * (4 * 64 * 4)  # absmax, absmin, absfuzz, absflat
        os.write(self.fd, name_bytes + dev_id + ff_effects_max + abs_arrays)
        fcntl.ioctl(self.fd, UI_DEV_CREATE)

    def _emit(self, type_: int, code: int, value: int) -> None:
        if self._closed:
            return
        now = time.time()
        sec = int(now)
        usec = int((now - sec) * 1_000_000)
        # struct input_event on 64-bit Linux: timeval (ll), type (H), code (H), value (i)
        frame = struct.pack("qqHHi", sec, usec, type_, code, int(value))
        os.write(self.fd, frame)

    def _syn(self) -> None:
        self._emit(EV_SYN, SYN_REPORT, 0)

    def _tap_code(self, code: int) -> None:
        self._emit(EV_KEY, code, 1)
        self._syn()
        self._emit(EV_KEY, code, 0)
        self._syn()

    def key(self, name: str) -> None:
        ev_name = KEYMAP.get(name.lower(), name.upper())
        code = KEY_CODES.get(ev_name)
        if code is None:
            return
        self._tap_code(code)

    def pointer(self, dx: float, dy: float) -> None:
        rx = int(round(dx))
        ry = int(round(dy))
        if rx == 0 and ry == 0:
            return
        if rx != 0:
            self._emit(EV_REL, REL_X, rx)
        if ry != 0:
            self._emit(EV_REL, REL_Y, ry)
        self._syn()

    def click(self) -> None:
        self._tap_code(BTN_LEFT)

    def scroll(self, dy: float) -> None:
        steps = int(round(dy))
        if steps == 0:
            steps = 1 if dy > 0 else (-1 if dy < 0 else 0)
        if steps == 0:
            return
        self._emit(EV_REL, REL_WHEEL, steps)
        self._syn()

    def text(self, text: str) -> None:
        shift_code = KEY_CODES["KEY_LEFTSHIFT"]
        for ch in text:
            mapping = ASCII_KEYMAP.get(ch)
            if mapping is None:
                continue
            key_name, needs_shift = mapping
            code = KEY_CODES.get(key_name)
            if code is None:
                continue
            if needs_shift:
                self._emit(EV_KEY, shift_code, 1)
                self._syn()
            self._tap_code(code)
            if needs_shift:
                self._emit(EV_KEY, shift_code, 0)
                self._syn()

    def close(self) -> None:
        if self._closed:
            return
        self._closed = True
        try:
            import fcntl
            fcntl.ioctl(self.fd, UI_DEV_DESTROY)
        except (ImportError, OSError):
            pass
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
