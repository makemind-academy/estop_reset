# estop-reset

Someone hits the emergency stop because a hand or a sleeve is in the bowl; a moment later someone else twists the button back out. If that restarts the machine, the button has made things worse. So the mixer's controller itself stays stopped when the button is released. It runs again only after a reset and then a start, each a separate act. It refuses a reset while the button is still pressed, and every refusal says which step is missing. The screen subscribes to `bakery://floor/mixer-2` and shows the controller's own answers, with a count of restarts without a reset, which stays at 0.

| What happens | The controller |
|---|---|
| Emergency stop pressed while running | emergency stop · motor stopped at once |
| Start with the button pressed | refused: the emergency stop is pressed · release it, then reset |
| Reset with the button pressed | refused: the emergency stop is still pressed · release it first |
| Button twisted back out | button released · still stopped · a reset is needed before a start |
| Start before a reset | refused: reset first · releasing the button does not restart the mixer |
| Reset | reset · ready to start (and it does not start by itself) |
| Start | mixer started |

## What is here

- `mixer/mixer.c` — a C stand-in for the mixer's controller, its motor and its emergency-stop button. There is no hardware; the press and twist-out buttons stand in for the real button and are labelled so.
- `mixer_server/` — Dart MCP server (`mcp_server` from pub.dev) that runs the controller, keeps its reports and log as the resource `bakery://floor/mixer-2`, and serves the app's page as a `ui://` resource.
- `estop_reset.mbd/` — the app as a folder of JSON. No build step.
- `captures/` — screenshots taken from AppPlayer by `verify.py`.
- `verify.py`, `verify.sh` — the check.

## Open it in AppPlayer

Build the stand-in once with `cc -O2 -o mixer mixer.c` in `mixer/`. Add a server app with command `dart`, arguments `run <absolute path>/mixer_server/bin/server.dart`. The server finds its own files from where it is, so no working folder is needed.

## Verify

```bash
bash verify.sh
```

Over MCP first, every row of the table and the same two steps after a press while stopped, then on the screen.
