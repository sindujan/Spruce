# Contributing to Spruce

Thanks for helping. Spruce is a free, open-source Mac cleaner maintained by Sindujan De Silva (Studio SinX).

## Ground rules

- **Safety first.** Spruce removes files. Any change that touches what gets found, pre-selected or removed needs a test, and must keep these rules:
  - every removal is reviewed by the user and confirmed;
  - everything goes to the Trash, except an explicit Empty Trash and maintenance tasks that are confirmed first and say plainly what they change for good;
  - `SafetyGuard` is never bypassed.
- **Privacy.** No analytics, telemetry or tracking, and no network code beyond the update check (`Sources/Spruce/Updater.swift`). File names and paths never leave the Mac and are never written to disk. See [PRIVACY.md](PRIVACY.md).
- Be kind. This project follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## Reporting a bug or asking for a feature

Open an issue and pick the matching form. For security problems, don't open a public issue: see [SECURITY.md](SECURITY.md).

## Building and testing

To build Spruce you need Swift 6.4: Xcode 27, or the matching Xcode Command Line Tools (`xcode-select --install`), on a macOS version they support. The app itself runs on macOS 14 or later.

```bash
./scripts/test.sh          # run the tests
./scripts/build-app.sh     # build build/Spruce.app
./scripts/build-dmg.sh     # build build/Spruce-<version>.dmg and its .sha256
```

**Never test cleanups on your real files.** Use test mode, which confines every scan and removal to a folder of fake junk:

```bash
./scripts/make-test-home.sh ~/Desktop/spruce-testhome
open build/Spruce.app --args --home=$HOME/Desktop/spruce-testhome
```

## Pull requests

1. Fork the repository and create a branch from `main`.
2. Keep each pull request to one change. Add or update tests in `Tests/SpruceCoreTests`.
3. Run `./scripts/test.sh` before you push. CI runs it on every pull request.
4. Add a line under **Unreleased** in [CHANGELOG.md](CHANGELOG.md).
5. Describe what changed and how you checked it, including screenshots for UI changes.

By contributing, you agree that your contribution is licensed under the project's [MIT License](LICENSE).

## Releases (maintainer)

Spruce uses [Semantic Versioning](https://semver.org): `MAJOR.MINOR.PATCH`.

1. Set the new version in the `VERSION` file (for example `1.1.0`).
2. In `CHANGELOG.md`, rename **Unreleased** to `[1.1.0] - YYYY-MM-DD`, add a new empty `## [Unreleased]` above it, and update the links at the bottom: `[unreleased]` compares from the new tag, and add a `[1.1.0]` compare link. If `PRIVACY.md` changed, set its **Effective date** and **Last updated** to the release date.
3. Commit both, then tag and push:
   ```bash
   git tag -a v1.1.0 -m "Spruce 1.1.0"
   git push origin main v1.1.0
   ```
4. The **Release** workflow checks that the tag matches `VERSION`, runs the tests, builds `Spruce-<version>.dmg` and its `.sha256`, and publishes a GitHub Release. The release notes come from that version's section of the changelog.

It also publishes `appcast.xml`, the update feed that **Check for Updates…** reads, signed with the update key (below). Pre-releases get no feed, so they are never offered as updates.

For a pre-release, use a version like `1.1.0-beta.1`. (The first version with updates, 1.1.0, must be a stable release: until a stable release has a feed, **Check for Updates…** in a pre-release finds no feed and shows an error.) The tag is `v1.1.0-beta.1`, and it is published as a GitHub pre-release. The app itself shows `1.1.0`.

The build number (`CFBundleVersion`) is the number of commits, so it always increases.

### The update signing key

Spruce installs an update only if it is signed with the Studio SinX EdDSA key, whose public half is `SUPublicEDKey` in `Resources/Info.plist`. Sparkle's tools are in `.build/artifacts/sparkle/Sparkle/bin/` after any build.

- **Where it lives:** the private key is in the maintainer's login Keychain (account `spruce`) and in the repository secret `SPARKLE_ED_PRIVATE_KEY`, which the Release workflow uses.
- **Backup:** Spruce is not signed with an Apple Developer ID, so **if the key is lost, existing installs can no longer update** and everyone has to download the next version by hand. Keep an offline copy, for example in a password manager.
- **Exporting it** (for the secret or the backup): `generate_keys --account spruce -x spruce-update-key.txt` writes the key as one line. Paste that line into the secret (Settings → Secrets and variables → Actions) or your password manager, then delete the file. Never commit it or print it in a log.
- **On a new Mac:** `generate_keys --account spruce -f spruce-update-key.txt` imports it into the Keychain. `generate_keys --account spruce -p` prints the public key, which must match `SUPublicEDKey`.

### Testing an update locally

Do this before a release that changes the updater:

1. Build the older version with a low build number, `BUILD_NUMBER=100 ./scripts/build-app.sh`, and copy `build/Spruce.app` somewhere else, such as a temporary folder. (The next build overwrites `build/`.)
2. Build the newer version with a **higher** build number, which is what Sparkle compares: `BUILD_NUMBER=101 ./scripts/build-dmg.sh`, then `./scripts/make-appcast.sh http://localhost:8000/` (it signs with the Keychain key; `CHANGELOG.md` needs a section for the version in `VERSION`).
3. Serve it: `python3 -m http.server 8000 --bind localhost --directory build`.
4. Point Spruce at it: `defaults write com.studiosinx.Spruce SUFeedURL http://localhost:8000/appcast.xml`. This affects **every** copy of Spruce on this Mac until you remove it.
5. Open the older copy and choose **Spruce → Check for Updates…**, **Install Update**, **Install and Relaunch**. **About Spruce** should then show the newer version.
6. Clean up: `defaults delete com.studiosinx.Spruce SUFeedURL`, and stop the server.
