-- Hey Sky: stop
-- STATUS: see "Stopping by voice" in STATUS.md for what has been tested.
-- stop-first.applescript is the earlier version, run by hand with Skydive.
--
-- The only action in the "Stop Skydive" shortcut, as "Run AppleScript". It asks
-- Skydive to quit, which ends listening AND any task Skydive is doing. First it
-- saves the time, so that a start still waiting for ChatGPT or Skydive gives up.
-- It isn't a switch: it never opens Skydive, and running it twice is harmless.
--
--   SUCCESS  Skydive has quit and stayed closed for 3 seconds, or it had quit
--            and a newer "Open Sky" has taken over.
--   NOTHING  Skydive wasn't open.
--   FAILED   Skydive still seems to be open. Quit it from the Dock.
--   UNKNOWN  Skydive is closed, but a waiting start couldn't be cancelled.
--   DRY RUN  Quitting is switched off below.
--
-- It never forces Skydive to quit, and never refuses for being late or because
-- the Mac may be locked. Quitting from the Dock needs none of this.

use scripting additions
use framework "Foundation"
use framework "AppKit"

property allowQuit : true
property skydiveName : "Skydive"
property helperName : "SkydiveHelper" -- keeps running after Skydive quits
property pollTime : 0.25
property closedFor : 3 -- seconds it must stay closed, to catch a late launch
property askAgainAfter : 5 -- seconds between requests to quit
property mostAsks : 3
property timeLimit : 25

on run {input, parameters}
	if allowQuit then
		set outcome to stopSkydive()
	else
		set outcome to "DRY RUN: would ask Skydive to quit. Skydive is " & (state of lookForSkydive()) & "."
	end if
	if outcome does not start with "SUCCESS" then display notification outcome with title "Stop Skydive"
	return outcome
end run

on stopSkydive()
	set began to awakeSeconds()
	set stoppedAt to cancelStart()
	set wasFound to false
	set asks to 0
	set askedAt to 0
	set closedSince to missing value
	repeat until awakeSeconds() - began > timeLimit
		set seen to lookForSkydive()
		if state of seen is "closed" then
			if closedSince is missing value then set closedSince to awakeSeconds()
			if awakeSeconds() - closedSince ≥ closedFor then
				if stoppedAt is 0 then return "UNKNOWN: Skydive is closed, but a waiting start could not be cancelled. Watch for it to open."
				if wasFound then return "SUCCESS: Skydive has quit."
				return "NOTHING: Skydive wasn't open."
			end if
		else
			set closedSince to missing value
			if state of seen is "open" then
				-- Someone said "Open Sky" after this stop. Leave the new one alone.
				if newerStart(stoppedAt) then return "SUCCESS: A newer start has taken over."
				set wasFound to true
				if asks < mostAsks and (asks is 0 or awakeSeconds() - askedAt ≥ askAgainAfter) then
					askToQuit(processID of seen, asks)
					set asks to asks + 1
					set askedAt to awakeSeconds()
				end if
			end if
		end if
		delay pollTime
	end repeat
	return "FAILED: Skydive may still be open and listening. Quit it from the Dock."
end stopSkydive

-- Returns the saved time, or 0 if it couldn't be saved. Then carry on anyway:
-- quitting matters more.
on cancelStart()
	try
		return (do shell script "D=\"$HOME/Library/Application Support/Hey Sky\"; /bin/mkdir -p \"$D\" && /bin/date +%s | /usr/bin/tee \"$D/last-stop\"") as real
	on error
		return 0
	end try
end cancelStart

-- A start saves its time just before it opens Skydive. One that was already
-- under way could save up to about a second after this stop, so allow for that.
on newerStart(stoppedAt)
	if stoppedAt is 0 then return false
	try
		set saved to do shell script "/bin/cat \"$HOME/Library/Application Support/Hey Sky/last-start\""
		return ((word 1 of saved) as real) > stoppedAt + 1
	on error
		return false
	end try
end newerStart

on lookForSkydive()
	try
		with timeout of 5 seconds
			tell application "System Events"
				set found to unix id of (every application process whose name is skydiveName)
				if found is not {} then return {state:"open", processID:item 1 of found}
				if exists (first application process whose name contains skydiveName and name is not helperName) then return {state:"unclear", processID:0}
			end tell
		end timeout
		return {state:"closed", processID:0}
	on error
		return {state:"unclear", processID:0}
	end try
end lookForSkydive

-- Uses Apple's documented way to quit an app normally. In tests macOS sometimes
-- said it had sent that, but it never arrived, so every request sends it again.
-- From the second request on, or if macOS refuses the first, a quit command goes
-- too. That one may make macOS ask to let this control Skydive. Neither waits
-- for an answer, so a question in Skydive can't hang this script.
on askToQuit(processID, asks)
	set wasSent to false
	try
		set theApp to current application's NSRunningApplication's runningApplicationWithProcessIdentifier:processID
		if theApp is not missing value then set wasSent to (theApp's terminate()) as boolean
	end try
	if asks > 0 or not wasSent then quitByName()
end askToQuit

on quitByName()
	try
		ignoring application responses
			tell application skydiveName to quit
		end ignoring
	end try
end quitByName

on awakeSeconds()
	return (current application's NSProcessInfo's processInfo()'s systemUptime()) as real
end awakeSeconds
