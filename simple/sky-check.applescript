-- Sky Check: a read-only look at what the launcher can see
-- STATUS: source for review. Compiles; never run.
--
-- The first action in a separate "Sky Check" shortcut, as "Run AppleScript",
-- followed by "Show Notification". It makes the same reads as readState() in
-- start.applescript, but says how far it got and the error number.
--
-- It has no command that presses, opens, quits, types or saves anything.
-- SKY-CHECK.md explains each result.

use scripting additions
use framework "Foundation"

on run {input, parameters}
	set clockTime to time string of (current date)
	set hostName to (current application's NSProcessInfo's processInfo()'s processName()) as text

	-- Three looks, so that a menu caught while changing shows up as a difference.
	set look1 to lookOnce()
	delay 0.5
	set look2 to lookOnce()
	delay 0.5
	set look3 to lookOnce()

	if look1 is look2 and look2 is look3 then
		set looks to "3 same: " & look1
	else
		set looks to look1 & " | " & look2 & " | " & look3
	end if
	return clockTime & " " & hostName & " | " & looks
end run

-- A  apps named Skydive       B  its menu bars
-- C  its Session menus        D  the Start Voice and Stop Voice items
on lookOnce()
	set found to ""
	set stepName to "A"
	try
		with timeout of 5 seconds
			tell application "System Events"
				set appCount to count of (every application process whose name is "Skydive")
				set found to "A" & appCount
				if appCount is 0 then
					set similarCount to count of (every application process whose name contains "Skydive" and name is not "SkydiveHelper")
					return found & " similar" & similarCount
				end if
				if appCount > 1 then return found
				tell (first application process whose name is "Skydive")
					set stepName to "B"
					set barCount to count of menu bars
					set found to found & " B" & barCount
					set stepName to "C"
					set sessionItems to (every menu bar item of menu bar 1 whose name is "Session")
					set sessionCount to count of sessionItems
					set found to found & " C" & sessionCount
					if sessionCount is not 1 then return found
					set stepName to "D"
					set sessionMenu to menu 1 of item 1 of sessionItems
					set startItems to enabled of (every menu item of sessionMenu whose name is "Start Voice")
					set stopItems to enabled of (every menu item of sessionMenu whose name is "Stop Voice")
				end tell
			end tell
		end timeout
	on error number errorNumber
		-- Leaves out the error's text, which could quote something on screen.
		if found is not "" then set found to found & " "
		return found & stepName & " error " & errorNumber
	end try
	return found & " Start[" & listText(startItems) & "] Stop[" & listText(stopItems) & "]"
end lookOnce

on listText(values)
	set saved to AppleScript's text item delimiters
	set AppleScript's text item delimiters to ","
	set joined to values as text
	set AppleScript's text item delimiters to saved
	return joined
end listText
