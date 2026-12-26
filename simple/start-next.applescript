-- Hey Sky: start, next version
-- STATUS: source for review. Tested only against a pretend app; NEVER RUN with
-- Skydive. start.applescript is the version in use. All switches are off here.
--
-- Differences from start.applescript:
--   1. When Skydive's state isn't clear, it says which step failed and the error.
--   2. An unclear look before acting is repeated for up to 2 seconds, unless macOS
--      refused access. It still needs a clear ON or OFF before doing anything.
--      Tests showed why: the service that reads menus is sometimes too busy to
--      answer within 5 seconds (error -1712).
--   3. While voice is coming on after a launch, one unclear look no longer ends
--      the wait. It keeps looking until connectLimit.
--   4. If voice comes on by itself just before Start Voice would be chosen, that
--      counts as success, not failure.
--   5. Before opening anything, it checks that it can read menus at all.
--
-- The only action in the "Hey Sky" shortcut, as "Run AppleScript". If Skydive is
-- closed it opens it, opening ChatGPT first if needed. Then it chooses Start
-- Voice if Skydive's Session menu offers it. Every run ends in one of these,
-- followed by how many seconds each step took:
--   SUCCESS  Skydive's menu says voice is on. Not proof that it hears you.
--   FAILED   Nothing was sent to Skydive. Safe to try again.
--   UNKNOWN  Something was sent and the result isn't clear. Look at Skydive.
--   DRY RUN  Stopped just before an action that is switched off below.
--
-- A start waits if another has just acted, but two can still overlap, so it relies
-- on its actions being harmless when repeated. That is NOT assumed: each stays off until README.md's
-- tests show it. "Stop Skydive" cancels a start that is still waiting.

use scripting additions
use framework "Foundation"
use framework "AppKit"
use framework "CoreGraphics"

property allowOpen : false -- opens ChatGPT and Skydive, only when no Skydive is found
property allowPress : false -- chooses Start Voice, only when the menu offers it

property chatName : "ChatGPT"
property skydiveName : "Skydive"
property helperName : "SkydiveHelper" -- keeps running after Skydive quits
-- If the name fails when Skydive is closed, tests may allow "-b com.openai.sky.dive", the
-- identifier Skywake uses.
property openSkydiveWith : "-a Skydive"
property menuName : "Session"
property startName : "Start Voice"
property stopName : "Stop Voice"

-- Seconds. All are guesses until measured. The limits only matter when
-- something goes wrong; each wait ends as soon as it can.
property pollTime : 0.2
property chatLimit : 20
property openLimit : 20
-- While voice connects, the menu still says Start Voice. After Skydive opens, or
-- another start acts, voice gets this long to come on before Start Voice is chosen.
property connectLimit : 10
property unclearLimit : 2
property confirmLimit : 10
property timeLimit : 60 -- no action later than this after starting
property sleepAllowance : 2 -- a larger gap between the clocks counts as sleep

-- macOS refused Automation, or Accessibility.
property refusals : {-1743, -25211}

property ourError : 9000
property dryRun : 9001

global somethingSent, wallAtStart, awakeAtStart, timings, myStart, whyUnclear, wasRefused

on run {input, parameters}
	set somethingSent to false
	set timings to ""
	set myStart to ""
	set whyUnclear to ""
	set wasRefused to false
	try
		set outcome to "SUCCESS: " & startVoice()
	on error errorMessage number errorNumber
		if errorNumber is dryRun then
			set outcome to "DRY RUN: " & errorMessage
		else
			-- Other messages could quote something from the screen.
			if errorNumber is not ourError then set errorMessage to "macOS error " & errorNumber & "."
			if somethingSent then
				set outcome to "UNKNOWN: " & errorMessage & " Look at Skydive before trying again."
			else
				set outcome to "FAILED: " & errorMessage & " Nothing was sent to Skydive."
			end if
		end if
	end try
	if outcome does not start with "SUCCESS" then display notification outcome with title "Hey Sky"
	return outcome & " [Seconds: " & timings & "]"
end run

on startVoice()
	set wallAtStart to wallSeconds()
	set awakeAtStart to awakeSeconds()

	set seen to lookClearly()
	mark("first look")
	if seen is "NOT FOUND" then
		set seen to openSkydive()
	else if seen is "OFF" and otherStart() then
		set seen to waitForVoice()
	end if
	checkMac()
	if seen is "ON" then return "Skydive's menu says voice is on. Start Voice was not pressed."
	if seen is not "OFF" then giveUp("Skydive's state isn't clear: " & whyUnclear & ".")

	-- Voice looks off. Look again, so a flicker doesn't count.
	delay pollTime
	set seen to lookClearly()
	if seen is "ON" then return "Skydive's menu says voice is on. Start Voice was not pressed."
	if seen is not "OFF" then giveUp("Skydive changed while it was being checked.")
	checkMac()
	if not allowPress then error "would press Start Voice." number dryRun
	if otherStart() then giveUp("Another start is under way.")
	noteStart()
	pressStart()
	mark("pressed")

	set timesOn to 0
	set deadline to wallSeconds() + confirmLimit
	repeat until wallSeconds() > deadline
		delay pollTime
		checkMac()
		if readState() is "ON" then
			set timesOn to timesOn + 1
			if timesOn is 2 then
				mark("voice on")
				return "Skydive's menu says voice is on."
			end if
		else
			set timesOn to 0
		end if
	end repeat
	giveUp("Start Voice was pressed, but the menu doesn't say voice is on.")
end startVoice

-- Always looks again at least once if the first look is unclear.
on lookClearly()
	set seen to readState()
	set deadline to wallSeconds() + unclearLimit
	repeat while seen is "UNCLEAR" and not wasRefused and wallSeconds() < deadline
		delay pollTime
		set seen to readState()
	end repeat
	return seen
end lookClearly

-- Notes the seconds since this script started. Speaking the phrase and starting
-- the shortcut take extra time that can't be seen here.
on mark(stepName)
	set elapsed to awakeSeconds() - awakeAtStart
	set tenths to round (elapsed * 10)
	if timings is not "" then set timings to timings & ", "
	set timings to timings & stepName & " " & (tenths / 10)
end mark

-- OPENING

-- Opens ChatGPT first if it isn't ready, then Skydive, each once. Opening
-- ChatGPT doesn't open Skydive. This opened a closed Skydive once, with ChatGPT open.
-- Finding none first can't prove that none is there, so this is safe only if
-- opening Skydive again changes nothing.
on openSkydive()
	checkMac()
	checkMenuAccess()
	if not chatIsReady() then
		if not allowOpen then error "would open ChatGPT, then Skydive." number dryRun
		do shell script "/usr/bin/open -g -a " & quoted form of chatName
		set deadline to wallSeconds() + chatLimit
		repeat until chatIsReady()
			if wallSeconds() > deadline then giveUp("ChatGPT didn't open.")
			delay pollTime
		end repeat
		mark("ChatGPT ready")
		checkMac()
		-- ChatGPT might have opened Skydive by itself.
		if readState() is not "NOT FOUND" then return waitForSkydive()
	end if

	if not allowOpen then error "would open Skydive." number dryRun
	noteStart()
	set somethingSent to true
	try
		do shell script "/usr/bin/open " & openSkydiveWith
	on error
		giveUp("macOS couldn't find Skydive to open it.")
	end try
	return waitForSkydive()
end openSkydive

-- Counts Finder's menu bars, since Finder is normally running. Without this, a
-- caller that can't read menus would open apps and then be unable to check them.
on checkMenuAccess()
	try
		with timeout of 5 seconds
			tell application "System Events" to set barCount to count of menu bars of (first application process whose name is "Finder")
		end timeout
	on error number errorNumber
		giveUp("This way of starting can't read menus (error " & errorNumber & ").")
	end try
	if barCount is 0 then giveUp("This way of starting can't read menus.")
end checkMenuAccess

-- Ready means that macOS can read its menu bar. That may be too early for
-- ChatGPT to help Skydive open; the tests check it.
on chatIsReady()
	try
		with timeout of 5 seconds
			tell application "System Events"
				return exists menu bar 1 of (first application process whose name is chatName)
			end tell
		end timeout
	on error
		return false
	end try
end chatIsReady

on waitForSkydive()
	set deadline to wallSeconds() + openLimit
	set seen to readState()
	repeat until seen is "ON" or seen is "OFF"
		if wallSeconds() > deadline then giveUp("Skydive didn't open, or its menu can't be read.")
		delay pollTime
		set seen to readState()
	end repeat
	mark("Skydive open")
	return waitForVoice()
end waitForSkydive

-- Returns as soon as voice is on, or once it has stayed off for connectLimit.
on waitForVoice()
	set seen to "OFF"
	set deadline to wallSeconds() + connectLimit
	repeat while (seen is "OFF" or seen is "UNCLEAR") and not wasRefused and wallSeconds() < deadline
		delay pollTime
		set seen to readState()
	end repeat
	if seen is "UNCLEAR" and not wasRefused then return lookClearly()
	return seen
end waitForVoice

-- Saves the time, so that another "Hey Sky" soon after waits instead of acting
-- too. Two that act within the same fraction of a second can still overlap.
on noteStart()
	set myStart to do shell script "D=\"$HOME/Library/Application Support/Hey Sky\"; /bin/mkdir -p \"$D\" && echo \"$(/bin/date +%s) $$\" | /usr/bin/tee \"$D/last-start\""
end noteStart

on otherStart()
	set saved to readSaved("last-start")
	if saved is myStart then return false
	try
		return ((word 1 of saved) as real) + connectLimit > wallSeconds()
	on error
		giveUp("The last start can't be read.")
	end try
end otherStart

-- Returns "0" if the file isn't there.
on readSaved(fileName)
	return do shell script "F=\"$HOME/Library/Application Support/Hey Sky/" & fileName & "\"; if [ -e \"$F\" ]; then /bin/cat \"$F\"; else echo 0; fi"
end readSaved

-- PRESSING

-- Finds the item by its exact name in the same command that presses it. macOS
-- doesn't promise that these happen as one step.
on pressStart()
	set somethingSent to true
	with timeout of 10 seconds
		tell application "System Events"
			tell (first application process whose name is skydiveName)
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

-- READING SKYDIVE

-- Reads only the Session menu's Start Voice and Stop Voice items.
-- ON or OFF needs exactly one of them, switched on. Anything else is UNCLEAR.
-- whyUnclear says why, using only counts, step names and error numbers.
on readState()
	set whyUnclear to ""
	set wasRefused to false
	set stepName to "finding Skydive"
	try
		with timeout of 5 seconds
			tell application "System Events"
				set found to count of (every application process whose name is skydiveName)
				if found is 0 then
					-- A similar name may mean Skydive was renamed.
					if exists (first application process whose name contains skydiveName and name is not helperName) then
						set whyUnclear to "only an app with a similar name was found"
						return "UNCLEAR"
					end if
					return "NOT FOUND"
				end if
				if found > 1 then
					set whyUnclear to "more than one Skydive is open"
					return "UNCLEAR"
				end if
				set stepName to "reading its menu bar"
				tell (first application process whose name is skydiveName)
					set sessionMenus to (every menu bar item of menu bar 1 whose name is menuName)
					set menuCount to count of sessionMenus
					if menuCount is not 1 then
						set whyUnclear to "it has " & menuCount & " Session menus"
						return "UNCLEAR"
					end if
					set stepName to "reading its Session menu"
					set sessionMenu to menu 1 of item 1 of sessionMenus
					set startItems to enabled of (every menu item of sessionMenu whose name is startName)
					set stopItems to enabled of (every menu item of sessionMenu whose name is stopName)
				end tell
			end tell
		end timeout
	on error number errorNumber
		set whyUnclear to stepName & " failed with error " & errorNumber
		if errorNumber is in refusals then
			set wasRefused to true
			set whyUnclear to whyUnclear & ". If access was only just allowed, quit and reopen Skydive"
		end if
		return "UNCLEAR"
	end try
	if startItems is {true} and stopItems is {} then return "OFF"
	if startItems is {} and stopItems is {true} then return "ON"
	set whyUnclear to "Start Voice and Stop Voice aren't as expected"
	return "UNCLEAR"
end readState

-- LATENESS, STOP, SLEEP AND LOCKING

-- Called before every action. The Mac can still sleep or lock between this and
-- the action itself, and passing does NOT prove that the Mac is unlocked.
on checkMac()
	set elapsed to wallSeconds() - wallAtStart
	if elapsed > timeLimit then giveUp("Too much time has passed.")
	checkStop()
	-- Ordinary time keeps going during sleep and awake time doesn't.
	set gap to elapsed - (awakeSeconds() - awakeAtStart)
	if gap > sleepAllowance or gap < -sleepAllowance then giveUp("The Mac slept, or its clock changed.")

	set session to readSession()
	if onConsole of session is not true then giveUp("This account may not be the one on screen.")
	if displayAwake of session is not true then giveUp("The display may be asleep.")
	if dataAvailable of session is not true then giveUp("The Mac may be locked.")
end checkMac

-- "Stop Skydive" saves its time in this file. A stop in the same second as this
-- start also counts. If the file can't be understood, start refuses.
on checkStop()
	set stoppedAt to readSaved("last-stop")
	try
		set stoppedAt to stoppedAt as real
	on error
		giveUp("The last stop can't be read. Say Stop Skydive, then try again.")
	end try
	if stoppedAt + 1 > wallAtStart then giveUp("Stop was requested.")
end checkStop

-- THE MAC

on wallSeconds()
	return (current application's NSDate's |date|()'s timeIntervalSince1970()) as real
end wallSeconds

-- Apple: the time the system has been awake since it last restarted.
on awakeSeconds()
	return (current application's NSProcessInfo's processInfo()'s systemUptime()) as real
end awakeSeconds

-- Each value is true, false, or missing if macOS didn't answer.
--   onConsole      this account is the one using the screen
--   displayAwake   the main display is on
--   dataAvailable  data protected by the lock can be read
on readSession()
	set onConsole to missing value
	set displayAwake to missing value
	set dataAvailable to missing value
	try
		-- /dev/console belongs to the account using the screen.
		set onConsole to ((do shell script "/usr/bin/stat -f %u /dev/console") is (do shell script "/usr/bin/id -u"))
	end try
	try
		set asleep to (current application's CGDisplayIsAsleep(current application's CGMainDisplayID())) as integer
		set displayAwake to (asleep is 0)
	end try
	try
		set dataAvailable to (current application's NSApplication's sharedApplication()'s isProtectedDataAvailable()) as boolean
	end try
	return {onConsole:onConsole, displayAwake:displayAwake, dataAvailable:dataAvailable}
end readSession
