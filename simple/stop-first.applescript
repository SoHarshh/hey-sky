-- Hey Sky: stop (simple version)
-- STATUS: tested on one Mac on December 25, 2026, by hand. Switched ON.
--
-- The only action in the "Stop Skydive" shortcut, as "Run AppleScript". It asks
-- Skydive to quit, which ends listening and any task Skydive is doing. First it
-- saves the time, so that a start still waiting for ChatGPT or Skydive gives up.
--
--   SUCCESS  Skydive was found, has quit, and stayed closed for 5 seconds.
--   FAILED   Skydive still seems to be open. Quit it from the Dock.
--   UNKNOWN  Skydive wasn't found, or a waiting start couldn't be cancelled.
--   DRY RUN  Quitting is switched off below.
--
-- It never refuses for being late or because the Mac may be locked. Quitting
-- from the Dock always works and needs none of this.

property allowQuit : true
property skydiveName : "Skydive"
property helperName : "SkydiveHelper" -- keeps running after Skydive quits
property checksInAll : 60 -- at least half a second each
property checksClosed : 10 -- in a row, to catch a start that opens it again

on run {input, parameters}
	if allowQuit then
		set outcome to stopSkydive()
	else
		set outcome to "DRY RUN: would ask Skydive to quit. Skydive is " & lookForSkydive() & "."
	end if
	if outcome does not start with "SUCCESS" then display notification outcome with title "Stop Skydive"
	return outcome
end run

on stopSkydive()
	set cancelled to cancelStart()
	set wasFound to false
	set timesOpen to 0
	set timesClosed to 0
	repeat checksInAll times
		set seen to lookForSkydive()
		if seen is "not found" then
			set timesClosed to timesClosed + 1
			if timesClosed is checksClosed then
				if not cancelled then return "UNKNOWN: Skydive isn't running, but a waiting start could not be cancelled. Watch for it to open."
				if wasFound then return "SUCCESS: Skydive has quit."
				return "UNKNOWN: No Skydive was found. If you can see it, quit it from the Dock."
			end if
		else
			set timesClosed to 0
			if seen is "open" then
				set wasFound to true
				if timesOpen mod 10 is 0 then askToQuit()
				set timesOpen to timesOpen + 1
			end if
		end if
		delay 0.5
	end repeat
	return "FAILED: Skydive may still be open and listening. Quit it from the Dock."
end stopSkydive

-- If this fails, carry on: quitting matters more.
on cancelStart()
	try
		do shell script "D=\"$HOME/Library/Application Support/Hey Sky\"; /bin/mkdir -p \"$D\" && /bin/date +%s > \"$D/last-stop\""
		return true
	on error
		return false
	end try
end cancelStart

on lookForSkydive()
	try
		with timeout of 5 seconds
			tell application "System Events"
				if exists (first application process whose name is skydiveName) then return "open"
				if exists (first application process whose name contains skydiveName and name is not helperName) then return "unclear"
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
