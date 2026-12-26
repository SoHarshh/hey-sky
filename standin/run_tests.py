"""Tests copies of the candidate scripts against Tandem Test, a pretend app.

STATUS: source for review. An earlier version was built once. This version has
never been built, and no version has run a test.

    python3 -B standin/run_tests.py build
    python3 -B standin/run_tests.py run --session-ended
    python3 -B standin/run_tests.py clean

Everything it makes goes in standin/build. The candidate is only read. The
copies act only on the pretend app at its exact path, and keep their records in
standin/build/records. Uses only Python's standard library, and no network.

Each build gives the pretend app a new random name and identifier, so nothing
else on the Mac can share them. If anything doesn't match, it stops.
"""
import difflib
import hashlib
import json
import os
import secrets
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
CANDIDATE = HERE.parent / "candidate"
BUILD = HERE / "build"
MARKER = BUILD / "made-by-run_tests"
RECORDS = BUILD / "records"
OPTIONS = BUILD / "options.txt"
EVENTS = BUILD / "events.log"
RESULTS = BUILD / "results.txt"
MANIFEST = BUILD / "manifest.json"

BASE_NAME = "Tandem Test"
BASE_ID = "local.scripttest.tandem"
# New for each build. 48 random bits, so a clash isn't realistic.
NAME = f"{BASE_NAME} {secrets.token_hex(6)}"
if sys.argv[1:] != ["build"] and MANIFEST.exists():
    NAME = json.loads(MANIFEST.read_text())["name"]
APP = BUILD / f"{NAME}.app"
PROGRAM = APP / "Contents" / "MacOS" / NAME

# Each text must appear exactly once in the candidate, or the build stops.
FOR_BOTH = [
    ('property skydiveName : "Skydive"', f'property skydiveName : "{NAME}"'),
    ("$HOME/Library/Application Support/Hey Sky/", f"{RECORDS}/"),
]
FOR_START = FOR_BOTH + [
    # Always running, and only looked for. Skips the step that opens ChatGPT.
    ('property chatName : "ChatGPT"', 'property chatName : "Finder"'),
    ('with title "Hey Sky"', 'with title "TEST start"'),
    # Opens by exact path. The candidate opens by name.
    (
        '"/usr/bin/open -a " & quoted form of skydiveName',
        f'"/usr/bin/open -a " & quoted form of "{APP}"',
    ),
    # Checks the program's path just before the press.
    (
        "on pressStart(theID)\n",
        "on pressStart(theID)\n"
        f'\tif (do shell script "/bin/ps -ww -o comm= -p " & theID) is not "{PROGRAM}"'
        ' then giveUp("The target is not the test app.")\n',
    ),
]
FOR_STOP = FOR_BOTH + [
    ('with title "Stop Skydive"', 'with title "TEST stop"'),
    # Quits by exact path, and only if that program is running. grep fails when
    # it finds none, which skips the quit.
    (
        "\t\tignoring application responses\n\t\t\ttell application skydiveName to quit\n",
        f'\t\tdo shell script "/bin/ps -axww -o comm= | /usr/bin/grep -Fx " & quoted form of "{PROGRAM}"\n'
        f'\t\tset testApp to "{APP}"\n'
        "\t\tignoring application responses\n\t\t\ttell application testApp to quit\n",
    ),
]
PRESS = ("property allowPress : false", "property allowPress : true")
OPEN = ("property allowOpen : false", "property allowOpen : true")
QUIT = ("property allowQuit : false", "property allowQuit : true")

COPIES = {
    "start-dry": ("start.applescript", FOR_START),
    "start-press": ("start.applescript", FOR_START + [PRESS]),
    "start-full": ("start.applescript", FOR_START + [PRESS, OPEN]),
    "stop-dry": ("stop.applescript", FOR_STOP),
    "stop-real": ("stop.applescript", FOR_STOP + [QUIT]),
}
# None of these may be left in a copy.
FORBIDDEN = ['"Skydive"', '"ChatGPT"', "Application Support", "tell application skydiveName"]


class Failed(Exception):
    pass


# Build


def fingerprint(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources():
    files = [CANDIDATE / "start.applescript", CANDIDATE / "stop.applescript"]
    files += [HERE / "TandemTest.swift", HERE / "Info.plist", HERE / "run_tests.py"]
    return {file.name: fingerprint(file) for file in files}


def built_files():
    files = [BUILD / f"{name}.scpt" for name in COPIES]
    files += [PROGRAM, APP / "Contents" / "Info.plist"]
    return {str(file.relative_to(BUILD)): fingerprint(file) for file in files}


def check_target():
    """Stops unless the build is intact and nothing else has the app's name."""
    try:
        manifest = json.loads(MANIFEST.read_text())
        intact = manifest["sources"] == sources() and manifest["built"] == built_files()
    except (OSError, ValueError, KeyError):
        intact = False
    if not intact:
        sys.exit("Stopped: the build is missing, old or changed. Build again.")
    for path in running_programs().values():
        if NAME in path and path != str(PROGRAM):
            sys.exit("Stopped: another program has the test app's name.")


def test_copy(source, changes):
    text = (CANDIDATE / source).read_text()
    for old, new in changes:
        if text.count(old) != 1:
            sys.exit(f"Stopped: expected exactly one {old!r} in {source}.")
        text = text.replace(old, new)
    for word in FORBIDDEN:
        if word in text:
            sys.exit(f"Stopped: {word} is still in the copy of {source}.")
    return text


def build():
    if any(character in str(BUILD) for character in '"$`\\'):
        sys.exit("Stopped: the folder path has a character the scripts can't quote.")
    clean()
    BUILD.mkdir()
    MARKER.touch()

    differences = []
    for name, (source, changes) in COPIES.items():
        text = test_copy(source, changes)
        copy = BUILD / f"{name}.applescript"
        copy.write_text(text)
        original = (CANDIDATE / source).read_text().splitlines(keepends=True)
        differences += difflib.unified_diff(
            original, text.splitlines(keepends=True), source, copy.name, n=0
        )
        command("/usr/bin/osacompile", "-o", BUILD / f"{name}.scpt", copy)
    (BUILD / "copies.diff").write_text("".join(differences))

    PROGRAM.parent.mkdir(parents=True)
    plist = (HERE / "Info.plist").read_text()
    plist = plist.replace(BASE_ID, f"{BASE_ID}.{NAME.split()[-1]}").replace(BASE_NAME, NAME)
    (APP / "Contents" / "Info.plist").write_text(plist)
    target = f"{os.uname().machine}-apple-macos26.0"
    command("/usr/bin/swiftc", "-target", target, "-o", PROGRAM, HERE / "TandemTest.swift")
    command("/usr/bin/codesign", "--force", "--sign", "-", APP)
    # Written last, so an unfinished build can't be run.
    manifest = {"name": NAME, "sources": sources(), "built": built_files()}
    MANIFEST.write_text(json.dumps(manifest, indent=2))
    print("Built. Read standin/build/copies.diff before running the tests.")


def command(*parts):
    subprocess.run([str(part) for part in parts], check=True)


# The pretend app


def running_programs():
    """Maps process ID to program path."""
    listing = subprocess.run(
        ["/bin/ps", "-axww", "-o", "pid=,comm="],
        check=True, capture_output=True, text=True,
    ).stdout
    pairs = (line.split(None, 1) for line in listing.splitlines())
    return {int(pair[0]): pair[1].strip() for pair in pairs if len(pair) == 2}


def app_ids():
    """Only ever matches programs inside standin/build."""
    return [
        pid for pid, path in running_programs().items() if path.startswith(f"{BUILD}/")
    ]


def close_app():
    for pid in app_ids():
        os.kill(pid, signal.SIGTERM)
    wait_for(lambda: not app_ids(), 10, "Tandem Test did not close")


def set_options(**options):
    OPTIONS.write_text("".join(f"{name}={value}\n" for name, value in options.items()))


def open_app(**options):
    set_options(**options)
    before = count("ready")
    command("/usr/bin/open", APP)
    wait_for(lambda: count("ready") > before, 20, "Tandem Test did not open")


def events():
    return EVENTS.read_text().splitlines() if EVENTS.exists() else []


def count(event):
    return events().count(event)


def voice_is_on():
    """Pretend voice, for apps opened with voice off."""
    changes = [event for event in events() if event.startswith("voice ")]
    return bool(changes) and changes[-1] == "voice on"


# Scripts and checks


def begin(name):
    return subprocess.Popen(
        ["/usr/bin/osascript", str(BUILD / f"{name}.scpt"), "test", "test"],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
    )


def finish(process):
    try:
        output, problem = process.communicate(timeout=150)
    except subprocess.TimeoutExpired:
        process.kill()
        raise Failed("a script took longer than 150 seconds")
    if process.returncode:
        raise Failed(f"a script stopped with an error: {problem.strip()}")
    return output.strip()


def run_script(name):
    return finish(begin(name))


def wait_for(condition, limit, problem):
    deadline = time.monotonic() + limit
    while not condition():
        if time.monotonic() > deadline:
            raise Failed(problem)
        time.sleep(0.1)


def expect(condition, problem):
    if not condition:
        raise Failed(problem)


def expect_result(result, beginning):
    expect(result.startswith(beginning), f"expected {beginning!r}, got {result!r}")


# Cases that must pass


def dry_run_reads_without_acting():
    open_app()
    expect_result(run_script("start-dry"), "DRY RUN: would press Start Voice")
    expect_result(run_script("stop-dry"), "DRY RUN: would cancel")
    expect(count("press") == 0 and app_ids(), "a dry run did something")


def dry_run_does_not_open_the_app():
    expect_result(run_script("start-dry"), "DRY RUN: would open")
    expect(not app_ids(), "a dry run opened the app")


def stop_quits_the_app():
    open_app()
    expect_result(run_script("stop-real"), "SUCCESS")
    expect(not app_ids(), "the app is still open")


def stop_with_nothing_open():
    expect_result(run_script("stop-real"), "UNKNOWN: No Skydive was found")
    time.sleep(5)
    expect(count("launched") == 0, "stop opened the app")


def stop_says_so_when_the_app_refuses():
    open_app(quit="refuse")
    expect_result(run_script("stop-real"), "FAILED")
    expect(app_ids(), "the app closed, so this case proved nothing")


def start_presses_once():
    open_app()
    expect_result(run_script("start-press"), "SUCCESS")
    expect(count("press") == 1 and voice_is_on(), "expected one press and voice on")


def start_leaves_voice_alone_when_on():
    open_app(voice="on")
    expect_result(run_script("start-press"), "SUCCESS")
    expect(count("press") == 0, "it pressed although voice was on")


def start_refuses_an_unclear_menu():
    for menu in ("both", "neither"):
        open_app(menu=menu)
        expect_result(run_script("start-press"), "FAILED")
        expect(count("press") == 0, f"it pressed with a menu offering {menu}")
        close_app()


def two_starts_press_once():
    open_app()
    both = [begin("start-press"), begin("start-press")]
    results = [finish(process) for process in both]
    expect(any(r.startswith("SUCCESS") for r in results), f"neither worked: {results}")
    expect(count("press") == 1 and voice_is_on(), f"wrong presses: {results}")


def cold_start_opens_once():
    expect_result(run_script("start-full"), "SUCCESS")
    expect(count("launched") == 1 and count("press") == 1, "expected one launch and press")
    expect(voice_is_on(), "voice is off")


def cold_start_with_voice_already_on():
    set_options(voice="on")
    expect_result(run_script("start-full"), "SUCCESS")
    expect(count("press") == 0, "it pressed although voice was on")


def cold_start_waits_for_a_slow_menu():
    set_options(menuDelay=8)
    expect_result(run_script("start-full"), "SUCCESS")
    expect(count("press") == 1 and voice_is_on(), "expected one press and voice on")


def app_opened_by_someone_else_first():
    start = begin("start-full")
    time.sleep(1.5)
    open_app()
    expect_result(finish(start), "SUCCESS")
    expect(count("launched") == 1 and count("press") == 1, "expected one launch and press")


def stop_during_a_cold_start():
    for delay in (0.5, 2, 4, 6, 8, 10):
        start = begin("start-full")
        time.sleep(delay)
        stop_result = run_script("stop-real")
        start_result = finish(start)
        time.sleep(5)
        expect(
            not app_ids(),
            f"open after a stop at {delay} seconds: {start_result!r}, {stop_result!r}",
        )
        new_records(f"stop-at-{delay}")


def recovers_after_an_unconfirmed_press():
    open_app(press="nothing")
    expect_result(run_script("start-press"), "UNKNOWN")
    expect_result(run_script("start-press"), "FAILED: Another start")
    expect(count("press") == 1, "it pressed again without a stop")
    expect_result(run_script("stop-real"), "SUCCESS")
    open_app()
    expect_result(run_script("start-press"), "SUCCESS")


def recovers_after_a_killed_start():
    open_app()
    start = begin("start-press")
    wait_for(lambda: list(RECORDS.glob("*/run-1")), 20, "the start took no turn")
    start.kill()
    start.communicate()
    expect(not list(RECORDS.glob("*/voice-1")), "killed too late; run this again")
    expect_result(run_script("start-press"), "FAILED: Another start")
    expect_result(run_script("stop-real"), "SUCCESS")
    open_app()
    expect_result(run_script("start-press"), "SUCCESS")


# Known gaps. These show the danger is real, so they never count as passes.


def voice_changes_just_before_the_press():
    open_app(press="race")
    result = run_script("start-press")
    expect(count("press") == 1 and not voice_is_on(), "the danger did not appear")
    expect_result(result, "UNKNOWN")


def menu_is_out_of_date():
    open_app(voice="on", menu="stale")
    result = run_script("start-press")
    expect(count("press") == 1 and not voice_is_on(), "the danger did not appear")
    expect_result(result, "UNKNOWN")


MUST_PASS = [
    dry_run_reads_without_acting,
    dry_run_does_not_open_the_app,
    stop_quits_the_app,
    stop_with_nothing_open,
    stop_says_so_when_the_app_refuses,
    start_presses_once,
    start_leaves_voice_alone_when_on,
    start_refuses_an_unclear_menu,
    two_starts_press_once,
    cold_start_opens_once,
    cold_start_with_voice_already_on,
    cold_start_waits_for_a_slow_menu,
    app_opened_by_someone_else_first,
    stop_during_a_cold_start,
    recovers_after_an_unconfirmed_press,
    recovers_after_a_killed_start,
]
KNOWN_GAPS = [voice_changes_just_before_the_press, menu_is_out_of_date]


# Running


def new_records(finished_case):
    """Sets the last case's records and log aside, so each case starts fresh."""
    kept = BUILD / "kept" / finished_case
    kept.mkdir(parents=True, exist_ok=True)
    for item in (RECORDS, EVENTS):
        if item.exists():
            item.rename(kept / item.name)


def report(line):
    print(line, flush=True)
    with RESULTS.open("a") as file:
        file.write(line + "\n")


def run():
    check_target()
    if any(Path(path).name == "Skydive" for path in running_programs().values()):
        sys.exit("Stopped: Skydive is running. End your session first.")

    shutil.rmtree(BUILD / "kept", ignore_errors=True)
    RESULTS.write_text(
        f"{time.strftime('%Y-%m-%d %H:%M')}\n{json.dumps(sources(), indent=2)}\n"
    )
    # The first launch of a new app can be slow, so it isn't part of a case.
    close_app()
    open_app()
    close_app()
    new_records("first-open")

    for case in MUST_PASS + KNOWN_GAPS:
        gap = case in KNOWN_GAPS
        check_target()
        set_options()
        try:
            case()
        except Failed as problem:
            report(f"FAIL  {case.__name__}: {problem}")
            report("Stopped at the first failure.")
            sys.exit(1)
        finally:
            close_app()
        report(f"{'GAP ' if gap else 'PASS'}  {case.__name__}")
        new_records(case.__name__)
    report(f"{len(MUST_PASS)} passed. {len(KNOWN_GAPS)} known gaps are still open.")


def clean():
    if not BUILD.exists():
        return
    if BUILD.is_symlink() or not MARKER.exists():
        sys.exit("Stopped: standin/build wasn't made by this script.")
    close_app()
    shutil.rmtree(BUILD)


if __name__ == "__main__":
    if sys.argv[1:] == ["build"]:
        build()
    elif sys.argv[1:] == ["run", "--session-ended"]:
        run()
    elif sys.argv[1:] == ["clean"]:
        clean()
    else:
        sys.exit(__doc__)
