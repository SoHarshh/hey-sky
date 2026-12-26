"""Tries every possible order of steps and outside events.

STATUS: test-only. Results are in README.md.

An actor that is never chosen again behaves like one that crashed or froze,
so crashes are covered without a separate rule.
"""
from __future__ import annotations

from collections import deque
from dataclasses import replace

import fake_mac as mac
import machine

SLEEP = "the Mac sleeps"

EVENTS = {
    "voice on by hand": mac.voice_on_by_hand,
    "voice on, menu late": mac.voice_on_menu_late,
    "Skydive quits": mac.skydive_quits,
    "Skydive reopens": mac.skydive_reopens,
    "Skydive reopens with the old PID": mac.skydive_reopens_with_old_pid,
    "another app gets the old PID": mac.other_app_gets_old_pid,
}


def _moves(state, rules):
    """Every (description, next state) possible from here."""
    world, actors, events = state
    for index, actor in enumerate(actors):
        if actor.done:
            continue
        moved, new_world = machine.step(actor, world, rules)
        new_actors = actors[:index] + (moved,) + actors[index + 1 :]
        yield f"{actor.kind} {actor.spoken}: {actor.step}", (
            new_world,
            new_actors,
            events,
        )
    for event in events:
        left = events - {event}
        if event == SLEEP:
            slept = tuple(
                replace(a, slept=True) if a.in_progress else a for a in actors
            )
            yield event, (world, slept, left)
        else:
            new_world = EVENTS[event](world)
            if new_world is not None:
                yield event, (new_world, actors, left)


class Exploration:
    """All reachable states. Each event may happen at most once."""

    def __init__(self, actors, events=(), rules=mac.Rules(), world=mac.World()):
        self.rules = rules
        first = (world, tuple(actors), frozenset(events))
        self._came_from = {first: None}
        queue = deque([first])
        while queue:
            state = queue.popleft()
            for description, following in _moves(state, rules):
                if following not in self._came_from:
                    self._came_from[following] = (state, description)
                    queue.append(following)

    @property
    def worlds(self):
        return {world for world, _, _ in self._came_from}

    @property
    def facts(self):
        """Every forbidden thing that happened in any order of steps."""
        return set().union(*(world.facts for world in self.worlds))

    def results(self, kind):
        return {
            actor.result
            for _, actors, _ in self._came_from
            for actor in actors
            if actor.kind == kind and actor.done
        }

    def shortest_path_to(self, fact):
        """The steps leading to a forbidden thing, for people to read."""
        for state in self._came_from:  # in order of distance
            if fact in state[0].facts:
                path = []
                while self._came_from[state] is not None:
                    state, description = self._came_from[state]
                    path.append(description)
                return path[::-1]
        return None


def run_alone(actor, world, rules):
    """Runs one actor to the end with nothing else happening."""
    while not actor.done:
        actor, world = machine.step(actor, world, rules)
    return actor, world
