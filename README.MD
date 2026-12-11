# Wally

An Android-only, MTN MoMo-only, fully offline personal spending tracker for Ghana. Wally turns MoMo SMS alerts into a clean daily spending ledger with zero accounts, zero cloud sync, and no internet permission in release builds.

![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)
![Framework](https://img.shields.io/badge/Flutter-Dart-02569B?logo=flutter&logoColor=white)
![Offline](https://img.shields.io/badge/Network-Offline--Only-black)

## Demo

> 🎥 Demo video coming soon

## Technologies Used

- **Dart & Flutter** — Pure-Dart parsing engine (`packages/wally_parser`) and mobile UI (`apps/mobile`, upcoming in M2)
- **Drift (SQLite)** — Local-only structured persistence
- **Riverpod & GoRouter** — State management and navigation
- **Kotlin (`SmsBridge`)** — Thin Android `ContentResolver` inbox query and live `SMS_RECEIVED` bridge

## Features

- **Parses** MTN MoMo SMS alerts into structured transactions using exact integer-pesewa arithmetic (`int`, never `double`)
- **Filters** SMS senders inside the Android `ContentResolver` query so non-allowlisted messages are never read into memory
- **Protects** user privacy by stripping `INTERNET` from release builds (`tools:node="remove"`) and never logging SMS bodies, amounts, names, or phone numbers
- **Redacts** sensitive details on-device with `AlertRedactor` before any unrecognised sample leaves the device
- **Preserves** manual edits (`user_edited = true`) so re-parsing never overwrites user-categorized transactions
- **Supports** offline quick-logging (`QuickLogParser`) and `Africa/Accra` (UTC+0) time cycling

## How It Was Built

Wally started with a broad cross-platform, cloud-synced scope, but an architectural review forced a hard reset: only MTN MoMo had verified message fixtures, and iOS lacks an SMS-read API. Rather than building on unverified assumptions, I rescoped V1 to an install-and-go Android app that does one thing well—reading MTN MoMo SMS locally with no sign-in, no CSV imports, and no backend.

To keep the core testable and portable, Milestone 1 isolated all parsing, redaction, OTP/promo filtering, and money math inside `packages/wally_parser` in pure Dart. Flutter was kept over native-only Kotlin for UI animation and mascot freedom, while Android SMS access stays behind a minimal Kotlin `SmsBridge` that passes raw allowlisted messages over a `MethodChannel` without duplicating parsing logic.

## What I Learned

- **Scope to verified fixtures, not wishlists:** Dropping 12 unverified providers and cloud sync early prevented months of brittle regex guesswork and sync edge cases.
- **Privacy works best as a build constraint:** Removing the `INTERNET` permission in release manifests is a stronger guarantee than any privacy policy—and directly supports Google Play's SMS-based money management exception.
- **Domain math belongs in types:** Representing money strictly as `int` pesewas and storing timestamps as UTC epoch milliseconds formatted in `Africa/Accra` eliminates floating-point drift and timezone bugs across the entire codebase.

## Possible Improvements

- Build the `apps/mobile` Flutter shell, Drift database, and Kotlin `SmsBridge` (Milestones 2–5)
- Add Telecel Cash, AT Money, and Ghanaian bank parsers once verified, redacted fixtures are collected
- Introduce an animated mascot and interactive daily triage flow for P2P transfers

## How to Run the Project

> **Note:** Milestone 1 (`packages/wally_parser`) is implemented. The `apps/mobile` Flutter app is planned for Milestone 2.

1. **Prerequisites:** Install the [Dart SDK](https://dart.dev/get-dart) (`^3.14.2`).

2. **Navigate to the parser package:**
   ```bash
   cd packages/wally_parser
   ```

3. **Install dependencies:**
   ```bash
   dart pub get
   ```

4. **Run static analysis and tests:**
   ```bash
   dart analyze
   dart test
   ```