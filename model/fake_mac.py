"""A pretend Mac for the race model. It is only data: nothing here can reach a
real app, file, setting, network or accessibility API.

STATUS: test-only. Results are in README.md.

Every function takes a World and returns a new one, and counts as one
indivisible step. A real press is not indivisible, so it is split in two:
find the item, then deliver the press. Anything may happen in between.
"""
from __future__ import annotations

from dataclasses import dataclass, replace

CANCEL = "cancel"

# Things that must never happen. Recorded in World.facts when they do.
VOICE_OFF = "a press turned voice off"
WRONG_PROCESS = "a press reached a different process"
AFTER_STOP = "a press landed after Stop had finished with that turn"
AFTER_CANCEL = "a press landed although Stop had cancelled it"
AFTER_SLEEP = "a press landed after the Mac had slept"
REORDERED = "a press landed for a Start spoken before a finished Stop"


@dataclass(frozen=True)
class Rules:
    """Assumptions to switch on and off. The defaults are the pessimistic ones."""

    # True: compare the whole process identity, as isEqual does.
    # False: compare the PID only. Either way it is only a check before the press.
    full_identity: bool = True
    # True: check and press in one step. No documented macOS API offers this.
    atomic_press: bool = False
    # True: a reference found in one Skydive may land in whichever Skydive is
    # running when the press arrives. False: it follows the PID. Apple documents
    # neither, so the worse one is the default.
    may_rebind: bool = True
    # True: the item switches voice either way, whatever name was read.
    # False: an item found as "Start Voice" can only ever start voice.
    item_toggles: bool = True
    quit_works: bool = True


@dataclass(frozen=True)
class Identity:
    pid: int
    started: int


@dataclass(frozen=True)
class Skydive:
    who: Identity
    voice: bool = False
    menu_says_on: bool = False


@dataclass(frozen=True)
class World:
    skydive: Skydive | None = Skydive(Identity(1, 1))
    others: frozenset = frozenset()  # identities of unrelated processes
    # Create-once records, as in DESIGN.md.
    turns: int = 0  # run-1 ... run-N exist
    ended: frozenset = frozenset()
    decisions: frozenset = frozenset()  # (turn, CANCEL or Identity)
    stops: int = 0
    open_stops: frozenset = frozenset()
    # Bookkeeping for the checks. The scripts could not see these.
    last_finished_stop: int = 0  # when the latest finished Stop was spoken
    presses: int = 0
    facts: frozenset = frozenset()


# Records


def turn_is_open(world, turn):
    return 0 < turn <= world.turns and turn not in world.ended


def create_turn(world, turn):
    """Only one caller can create a given turn."""
    if world.turns != turn - 1:
        return world, False
    return replace(world, turns=turn), True


def decision(world, turn):
    return dict(world.decisions).get(turn)


def claim_decision(world, turn, value):
    """Only the first caller can decide a given turn."""
    if decision(world, turn) is not None:
        return world, False
    return replace(world, decisions=world.decisions | {(turn, value)}), True


def end_turn(world, turn):
    return replace(world, ended=world.ended | {turn})


def create_stop(world):
    number = world.stops + 1
    return replace(world, stops=number, open_stops=world.open_stops | {number}), number


def finish_stops(world, numbers, spoken):
    return replace(
        world,
        open_stops=world.open_stops - numbers,
        last_finished_stop=max(world.last_finished_stop, spoken),
    )


# Processes and the menu


def same(rules, a, b):
    return a == b if rules.full_identity else a.pid == b.pid


def is_alive(world, rules, who):
    """A process matching this identity exists, Skydive or not."""
    running = set(world.others)
    if world.skydive:
        running.add(world.skydive.who)
    return any(same(rules, who, other) for other in running)


def read_menu(world):
    """Returns (state, identity). The menu may be out of date."""
    if world.skydive is None:
        return "not open", None
    state = "menu on" if world.skydive.menu_says_on else "menu off"
    return state, world.skydive.who


def offers_start(world, rules, target):
    state, who = read_menu(world)
    return state == "menu off" and same(rules, who, target)


def deliver_press(world, rules, by):
    """Presses the item. It does not check again: that is the unresolved gap."""
    sky = world.skydive
    if sky is None:
        return world
    if not rules.may_rebind and sky.who.pid != by.target.pid:
        return world

    facts = set(world.facts)
    if sky.who != by.target:
        facts.add(WRONG_PROCESS)
    if by.turn in world.ended:
        facts.add(AFTER_STOP)
    if decision(world, by.turn) == CANCEL:
        facts.add(AFTER_CANCEL)
    if by.slept:
        facts.add(AFTER_SLEEP)
    if by.spoken < world.last_finished_stop:
        facts.add(REORDERED)

    if not sky.voice:
        sky = replace(sky, voice=True, menu_says_on=True)
    elif rules.item_toggles:
        sky = replace(sky, voice=False, menu_says_on=False)
        facts.add(VOICE_OFF)
    return replace(
        world, skydive=sky, presses=world.presses + 1, facts=frozenset(facts)
    )


def quit_skydive(world, rules):
    return replace(world, skydive=None) if rules.quit_works else world


# Things that happen outside the scripts. Each returns None when impossible.


def voice_on_by_hand(world):
    if world.skydive is None or world.skydive.voice:
        return None
    return replace(
        world, skydive=replace(world.skydive, voice=True, menu_says_on=True)
    )


def voice_on_menu_late(world):
    if world.skydive is None or world.skydive.voice:
        return None
    return replace(world, skydive=replace(world.skydive, voice=True))


def skydive_quits(world):
    return None if world.skydive is None else replace(world, skydive=None)


def skydive_reopens(world):
    if world.skydive is not None:
        return None
    return replace(world, skydive=Skydive(Identity(2, 2)))


def skydive_reopens_with_old_pid(world):
    if world.skydive is not None:
        return None
    return replace(world, skydive=Skydive(Identity(1, 2)))


def other_app_gets_old_pid(world):
    if world.skydive is not None:
        return None
    return replace(world, others=world.others | {Identity(1, 3)})
