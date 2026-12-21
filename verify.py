#!/usr/bin/env python3
"""estop-reset: after an emergency stop the mixer's controller stays stopped when the button is released: it starts again only after a reset and then a start, refuses a reset while the button is still pressed, and says which step is missing."""
import os
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "tools"))
from appplayer import AppPlayer  # noqa: E402
from mcpclient import Server  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SERVER = os.path.join(HERE, "mixer_server")
CAP = os.path.join(HERE, "captures")
SERVER_ID = "com.makemind.sample.estop_reset"
MAIN = os.path.join(SERVER, "bin", "server.dart")
C = "controller: "
STOPPED_AT_ONCE = C + "emergency stop · motor stopped at once"
RELEASED = C + "button released · still stopped · a reset is needed before a start"
RESET_FIRST = C + "refused: reset first · releasing the button does not restart the mixer"
STILL_PRESSED = C + "refused: the emergency stop is still pressed · release it first"
PRESSED_START = C + "refused: the emergency stop is pressed · release it, then reset"
RESET = C + "reset · ready to start"
NEVER = "restarts without a reset: 0"
READY = "mixer stopped · ready"
RUNNING = "MIXER RUNNING"
HELD = "EMERGENCY STOP · button pressed"
LATCHED = "EMERGENCY STOP · reset needed"


def until(s, test, tries=100):
    for _ in range(tries):
        st = s.call("mx.state")
        if test(st):
            return st
        time.sleep(0.1)
    raise AssertionError(st)


def lines(st):
    return [l["line"] for l in st["log"]]


def do(s, tool, line=None, status=None):
    s.call(tool)
    return until(s, lambda st: (line is None or lines(st)[-1:] == [line]) and (status is None or st["status"] == status))


# The rule, over MCP. The server is started by its absolute path from a folder of no meaning.
with Server(["dart", "run", MAIN], cwd="/") as s:
    until(s, lambda st: st["status"] == READY)
    do(s, "mx.start", C + "mixer started", RUNNING)
    do(s, "mx.press", STOPPED_AT_ONCE, HELD)
    do(s, "mx.start", PRESSED_START, HELD)
    do(s, "mx.reset", STILL_PRESSED, HELD)                       # no reset with the button in
    do(s, "mx.release", RELEASED, LATCHED)
    time.sleep(1.5)                                              # released, and it stays stopped
    assert s.call("mx.state")["status"] == LATCHED
    do(s, "mx.start", RESET_FIRST, LATCHED)
    do(s, "mx.reset", RESET, READY)
    time.sleep(1.0)                                              # a reset alone does not start it either
    assert s.call("mx.state")["status"] == READY
    do(s, "mx.start", C + "mixer started", RUNNING)
    do(s, "mx.stop", C + "mixer stopped", READY)
    do(s, "mx.press", C + "emergency stop pressed", HELD)        # pressed while stopped: the same two steps
    do(s, "mx.release", RELEASED, LATCHED)
    do(s, "mx.start", RESET_FIRST, LATCHED)
    st = do(s, "mx.reset", RESET, READY)
    assert st["unreset"] == NEVER, st

# The same on the screen.
ap = AppPlayer()
ap.register_server(SERVER_ID, "Estop Reset", server_dir=SERVER)
ap.restart()
ap.open_server(SERVER_ID)
ap.wait_text("OLD MILL BAKERY · DOUGH MIXER 2")
ap.wait_exact(READY, timeout=20)
ap.tap("Start mixer")
ap.wait_exact(RUNNING, timeout=10)
ap.tap("Stand-in: press the emergency stop")
ap.wait_exact(HELD, timeout=10)
ap.tap("Stand-in: twist it back out")
ap.wait_exact(LATCHED, timeout=10)
ap.tap("Start mixer")
ap.wait_text("refused: reset first · releasing the button does not restart the mixer", timeout=10)
ap.expect_text(LATCHED)
ap.shot(f"{CAP}/01_released_but_no_restart_without_a_reset.png")
ap.tap("Reset")
ap.wait_exact(READY, timeout=10)
ap.tap("Start mixer")
ap.wait_exact(RUNNING, timeout=10)
ap.expect_text(NEVER)
ap.shot(f"{CAP}/02_reset_then_start.png")
print("estop-reset: the emergency stop stopped the mixer at once; twisting the button out left it stopped and a start "
      "was refused until a reset; reset, then start, ran it again")
