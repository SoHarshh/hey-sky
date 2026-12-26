-- Hey Sky: stop
-- STATUS: candidate, never run. See TESTING.md.
-- WARNING: running this ends the live Skydive session.
--
-- Contents of the "Run AppleScript" action in the "Stop Skydive" shortcut.
--
-- Asks Skydive to quit, the scripted counterpart of the documented
-- "right-click its icon in the Dock and select Quit". It does not use Esc
-- twice: OpenAI documents that as stopping a task, not as ending listening,
-- and Esc would also reach whichever app is in front.

-- Skydive's process name, confirmed by the inspector WHILE Skydive is open.
-- Expected to be "Skydive", but a wrong name would make this report that a
-- live session is not open. Required.
property skydiveAppName : ""

-- Seconds to wait for Skydive to close. It is never force-quit.
property quitTimeout : 10

-- Tells a Start that is still waiting to give up. Keep the path identical in
-- both scripts.
property stopPath : "\"$(/usr/bin/getconf DARWIN_USER_TEMP_DIR)hey-sky.stop\""

-- Silent unless something fails. The returned text is for testing.
on run {input, parameters}
	try
		return stopSkydive()
	on error errorText number errorNumber
		display notification errorText with title "Stop Skydive failed"
		return "FAILED: " & errorText & " (" & errorNumber & ")"
	end try
end run

on stopSkydive()
	do shell script "/usr/bin/touch " & stopPath
	if skydiveAppName is "" then error "Not calibrated. Quit Skydive from the Dock."
	-- Checked first so that the quit request cannot launch Skydive.
	if not isRunning(skydiveAppName) then error "Skydive was not found. If it is open, quit it from the Dock."

	with timeout of quitTimeout seconds
		tell application skydiveAppName to quit
	end timeout

	repeat (quitTimeout * 2) times
		if not isRunning(skydiveAppName) then return "CLOSED: Skydive quit."
		delay 0.5
	end repeat
	error "Skydive is still open and may be listening. Quit it from the Dock."
end stopSkydive

on isRunning(appName)
	tell application "System Events" to return (exists application process appName)
end isRunning
