-- Uninstall Spruce: quits Spruce, then moves the app and everything it saved (history, settings, caches) to the
-- Trash, so it can all be put back until you empty the Trash. The only thing it clears outright is the copy of
-- Spruce's settings that macOS keeps in memory, and only once their file is safely in the Trash.
-- It touches only Spruce's own items: apps are checked by bundle identifier, and the history folder only if it
-- holds nothing but Spruce's history files. Startup agents that Spruce switched off are left where they are.
use AppleScript version "2.4"
use framework "Foundation"
use scripting additions

property bundleID : "com.studiosinx.Spruce"
property title : "Uninstall Spruce"

on run
	set homePath to POSIX path of (path to home folder)
	set iconFile to path to resource "applet.icns"
	set fm to current application's NSFileManager's defaultManager()

	-- What's there now (checked again after Spruce has quit).
	set installed to my spruceApps(homePath)
	set saved to my savedItems(homePath)
	set historyDir to homePath & "Library/Application Support/Spruce"
	set foreignHistory to ((fm's fileExistsAtPath:historyDir) as boolean) and not my isOnlySpruceHistory(historyDir)

	-- Apps this account can't move (for example /Applications for a standard user) are left to Finder.
	set blocked to {}
	repeat with p in installed
		if not ((fm's isDeletableFileAtPath:(p as text)) as boolean) then set end of blocked to (p as text)
	end repeat

	if installed is {} and saved is {} then
		display dialog "Spruce isn't installed in Applications and has no saved history or settings, so there's nothing to remove." buttons {"OK"} default button "OK" with title title with icon iconFile
		return
	else if blocked is not {} then
		display dialog "Spruce is installed where this account can't move it:" & return & (my joinList(blocked)) & return & return & "To remove the app, drag it to the Trash in Finder (Finder asks for an administrator's password)." & return & return & "Do you want to quit Spruce now and move its history and settings to the Trash?" buttons {"Cancel", "Move to Trash"} default button "Move to Trash" cancel button "Cancel" with title title with icon iconFile
		set removeApps to false
	else if installed is {} then
		display dialog "Spruce isn't installed in Applications." & return & return & "Do you want to move its saved history and settings to the Trash? This quits Spruce if it's open." buttons {"Cancel", "Move to Trash"} default button "Move to Trash" cancel button "Cancel" with title title with icon iconFile
		set removeApps to false
	else
		display dialog "Uninstall Spruce?" & return & return & "This quits Spruce and moves the app, its history and its settings to the Trash. You can put them back from the Trash until you empty it." buttons {"Cancel", "Uninstall"} default button "Uninstall" cancel button "Cancel" with title title with icon iconFile
		set removeApps to true
	end if

	-- 1. Quit Spruce, so it can't write its history or settings again after they're moved.
	if not my quitSpruce() then
		display dialog "Spruce couldn't be quit, so nothing was moved." & return & return & "Quit Spruce from its menu bar icon or the Dock, then open Uninstall Spruce again." buttons {"OK"} default button "OK" with title title with icon caution
		return
	end if
	delay 1 -- let macOS finish writing Spruce's settings and window state

	-- 2. Look again, then move the app and its data to the Trash.
	set toMove to my savedItems(homePath)
	if removeApps then set toMove to (my spruceApps(homePath)) & toMove
	set failed to {}
	set moved to {}
	repeat with p in toMove
		if my moveToTrash(p as text) then
			set end of moved to (p as text)
		else
			set end of failed to (p as text)
		end if
	end repeat

	-- 3. Forget the copy of the settings macOS holds in memory, but only once their file is in the Trash
	--    (or there was no file), so nothing is lost that can't be put back.
	set prefsFile to homePath & "Library/Preferences/" & bundleID & ".plist"
	if failed does not contain prefsFile and not ((fm's fileExistsAtPath:prefsFile) as boolean) then
		try
			do shell script "defaults delete " & bundleID & " 2>/dev/null || true"
		end try
	end if

	-- The closing message.
	if removeApps and failed is {} then
		set msg to "Spruce has been moved to the Trash."
	else if failed is {} then
		set msg to "Spruce's history and settings have been moved to the Trash."
	else
		set msg to "These couldn't be moved to the Trash:" & return & (my joinList(failed)) & return & return & "Drag them to the Trash yourself to finish."
	end if
	if blocked is not {} then set msg to msg & return & return & "To remove the app, drag it to the Trash in Finder:" & return & (my joinList(blocked))
	if foreignHistory then set msg to msg & return & return & "~/Library/Application Support/Spruce was left in place because it holds files Spruce didn't make."
	if my hasDisabledAgents(homePath) then set msg to msg & return & return & "Startup agents you switched off with Spruce are still in ~/Library/LaunchAgents/Disabled by Spruce. To switch one back on, move its file to ~/Library/LaunchAgents."
	if removeApps and failed is {} then set msg to msg & return & return & "You can now eject the Spruce disk image."
	if failed is {} then
		display dialog msg buttons {"Done"} default button "Done" with title title with icon iconFile
	else
		display dialog msg buttons {"OK"} default button "OK" with title title with icon caution
	end if
end run

-- Spruce apps in the Applications folders: only bundles whose identifier is Spruce's.
on spruceApps(homePath)
	set found to {}
	repeat with p in {"/Applications/Spruce.app", homePath & "Applications/Spruce.app"}
		set b to (current application's NSBundle's bundleWithPath:(p as text))
		if b is not missing value then
			if ((b's bundleIdentifier()) as text) is bundleID then set end of found to (p as text)
		end if
	end repeat
	return found
end spruceApps

-- Everything Spruce and the libraries it uses save for this account, that exists right now.
on savedItems(homePath)
	set candidates to {¬
		homePath & "Library/Preferences/" & bundleID & ".plist", ¬
		homePath & "Library/Caches/" & bundleID, ¬
		homePath & "Library/HTTPStorages/" & bundleID, ¬
		homePath & "Library/HTTPStorages/" & bundleID & ".binarycookies", ¬
		homePath & "Library/Saved Application State/" & bundleID & ".savedState"}
	set found to my existing(candidates)
	set historyDir to homePath & "Library/Application Support/Spruce"
	if my existing({historyDir}) is not {} and my isOnlySpruceHistory(historyDir) then set end of found to historyDir
	return found
end savedItems

-- True if the folder holds nothing but Spruce's history files (activity.json, activity-unreadable*.json).
on isOnlySpruceHistory(dir)
	set names to (current application's NSFileManager's defaultManager()'s contentsOfDirectoryAtPath:dir |error|:(missing value))
	if names is missing value then return false
	repeat with n in (names as list)
		set n to n as text
		if not (n is "activity.json" or n is ".DS_Store" or (n starts with "activity-unreadable" and n ends with ".json")) then return false
	end repeat
	return true
end isOnlySpruceHistory

on hasDisabledAgents(homePath)
	set names to (current application's NSFileManager's defaultManager()'s contentsOfDirectoryAtPath:(homePath & "Library/LaunchAgents/Disabled by Spruce") |error|:(missing value))
	if names is missing value then return false
	repeat with n in (names as list)
		if (n as text) ends with ".plist" then return true
	end repeat
	return false
end hasDisabledAgents

on runningSpruces()
	return (current application's NSRunningApplication's runningApplicationsWithBundleIdentifier:bundleID) as list
end runningSpruces

-- Asks every running Spruce to quit, then forces it if it hasn't after 10 seconds. Returns false if one is
-- still running.
on quitSpruce()
	if runningSpruces() is {} then return true
	repeat with a in runningSpruces()
		a's terminate()
	end repeat
	repeat 20 times
		if runningSpruces() is {} then return true
		delay 0.5
	end repeat
	repeat with a in runningSpruces()
		a's forceTerminate()
	end repeat
	repeat 10 times
		if runningSpruces() is {} then return true
		delay 0.5
	end repeat
	return false
end quitSpruce

-- The paths in the list that exist.
on existing(paths)
	set fm to current application's NSFileManager's defaultManager()
	set found to {}
	repeat with p in paths
		if (fm's fileExistsAtPath:(p as text)) as boolean then set end of found to (p as text)
	end repeat
	return found
end existing

-- Moves one item to the current user's Trash, as Finder does. Returns false if macOS refuses.
on moveToTrash(p)
	set fm to current application's NSFileManager's defaultManager()
	set theURL to current application's NSURL's fileURLWithPath:p
	set {ok, theError} to fm's trashItemAtURL:theURL resultingItemURL:(missing value) |error|:(reference)
	return ok as boolean
end moveToTrash

on joinList(l)
	set AppleScript's text item delimiters to return
	set s to l as text
	set AppleScript's text item delimiters to ""
	return s
end joinList
