-- Hey Sky: stop (second candidate)
-- STATUS: source for review. Compiles; never run.
--
-- Runs from Shortcuts as "Run AppleScript". Cancels any waiting start, then
-- asks Skydive to quit. That ends listening and any task Skydive is doing.
--
--   SUCCESS  Skydive was found, and has quit.
--   FAILED   Skydive still seems to be open. Quit it from the Dock.
--   UNKNOWN  Skydive wasn't found, or an earlier start might still act.
--
-- Quitting from the Dock always works and needs none of this.
--
-- New in this version: it counts its checks instead of watching the clock, so
-- sleep can't use up its time. It never refuses for being late, or because the
-- Mac may be locked: ending listening is the safe direction.

property allowQuit : false -- ships switched off; see TESTING.md

property skydiveName : "Skydive"

-- At least half a second each, so 45 seconds or more. Meant to be longer than a
-- start can take to notice that it was cancelled.
property stopChecks : 90

global turn, stopNumber, startAction, recorded

on run {input, parameters}
	if not allowQuit then
		set outcome to "DRY RUN: would cancel any start and ask Skydive to quit. Skydive is " & lookForSkydive() & "."
	else
		set outcome to stopSkydive()
	end if
	if outcome does not start with "SUCCESS" then display notification outcome with title "Stop Skydive"
	return outcome
end run

on stopSkydive()
	set recorded to false
	try
		cancelStart()
		set recorded to true
	end try
	-- Even if that failed, carry on: quitting matters more than the records.

	set wasFound to false
	set timesGone to 0
	set checks to 0
	repeat stopChecks times
		set seen to lookForSkydive()
		if seen is "open" then
			set wasFound to true
			set timesGone to 0
			if checks mod 10 is 0 then askToQuit()
			set checks to checks + 1
		else if seen is "not found" then
			set timesGone to timesGone + 1
			if timesGone ≥ 4 and (not recorded or startIsOver()) then exit repeat
		else
			set timesGone to 0
		end if
		delay 0.5
	end repeat

	if timesGone < 4 then return "FAILED: Skydive may still be open and listening. Quit it from the Dock."
	if not recorded then return "UNKNOWN: Skydive isn't running now, but an earlier start could not be cancelled. Watch for it to reopen."
	if not startIsOver() then return "UNKNOWN: Skydive isn't running now, but an earlier start may still act. Watch for it to reopen."

	try
		closeRecords()
	on error
		return "UNKNOWN: Skydive isn't running, but the records could not be closed. Hey Sky will refuse until they are."
	end try
	if wasFound then return "SUCCESS: Skydive has quit."
	return "UNKNOWN: No Skydive was found. If you can see it, quit it from the Dock."
end stopSkydive

on lookForSkydive()
	try
		with timeout of 5 seconds
			tell application "System Events"
				if exists (first application process whose name is skydiveName) then return "open"
				if exists (first application process whose name contains skydiveName) then return "unclear"
			end tell
		end timeout
		return "not found"
	on error
		return "unclear"
	end try
end lookForSkydive

-- Doesn't wait for a reply, so a dialog in Skydive can't hang this script.
on askToQuit()
	try
		ignoring application responses
			tell application skydiveName to quit
		end ignoring
	end try
end askToQuit

-- RECORDS (recordTools() is the same in start.applescript, which explains them)

on recordTools()
	return "umask 077; B=$(/usr/sbin/sysctl -n kern.bootsessionuuid) && [ -n \"$B\" ] || exit 9; D=\"$HOME/Library/Application Support/Hey Sky/$B\"; /bin/mkdir -p \"$D\" && cd \"$D\" || exit 9; make() { t=$(/usr/bin/mktemp tmp.XXXXXX) || return 9; printf %s \"$2\" > \"$t\" && /bin/ln \"$t\" \"$1\" 2>/dev/null; s=$?; /bin/rm -f \"$t\"; return $s; }; "
end recordTools

-- Announces this stop, then cancels both actions of any open turn. An action
-- that Start has already claimed can't be cancelled.
on cancelStart()
	set announce to "m=1; while [ -e \"stop-$m\" ]; do m=$((m+1)); done; make \"stop-$m\" x || exit 1; "
	set cancel to "n=0; while [ -e \"run-$((n+1))\" ]; do n=$((n+1)); done; r=none; if [ $n -gt 0 ] && [ ! -e \"ended-$n\" ]; then r=cancelled; for a in open voice; do make \"$a-$n\" cancelled; [ \"$(/bin/cat \"$a-$n\")\" = cancelled ] || r=claimed; done; fi; echo \"$m $n $r\""
	set reply to do shell script recordTools() & announce & cancel
	set stopNumber to word 1 of reply
	set turn to word 2 of reply
	set startAction to word 3 of reply
end cancelStart

-- True once no earlier start can still open Skydive or press anything.
on startIsOver()
	if startAction is not "claimed" then return true
	try
		do shell script recordTools() & "[ -e finished-" & turn & " ]"
		return true
	on error
		return false
	end try
end startIsOver

-- Allows the next start. Also closes earlier stops that didn't finish.
on closeRecords()
	set endTurn to "if [ " & turn & " -gt 0 ]; then [ -e ended-" & turn & " ] || make ended-" & turn & " x || exit 1; fi; "
	set endStops to "i=1; while [ $i -le " & stopNumber & " ]; do [ -e \"stopped-$i\" ] || make \"stopped-$i\" x || exit 1; i=$((i+1)); done"
	do shell script recordTools() & endTurn & endStops
end closeRecords
