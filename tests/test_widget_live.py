"""Runs a copy of the real widget and watches how its window behaves while a
pretend Skydive opens and quits. The real Skydive isn't used.

    sh widget/build.sh && python3 -B tests/test_widget_live.py

A small square shows at the top right for about 30 seconds. Needs Accessibility
for the app that runs it, to press the widget's own buttons. The copy has its
own name, identifier and settings, and all of them are deleted at the end.
"""
import json, os, plistlib, secrets, shutil, signal, subprocess, tempfile, time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORK = Path(tempfile.mkdtemp(prefix="hey-sky-widget-")).resolve()
KEY = secrets.token_hex(4)
WIDGET, QUIET = WORK / f"Widget {KEY}.app", WORK / f"Quiet {KEY}.app"
WIDGET_ID, QUIET_ID = f"local.scripttest.widget.{KEY}", f"local.scripttest.quiet.{KEY}"
WINDOWS = """ObjC.import('CoreGraphics'); ObjC.import('AppKit');
function run(a) {
  const all = ObjC.deepUnwrap($.CFBridgingRelease ? ObjC.castRefToObject($.CGWindowListCopyWindowInfo(1, 0)) : []);
  const mine = all.filter(w => w.kCGWindowOwnerPID == a[0]);
  return JSON.stringify({windows: mine, front: $.NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier});
}"""


def sh(*parts, ok=True):
    return subprocess.run([str(p) for p in parts], check=ok, capture_output=True, text=True).stdout.strip()


def sign_with(app, **changes):
    file = app / "Contents/Info.plist"
    plist = plistlib.loads(file.read_bytes()) | changes
    file.write_bytes(plistlib.dumps(plist))
    sh("codesign", "--force", "--sign", "-", app)


def build():
    shutil.copytree(ROOT / "build/Hey Sky Usage.app", WIDGET)
    sign_with(WIDGET, CFBundleIdentifier=WIDGET_ID, CFBundleName=WIDGET.stem, HeySkyWatchedApp=QUIET_ID)
    (QUIET / "Contents/MacOS").mkdir(parents=True)
    sh("swiftc", "-o", QUIET / "Contents/MacOS" / QUIET.stem, ROOT / "tests/QuietApp.swift")
    (QUIET / "Contents/Info.plist").write_bytes(plistlib.dumps({
        "CFBundleIdentifier": QUIET_ID, "CFBundleName": QUIET.stem, "CFBundleExecutable": QUIET.stem,
        "CFBundlePackageType": "APPL", "LSUIElement": True}))
    sign_with(QUIET)


def pids(app):
    lines = sh("ps", "-axww", "-o", "pid=,comm=").splitlines()
    return [int(l.split(None, 1)[0]) for l in lines if str(app) in l]


def end(app):
    for pid in pids(app):
        os.kill(pid, signal.SIGTERM)
    until(lambda: not pids(app), "didn't end")


def look():
    pid = pids(WIDGET)
    found = json.loads(sh("osascript", "-l", "JavaScript", "-e", WINDOWS, pid[0] if pid else 0))
    shown = [w for w in found["windows"] if w["kCGWindowAlpha"] > 0.01]
    return shown[0] if shown else None, found["front"]


def until(condition, problem, limit=8):
    deadline = time.time() + limit
    while not condition():
        if time.time() > deadline:
            raise AssertionError(problem)
        time.sleep(0.05)


def full():
    window = look()[0]
    return bool(window) and window["kCGWindowAlpha"] > 0.99


def press(symbol):
    # Opening it again, in front, selects it, which shows its buttons.
    sh("open", WIDGET)
    time.sleep(0.8)
    sh("osascript", "-e", f'''with timeout of 5 seconds
tell application "System Events" to tell (first application process whose unix id is {pids(WIDGET)[0]})
set things to entire contents of window 1
repeat with i from 1 to count things
set thing to item i of things
try
if value of attribute "AXIdentifier" of thing is "{symbol}" then
perform action "AXPress" of thing
return "pressed"
end if
end try
end repeat
error "no button"
end tell
end timeout''')


def passed(name):
    print("PASS ", name, flush=True)


def main():
    build()
    front = look()[1]
    sh("open", "-g", WIDGET)
    until(full, "never showed")
    window, now_front = look()
    assert now_front == front, "it took the front from another app"
    passed("opens at " + str({k: round(v) for k, v in window["kCGWindowBounds"].items()}) + " without taking the front")

    press("xmark")
    until(lambda: not look()[0], "didn't close")
    assert pids(WIDGET), "closing ended it"
    passed("closes, and keeps running")

    front = look()[1]
    began = time.time()
    sh("open", "-g", QUIET)
    until(lambda: look()[0], "didn't come back")
    first = time.time() - began
    until(full, "didn't finish appearing")
    assert look()[1] == front, "it took the front from another app"
    passed(f"appears by itself when the app opens: seen after {first:.1f}s, complete after {time.time() - began:.1f}s")

    end(QUIET)
    until(lambda: not look()[0], "stayed")
    passed("leaves by itself when the app quits")

    sh("open", "-g", QUIET)
    until(full, "didn't come back")
    press("xmark")
    until(lambda: not look()[0], "didn't close")
    time.sleep(2)
    assert pids(QUIET), "the pretend app had ended"
    assert not look()[0], f"the widget came back: {look()[0]}"
    passed("closing it leaves the app running, and it stays closed")

    sh("open", "-g", WIDGET)
    until(full, "didn't reopen")
    end(QUIET)
    time.sleep(2)
    assert full(), "left although opened by hand"
    passed("reopens by hand, and then stays when the app quits")

    press("minus")
    time.sleep(1)
    assert full()
    passed("minimizes")

    sh("osascript", "-e", f'tell application "System Events" to set position of window 1 of '
       f'(first application process whose unix id is {pids(WIDGET)[0]}) to {{300, 260}}')
    time.sleep(0.5)
    before = look()[0]["kCGWindowBounds"]
    end(WIDGET)
    sh("open", "-g", WIDGET)
    until(full, "didn't show")
    assert look()[0]["kCGWindowBounds"] == before and before["X"] == 300, (before, look()[0]["kCGWindowBounds"])
    passed("moves, and remembers where after quitting")
    print("All passed.")


try:
    main()
finally:
    for app in (WIDGET, QUIET):
        end(app)
    sh("defaults", "delete", WIDGET_ID, ok=False)
    shutil.rmtree(WORK, ignore_errors=True)
