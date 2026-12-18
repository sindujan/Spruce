# Changelog

All notable changes to Spruce are listed here.

The format follows [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/), and Spruce uses [Semantic Versioning 2.0.0](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **Spruce updates itself.** **Spruce → Check for Updates…** shows what's new in a newer version. It downloads the update only when you click **Install Update**, and installs it when you click **Install and Relaunch** (or when you next quit Spruce). Automatic checks, about once a day, are off until you turn them on: Spruce asks once, and **Spruce → Check for Updates Automatically** changes it. Updates come from this project's GitHub releases and must be signed with the Studio SinX key. Built with [Sparkle](https://sparkle-project.org) 2.11.0.
- Screenshots of Spruce in the README.
- `scripts/make-demo-home.sh`, which makes a folder of realistic made-up files for screenshots, and a `--screenshot` flag that hides the test-mode banner.

### Changed

- The privacy policy explains the update check: what is sent (a request to GitHub with the app's name and version), when, and what Spruce saves for it. Spruce refuses the cookies GitHub sets, so checks carry no identifier.
- **Help → Check for New Versions** is now **Help → Release Notes**.

### Fixed

- Malware Check now says "1 item needs a look" instead of "1 items need a look".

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

[unreleased]: https://github.com/sindujan/Spruce/compare/v1.0.1...HEAD
[1.0.1]: https://github.com/sindujan/Spruce/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/sindujan/Spruce/releases/tag/v1.0.0
