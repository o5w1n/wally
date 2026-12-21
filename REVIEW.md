# Review guide

Read before calling a Wally branch ready to merge. CI already runs `scripts/check.sh` (analyze and tests) and a debug APK build, so don't re-check what they cover.

## What counts as a failure

Any of these blocks the merge. Each one breaks a promise the app makes to its users (see `AGENTS.md` and the V1 spec):

- A `double` anywhere in a money path. Money is `int` pesewas from exact decimal string parsing.
- A timestamp that isn't UTC epoch milliseconds, or cycle and display logic outside `Africa/Accra`.
- A parser template with no matching verified, redacted fixture.
- Logging that could include an SMS body, amount, name or phone number.
- Reading SMS from senders outside the allowlist, or filtering after the `ContentResolver` query instead of inside it.
- Re-parsing that overwrites a field on a transaction where `user_edited = true`.
- An unredacted SMS anywhere in the repo, including tests and fixtures.
- The `INTERNET` permission reaching a release build.
- A feature listed under "Not in V1" (spec §2) with no spec change.
- UI that breaks a `[check]` rule in `docs/hci-contract.md`.

## How to report

- One finding per item, with a file and line as evidence (`apps/mobile/lib/...:42`) and the rule it breaks.
- Failures first. Then at most five nits; drop the rest.
- If nothing fails, say so in one line.
