# Spruce Privacy Policy

**Effective date:** 18 December 2026
**Last updated:** 18 December 2026 (version 1.1.0: checking for updates)
**Applies to:** Spruce for macOS, version 1.0.0 and later
**Published by:** Studio SinX (developer: Sindujan De Silva)

## The short version

Spruce runs entirely on your Mac. It sends no personal data to Studio SinX, and Studio SinX never sees how you use it. It has no accounts, no analytics, no advertising and no crash reporting. The only thing Spruce sends anywhere is a check for a new version of Spruce, to GitHub, when you ask or after you turn on automatic checks. Like any web request, that shows GitHub your IP address (see [Network](#network)).

## What Spruce looks at on your Mac

To find things you can clean, Spruce reads file and folder information **on your Mac only**. This includes names, sizes and dates, plus the contents of files when it looks for duplicates. The places it looks:

- Caches, logs, saved application state and developer tool caches in your user Library
- Your Trash
- Browser caches, history and cookie files (Safari, Chrome, Edge, Brave, Arc, Dia, Vivaldi, Firefox), so you can choose to remove them
- Startup items (launch agents and daemons), to flag suspicious ones
- Installed applications and their support files, for the Uninstaller
- Your home folder, for Large & Old Files, Duplicates and Space Lens
- System statistics (CPU, memory, disk, battery and running processes), for Monitor and the menu bar

Duplicates compares files by computing a checksum (SHA-256) of their contents. The checksum is kept in memory only while the scan runs.

None of this information leaves your Mac. When you quit the app, scan results are discarded, except for the summary described below.

## What Spruce saves on your Mac

Spruce keeps one small file so its Dashboard can show your last checkup and what you've cleaned over time:

`~/Library/Application Support/Spruce/activity.json`

It contains only dates, area names (such as "System Junk"), item counts and sizes. It contains **no file names, paths or file contents**. You can delete this file at any time. Spruce then starts a fresh history.

macOS may also save ordinary app state, such as window size and position, as it does for every app.

For software updates, Spruce saves a few settings in its preferences (`~/Library/Preferences/com.studiosinx.Spruce.plist`): whether automatic checks are on, whether it has asked you about them, when it last checked, any version you chose to skip, and a random number that Sparkle uses only on your Mac to spread updates out over time (it is never sent). While an update is being installed, the downloaded copy is kept in `~/Library/Caches/com.studiosinx.Spruce/org.sparkle-project.Sparkle` and removed when the installation finishes; anything left over and older than 10 days is removed the next time Spruce downloads an update. Spruce keeps no cookies and no copy of web responses.

## What Spruce changes on your Mac

Spruce removes nothing unless you select it and confirm.

- Everything you clean is **moved to the Trash**, so you can put it back.
- **Empty Trash** is the only action that deletes permanently. It asks you first and deletes only the items it listed.
- Maintenance tasks such as flushing the DNS cache are standard macOS commands that run only when you press Run.

## Permissions

- **Full Disk Access** (optional, granted by you in System Settings → Privacy & Security) lets Spruce see Mail and Safari data. You can turn it off at any time.
- **Folder access prompts** for Desktop, Documents, Downloads and similar folders come from macOS. You can allow or deny each one.
- **Administrator password:** some maintenance tasks need administrator rights. macOS asks for your password in its own dialog; Spruce never sees or stores it.

## Network

Spruce connects to the internet for one thing only: **checking for a new version of Spruce**. It uses [Sparkle](https://sparkle-project.org), the open-source updater many Mac apps use.

- **When:** only when you choose **Spruce → Check for Updates…**, or, if you turn on **Check for Updates Automatically**, about once a day. Spruce asks once, on its second launch, whether to check automatically; the answer is off until you choose. You can change it at any time in the Spruce menu.
- **What is sent:** a request to GitHub, where Spruce is published, for the update list (`github.com/sindujan/Spruce/releases`) and, only if you click **Install Update**, a download of the new version. GitHub serves these files from `github.com` and `release-assets.githubusercontent.com`. Each request includes your IP address, the app's name and version (for example `Spruce/1.1.0 Sparkle/2.11.0`) and standard web headers such as your preferred languages. There is no identifier: Spruce refuses the cookies GitHub sets. Sparkle's optional system profile is turned off, and nothing about your files or your Mac is sent.
- **Who receives it:** GitHub, which hosts Spruce's releases, under [GitHub's privacy statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement). Studio SinX does not receive it and can't see who checked.
- **Installing:** if a new version exists, Spruce shows you what's new. Nothing is downloaded or installed until you click **Install Update**. Spruce then installs it when you click **Install and Relaunch**, or the next time you quit Spruce. Every update must be signed with Studio SinX's key, or Spruce refuses it.

Test mode (`--home=`, for developers) never checks for updates.

Links in the Help menu and the About panel (to the GitHub project page, releases and issues) open in your web browser only when you click them. **Contact the Developer…** and the email address in the About panel only open a new message in your own mail app. Nothing is sent unless you write and send it yourself.
## Children

Spruce is general-purpose utility software. It collects no data from anyone, including children.

## Your rights

Spruce sends nothing to Studio SinX. Apart from the update check described in [Network](#network), the data Spruce uses stays on your Mac, under your control. The only personal data Studio SinX may hold is an email you choose to send. You can ask to see, correct or delete it at any time (see Contact below).

## Changes to this policy

If a future version changes how Spruce handles data, this policy will be updated before that version is released. The change will be listed in the [changelog](CHANGELOG.md), and the effective date above will change.

## Contact

For questions about privacy, email Sindujan De Silva (Studio SinX) at **[sindujands@gmail.com](mailto:sindujands@gmail.com)**, or open an issue on the project's GitHub page. Please don't post personal information in a public issue.

If you email, your message and email address are used only to read and respond to it, including investigating a problem you report. Emails are stored in the developer's Gmail account, with Google as the email provider. They are not shared with anyone else and never sold. Your name is published, for example as credit for a security report, only if you ask for that.

Emails are kept only as long as needed to deal with them. The lawful basis is the legitimate interest in answering you. You can ask to see, correct or delete your emails at any time by writing to the same address. If you're unhappy with how your data is handled, you can complain to the UK Information Commissioner's Office ([ico.org.uk](https://ico.org.uk)) or your local data protection authority.

For security problems, use the private reporting described in [SECURITY.md](SECURITY.md).
