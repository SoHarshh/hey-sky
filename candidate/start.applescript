-- Hey Sky: start (candidate)
-- STATUS: source for review. Compiles; never run.
--
-- Runs from Shortcuts as "Run AppleScript". Every run ends in one of:
--   SUCCESS  Skydive's menu says voice is on. Not proof that it hears you.
--   FAILED   Nothing was sent to Skydive. Safe to try again.
--   UNKNOWN  Something was sent and the result isn't clear. Check Skydive.
--   DRY RUN  Stopped just before an action that is switched off below.
--
-- It can open Skydive at most once and press Start Voice at most once. Both
-- can act wrongly if Skydive changes just after the last check. See README.md.
-- It never sends keys: OpenAI says Skydive's shortcut can also stop and exit it.

-- Both ship switched off. Turn one on only when TESTING.md says so.
property allowOpen : false -- opens Skydive as an app, only when none is found
property allowPress : false -- presses Start Voice, only when the menu offers it

property chatName : "ChatGPT"
property skydiveName : "Skydive"
property menuName : "Session"
property startName : "Start Voice"
property stopName : "Stop Voice"

-- Seconds. All are guesses until measured.
property chatSettles : 10
property skydiveSettles : 3
property openLimit : 20
property confirmLimit : 10
property actionLimit : 60 -- no action later than this after starting

property ourError : 9000
property dryRun : 9001

global turn, startedAt, somethingSent

on run {input, parameters}
	set turn to 0
	set startedAt to current date
	set somethingSent to false
	set release to true

	try
		set outcome to "SUCCESS: " & startVoice()
	on error errorMessage number errorNumber
		if errorNumber is dryRun then
			set outcome to "DRY RUN: " & errorMessage
		else
			-- Other messages could quote something from the screen.
			if errorNumber is not ourError then set errorMessage to "macOS error " & errorNumber & "."
			if somethingSent then
				set release to false
				set outcome to "UNKNOWN: " & errorMessage & " Check Skydive, then say Stop Skydive before trying again."
			else
				set outcome to "FAILED: " & errorMessage & " Nothing was sent to Skydive."
			end if
		end if
	end try

	try
		finishTurn(release)
	on error
		set outcome to outcome & " Its record could not be closed, so the next start will refuse."
	end try

	if outcome does not start with "SUCCESS" then display notification outcome with title "Hey Sky"
	return outcome
end run

on startVoice()
	beginTurn()

	set seen to readState()
	if voiceState of seen is "NOT FOUND" then set seen to openSkydive()

	if voiceState of seen is "ON" then return "Skydive's menu says voice is on. Start Voice was not pressed."
	if voiceState of seen is not "OFF" then giveUp("Skydive's state isn't clear.")

	-- Voice looks off. Check that this is the same process, and still off.
	set thisID to ownerID of seen
	set startedAs to processStart(thisID)
	delay 1
	set seenAgain to readState()
	if voiceState of seenAgain is not "OFF" or ownerID of seenAgain is not thisID then giveUp("Skydive changed while it was being checked.")
	if processStart(thisID) is not startedAs then giveUp("Skydive restarted while it was being checked.")

	if not allowPress then error "would press Start Voice." number dryRun
	claim("voice")
	pressStart(thisID)

	-- Two readings in a row, so a flicker doesn't count.
	set timesOn to 0
	repeat confirmLimit times
		delay 1
		set seen to readState()
		if voiceState of seen is "ON" and ownerID of seen is thisID then
			set timesOn to timesOn + 1
			if timesOn is 2 then return "Skydive's menu says voice is on."
		else
			set timesOn to 0
		end if
	end repeat
	giveUp("Start Voice was pressed, but the menu doesn't say voice is on.")
end startVoice

-- OPENING SKYDIVE

-- Asks macOS to open Skydive by name. Untested: macOS may not know it by that
-- name, it may need ChatGPT, and what this does to a Skydive that is already
-- open is unknown. Finding none first can't rule that out, because Skydive may
-- open in the same instant.
on openSkydive()
	if not chatIsRunning() then
		if not allowOpen then error "would open ChatGPT, then Skydive." number dryRun
		do shell script "/usr/bin/open -g -a " & quoted form of chatName
		repeat openLimit times
			if chatIsRunning() then exit repeat
			delay 1
		end repeat
		if not chatIsRunning() then giveUp("ChatGPT didn't open.")
		delay chatSettles
	end if

	-- Skydive may appear by itself, so watch before sending anything.
	repeat 6 times
		set seen to readState()
		if voiceState of seen is not "NOT FOUND" then return waitUntilClear()
		delay 0.5
	end repeat

	if not allowOpen then error "would open Skydive." number dryRun
	claim("open")
	set somethingSent to true
	do shell script "/usr/bin/open -a " & quoted form of skydiveName
	set seen to waitUntilClear()
	if voiceState of seen is "NOT FOUND" then giveUp("Skydive didn't appear.")
	return seen
end openSkydive

-- Waits for a readable state, then lets it settle in case voice starts itself.
on waitUntilClear()
	repeat openLimit times
		set seen to readState()
		if voiceState of seen is "ON" or voiceState of seen is "OFF" then
			delay skydiveSettles
			return readState()
		end if
		delay 1
	end repeat
	return readState()
end waitUntilClear

on chatIsRunning()
	tell application "System Events"
		return exists (first application process whose name is chatName)
	end tell
end chatIsRunning

-- READING

-- Reads only the Session menu's Start Voice and Stop Voice items.
-- ON or OFF needs exactly one of them, switched on. Anything else is UNCLEAR.
on readState()
	try
		with timeout of 5 seconds
			tell application "System Events"
				set matches to unix id of (every application process whose name is skydiveName)
				if (count of matches) is 0 then
					-- A similar name may mean Skydive was renamed.
					if exists (first application process whose name contains skydiveName) then return {voiceState:"UNCLEAR", ownerID:0}
					return {voiceState:"NOT FOUND", ownerID:0}
				end if
				if (count of matches) > 1 then return {voiceState:"UNCLEAR", ownerID:0}
				set foundID to item 1 of matches

				tell (first application process whose unix id is foundID)
					set sessionMenus to (every menu bar item of menu bar 1 whose name is menuName)
					if (count of sessionMenus) is not 1 then return {voiceState:"UNCLEAR", ownerID:foundID}
					set sessionMenu to menu 1 of item 1 of sessionMenus
					set startItems to enabled of (every menu item of sessionMenu whose name is startName)
					set stopItems to enabled of (every menu item of sessionMenu whose name is stopName)
				end tell
			end tell
		end timeout
	on error
		return {voiceState:"UNCLEAR", ownerID:0}
	end try

	if startItems is {true} and stopItems is {} then return {voiceState:"OFF", ownerID:foundID}
	if startItems is {} and stopItems is {true} then return {voiceState:"ON", ownerID:foundID}
	return {voiceState:"UNCLEAR", ownerID:foundID}
end readState

-- A process ID can be reused, so its start time is compared as well.
on processStart(ownerID)
	return do shell script "LC_ALL=C /bin/ps -o lstart= -p " & ownerID
end processStart

-- ACTING

-- Finds the item by name in the same command that presses it. macOS doesn't
-- promise that these happen as one step.
on pressStart(theID)
	set somethingSent to true
	with timeout of 10 seconds
		tell application "System Events"
			tell (first application process whose unix id is theID and name is skydiveName)
				tell menu 1 of (first menu bar item of menu bar 1 whose name is menuName)
					perform action "AXPress" of (first menu item whose name is startName and enabled is true)
				end tell
			end tell
		end tell
	end timeout
end pressStart

on giveUp(reason)
	error reason number ourError
end giveUp

-- RECORDS (recordTools() is the same in stop.applescript)
--
-- Small files, each created once and never changed. If two scripts try to
-- create the same one, only the first succeeds. For turn N:
--   run-N       a Start took this turn
--   open-N      Start may open Skydive, or Stop cancelled it
--   voice-N     Start may press Start Voice, or Stop cancelled it
--   finished-N  that Start will do nothing more
--   ended-N     the next Start may begin
-- stop-M and stopped-M mark a Stop beginning and finishing.

on recordTools()
	return "umask 077; B=$(/usr/sbin/sysctl -n kern.bootsessionuuid) && [ -n \"$B\" ] || exit 9; D=\"$HOME/Library/Application Support/Hey Sky/$B\"; /bin/mkdir -p \"$D\" && cd \"$D\" || exit 9; make() { t=$(/usr/bin/mktemp tmp.XXXXXX) || return 9; printf %s \"$2\" > \"$t\" && /bin/ln \"$t\" \"$1\" 2>/dev/null; s=$?; /bin/rm -f \"$t\"; return $s; }; "
end recordTools

on beginTurn()
	set takeTurn to "n=0; while [ -e \"run-$((n+1))\" ]; do n=$((n+1)); done; if [ $n -gt 0 ] && [ ! -e \"ended-$n\" ]; then echo busy; exit 0; fi; n=$((n+1)); make \"run-$n\" start || { echo busy; exit 0; }; "
	set lookForStop to "for s in stop-*; do [ -e \"$s\" ] || continue; if [ ! -e \"stopped-${s#stop-}\" ]; then make \"finished-$n\" x; make \"ended-$n\" x; echo stopping; exit 0; fi; done; echo $n"
	set reply to do shell script recordTools() & takeTurn & lookForStop
	if reply is "busy" then giveUp("Another start is active, or an earlier one needs Stop Skydive first.")
	if reply is "stopping" then giveUp("A stop is still open. Say Stop Skydive again.")
	set turn to reply as integer
end beginTurn

-- Wins the right to do one action, once. Fails if Stop got there first.
on claim(actionName)
	if (current date) - startedAt > actionLimit then giveUp("Too much time has passed.")
	try
		do shell script recordTools() & "make " & actionName & "-" & turn & " claimed"
	on error
		giveUp("Stop was requested, or the record could not be written.")
	end try
end claim

on finishTurn(release)
	if turn is 0 then return
	set theScript to "make finished-" & turn & " x || exit 1"
	if release then set theScript to theScript & "; make ended-" & turn & " x || [ -e ended-" & turn & " ]"
	do shell script recordTools() & theScript
end finishTurn
