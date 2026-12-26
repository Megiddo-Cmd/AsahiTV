"""Unit tests for NullBackend and UInputBackend (mocked Linux syscalls)."""
import struct
import sys
import types
from unittest.mock import patch

from asahitv_remote.input_backend import (
    BTN_LEFT,
    EV_KEY,
    EV_REL,
    EV_SYN,
    KEY_CODES,
    REL_WHEEL,
    REL_X,
    REL_Y,
    SYN_REPORT,
    UI_DEV_CREATE,
    UI_DEV_DESTROY,
    NullBackend,
    UInputBackend,
    make_backend,
)


def _decode_events(writes: list[bytes]) -> list[tuple[int, int, int]]:
    events = []
    for buf in writes:
        if len(buf) == 24:
            _, _, ev_type, code, value = struct.unpack("qqHHi", buf)
            events.append((ev_type, code, value))
    return events


def test_null_backend_records_all():
    b = NullBackend()
    b.key("up")
    b.pointer(10.0, -5.0)
    b.click()
    b.scroll(2.0)
    b.text("hi")
    b.close()
    assert b.events == [
        ("key", "up"),
        ("pointer", 10.0, -5.0),
        ("click",),
        ("scroll", 2.0),
        ("text", "hi"),
    ]


def test_make_backend_defaults_to_null():
    assert isinstance(make_backend("null"), NullBackend)


def test_uinput_backend_emits_key_pointer_click_scroll_text():
    writes: list[bytes] = []
    ioctls: list[int] = []
    closed: list[int] = []

    fake_fcntl = types.ModuleType("fcntl")
    fake_fcntl.ioctl = lambda fd, req, arg=0: ioctls.append(req)

    with (
        patch.dict(sys.modules, {"fcntl": fake_fcntl}),
        patch("os.open", return_value=42),
        patch("os.write", side_effect=lambda fd, data: writes.append(data) or len(data)),
        patch("os.close", side_effect=lambda fd: closed.append(fd)),
    ):
        backend = UInputBackend()
        assert UI_DEV_CREATE in ioctls

        writes.clear()
        backend.key("enter")
        assert _decode_events(writes) == [
            (EV_KEY, KEY_CODES["KEY_ENTER"], 1),
            (EV_SYN, SYN_REPORT, 0),
            (EV_KEY, KEY_CODES["KEY_ENTER"], 0),
            (EV_SYN, SYN_REPORT, 0),
        ]

        writes.clear()
        backend.pointer(4.2, -3.1)
        assert _decode_events(writes) == [
            (EV_REL, REL_X, 4),
            (EV_REL, REL_Y, -3),
            (EV_SYN, SYN_REPORT, 0),
        ]

        writes.clear()
        backend.click()
        assert _decode_events(writes) == [
            (EV_KEY, BTN_LEFT, 1),
            (EV_SYN, SYN_REPORT, 0),
            (EV_KEY, BTN_LEFT, 0),
            (EV_SYN, SYN_REPORT, 0),
        ]

        writes.clear()
        backend.scroll(-2.0)
        assert _decode_events(writes) == [
            (EV_REL, REL_WHEEL, -2),
            (EV_SYN, SYN_REPORT, 0),
        ]

        writes.clear()
        backend.text("Ab")
        decoded = _decode_events(writes)
        assert (EV_KEY, KEY_CODES["KEY_LEFTSHIFT"], 1) in decoded
        assert (EV_KEY, KEY_CODES["KEY_A"], 1) in decoded
        assert (EV_KEY, KEY_CODES["KEY_LEFTSHIFT"], 0) in decoded
        assert (EV_KEY, KEY_CODES["KEY_B"], 1) in decoded

        backend.close()
        assert UI_DEV_DESTROY in ioctls
        assert closed == [42]
