-- Hey Sky: read the Mac (test only)
-- STATUS: source for review. Compiles; never run.
--
-- Shows what the start script would see while the Mac sleeps, locks or changes
-- user. It reads every 2 seconds for about a minute, then returns the list. It
-- doesn't look at Skydive or any other app, and saves nothing.
--
-- Run it from Shortcuts, as the start script is. Another app may get other
-- answers.

use scripting additions
use framework "Foundation"
use framework "AppKit"
use framework "CoreGraphics"

on run {input, parameters}
	set wallAtStart to wallSeconds()
	set awakeAtStart to awakeSeconds()
	set report to "Seconds, seconds asleep, on screen, logged in, display on, data available"
	repeat 30 times
		set wall to wallSeconds() - wallAtStart
		set awake to awakeSeconds() - awakeAtStart
		set session to readSession()
		set report to report & linefeed & (round wall) & ", " & (round (wall - awake)) & ", " & answer(onConsole of session) & ", " & answer(loginDone of session) & ", " & answer(displayAwake of session) & ", " & answer(dataAvailable of session)
		delay 2
	end repeat
	return report
end run

on answer(reading)
	if reading is true then return "yes"
	if reading is false then return "NO"
	return "no answer"
end answer

-- THE MAC (this section is the same in read-mac.applescript)

on wallSeconds()
	return (current application's NSDate's |date|()'s timeIntervalSince1970()) as real
end wallSeconds

-- Apple: the time the system has been awake since it last restarted.
on awakeSeconds()
	return (current application's NSProcessInfo's processInfo()'s systemUptime()) as real
end awakeSeconds

-- Each value is true, false, or missing if macOS didn't answer.
--   onConsole      this account is the one using the screen
--   loginDone      login has finished
--   displayAwake   the main display is on
--   dataAvailable  data protected by the lock can be read
on readSession()
	set onConsole to missing value
	set loginDone to missing value
	set displayAwake to missing value
	set dataAvailable to missing value
	try
		-- Key names from Apple's CGSession.h.
		set sessionInfo to current application's CGSessionCopyCurrentDictionary()
		set onConsole to (sessionInfo's objectForKey:"kCGSSessionOnConsoleKey") as boolean
		set loginDone to (sessionInfo's objectForKey:"kCGSessionLoginDoneKey") as boolean
	end try
	try
		set asleep to (current application's CGDisplayIsAsleep(current application's CGMainDisplayID())) as integer
		set displayAwake to (asleep is 0)
	end try
	try
		set dataAvailable to (current application's NSApplication's sharedApplication()'s isProtectedDataAvailable()) as boolean
	end try
	return {onConsole:onConsole, loginDone:loginDone, displayAwake:displayAwake, dataAvailable:dataAvailable}
end readSession
