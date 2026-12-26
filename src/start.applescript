-- Hey Sky: start
-- STATUS: candidate, never run. Refuses to act until calibrated (TESTING.md).
--
-- Contents of the "Run AppleScript" action in the "Hey Sky" shortcut.
--
-- Two documented keys do the work, and both are TOGGLES:
--   Control-Space  opens or reopens Skydive;  if it is showing, minimizes it.
--   Command-D      switches an active Skydive between Voice and Typing.
-- So the script reads Skydive's state first and sends a key only when that
-- state makes the result unambiguous. Unknown state: no key, and a notice.
--
-- Only one run at a time. If a run fails AFTER sending a key, later runs are
-- refused until you check Skydive and clear the lock (README.md), because
-- trying again could send the same toggle twice.

-- CALIBRATION ------------------------------------------------------------
-- Copy these from inspect-state.applescript. Each signature must appear in
-- every sample of its own state and in no sample of any other state.

-- Skydive's process name, confirmed by the inspector WHILE Skydive is open.
-- Expected to be "Skydive", but a wrong name would make a live session look
-- closed, and Control-Space would then be sent to it. Required.
property skydiveAppName : ""

property listeningSignature : "" -- required: voice is on
property inactiveSignature : "" -- required: showing, voice is off
property minimizedSignature : "" -- optional: without it, minimized is unknown

-- SETTINGS ---------------------------------------------------------------

property chatAppName : "ChatGPT"

-- Seconds to wait after a cold launch before sending Control-Space. A guess:
-- OpenAI publishes no "ready" signal.
property coldLaunchDelay : 10

-- Seconds to keep looking for each app or state. Slow reads can extend it.
property appearTimeout : 20

-- Expanded by the shell, not by this script.
property lockPath : "\"$(/usr/bin/getconf DARWIN_USER_TEMP_DIR)hey-sky-$(/usr/sbin/sysctl -n kern.bootsessionuuid).lock\""

-- The Stop script creates this file. Keep the path identical in both.
property stopPath : "\"$(/usr/bin/getconf DARWIN_USER_TEMP_DIR)hey-sky.stop\""

-- Must match ChatGPT > Settings > Keyboard shortcuts > Open Skydive.
on sendOpenShortcut()
	tell application "System Events" to keystroke space using {control down}
end sendOpenShortcut

-- MAIN -------------------------------------------------------------------

property keySent : false

-- Silent only when voice is confirmed on. The returned text is for testing.
on run {input, parameters}
	set keySent to false
	set haveLock to false
	try
		if skydiveAppName is "" or listeningSignature is "" or inactiveSignature is "" then error "Not calibrated. Nothing was sent."
		takeLock()
		set haveLock to true
		do shell script "/bin/rm -f " & stopPath
		set outcome to startSkydive()
		try -- If this fails, voice is still on; the next run is refused.
			releaseLock()
		end try
		return outcome
	on error errorText number errorNumber
		if haveLock and not keySent then
			try
				releaseLock()
			end try
		end if
		display notification errorText with title "Hey Sky"
		return "FAILED: " & errorText & " (" & errorNumber & ")"
	end try
end run

on startSkydive()
	if isRunning(skydiveAppName) then
		set currentState to waitForState({"listening", "inactive", "minimized"})
		if currentState is "minimized" then
			requireNotStopped()
			set keySent to true
			sendOpenShortcut()
			set currentState to waitForState({"listening", "inactive"})
		end if
	else
		openSkydive()
		set currentState to waitForState({"listening", "inactive"})
	end if

	requireNotStopped()
	if currentState is "listening" then return "LISTENING: voice was already on."
	if currentState is not "inactive" then
		if presence() is "no window" then error "Skydive is running but shows no readable window, so voice was left alone."
		error "Skydive's state was not recognized, so voice was left alone."
	end if

	bringSkydiveToFront()
	requireNotStopped()
	if readState() is not "inactive" then error "Skydive's state changed, so voice was left alone."
	-- Reading can be slow, so focus is checked last, directly before the key.
	tell application "System Events"
		if not (frontmost of application process skydiveAppName) then error "Skydive lost focus, so voice was left alone."
		set keySent of me to true
		keystroke "d" using {command down}
	end tell

	set currentState to waitForState({"listening"})
	requireNotStopped()
	if currentState is "listening" then return "LISTENING: voice started."
	error "Voice was requested, but listening was not detected."
end startSkydive

on openSkydive()
	if not isRunning(chatAppName) then
		do shell script "/usr/bin/open -g -a " & quoted form of chatAppName
		if not waitUntilRunning(chatAppName) then error "ChatGPT did not launch."
		delay coldLaunchDelay
	end if
	requireNotStopped()
	if isRunning(skydiveAppName) then return -- It opened by itself.
	set keySent to true
	sendOpenShortcut()
	-- No retry: a second press could minimize a Skydive that opened slowly.
	if not waitUntilRunning(skydiveAppName) then error "Skydive did not open."
end openSkydive

-- Command-D means something else in other apps (Finder duplicates files).
on bringSkydiveToFront()
	tell application "System Events"
		set frontmost of application process skydiveAppName to true
		repeat 10 times
			if frontmost of application process skydiveAppName then return
			delay 0.2
		end repeat
	end tell
	error "Skydive could not be brought to the front, so voice was left alone."
end bringSkydiveToFront

-- LOCK -------------------------------------------------------------------

-- mkdir either creates the folder or fails, so two runs cannot both pass.
-- The boot ID in the name means a restart also clears it.
on takeLock()
	try
		do shell script "/bin/mkdir " & lockPath
	on error
		error "Another run is active, or an earlier one needs checking. This one sent nothing."
	end try
end takeLock

-- Called before each key and before reporting success, so "Stop Skydive" also
-- cancels a Start that is still waiting.
on requireNotStopped()
	if (do shell script "/bin/test -e " & stopPath & " && echo stopped || echo clear") is not "clear" then error "Stop was requested, so this start gave up. If Skydive is open, quit it from the Dock."
end requireNotStopped

on releaseLock()
	do shell script "/bin/rmdir " & lockPath
end releaseLock

-- STATE ------------------------------------------------------------------

-- Waits for a wanted state seen twice in a row; otherwise returns "unknown".
on waitForState(wantedStates)
	set previousState to "unknown"
	repeat (appearTimeout * 2) times
		set currentState to readState()
		if currentState is previousState and currentState is in wantedStates then return currentState
		set previousState to currentState
		delay 0.5
	end repeat
	return "unknown"
end waitForState

on readState()
	set seen to controlSignatures()
	set matches to {}
	considering case
		if seen contains {listeningSignature} then set end of matches to "listening"
		if seen contains {inactiveSignature} then set end of matches to "inactive"
		if minimizedSignature is not "" and seen contains {minimizedSignature} then set end of matches to "minimized"
	end considering
	-- None, or more than one, means the state cannot be trusted.
	if (count of matches) is 1 then return item 1 of matches
	return "unknown"
end readState

-- "no process", "no window" or "window". "No process" means only that nothing
-- runs under this exact name.
on presence()
	tell application "System Events"
		if not (exists application process skydiveAppName) then return "no process"
		if (count of windows of application process skydiveAppName) is 0 then return "no window"
	end tell
	return "window"
end presence

on isRunning(appName)
	tell application "System Events" to return (exists application process appName)
end isRunning

on waitUntilRunning(appName)
	repeat (appearTimeout * 2) times
		if isRunning(appName) then return true
		delay 0.5
	end repeat
	return false
end waitUntilRunning

-- READING CONTROLS (keep identical in inspect-state.applescript) ----------

-- One line per control: role | name | description | on/off value.
-- Text fields and conversation text are skipped.
on controlSignatures()
	set found to {}
	tell application "System Events"
		if not (exists application process skydiveAppName) then return found
		repeat with aWindow in (windows of application process skydiveAppName)
			repeat with anElement in (entire contents of aWindow)
				try -- Elements can disappear while being read.
					if role of anElement is in {"AXButton", "AXCheckBox", "AXRadioButton", "AXMenuButton", "AXPopUpButton"} then
						set end of found to my signatureOf(contents of anElement)
					end if
				end try
			end repeat
		end repeat
	end tell
	return found
end controlSignatures

on signatureOf(anElement)
	set {theName, theDescription, theValue} to {"", "", ""}
	tell application "System Events"
		set theRole to role of anElement
		try
			set theName to (name of anElement) as text
		end try
		try
			set theDescription to (description of anElement) as text
		end try
		try
			set rawValue to value of anElement
			if class of rawValue is in {integer, boolean} then set theValue to rawValue as text
		end try
	end tell
	return theRole & " | " & theName & " | " & theDescription & " | " & theValue
end signatureOf
