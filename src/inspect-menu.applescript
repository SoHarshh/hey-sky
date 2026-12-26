-- Hey Sky: inspect menu
-- STATUS: candidate, never run. For the Session menu test in TESTING.md only,
-- NOT for a session you need.
--
-- Read-only: checks whether Skydive's own menu bar has a Session menu that
-- offers Start Voice or Stop Voice. It presses, selects and opens nothing,
-- sends no keys, and writes no files or logs. It does not read windows.
--
-- The menu and item names are a claim from another project (PRIOR_ART.md), not
-- from OpenAI. Any other menu or item is counted, never named, because it
-- could contain personal text.
--
-- "OFFERS START" describes the menu. Whether it means voice is off is what
-- the test has to establish.

property skydiveName : "Skydive"
property menuName : "Session"
property startNames : {"Start Voice"}
property stopNames : {"Stop Voice"}

-- Time to put Skydive back in the state being tested.
property countdown : 5

on run
	delay countdown
	set currentStep to "finding the process"
	try
		with timeout of 10 seconds
			tell application "System Events"
				set ownerIDs to unix id of (every application process whose name is skydiveName)
				if (count of ownerIDs) is not 1 then return "RESULT: " & (count of ownerIDs) & " PROCESSES NAMED " & skydiveName
				set ownerID to item 1 of ownerIDs

				tell (first application process whose unix id is ownerID)
					set report to linefeed & "Owner: " & skydiveName & ", process ID " & ownerID & ", in front: " & frontmost & ", windows: " & (count of windows)

					set currentStep to "finding the menu"
					if not (exists menu bar 1) then return "RESULT: NO MENU BAR" & report
					set report to report & linefeed & "Top-level menus: " & (count of menu bar items of menu bar 1)
					set sessionMenus to (every menu bar item of menu bar 1 whose name is menuName)
					if (count of sessionMenus) is not 1 then return "RESULT: " & (count of sessionMenus) & " MENUS NAMED " & menuName & report

					set currentStep to "reading the menu"
					set startOffered to false
					set stopOffered to false
					set otherCount to 0
					repeat with anItem in (menu items of menu 1 of item 1 of sessionMenus)
						set itemKind to my classify(name of anItem)
						if itemKind is "OTHER" then
							set otherCount to otherCount + 1
						else
							set isEnabled to enabled of anItem
							if itemKind is "START" and isEnabled then set startOffered to true
							if itemKind is "STOP" and isEnabled then set stopOffered to true
							set report to report & linefeed & itemKind & ": \"" & (name of anItem) & "\", role: " & (role of anItem) & ", enabled: " & isEnabled & ", actions: " & my joined(name of actions of anItem)
						end if
					end repeat
					set report to report & linefeed & "Other items, not named: " & otherCount
				end tell
			end tell
		end timeout
	on error number errorNumber
		-- The message is left out: it can quote an item's name.
		return "RESULT: UNREADABLE while " & currentStep & " (" & errorNumber & ")"
	end try

	if startOffered and stopOffered then return "RESULT: OFFERS BOTH" & report
	if startOffered then return "RESULT: OFFERS START" & report
	if stopOffered then return "RESULT: OFFERS STOP" & report
	return "RESULT: OFFERS NEITHER" & report
end run

-- Exact names only. Near matches count as OTHER.
on classify(itemName)
	considering case
		if startNames contains {itemName} then return "START"
		if stopNames contains {itemName} then return "STOP"
	end considering
	return "OTHER"
end classify

on joined(theItems)
	set AppleScript's text item delimiters to ", "
	set joinedText to theItems as text
	set AppleScript's text item delimiters to ""
	return joinedText
end joined
