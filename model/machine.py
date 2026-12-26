"""Start and Stop from DESIGN.md, one small step at a time.

STATUS: test-only. It is not the launcher and must not become it. Results are
in README.md.
It can touch only the pretend Mac in fake_mac.py.

There is no step that opens Skydive. Cold launch is unresolved, so Start
gives up when Skydive is not found.
"""
from __future__ import annotations

from dataclasses import dataclass, replace

import fake_mac as mac


@dataclass(frozen=True)
class Actor:
    kind: str  # "start" or "stop"
    spoken: int  # order in which the commands were spoken; scripts can't see it
    step: str
    turn: int = 0
    target: mac.Identity | None = None
    stop: int = 0
    seen_stops: frozenset = frozenset()
    slept: bool = False
    result: str = ""

    @property
    def done(self):
        return self.step == "done"

    @property
    def in_progress(self):
        return self.step not in ("done", "read turn", "announce")


def start(spoken):
    return Actor("start", spoken, "read turn")


def stop(spoken):
    return Actor("stop", spoken, "announce")


def _finish(actor, result):
    return replace(actor, step="done", result=result)


def _end(actor, world, result):
    """Ends a turn this Start owns and will not press for again."""
    return _finish(actor, result), mac.end_turn(world, actor.turn)


# Start


def _read_turn(actor, world, rules):
    if mac.turn_is_open(world, world.turns):
        return _finish(actor, "refused: another turn is open"), world
    return replace(actor, turn=world.turns + 1, step="take turn"), world


def _take_turn(actor, world, rules):
    world, won = mac.create_turn(world, actor.turn)
    if not won:
        return _finish(actor, "refused: another turn is open"), world
    return replace(actor, step="look for stop"), world


def _look_for_stop(actor, world, rules):
    if world.open_stops:
        return _end(actor, world, "refused: a stop is open")
    return replace(actor, step="first reading"), world


def _first_reading(actor, world, rules):
    state, who = mac.read_menu(world)
    if state != "menu off":
        return _end(actor, world, state)
    return replace(actor, target=who, step="second reading"), world


def _second_reading(actor, world, rules):
    if not mac.offers_start(world, rules, actor.target):
        return _end(actor, world, "gave up: something changed")
    return replace(actor, step="claim press"), world


def _claim_press(actor, world, rules):
    if actor.slept:
        return _end(actor, world, "gave up: the Mac slept")
    world, won = mac.claim_decision(world, actor.turn, actor.target)
    if not won:
        return _end(actor, world, "cancelled")
    return replace(actor, step="find item"), world


def _find_item(actor, world, rules):
    if actor.slept:
        return _end(actor, world, "gave up: the Mac slept")
    if not mac.offers_start(world, rules, actor.target):
        return _end(actor, world, "gave up: something changed")
    actor = replace(actor, step="press")
    if rules.atomic_press:
        return _press(actor, world, rules)
    return actor, world


def _press(actor, world, rules):
    world = mac.deliver_press(world, rules, actor)
    return replace(actor, step="confirm"), world


def _confirm(actor, world, rules):
    state, who = mac.read_menu(world)
    if state == "menu on" and mac.same(rules, who, actor.target):
        return _end(actor, world, "menu on")
    # The turn stays open on purpose, so nothing presses again until a Stop.
    return _finish(actor, "not confirmed"), world


# Stop


def _announce(actor, world, rules):
    world, number = mac.create_stop(world)
    seen = world.open_stops
    return replace(actor, stop=number, seen_stops=seen, step="find turn"), world


def _find_turn(actor, world, rules):
    turn = world.turns if mac.turn_is_open(world, world.turns) else 0
    return replace(actor, turn=turn, step="cancel"), world


def _cancel(actor, world, rules):
    if actor.turn:
        world, _ = mac.claim_decision(world, actor.turn, mac.CANCEL)
    return replace(actor, step="quit"), world


def _quit(actor, world, rules):
    return replace(actor, step="check gone"), mac.quit_skydive(world, rules)


def _check_gone(actor, world, rules):
    decided = mac.decision(world, actor.turn)
    pressed_in = decided if isinstance(decided, mac.Identity) else None
    if world.skydive is not None:
        return _finish(actor, "failed: Skydive is still open"), world
    if pressed_in and mac.is_alive(world, rules, pressed_in):
        return _finish(actor, "failed: the old process seems alive"), world
    return replace(actor, step="close"), world


def _close(actor, world, rules):
    if actor.turn:
        world = mac.end_turn(world, actor.turn)
    world = mac.finish_stops(world, actor.seen_stops, actor.spoken)
    return _finish(actor, "closed"), world


STEPS = {
    "read turn": _read_turn,
    "take turn": _take_turn,
    "look for stop": _look_for_stop,
    "first reading": _first_reading,
    "second reading": _second_reading,
    "claim press": _claim_press,
    "find item": _find_item,
    "press": _press,
    "confirm": _confirm,
    "announce": _announce,
    "find turn": _find_turn,
    "cancel": _cancel,
    "quit": _quit,
    "check gone": _check_gone,
    "close": _close,
}


def step(actor, world, rules):
    """Does one step. Returns the new actor and world."""
    return STEPS[actor.step](actor, world, rules)
