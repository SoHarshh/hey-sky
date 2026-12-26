-- Hey Sky: inspect state
-- STATUS: candidate. For test 3 only, NOT for a session you need.
-- An earlier version was run once, with Skydive collapsed, and found no
-- controls. It could not say why; this version reports the reason.
--
-- Read-only: reports Skydive's process, windows and control labels. It sends
-- no keys, clicks nothing, opens nothing and saves nothing. Put Skydive in one
-- state by hand, run this, and return to Skydive during the countdown.
--
-- PRIVATE OUTPUT: button names and descriptions can contain personal text,
-- such as a chat title. Remove those lines before sharing the result, and
-- never use one as a signature.
--
-- RESULT line:
--   NO PROCESS   nothing runs under this exact name: closed, or named otherwise
--   NO WINDOW    running, but macOS Accessibility reports no window
--   NO CONTROLS  a window is reported, but no control of a known kind
--   CONTROLS     labels follow
--   UNREADABLE   macOS refused or failed; says nothing about Skydive
-- "Process ID" must equal the PID that Activity Monitor shows for Skydive.
-- Only CONTROLS can supply a signature. None of the others proves that Skydive
-- is closed, minimized or not listening.

property skydiveAppName : "Skydive"
property countdown : 5

-- No parameters, so it also runs in Script Editor.
on run
	delay countdown
	try
		return inspect()
	on error errorText number errorNumber
		return "RESULT: UNREADABLE: " & errorText & " (" & errorNumber & ")"
	end try
end run

on inspect()
	tell application "System Events"
		set similarNames to name of (every application process whose name contains skydiveAppName or displayed name contains skydiveAppName)
	end tell
	set report to "Matching process names: " & joined(similarNames, ", ")

	set currentPresence to presence()
	if currentPresence is "no process" then return "RESULT: NO PROCESS" & linefeed & report

	tell application "System Events" to tell application process skydiveAppName
		set report to report & linefeed & "Process ID: " & unix id
		set report to report & linefeed & "In front: " & frontmost & linefeed & "Visible: " & visible
		set report to report & linefeed & "Windows: " & (count of windows)
	end tell
	if currentPresence is "no window" then return "RESULT: NO WINDOW" & linefeed & report

	set elementCount to 0
	tell application "System Events"
		repeat with aWindow in (windows of application process skydiveAppName)
			set elementCount to elementCount + (count of (entire contents of aWindow))
		end repeat
	end tell
	set report to report & linefeed & "Elements: " & elementCount

	set found to controlSignatures()
	if found is {} then return "RESULT: NO CONTROLS" & linefeed & report
	return "RESULT: CONTROLS" & linefeed & report & linefeed & "PRIVATE: remove personal text before sharing." & linefeed & joined(found, linefeed)
end inspect

on joined(theItems, separator)
	set AppleScript's text item delimiters to separator
	set joinedText to theItems as text
	set AppleScript's text item delimiters to ""
	return joinedText
end joined

-- "no process", "no window" or "window". "No process" means only that nothing
-- runs under this exact name.
on presence()
	tell application "System Events"
		if not (exists application process skydiveAppName) then return "no process"
		if (count of windows of application process skydiveAppName) is 0 then return "no window"
	end tell
	return "window"
end presence

-- READING CONTROLS (keep identical in start.applescript) ------------------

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
