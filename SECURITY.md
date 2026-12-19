# Security policy

## Supported versions

Only the latest release gets security fixes. Link Director updates itself, so please update before
reporting.

| Version | Supported |
|---|---|
| Latest release | Yes |
| Older releases | No |

## Reporting a vulnerability

Please don't open a public issue for a security problem. Report it privately instead:
[Report a vulnerability](https://github.com/ItsMrAkhil/link-director/security/advisories/new).

Include what you found, the steps to reproduce it, and the version and macOS version you used.
You'll get a reply within 7 days. Once a fix is released, you'll be credited in the release notes
unless you'd rather not be.

## Scope

Link Director is the default browser, so it sees every link you open. Reports about these are
especially welcome:

- links opening somewhere other than where the user chose, or rules being bypassed
- the update process (Sparkle, the appcast and its signatures)
- anything that sends link data off the Mac, beyond short-link lookups and the update check
