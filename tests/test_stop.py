"""Tests copies of simple/stop.applescript and simple/start.applescript against a
pretend Skydive. It never looks for, opens or quits the real Skydive or ChatGPT.

    python3 -B tests/test_stop.py              every case, mostly four at a time
    python3 -B tests/test_stop.py stop_twice_at_once

Needs Apple's developer tools, and Accessibility plus Automation (System Events)
for the app that runs it. Everything it makes is in a temporary folder that it
deletes. HEY_SKY_START=start-next.applescript tests that launcher instead, with
its switches turned on in the copy. The pretend app has a random name and no window or Dock icon.

The copies differ from the originals only in the replacements listed below. If
one of those lines isn't found exactly once, nothing runs.
"""
import os, plistlib, secrets, shutil, signal, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

START_FILE = os.environ.get("HEY_SKY_START", "start.applescript")
SIMPLE = Path(__file__).resolve().parent.parent / "simple"
BUILD = Path(tempfile.mkdtemp(prefix="hey-sky-test-")).resolve()
NAME = f"Quiet {secrets.token_hex(6)}"
APP = BUILD / f"{NAME}.app"
PROGRAM = APP / "Contents/MacOS" / NAME
RECORDS, EVENTS = BUILD / "records", BUILD / "events.log"
SAVED = "$HOME/Library/Application Support/Hey Sky"
NOTE = 'do shell script "echo note >> {}"'.format(EVENTS)

BOTH = [('property skydiveName : "Skydive"', f'property skydiveName : "{NAME}"', 1)]
STOP = BOTH + [
    (SAVED, str(RECORDS), 2),
    ('display notification outcome with title "Stop Skydive"', NOTE, 1),
    # Could make macOS show a permission request, so it is only noted here.
    ("tell application skydiveName to quit", f'do shell script "echo quit command >> {EVENTS}"', 1),
]
START = BOTH + [
    (SAVED, str(RECORDS), 2),
    ('display notification outcome with title "Hey Sky"', NOTE, 1),
    ('property chatName : "ChatGPT"', 'property chatName : "Finder"', 1), # always open
    ('property openSkydiveWith : "-a Skydive"', f"property openSkydiveWith : \"-g '{APP}'\"", 1),
]

if START_FILE == "start-next.applescript":
    START += [(f"property {name} : false", f"property {name} : true", 1) for name in ("allowOpen", "allowPress")]


def make_copy(source, changes):
    text = (SIMPLE / source).read_text()
    for old, new, times in changes:
        assert text.count(old) == times, f"{source}: found {text.count(old)} of {old!r}"
        text = text.replace(old, new)
    code = "\n".join(line.split("--")[0] for line in text.splitlines())
    for word in ('"Skydive"', '"ChatGPT"', "Application Support", "display notification"):
        assert word not in code, f"{word} is still in the copy of {source}"
    copy = BUILD / ("stop.applescript" if source == "stop.applescript" else "start.applescript")
    copy.write_text(text)
    subprocess.run(["osacompile", "-o", copy.with_suffix(".scpt"), copy], check=True)


def build():
    PROGRAM.parent.mkdir(parents=True)
    (APP / "Contents/Info.plist").write_bytes(plistlib.dumps({
        "CFBundleIdentifier": "local.scripttest." + NAME.split()[1], "CFBundleName": NAME,
        "CFBundleExecutable": NAME, "CFBundlePackageType": "APPL", "LSUIElement": True}))
    source = Path(__file__).with_name("QuietApp.swift")
    subprocess.run(["swiftc", "-o", PROGRAM, source], check=True)
    subprocess.run(["codesign", "--force", "--sign", "-", APP], check=True, capture_output=True)
    make_copy("stop.applescript", STOP)
    make_copy(START_FILE, START)


def running():
    lines = subprocess.run(["ps", "-axww", "-o", "pid=,comm="], capture_output=True, text=True).stdout
    return [int(l.split(None, 1)[0]) for l in lines.splitlines() if l.endswith(str(PROGRAM))]


def begin(script):
    return subprocess.Popen(["osascript", BUILD / f"{script}.scpt", "t", "t"],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def finish(process):
    return process.communicate(timeout=90)[0].strip()


def open_app(options=""):
    (BUILD / "options.txt").write_text(options)
    before = count("launched")
    subprocess.run(["open", "-g", APP], check=True)
    deadline = time.time() + 15
    while count("launched") == before:
        assert time.time() < deadline, "the pretend app didn't open"
        time.sleep(0.05)


def count(event):
    return EVENTS.read_text().splitlines().count(event) if EVENTS.exists() else 0


def check(condition, problem):
    if not condition:
        raise AssertionError(f"{problem}; events: {EVENTS.read_text().split(chr(10)) if EVENTS.exists() else []}")


def stop_an_open_app():
    open_app("voice=on")
    result = finish(begin("stop"))
    check(result == "SUCCESS: Skydive has quit." and not running(), result)
    check(count("asked to quit") == 1 and count("note") == 0, "one quiet request")


def stop_with_nothing_open():
    result = finish(begin("stop"))
    check(result.startswith("NOTHING") and count("launched") == 0, result)


def stop_twice_at_once():
    open_app()
    results = [finish(p) for p in [begin("stop"), begin("stop")]]
    check(not running() and count("launched") == 1, results)
    check(all(r.startswith(("SUCCESS", "NOTHING")) for r in results), results)


def slow_to_quit():
    open_app("quit=slow")
    result = finish(begin("stop"))
    check(result.startswith("SUCCESS") and not running(), result)


def refuses_to_quit():
    open_app("quit=refuse")
    result = finish(begin("stop"))
    check(result.startswith("FAILED") and running(), result)
    check(count("asked to quit") <= 3 and 1 <= count("quit command") <= 3, "three requests at most, with the backup")


def records_cannot_be_saved():
    RECORDS.write_text("a file where the folder should be")
    open_app()
    result = finish(begin("stop"))
    check(result.startswith("UNKNOWN") and not running(), result)


def new_start_during_the_watch_is_left_alone():
    open_app("voice=on")
    stop = begin("stop")
    while running():
        time.sleep(0.05)
    time.sleep(1.2)
    result = finish(begin("start"))
    stopped = finish(stop)
    time.sleep(2)
    check(result.startswith("SUCCESS") and running(), f"{result} / {stopped}")
    check(stopped.startswith("SUCCESS") and count("asked to quit") == 1, stopped)


def stop_during_a_launch(wait):
    def case():
        (BUILD / "options.txt").write_text("voice=on")
        start = begin("start")
        time.sleep(wait)
        stopped, started = finish(begin("stop")), finish(start)
        time.sleep(1)
        check(not running(), f"{stopped} / {started}")
    case.__name__ = f"stop_{wait}s_into_a_launch"
    return case


def start_after_a_stop():
    finish(begin("stop"))
    time.sleep(1.2)
    result = finish(begin("start"))
    check(result.startswith("SUCCESS") and running(), result)


CASES = [stop_an_open_app, stop_with_nothing_open, stop_twice_at_once, slow_to_quit, refuses_to_quit,
         records_cannot_be_saved, new_start_during_the_watch_is_left_alone, start_after_a_stop]
CASES += [stop_during_a_launch(wait) for wait in (0, 0.25, 0.5, 0.75, 1, 1.5, 2, 3)]


def fresh():
    for pid in running():
        os.kill(pid, signal.SIGTERM)
    deadline = time.time() + 10
    while running():
        assert time.time() < deadline
        time.sleep(0.05)
    for item in (RECORDS, EVENTS, BUILD / "options.txt"):
        shutil.rmtree(item) if item.is_dir() else item.unlink(missing_ok=True)


# Reads the menu for 10 seconds. With other cases running, the service that reads
# menus has stalled for longer than that (error -1712).
ALONE = [start_after_a_stop]


def run_one(name):
    """Builds its own pretend app, with its own name and folder."""
    case = next(case for case in CASES if case.__name__ == name)
    try:
        build()
        fresh()
        case()
        print(f"PASS  {name}")
    except (AssertionError, subprocess.SubprocessError) as problem:
        sys.exit(f"FAIL  {name}: {problem}")
    finally:
        fresh()
        shutil.rmtree(BUILD, ignore_errors=True)


def run_all():
    BUILD.rmdir()

    def separately(case):
        done = subprocess.run([sys.executable, "-B", __file__, case.__name__], capture_output=True, text=True)
        print((done.stdout + done.stderr).strip(), flush=True)
        return done.returncode == 0

    with ThreadPoolExecutor(4) as pool:
        results = list(pool.map(separately, [case for case in CASES if case not in ALONE]))
    results += map(separately, ALONE)
    print(f"{sum(results)} of {len(results)} passed.")
    sys.exit(not all(results))


if __name__ == "__main__":
    run_one(sys.argv[1]) if sys.argv[1:] else run_all()
