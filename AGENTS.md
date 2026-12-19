# Wally

Android-only, MTN MoMo-only, fully offline personal spending tracker for Ghana (Flutter + Drift + Riverpod + GoRouter, with a thin Kotlin `SmsBridge`).

## Definition of Done

This overrides any global npm/Next.js defaults. `bash scripts/check.sh` runs all of these; it's what the pre-push hook and CI run, so it must pass before you call work done. Review against `REVIEW.md` before saying a branch is ready to merge.
- `dart analyze` passes with zero issues in every touched Dart package.
- `dart test` passes in every touched Dart package.
- From Milestone 2 onward, `flutter analyze` and `flutter test` in `apps/mobile` pass with zero issues.

## Hard Rules (Carried from Quail)

- **Money is `int` pesewas**, parsed by exact decimal string arithmetic. Never use `double` in money paths.
- **Time is UTC epoch milliseconds**, formatted and cycled in `Africa/Accra` (UTC+0, no DST).
- **Never invent message formats.** Every parser template exists only where a verified redacted fixture exists.
- **Never log SMS bodies, amounts, names, or phone numbers** (release builds use a no-op logger; test output stays pristine).
- **Filter senders inside the Android `ContentResolver` query.** Never read non-allowlisted SMS into memory.
- **User edits win.** Re-parsing never overwrites fields on a transaction where `user_edited = true`.
- **Unredacted SMS never enter the repository.**
- **No `INTERNET` permission in release builds.** The main `AndroidManifest.xml` strips it with `tools:node="remove"`.

## Read First

- **V1 Design Spec (binding authority):** `docs/superpowers/specs/2026-12-10-wally-design.md` (read before starting any milestone).
- **Models & Contracts Addendum:** `docs/superpowers/specs/2026-12-10-wally-models-and-contracts.md`.
- **HCI & UX Contract:** `docs/hci-contract.md` (read before any UI work; `[check]` rules are verified in M4 and gate release in M5).
- **V1 Scope Guard:** Anything listed under "Not in V1" in the spec (`§2`) requires an explicit spec change before implementation.
