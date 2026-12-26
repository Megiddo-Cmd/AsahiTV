import time
from asahitv_remote.pairing import PairingManager


def test_issue_and_verify():
    pm = PairingManager(ttl=60)
    code = pm.issue()
    assert len(code.code) == 6 and code.code.isdigit()
    assert pm.verify(code.code, code.nonce)
    assert not pm.verify("000000", code.nonce) or code.code == "000000"
    assert not pm.verify(code.code, "wrong-nonce")


def test_expiry():
    pm = PairingManager(ttl=0.01)
    code = pm.issue()
    time.sleep(0.03)
    assert pm.current() is None
    assert not pm.verify(code.code, code.nonce)


def test_single_use():
    pm = PairingManager(ttl=60)
    code = pm.issue()
    pm.consume()
    assert pm.current() is None
    assert not pm.verify(code.code, code.nonce)


def test_pending_approval():
    pm = PairingManager()
    pm.issue()
    p = pm.set_pending("준호의 iPhone")
    assert p.device_name == "준호의 iPhone"
    assert pm.pending() is p
    pm.clear_pending()
    assert pm.pending() is None
