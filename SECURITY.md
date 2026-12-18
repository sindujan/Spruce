# Security Policy

Spruce moves files to the Trash and can delete them permanently, so safety bugs matter. A safety bug is one that could make the app remove something the user didn't choose, or something outside the places it is meant to clean. A way to make Spruce install an update that wasn't signed with the Studio SinX key, or to make its update check send more than the [privacy policy](PRIVACY.md#network) says, is a security bug too.

## Supported versions

Only the latest release gets fixes. Please update before reporting.

| Version | Supported |
|---|---|
| Latest 1.x | ✅ |
| Older | ❌ |

## Reporting a vulnerability

**Please don't open a public issue.** Use GitHub's private reporting instead: go to the repository's **Security** tab, then **Report a vulnerability**.

If you can't use GitHub, email **[sindujands@gmail.com](mailto:sindujands@gmail.com)** with "Spruce security" in the subject.

Include:
- the Spruce version and macOS version;
- what happened and what you expected;
- steps to reproduce, ideally using test mode (`--home=<folder>`) rather than real files.

You should get a reply within 7 days. Once a fix is released, the report can be made public, with credit to you if you'd like.
