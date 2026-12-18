# Changelog

All notable changes to Spruce are listed here.

The format follows [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/), and Spruce uses [Semantic Versioning 2.0.0](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.1] - 2026-12-18

### Added

- **Uninstall Spruce** on the disk image. It quits Spruce and moves the app, its history and its settings to the Trash, so you can still put them back until you empty the Trash. Startup agents you switched off with Spruce are left where they are, and it tells you where.

### Changed

- A new installer window: the Spruce icon and **Install Spruce** at the top, an arrow showing where to drag Spruce, and Uninstall Spruce below, on a light green background.
- Release pages and the README show the Spruce icon at the top, so you can see what you're downloading.

## [1.1.0] - 2026-12-18

### Added

- **Spruce updates itself.** **Spruce → Check for Updates…** shows what's new in a newer version. It downloads the update only when you click **Install Update**, and installs it when you click **Install and Relaunch** (or when you next quit Spruce). Automatic checks, about once a day, are off until you turn them on: Spruce asks once, and **Spruce → Check for Updates Automatically** changes it. Updates come from this project's GitHub releases and must be signed with the Studio SinX key. Built with [Sparkle](https://sparkle-project.org) 2.11.0. Spruce 1.0.x can't update itself, so download this version once; later versions can then be installed from Spruce.

### Changed

- The privacy policy explains the update check: what is sent (a request to GitHub with the app's name and version), when, and what Spruce saves for it. Spruce refuses the cookies GitHub sets, so checks carry no identifier.
- **Help → Check for New Versions** is now **Help → Release Notes**.

## [1.0.2] - 2026-12-18

### Added

- Screenshots of Spruce in the README.
- `scripts/make-demo-home.sh`, which makes a folder of realistic made-up files for screenshots, and a `--screenshot` flag that hides the test-mode banner.
- Performance asks for confirmation before running maintenance tasks, and says plainly what each one changes for good.

### Changed

- Module names: **Smart Care** is now **Checkup**, **Space Lens** is now **Disk Map**, **Trash Bins** is now **Trash**, and **Large & Old Files** is now **Large Files**.
- Malware Check says "Nothing suspicious found" instead of "No threats found", since it checks startup items only.
- Maintenance task descriptions no longer promise fixes they can't guarantee. Thinning Time Machine snapshots now says it deletes local snapshots permanently.
- The Full Disk Access banner now also appears in Checkup, Trash and Privacy, and explains that without it the Trash, Mail downloads, Safari data and recent-items lists look empty.

### Fixed

- **Duplicates** can no longer remove every copy of a file: one copy of each is always kept, even if you tick the whole group.
- **Privacy:** Firefox's saved form entries (autofill) are no longer pre-selected.
- The README, privacy policy and About panel no longer say Empty Trash is the only permanent action, and describe accurately what Privacy, the Uninstaller and the safety guard cover.
- The privacy policy now covers everything Spruce reads and changes, including startup agents it switches off.
- Malware Check now says "1 item needs a look" instead of "1 items need a look".
- Checkup and Dashboard say "1 suspicious startup item" in the singular.
- The release workflow stops if the changelog has no section for the version, instead of publishing empty notes.

## [1.0.1] - 2026-12-18

### Added
- Contact details for the developer: **Help → Contact the Developer…** and an email link in the About panel. Both only open a new message in your own mail app.
- A Contact section in the README.

### Changed
- The privacy policy, security policy and code of conduct now list **sindujands@gmail.com** as a contact. The privacy policy explains how emails you choose to send are handled, stored and deleted on request.
- The "New issue" page on GitHub now points to the contact details for questions and feedback.

## [1.0.0] - 2026-12-18

First public release.

### Added
- **Dashboard:** health status, live CPU, memory, disk and battery, the last checkup's findings, cleanup history for the last 30 days, and quick actions.
- **Smart Care:** a one-click checkup across junk, Trash, startup items, app leftovers and large files.
- **Cleanup:**
  - **System Junk:** caches, logs, saved app state, developer caches, Mail attachments and old installers.
  - **Trash Bins:** permanently deletes only the items you tick.
- **Protection:**
  - **Malware Check:** heuristic review of launch agents and daemons.
  - **Privacy:** browser history, caches and cookies, and recent-items lists.
- **Speed:**
  - **Performance:** maintenance tasks, and switching your own startup agents on and off.
  - **Monitor:** live system stats, also in the menu bar.
- **Applications:** an **Uninstaller** that also removes an app's leftovers, and finds leftovers of apps already deleted.
- **Files:**
  - **Large & Old Files**
  - **Duplicates:** always keeps one copy
  - **Space Lens**
- **Safety:**
  - Everything goes to the Trash first.
  - Every removal is confirmed.
  - A safety guard protects system, credential and personal-data locations, even through symlinks.
- **Test mode** (`--home=<folder>`) for trying cleanups on fake files.
- About panel, Help menu links, privacy policy, and install guide.
- Universal app (Apple silicon and Intel) for macOS 14 and later.

[unreleased]: https://github.com/sindujan/Spruce/compare/v1.1.1...HEAD
[1.1.1]: https://github.com/sindujan/Spruce/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/sindujan/Spruce/compare/v1.0.2...v1.1.0
[1.0.2]: https://github.com/sindujan/Spruce/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/sindujan/Spruce/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/sindujan/Spruce/releases/tag/v1.0.0
