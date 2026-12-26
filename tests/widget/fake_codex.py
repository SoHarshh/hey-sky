#!/usr/bin/env python3
"""A pretend `codex app-server` with made-up figures. Its file name picks what it
does, up to the first dot: "plus.changing" does what "plus" does. Copies are made
by test_widget.sh and by the tests. No network and no account.

If FAKE_CODEX_LOG names a file, each start adds a line to it: the name and the
process number. The tests count those lines to see how often it was run. The
first message it is sent adds a line that begins "asked", so the tests can also
see that one was started and then told nothing."""
import json, os, sys, time

name = os.path.basename(sys.argv[0])
mode = name.split(".")[0]
if os.environ.get("FAKE_CODEX_LOG"):
    with open(os.environ["FAKE_CODEX_LOG"], "a") as log:
        log.write(f"{name} {os.getpid()}\n")

now = int(time.time())
week = {"usedPercent": 36.4, "windowDurationMins": 10080, "resetsAt": now + 3 * 86400}
short = {"usedPercent": 90, "windowDurationMins": 300, "resetsAt": now + 3600}
spend = {"limit": "100", "used": "12"}


def listed(primary, secondary=None, **more):
    """Limits listed under "codex", which says whose they are."""
    return {"rateLimits": {"primary": None, "secondary": None},
            "rateLimitsByLimitId": {"codex": {"primary": primary, "secondary": secondary, **more}}}


def general(primary, secondary=None, **more):
    """Only the general entry. Nothing but its own limitId says whose it is."""
    return {"rateLimits": {"primary": primary, "secondary": secondary, **more}}


answers = {
    "plus": listed(short, week),
    "pro": listed(week),
    "names-itself": general(short, week, limitId="codex"),
    "unnamed": general(short, week),
    "other-limit": general(short, week, limitId="codex_other"),
    "listed-elsewhere": {"rateLimits": None, "rateLimitsByLimitId": {"other": {"primary": week, "secondary": None}}},
    "short-only": listed(short),
    "two-weeks": listed(week, week),
    "old": listed({**week, "resetsAt": now - 60}),
    "bool": listed({**week, "usedPercent": True}),
    "bool-reset": listed({**week, "resetsAt": True}),
    "fraction": listed({**week, "windowDurationMins": 10080.9}),
    "text": listed({**week, "usedPercent": "36.4"}),
    "provider": general(None, None, limitId="codex", individualLimit=spend),
    "provider-week": listed(week, individualLimit=spend),
}
errors = {
    "signed-out": {"code": -32600, "message": "Unauthorized: not logged in"},
    "signed-out-data": {"code": -32603, "message": "request failed", "data": {"status": 401}},
    "error": {"code": -32603, "message": "Internal error"},
}
greeted = False
assert sys.argv[1:] == ["app-server"]


def note_asked():
    if os.environ.get("FAKE_CODEX_LOG"):
        with open(os.environ["FAKE_CODEX_LOG"], "a") as log:
            log.write(f"asked {name} {os.getpid()}\n")


def say(message):
    text = json.dumps(message) + "\n"
    for part in (text[:20], text[20:]): # in pieces, as a pipe may deliver it
        sys.stdout.write(part); sys.stdout.flush(); time.sleep(0.01)


if mode == "ends":
    sys.exit(1)
if mode == "deaf":
    time.sleep(60)
for number, line in enumerate(sys.stdin):
    if number == 0:
        note_asked()
    message = json.loads(line)
    if "jsonrpc" in message:
        sys.exit("must not be sent")
    if message["method"] == "initialize":
        say({"id": message["id"], "result": {}})
        say({"method": "configWarning", "params": {}})
    elif message["method"] == "initialized":
        greeted = True
    elif message["method"] == "account/rateLimits/read" and greeted:
        say({"method": "account/rateLimits/updated", "params": {}})
        if mode in errors:
            say({"id": message["id"], "error": errors[mode]})
        elif mode == "garbled":
            print("not json", flush=True); sys.exit(0)
        else:
            say({"id": message["id"], "result": answers[mode]})
