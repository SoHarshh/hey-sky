"""Runs a copy of Sky against a pretend Skydive. The real one isn't used.

    python3 -B tests/test_sky_live.py          opening and closing
    python3 -B tests/test_sky_live.py pause    Skydive's pause at half the allowance
    python3 -B tests/test_sky_live.py order    requests that overtake each other
    python3 -B tests/test_sky_live.py resume   "Sky, are you there?" and "Are you there?"
    python3 -B tests/test_sky_live.py again    a phrase said again while Sky is still at work

Each takes a minute or two and shows a small square at the top right. The copy
opens the pretend app in the background, so it never takes the keyboard. The copy has a
random name and identifier, listens to spoken sound files and not a microphone,
and is started directly rather than by macOS, so it borrows this program's
permissions. That means these are NOT tested: the real microphone, and macOS's
permission requests. Everything made is deleted at the end.
"""
import json, os, plistlib, signal, subprocess, sys, time, wave
import test_stop as pretend
from test_stop import BUILD, EVENTS, count, open_app, running

KEY = pretend.NAME.split()[1]
SKY, SKY_ID = BUILD / f"Sky {KEY}.app", f"local.scripttest.sky.{KEY}"
ROOT = pretend.SIMPLE.parent
WINDOWS = """ObjC.import('CoreGraphics'); ObjC.import('AppKit');
function run(a) {
  const all = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo(1, 0)));
  return JSON.stringify([all.some(w => w.kCGWindowOwnerPID == a[0] && w.kCGWindowAlpha > 0.9),
                         $.NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier]);
}"""
RESUME, ASK = "Sky, are you there?", "Are you there?"
RECORD = BUILD / "Sky.log"
sky = None


def sh(*parts):
    done = subprocess.run([str(p) for p in parts], capture_output=True, text=True)
    assert done.returncode == 0, done.stderr
    return done.stdout.strip()


def look():
    return json.loads(sh("osascript", "-l", "JavaScript", "-e", WINDOWS, sky.pid))


def shows():
    return look()[0]


def until(condition, problem, limit=15):
    deadline = time.time() + limit
    while not condition():
        assert time.time() < deadline, f"{problem}; events: {EVENTS.read_text().split() if EVENTS.exists() else []}"
        time.sleep(0.1)


def say(text):
    subprocess.run(["say", "-v", "Samantha", "-r", "175", "-o", BUILD / "say.wav", "--data-format=LEI16@16000", text], check=True)
    with wave.open(str(BUILD / "say.wav")) as sound:
        samples = sound.readframes(sound.getnframes())
    (BUILD / "said.tmp").write_bytes(bytes(16000) + samples + bytes(32000))
    (BUILD / "said.tmp").rename(BUILD / "say.raw")


def launch(options="voice=on"):
    global sky
    (BUILD / "options.txt").write_text(options)
    sky = subprocess.Popen([SKY / "Contents/MacOS" / SKY.stem], stderr=subprocess.DEVNULL,
                           env=os.environ | {"SKY_RECORD": str(RECORD)})


def record(*parts):
    """How many lines of the copy's own record hold all of these."""
    lines = RECORD.read_text().splitlines() if RECORD.exists() else []
    return sum(all(part in line for part in parts) for line in lines)


def open_again():
    sh("open", "-g", SKY)


def quit_sky():
    sh("osascript", "-l", "JavaScript", "-e",
       f"ObjC.import('AppKit'); $.NSRunningApplication.runningApplicationWithProcessIdentifier({sky.pid}).terminate")


def in_square(script):
    return sh("osascript", "-e", f'''with timeout of 5 seconds
tell application "System Events" to tell (first application process whose unix id is {sky.pid})
set things to entire contents of window 1
repeat with i from 1 to count things
set thing to item i of things
if role of thing is "AXStaticText" then
{script}
end if
end repeat
end tell
end timeout''')


def says(text):
    try:
        return text in in_square("return value of thing")
    except AssertionError:
        return False # The text changed while it was being read. Look again.


def opens_and_starts():
    launch()
    until(running, "didn't open it")
    until(shows, "no square")
    until(lambda: says("Unavailable"), "message stayed", 6)
    assert count("launched") == 1 and count("press") == 0


def opening_again_changes_nothing():
    front = look()[1]
    open_again(); open_again()
    time.sleep(3)
    assert count("launched") == 1 and count("press") == 0 and count("asked to quit") == 0
    assert look()[1] == front, "took the front"


def closing_the_square_leaves_it_running():
    in_square('''repeat with j from 1 to count (actions of thing)
if name of action j of thing starts with "Name:Close" then
perform action j of thing
return "closed"
end if
end repeat''')
    until(lambda: not shows(), "still showing")
    time.sleep(3)
    assert not shows(), "came back by itself"
    assert running() and sky.poll() is None and count("asked to quit") == 0
    open_again()
    until(shows, "didn't come back")


def close_sky_by_voice():
    RECORD.write_text("")
    say("Close Sky")
    until(lambda: not running(), "still open")
    until(lambda: not shows(), "square stayed")
    assert sky.poll() is None, "Sky must keep listening"
    assert count("asked to quit") == 1
    # The record says what was heard and what was done about it, in order.
    until(lambda: record("launcher: close done after"), "the record doesn't say the close ended", 10)
    assert record(": close, passed on") == 1 and record("launcher: close asked") == 1
    assert record("launcher: asked Skydive to quit, time 1") == 1 and record("launcher: Skydive gone", "s after") == 1
    assert record("launcher: says: Closing Skydive…") == 1


def ordinary_speech_opens_nothing():
    for text in ("Open Safari", "The open sky was so blue", "Okay, close the door"):
        say(text)
        time.sleep(2.5)
    assert not running() and count("launched") == 1, "opened it"


def open_sky_by_voice():
    front = look()[1]
    began = time.time()
    RECORD.write_text("")
    say("Open Sky")
    until(running, "didn't open")
    print(f"      opened {time.time() - began:.1f} s after the phrase was handed over, including making it")
    until(shows, "no square")
    assert count("launched") == 2 and count("press") == 0
    until(lambda: record("launcher: open done after") == 1, "the record doesn't say the open ended", 20)
    assert record("burst ", ": open, passed on") == 1 and record("launcher: open asked") == 1
    assert record("launcher: Skydive is running") == 1 and record("launcher: voice is on") == 1
    assert record("pressing") == 0


def ordinary_speech_does_nothing():
    for text in ("Close the door", "Open Safari", "I told her to open sky and then close sky, but she was not listening"):
        say(text)
        time.sleep(2.5)
    assert running() and count("launched") == 2 and count("asked to quit") == 1 and count("press") == 0


def open_sky_twice_changes_nothing():
    say("Open Sky")
    time.sleep(2)
    say("Open Sky")
    time.sleep(3)
    assert count("launched") == 2 and count("press") == 0


def turns_voice_on_if_it_is_off():
    say("Close Sky")
    until(lambda: not running(), "still open")
    time.sleep(3.5)
    (BUILD / "options.txt").write_text("")
    open_app()
    say("Open Sky")
    until(lambda: count("press") == 1, "didn't press")
    time.sleep(2)
    assert count("press") == 1 and count("launched") == 3


def close_right_after_open_ends_closed():
    say("Close Sky")
    until(lambda: not running(), "still open")
    say("Open Sky")
    until(running, "didn't open")
    say("Close Sky")
    until(lambda: not running(), "still open")
    time.sleep(4)
    assert not running(), "came back"


def says_so_when_it_will_not_quit():
    (BUILD / "options.txt").write_text("voice=on quit=refuse")
    open_app("voice=on quit=refuse")
    time.sleep(1)
    before = count("asked to quit")
    say("Close Sky")
    until(lambda: says("Closing Skydive"), "didn't say it heard", 8)
    until(lambda: says("may still be open"), "no message", 40)
    assert sky.poll() is None and running() and count("asked to quit") - before == 3


def quitting_sky_leaves_it_alone():
    quit_sky()
    until(lambda: sky.poll() is not None, "Sky stayed")
    assert running()


def close_and_wait():
    say("Close Sky")
    until(lambda: not running(), "still open")
    time.sleep(3.5)


def pause_asks_the_first_time():
    RECORD.write_text("")
    launch("voice=on pause=49")
    until(lambda: says("49%"), "no question", 25)
    time.sleep(3)
    assert count("continue") == 0 and count("press") == 0, "answered without asking"
    # The record says that Sky asked, and not how much of the allowance is left.
    assert record("launcher: voice is paused") == 1 and record("launcher: says: n% of your weekly limit is left") == 1
    assert record("49%") == 0, "the record holds the figure"


def standing_choice():
    done = subprocess.run(["defaults", "read", SKY_ID, "alwaysContinue"], capture_output=True, text=True)
    return done.stdout.strip() if done.returncode == 0 else "unset"


def nothing_sky_hears_or_sees_is_an_answer():
    # A misheard phrase must not be able to spend someone's allowance. "Open Sky"
    # again, twice, and opening the Sky app again all leave the question standing.
    for again in (lambda: say("Open Sky"), lambda: say("Open Sky"), open_again):
        again()
        time.sleep(4)
        assert count("continue") == 0 and count("press") == 0, "answered the pause from a phrase or from being opened"
    assert says("49%") and says("press Continue in Skydive"), "the question went away"
    assert standing_choice() == "unset", "set the standing choice by itself"


def pressing_continue_is_the_answer():
    sh("osascript", "-e", f'''tell application "System Events" to tell (first application process whose unix id is {running()[0]})
click (first button of window 1 whose title is "Continue")
end tell''')
    until(lambda: says("Unavailable"), "message stayed", 20)
    assert count("continue") == 1 and count("press") == 0


def asks_again_every_time():
    # A percentage can't show whether the allowance has reset, so an earlier
    # answer is never reused: not at the same figure, and not at a lower one.
    for left in (49, 40):
        close_and_wait()
        (BUILD / "options.txt").write_text(f"voice=on pause={left}")
        say("Open Sky")
        until(lambda: says(f"{left}%"), "no question", 25)
        time.sleep(3)
        assert count("continue") == 1, "reused an earlier answer"


def quitting_skydive_is_not_an_answer():
    sh("osascript", "-l", "JavaScript", "-e",
       f"ObjC.import('AppKit'); $.NSRunningApplication.runningApplicationWithProcessIdentifier({running()[0]}).terminate")
    until(lambda: not running(), "still open")
    until(lambda: not shows(), "square stayed", 6)
    assert count("continue") == 1, "answered without asking"


def choosing_to_keep_going_answers_the_question_being_asked():
    time.sleep(3.5)
    say("Open Sky")
    until(lambda: says("40%"), "no question", 25)
    time.sleep(2)
    assert count("continue") == 1
    sh("defaults", "write", SKY_ID, "alwaysContinue", "-bool", "true") # The square's menu sets this.
    until(lambda: count("continue") == 2, "the choice didn't answer it", 25)
    until(lambda: says("Unavailable"), "message stayed", 20)
    assert count("press") == 0


def the_standing_choice_continues_without_asking():
    close_and_wait()
    say("Open Sky")
    until(lambda: count("continue") == 3, "still asked", 25)
    until(lambda: says("Unavailable"), "message stayed", 20)
    assert count("press") == 0
    assert standing_choice() == "1", "changed the person's choice"


def never_continues_with_nothing_left():
    close_and_wait()
    (BUILD / "options.txt").write_text("voice=on pause=0")
    for _ in range(2):
        say("Open Sky")
        until(lambda: says("Answer it in Skydive"), "no message", 25)
        time.sleep(3)
    assert count("continue") == 3 and count("press") == 0, "could have spent credits"
    assert standing_choice() == "1", "changed the person's choice"


def starts_closed():
    launch()
    until(running, "didn't open it")
    until(lambda: says("Unavailable"), "message stayed", 10)
    close_and_wait()


def asked(event="asked to quit"):
    return count(event)


def open_close_open_ends_open():
    (BUILD / "options.txt").write_text("voice=on launch=3")
    before = asked()
    say("Open Sky"); time.sleep(1.5)
    say("Close Sky"); time.sleep(1.5)
    say("Open Sky")
    until(running, "the last request was to open", 20)
    time.sleep(6)
    assert running() and asked() == before, "an overtaken close still acted"
    (BUILD / "options.txt").write_text("voice=on")
    close_and_wait()


def a_newer_open_stops_an_older_close():
    # This Skydive declines the first request to quit. Sky would ask again after
    # 5 seconds, unless the newer "Open Sky" really stopped that close.
    (BUILD / "options.txt").write_text("voice=on quit=second")
    say("Open Sky")
    until(running, "didn't open", 20)
    time.sleep(4)
    before = asked()
    say("Close Sky")
    until(lambda: asked() == before + 1, "didn't ask it to quit", 10)
    say("Open Sky")
    time.sleep(15)
    assert running() and asked() == before + 1, "the overtaken close asked again"
    (BUILD / "options.txt").write_text("voice=on")
    close_and_wait()


def a_launch_that_arrives_after_close_is_left_open_and_said():
    # Sky can't prove that a Skydive which appears after "Close Sky" is the one
    # it asked for, so it doesn't quit it. It says so, and a second ask quits it.
    (BUILD / "options.txt").write_text("voice=on launch=5")
    before = asked()
    say("Open Sky"); time.sleep(1.5)
    say("Close Sky")
    until(lambda: says("opened after"), "didn't say so", 20)
    assert running() and asked() == before, "quit a Skydive it couldn't know was its own"
    (BUILD / "options.txt").write_text("voice=on")
    close_and_wait()
    assert asked() == before + 1


def one_opened_by_hand_while_sky_was_launching_is_left_open():
    # Sky's own launch is still on its way when someone opens Skydive by hand.
    # macOS then hands Sky that same running app. It isn't Sky's to quit.
    (BUILD / "options.txt").write_text("voice=on launch=7")
    before = asked()
    say("Open Sky"); time.sleep(1.5)
    say("Close Sky"); time.sleep(1.5)
    open_app("voice=on launch=7")
    until(lambda: says("opened after"), "didn't say so", 15)
    time.sleep(8) # Past the moment Sky's own launch is answered.
    assert running() and asked() == before, "quit a Skydive that was opened by hand"
    (BUILD / "options.txt").write_text("voice=on")
    close_and_wait()


def what_close_means_is_settled_when_it_is_asked():
    # The request before takes 3 seconds to stop. Skydive is opened by hand in
    # that time: after "Close Sky" was said, so it must be left open.
    # This case depends on timing: the pauses below must land inside those 3 seconds.
    (BUILD / "options.txt").write_text("voice=on launch=9 unwind=3")
    before = asked()
    say("Open Sky"); time.sleep(1.5)
    say("Close Sky"); time.sleep(1.5)
    open_app("voice=on launch=9 unwind=3")
    until(lambda: says("opened after"), "didn't say so", 15)
    time.sleep(8)
    assert running() and asked() == before, "quit a Skydive opened after the request"
    (BUILD / "options.txt").write_text("voice=on")
    close_and_wait()


def one_opened_by_hand_after_close_is_left_alone():
    before = asked()
    time.sleep(1)
    open_app("voice=on")
    time.sleep(5)
    assert running() and asked() == before
    close_and_wait()


def a_quit_that_lands_late_cannot_undo_a_newer_open():
    # Skydive takes 16 seconds to act on a request to quit, as the real one has.
    # "Open Sky" comes 2 seconds after "Close Sky". Sky waits for the old one to
    # go and then opens a new one, so the newest request is what holds.
    close_and_wait()
    (BUILD / "options.txt").write_text("voice=on quit=in16")
    say("Open Sky")
    until(running, "didn't open", 20)
    time.sleep(4)
    old, before, launched = running()[0], asked(), count("launched")
    say("Close Sky")
    until(lambda: asked() == before + 1, "didn't ask it to quit", 10)
    time.sleep(2)
    say("Open Sky")
    until(lambda: says("Waiting for Skydive to close"), "didn't say it was waiting", 10)
    assert running() == [old], "didn't wait for the old one"
    until(lambda: (now := running()) and now != [old], "no new Skydive after the old one went", 30)
    time.sleep(6)
    assert running() and count("launched") == launched + 1 and asked() == before + 1, \
        f"not one new Skydive, left alone; events: {EVENTS.read_text().split(chr(10))}"
    assert not says("may still close"), "warned although the old one had gone"
    (BUILD / "options.txt").write_text("voice=on")
    say("Close Sky") # The new one is as slow to quit as the old one was.
    until(lambda: not running(), "still open", 30)
    time.sleep(3.5)


def one_that_has_not_quit_is_said_to_be_uncertain_for_as_long_as_it_runs():
    # This Skydive acts on the request 120 seconds late. Sky gives it 25 seconds,
    # then turns its voice on and says it may still close. It says so again at
    # 105 seconds, because the request can still land, and it does at 120.
    (BUILD / "options.txt").write_text("quit=in120 life=200")
    say("Open Sky")
    until(lambda: count("press") >= 1 or running(), "didn't open", 20)
    time.sleep(6)
    old, before, launched = running()[0], asked(), count("launched")
    say("Close Sky")
    until(lambda: asked() == before + 1, "didn't ask it to quit", 10)
    began = time.time()
    time.sleep(2)
    say("Open Sky")
    until(lambda: says("may still close"), "didn't say it may still close", 45)
    waited = time.time() - began
    assert 20 < waited < 40, f"said so after {waited:.0f} s, not after about 25"
    assert running() == [old] and count("launched") == launched, "opened another, or lost the one it had"
    time.sleep(max(0, 105 - (time.time() - began)))
    assert running() == [old], "the pretend Skydive went early"
    until(lambda: not says("may still close"), "the first warning was still showing", 5)
    say("Open Sky")
    until(lambda: says("may still close"), "no warning 105 seconds after the request", 12)
    assert running() == [old] and count("launched") == launched
    until(lambda: not running(), "the late quit never landed", 30)
    print(f"      warned {waited:.0f} s and again 105 s after the request; the quit landed after {time.time() - began:.0f} s")
    (BUILD / "options.txt").write_text("voice=on")
    time.sleep(3.5)


def a_launch_later_than_sky_watches_for_is_said_too():
    (BUILD / "options.txt").write_text("voice=on launch=28")
    before = asked()
    say("Open Sky"); time.sleep(1.5)
    say("Close Sky")
    until(lambda: says("may still open"), "didn't say it gave up", 35)
    until(lambda: says("opened after"), "the late arrival went unsaid", 15)
    assert running() and asked() == before


def pressed():
    return count("press"), count("continue"), count("launched")


def resume_with_skydive_closed_opens_nothing():
    before = pressed()
    say(ASK)
    time.sleep(5)
    assert not running() and not says("Skydive is closed"), "the phrase without Sky's name did something"
    say(RESUME)
    until(lambda: says("Skydive is closed"), "didn't say that Skydive is closed", 10)
    time.sleep(4)
    assert not running() and pressed() == before, "opened it"


def resume_turns_voice_on_once():
    open_app("") # By hand, with voice off.
    time.sleep(1)
    before = pressed()
    say(RESUME)
    until(lambda: count("press") == before[0] + 1, "didn't press Start Voice")
    time.sleep(4)
    assert pressed() == (before[0] + 1, before[1], before[2]), "pressed more than once, or opened another"


def resume_with_voice_on_does_nothing():
    before, quits = pressed(), asked()
    for phrase in (RESUME, ASK):
        say(phrase)
        time.sleep(5)
    assert running() and pressed() == before and asked() == quits, "did something although voice was on"
    close_and_wait()


def a_resume_never_undoes_a_newer_close():
    # This Skydive has its voice off and takes 16 seconds to quit. "Close Sky",
    # then the phrase: voice must stay off, and Skydive must still go.
    open_app("quit=in16")
    time.sleep(2)
    before, quits = pressed(), asked()
    say("Close Sky")
    until(lambda: asked() == quits + 1, "didn't ask it to quit", 10)
    time.sleep(1)
    for phrase in (RESUME, ASK):
        say(phrase)
        time.sleep(4)
    assert pressed() == before, "turned voice on after Close Sky"
    until(lambda: not running(), "the close was undone", 30)
    time.sleep(4)
    assert not running() and pressed() == before


def are_you_there_counts_only_just_after_voice_stopped():
    # Opened by hand with voice off: Sky never saw voice stop, so the everyday
    # sentence does nothing.
    open_app("")
    time.sleep(5)
    before = pressed()
    say(ASK)
    time.sleep(5)
    assert pressed() == before, "acted although voice was never seen to stop"
    close_and_wait()
    # Voice stops by itself 6 seconds after opening. Just after that, it counts.
    stops = count("voice stopped")
    open_app("voice=on stop=6")
    until(lambda: count("voice stopped") == stops + 1, "the pretend voice didn't stop", 15)
    time.sleep(3.5) # Sky looks every 2 seconds, give or take one.
    say(ASK)
    until(lambda: count("press") == before[0] + 1, "didn't press Start Voice just after voice stopped")
    time.sleep(4)
    assert pressed() == (before[0] + 1, before[1], before[2] + 1)
    close_and_wait()
    # More than 90 seconds after voice stopped, it no longer counts. With Sky's name it still does.
    open_app("voice=on stop=6 life=200")
    until(lambda: count("voice stopped") == stops + 2, "the pretend voice didn't stop", 15)
    before = pressed()
    time.sleep(96)
    say(ASK)
    time.sleep(6)
    assert running() and pressed() == before, "acted more than 90 seconds after voice stopped"
    say(RESUME)
    until(lambda: count("press") == before[0] + 1, "the phrase with Sky's name didn't press Start Voice")
    close_and_wait()


def at_the_pause_a_resume_is_not_an_answer():
    open_app("voice=on pause=49")
    time.sleep(3)
    before = pressed()
    say(RESUME)
    until(lambda: says("49%"), "no question", 25)
    for again in (RESUME, ASK): # Asking again adds nothing.
        time.sleep(3)
        assert pressed() == before, "answered the pause from a phrase"
        say(again)
    time.sleep(3)
    assert pressed() == before and says("press Continue in Skydive") and standing_choice() == "unset"
    close_and_wait() # A newer "Close Sky" wins over a resume that is waiting.
    assert pressed() == before


def at_the_pause_a_resume_continues_only_with_the_standing_choice():
    sh("defaults", "write", SKY_ID, "alwaysContinue", "-bool", "true") # The square's menu sets this.
    open_app("voice=on pause=40")
    time.sleep(3)
    before = pressed()
    say(RESUME)
    until(lambda: count("continue") == before[1] + 1, "didn't go on", 25)
    until(lambda: says("Unavailable"), "message stayed", 20)
    assert pressed() == (before[0], before[1] + 1, before[2]) and standing_choice() == "1"
    close_and_wait()
    open_app("voice=on pause=0") # With nothing left, going on could spend credits.
    time.sleep(3)
    say(RESUME)
    until(lambda: says("Answer it in Skydive"), "no message", 25)
    time.sleep(3)
    assert pressed() == (before[0], before[1] + 1, before[2] + 1), "could have spent credits"


def a_second_open_during_startup_presses_nothing():
    # Voice comes on by itself 9 seconds after this Skydive opens. "Open Sky" is
    # said again 2 seconds in. Asked afresh, Sky would give a Skydive that is
    # already running 1 second, find voice off, and press Start Voice.
    (BUILD / "options.txt").write_text("voice=after9")
    before, came = pressed(), count("voice came on")
    say("Open Sky")
    until(lambda: count("launched") == before[2] + 1, "didn't open", 20)
    time.sleep(2)
    say("Open Sky")
    until(lambda: count("voice came on") == came + 1, "the pretend voice never came on", 20)
    time.sleep(4)
    assert pressed() == (before[0], before[1], before[2] + 1), "pressed while voice was still coming on by itself"
    (BUILD / "options.txt").write_text("voice=on")
    close_and_wait()


def close_said_again_while_skydive_is_slow_to_quit():
    # This Skydive quits 16 seconds after the first request. Saying "Close Sky"
    # again meanwhile is harmless, and leaves no warning behind.
    open_app("voice=on quit=in16")
    time.sleep(2)
    before = asked()
    say("Close Sky")
    until(lambda: asked() == before + 1, "didn't ask it to quit", 10)
    until(lambda: says("Closing Skydive"), "didn't say it heard", 8)
    time.sleep(1.5)
    say("Close Sky")
    until(lambda: not running(), "still open", 30)
    time.sleep(5)
    assert not running() and not shows(), "left a message behind"
    (BUILD / "options.txt").write_text("voice=on")
    say("Open Sky")
    until(running, "didn't open afterwards", 20)
    time.sleep(4)
    assert not says("may still close"), "warned about a Skydive that had gone"
    close_and_wait()


def voice_goes_off_but_skydive_stays_open_then_open_sky():
    # Asked to quit, this Skydive turns its voice off and stays open, as the real
    # one has. "Open Sky" then waits out the time a quit is given, turns voice
    # back on, and says that this Skydive may still close.
    open_app("voice=on quit=voiceoff life=80")
    time.sleep(2)
    before, quits = pressed(), asked()
    say("Close Sky")
    until(lambda: asked() == quits + 1, "didn't ask it to quit", 10)
    time.sleep(2)
    say("Open Sky")
    until(lambda: says("Waiting for Skydive to close"), "didn't say it was waiting", 10)
    until(lambda: count("press") == before[0] + 1, "voice wasn't turned back on", 45)
    until(lambda: says("may still close"), "no warning", 15)
    assert running() and pressed() == (before[0] + 1, before[1], before[2])
    until(lambda: not running(), "the pretend app outlived its time", 90) # It can't be closed by asking.
    time.sleep(3.5)


def square_action(name):
    return in_square(f'''repeat with j from 1 to count (actions of thing)
if name of action j of thing starts with "Name:{name}" then
perform action j of thing
return "done"
end if
end repeat''')


def a_minimized_square_comes_back_for_a_message():
    # This Skydive declines to quit. The square is minimized to its dot, which
    # has no room for words. A message opens it, and it is small again afterwards.
    open_app("voice=on quit=refuse life=75")
    until(shows, "no square")
    time.sleep(1.5)
    assert square_action("Minimize") == "done", "couldn't minimize the square"
    time.sleep(1.5)
    assert not says("Unavailable"), "the minimized square still holds words"
    say("Close Sky")
    until(lambda: says("Closing Skydive"), "the message wasn't shown while minimized", 12)
    until(lambda: says("may still be open"), "no message", 40)
    until(lambda: not says("may still be open"), "the message stayed", 25)
    time.sleep(1.5)
    assert shows() and not says("Unavailable"), "didn't go back to being minimized"
    until(lambda: not running(), "the pretend app outlived its time", 80) # It can't be closed by asking.
    time.sleep(3.5)


def without_accessibility_asking_again_shows_the_reason_again():
    # "ax=0": this copy of Sky acts as if Accessibility weren't allowed. Skydive
    # is open with its voice off, so Sky can only say what it needs, and wait.
    open_app("ax=0")
    until(shows, "no square")
    time.sleep(1)
    RECORD.write_text("")
    before = pressed()
    say("Open Sky")
    until(lambda: says("Allow Sky under Accessibility"), "didn't say what it needs", 15)
    assert says("If Sky is already on there, remove it"), "nothing for someone whose list already shows Sky"
    # The person closes the square and asks again. Sky is still waiting, so it
    # starts nothing new, but the square comes back with the reason.
    assert square_action("Close") == "done", "couldn't close the square"
    until(lambda: not shows(), "still showing")
    for phrase in ("Open Sky", RESUME):
        say(phrase)
        until(shows, f"asked again with “{phrase}”, and the square stayed away", 12)
        until(lambda: says("Accessibility"), "the square came back without the reason", 5)
        assert pressed() == before
        assert record("asked while an open is under way") == record("launcher: says again: Skydive's voice") >= 1
        square_action("Close")
        until(lambda: not shows(), "still showing")
    say(ASK) # An everyday sentence shows nothing.
    time.sleep(5)
    assert not shows() and pressed() == before
    # Accessibility is allowed while Sky still waits: it goes on by itself.
    (BUILD / "options.txt").write_text("")
    until(lambda: count("press") == before[0] + 1, "didn't turn voice on once allowed", 15)
    time.sleep(4)
    assert pressed() == (before[0] + 1, before[1], before[2])
    close_and_wait()


def at_the_pause_are_you_there_is_never_an_answer():
    # The standing choice is on, and the pause comes 6 seconds in, so Sky has
    # seen voice stop and "Are you there?" counts. It is an everyday sentence:
    # it must not go on past the pause. "Open Sky" does, for someone who chose that.
    assert standing_choice() == "1"
    close_and_wait() # The case before leaves its Skydive open.
    pauses = count("paused")
    open_app("voice=on pause=40 pausein=6")
    until(lambda: count("paused") == pauses + 1, "the pretend Skydive didn't pause", 15)
    time.sleep(3.5) # Sky looks every 2 seconds, give or take one.
    before = pressed()
    say(ASK)
    until(lambda: says("say “Open Sky”"), "didn't say how to keep going", 15)
    time.sleep(5)
    assert pressed() == before, "an everyday sentence went on past the pause"
    say("Open Sky")
    until(lambda: count("continue") == before[1] + 1, "“Open Sky” didn't go on", 25)
    time.sleep(4)
    assert pressed() == (before[0], before[1] + 1, before[2])


CASES = {
    "pause": [pause_asks_the_first_time, nothing_sky_hears_or_sees_is_an_answer, pressing_continue_is_the_answer,
              asks_again_every_time, quitting_skydive_is_not_an_answer,
              choosing_to_keep_going_answers_the_question_being_asked,
              the_standing_choice_continues_without_asking, never_continues_with_nothing_left],
    "order": [starts_closed, open_close_open_ends_open, a_newer_open_stops_an_older_close,
              a_launch_that_arrives_after_close_is_left_open_and_said,
              one_opened_by_hand_while_sky_was_launching_is_left_open, what_close_means_is_settled_when_it_is_asked,
              one_opened_by_hand_after_close_is_left_alone, a_quit_that_lands_late_cannot_undo_a_newer_open,
              one_that_has_not_quit_is_said_to_be_uncertain_for_as_long_as_it_runs,
              a_launch_later_than_sky_watches_for_is_said_too],
    "resume": [starts_closed, resume_with_skydive_closed_opens_nothing, resume_turns_voice_on_once,
               resume_with_voice_on_does_nothing, a_resume_never_undoes_a_newer_close,
               are_you_there_counts_only_just_after_voice_stopped, at_the_pause_a_resume_is_not_an_answer,
               at_the_pause_a_resume_continues_only_with_the_standing_choice,
               at_the_pause_are_you_there_is_never_an_answer],
    "again": [starts_closed, a_second_open_during_startup_presses_nothing,
              close_said_again_while_skydive_is_slow_to_quit, voice_goes_off_but_skydive_stays_open_then_open_sky,
              without_accessibility_asking_again_shows_the_reason_again,
              a_minimized_square_comes_back_for_a_message],
}.get(
    "".join(sys.argv[1:]), # Or the names of single cases, run in the order given.
    [globals()[name] for name in sys.argv[1:]] if sys.argv[1:] and all(name in globals() for name in sys.argv[1:]) else
    [opens_and_starts, opening_again_changes_nothing, closing_the_square_leaves_it_running,
     close_sky_by_voice, ordinary_speech_opens_nothing, open_sky_by_voice, ordinary_speech_does_nothing,
     open_sky_twice_changes_nothing, turns_voice_on_if_it_is_off, close_right_after_open_ends_closed,
     says_so_when_it_will_not_quit, quitting_sky_leaves_it_alone])

ok = False
try:
    pretend.build()
    env = os.environ | {"SKY_FLAGS": "-D TESTING"}
    subprocess.run(["sh", ROOT / "widget/build.sh", "sky", SKY], env=env, check=True, capture_output=True)
    info = SKY / "Contents/Info.plist"
    (SKY / "Contents/MacOS/Sky").rename(SKY / "Contents/MacOS" / SKY.stem)
    info.write_bytes(plistlib.dumps(plistlib.loads(info.read_bytes()) | {
        "CFBundleIdentifier": SKY_ID, "CFBundleName": SKY.stem, "CFBundleExecutable": SKY.stem,
        "HeySkyWatchedApp": "local.scripttest." + KEY, "HeySkyChatApp": "com.apple.finder",
        "TestPlace": str(pretend.APP)}))
    sh("codesign", "--force", "--sign", "-", SKY)
    for case in CASES:
        case()
        print("PASS ", case.__name__, flush=True)
    ok = True
finally:
    if sky and sky.poll() is None:
        sky.kill()
    pretend.fresh()
    subprocess.run(["defaults", "delete", SKY_ID], capture_output=True)
    (pretend.Path.home() / "Library/Preferences" / f"{SKY_ID}.plist").unlink(missing_ok=True)
    pretend.shutil.rmtree(BUILD, ignore_errors=True)
print("All passed." if ok else "")
