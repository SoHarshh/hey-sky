"""Synthetic race cases for the design. Nothing real is touched.

STATUS: test-only. Results are in README.md. The expected results were written
by reading the code, before the first run.

"Holds" tests must find no forbidden thing in any order of steps.
"Known gap" tests must find the listed dangers. They pass while the gap is
open, so a pass here means "still unresolved", never "safe".
"""
import unittest

import fake_mac as mac
from explore import SLEEP, Exploration, run_alone
from fake_mac import Rules, World
from machine import start, stop

REAL = Rules()
ATOMIC = Rules(atomic_press=True)
PID_ONLY = Rules(full_identity=False)
REOPEN = "Skydive reopens"
REOPEN_OLD_PID = "Skydive reopens with the old PID"


class Holds(unittest.TestCase):
    """Rules that should hold even though a real press is not atomic."""

    def test_two_starts_press_at_most_once(self):
        found = Exploration([start(1), start(2)])
        self.assertEqual(found.facts, set())
        self.assertEqual(max(w.presses for w in found.worlds), 1)

    def test_only_one_turn_is_ever_open(self):
        found = Exploration([start(1), start(2), stop(3)], [REOPEN])
        for world in found.worlds:
            self.assertLessEqual(world.turns - len(world.ended), 1)

    def test_start_against_one_or_two_stops(self):
        for actors in ([start(1), stop(2)], [start(1), stop(2), stop(3)]):
            with self.subTest(stops=len(actors) - 1):
                self.assertEqual(Exploration(actors).facts, set())

    def test_skydive_not_open_means_no_press(self):
        found = Exploration([start(1)], world=World(skydive=None))
        self.assertEqual(found.results("start"), {"not open"})
        self.assertEqual({w.presses for w in found.worlds}, {0})

    def test_failed_stop_blocks_later_starts(self):
        rules = Rules(quit_works=False)
        found = Exploration([start(1), stop(2)], rules=rules)
        blocked = [w for w in found.worlds if w.open_stops]
        self.assertTrue(blocked)
        for world in blocked:
            _, after = run_alone(start(3), world, rules)
            self.assertEqual(after.presses, world.presses)


class Recovery(unittest.TestCase):
    """One more Stop must clear up after a crash at any point."""

    def stuck(self, actors, events, rules):
        count = 0
        for world in Exploration(actors, events, rules).worlds:
            _, after = run_alone(stop(9), world, rules)
            if after.open_stops or mac.turn_is_open(after, after.turns):
                count += 1
        return count

    def test_after_a_crash_anywhere(self):
        self.assertEqual(self.stuck([start(1), stop(2)], [REOPEN], REAL), 0)

    def test_when_another_app_gets_the_old_pid(self):
        events = ["Skydive quits", "another app gets the old PID"]
        self.assertEqual(self.stuck([start(1)], events, REAL), 0)
        # With the PID alone, Stop can wait for ever for the wrong process.
        self.assertGreater(self.stuck([start(1)], events, PID_ONLY), 0)


class KnownGaps(unittest.TestCase):
    """Unresolved. Each shows the danger, then what would have to be true."""

    def facts(self, actors, events, rules):
        return Exploration(actors, events, rules).facts

    def test_voice_changes_just_before_the_press(self):
        case = ([start(1)], ["voice on by hand"])
        self.assertEqual(self.facts(*case, REAL), {mac.VOICE_OFF})
        self.assertEqual(self.facts(*case, ATOMIC), set())
        # Or the item could only ever start voice.
        self.assertEqual(self.facts(*case, Rules(item_toggles=False)), set())

    def test_menu_is_out_of_date(self):
        case = ([start(1)], ["voice on, menu late"])
        self.assertEqual(self.facts(*case, REAL), {mac.VOICE_OFF})
        # Even an atomic press would not help: it trusts the same menu.
        self.assertEqual(self.facts(*case, ATOMIC), {mac.VOICE_OFF})
        self.assertEqual(self.facts(*case, Rules(item_toggles=False)), set())

    def test_press_lands_in_a_new_skydive(self):
        case = ([stop(1), start(2)], [REOPEN])
        # REAL compares the whole identity first, as isEqual does. The process
        # can still be replaced between that check and the press.
        self.assertEqual(
            self.facts(*case, REAL), {mac.WRONG_PROCESS, mac.AFTER_STOP}
        )
        self.assertEqual(self.facts(*case, Rules(may_rebind=False)), set())
        self.assertEqual(self.facts(*case, ATOMIC), set())

    def test_old_pid_is_reused_by_a_new_skydive(self):
        case = ([stop(1), start(2)], [REOPEN_OLD_PID])
        danger = {mac.WRONG_PROCESS, mac.AFTER_STOP}
        self.assertEqual(self.facts(*case, REAL), danger)
        # Following the PID does not help when the PID is reused.
        self.assertEqual(self.facts(*case, Rules(may_rebind=False)), danger)
        # An atomic press fails too if it checks only the PID.
        pid_only = Rules(full_identity=False, atomic_press=True)
        self.assertEqual(self.facts(*case, pid_only), danger)
        self.assertEqual(self.facts(*case, ATOMIC), set())

    def test_mac_sleeps_just_before_the_press(self):
        case = ([start(1)], [SLEEP])
        self.assertEqual(self.facts(*case, REAL), {mac.AFTER_SLEEP})
        self.assertEqual(self.facts(*case, ATOMIC), set())

    def test_commands_run_in_the_wrong_order(self):
        # Spoken Start, then Stop. Stop ran first, then Skydive was reopened.
        case = ([start(1), stop(2)], [REOPEN])
        self.assertEqual(
            self.facts(*case, REAL),
            {mac.REORDERED, mac.WRONG_PROCESS, mac.AFTER_STOP},
        )
        # No kind of press helps. The scripts can't see the spoken order.
        self.assertEqual(self.facts(*case, ATOMIC), {mac.REORDERED})
        # Without reopening, refusing to cold-launch prevents it.
        self.assertEqual(self.facts([start(1), stop(2)], [], REAL), set())


if __name__ == "__main__":
    unittest.main()
