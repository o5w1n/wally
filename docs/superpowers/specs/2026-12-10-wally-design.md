# Wally — V1 Design Specification

**Date:** 2026-12-10 (rescoped same day after the LLM Council review, `docs/council/`)
**Status:** Draft for approval
**Workspace:** `c:\Users\O M E N\Desktop\projects\wally`
**Target platform:** Android (minSdk 26). iOS is not in V1.
**Stack:** Flutter (Dart) + Drift (SQLite) + Riverpod + GoRouter, with a thin Kotlin layer for SMS access.
**Original scope:** archived in `docs/archive/2026-12-10-original-scope/`.

---

## 1. What Wally Is

Wally is a daily spending tracker for people in Ghana who pay with MTN MoMo. The whole product is one workflow:

1. The user installs Wally from the Play Store.
2. Onboarding explains what Wally reads and why, then asks for SMS permission.
3. Wally reads the user's existing MoMo messages, builds their history, and keeps reading new ones.
4. The user sees where their money went, sorts the sends that need a category, logs cash spending by typing, and knows how much is safe to spend today.

No account, no sign-in, no imports, no setup beyond one permission. Everything stays on the phone.

### Lineage from Quail
Wally is a Flutter rebuild of Quail (`C:\Users\O M E N\Desktop\projects\Quail`), the author's offline Kotlin MoMo tracker. It carries over Quail's proven parts unchanged in behaviour:
- Integer pesewas money, parsed with exact decimal arithmetic.
- 103 real, redacted MTN MoMo SMS fixtures across 8 transaction types, and the parser written against them.
- The SMS capture design: paged inbox scan filtered by sender inside the query, live `SMS_RECEIVED` receiver, catch-up scan on every app open.
- Idempotent `IngestionPipeline`, dedup keys, categoriser precedence, `user_edited` protection.
- "To Sort" triage for person-to-person sends, separated Cash Withdrawn and Fees.
- `AlertRedactor` for sharing unrecognised message formats safely.

### Why Flutter
Flutter was chosen for control over animation and a mascot-led visual identity, and it leaves room for an iOS version later. It is not chosen for SMS capture: Android SMS access needs native Kotlin in any cross-platform framework.

---

## 2. Goals and Non-Goals

### V1 Goals
1. **One-permission onboarding.** Install, read a clear disclosure, grant SMS permission, see your MoMo history within a minute.
2. **Complete, correct MTN MoMo ledger.** Every allowlisted MoMo SMS in the inbox becomes exactly one transaction, or lands visibly in the Unrecognised queue. Totals are never wrong because of duplicates or missed messages.
3. **Fast daily loop.** Glance at Safe-to-Spend, sort new sends in one tap, log cash spending by typing ("35 waakye cash").
4. **Simple monthly budget.** One budget amount per cycle and a daily Safe-to-Spend figure.
5. **A mascot that reacts to the user's money state**, built with the same care as the numbers.
6. **Privacy by construction.** No network access in release builds. Raw SMS never leave the phone.

### Not in V1
Each item below is cut on purpose. It returns only with evidence (real fixtures, real user demand) and a spec update.
- **iOS.** iOS gives third-party apps no way to read SMS. A later iOS version would be manual entry plus paste.
- **Telecel Cash, AT Money and banks.** No verified samples exist. They are added one provider at a time as redacted samples arrive through the Unrecognised queue (§6.4).
- **Accounts, sign-in, cloud sync, backend.** No Supabase, no PowerSync, no Edge Functions.
- **Statement imports** (PDF/CSV) and **email alert forwarding.** The SMS inbox scan supplies history.
- **Notification-listener capture**, OEM battery guides, truncation guards. SMS is read directly.
- **AI features** (cloud quick-log fallback, AI categorisation, digests). Quick-log is fully on-device.
- **Over-the-air parser rule packs** and the generic multi-provider fallback parser.
- **Liquid Runway mode, 50/30/20, category caps, recurring bills, savings goals, net worth, self-transfer auto-linking, balance-gap detection.**
- **Multi-currency.** GH₵ only.

### Anti-Goals (failures even if the code compiles)
- Any raw SMS body leaving the device, or being logged.
- Reading SMS from senders outside the allowlist (OTPs, personal messages).
- Counting the same transaction twice, or counting a cash withdrawal and the cash purchase it funded twice.
- Shipping a parser pattern that has no real fixture behind it.
- Overwriting a user's edit when a message is re-parsed.
- Holding or moving money (Wally is a read-only ledger).

---

## 3. Platform and Store Constraints

These decide what V1 can be. They are requirements, not background.

- **Google Play SMS policy.** `READ_SMS` and `RECEIVE_SMS` are restricted. Wally qualifies only under the policy's exception for **"SMS-based money management"** (apps that track and manage budget), which is temporary, subject to review through the Permissions Declaration Form, and conditional on there being no alternative method and on not sharing non-financial SMS. Source: Play Console help, "Use of SMS or Call Log permission groups". The review can take weeks, so the declaration is filed as soon as a working build exists (M2), not at release.
- **Prominent disclosure.** A full-screen, in-app disclosure appears immediately before the permission request, stating what is read (MoMo messages from allowlisted senders only), what is not (everything else), and that nothing leaves the phone. Play's declaration accepts a short video of this flow.
- **Financial Features declaration.** Required in Play Console for any app with financial features.
- **Permission denied.** The app must stay usable: the user can log transactions manually, and can grant the permission later from Settings.
- **Sideloaded beta builds.** Android 13+ blocks SMS permissions for sideloaded apps until the user enables "Allow restricted settings". Onboarding detects the denial and shows Quail's step-by-step guide, deep-linking to `Settings.ACTION_APPLICATION_DETAILS_SETTINGS` and re-checking on return.
- **No network.** Release builds declare no `INTERNET` permission. The main `AndroidManifest.xml` removes it with `tools:node="remove"` so no plugin can add it back. Flutter's debug and profile manifests keep it for tooling. This is the strongest evidence for the "no sharing of SMS" condition, and it rules out crash reporting and analytics SDKs. *(Confirmed by owner, 2026-12-10.)*
- **New developer accounts.** Play requires new personal developer accounts to run a closed test with a minimum number of testers for a minimum period before production access. Check the current numbers in Play Console when M5 starts.
- **Privacy policy** at a public URL, required even for an offline app.
- **Ghana Data Protection Act, 2012 (Act 843).** Register with the Data Protection Commission before public release.

---

## 4. Architecture

```text
wally/
├── apps/
│   └── mobile/                  # Flutter app: Riverpod, GoRouter, Drift, UI, mascot
│       └── android/             # Kotlin: SmsBridge (inbox query, SMS_RECEIVED receiver, pending queue)
├── packages/
│   └── wally_parser/            # Pure Dart: Money, OtpPromoGuard, ParserRegistry, MtnMomoParser,
│       ├── lib/                 #   AlertRedactor, QuickLogParser. No Flutter or platform imports.
│       └── test/fixtures/momo/  # Quail's redacted fixtures, same layout and schema
└── docs/
```

- **`packages/wally_parser` is pure Dart** so every parser, redactor and quick-log rule runs under `dart test` in seconds, and Quail's fixtures prove the Dart port matches the Kotlin original.
- **Kotlin does only what Dart cannot:** query the SMS inbox and receive `SMS_RECEIVED`. It never parses. It hands raw `(id, address, body, date)` records to Dart.
- **Drift is the single source of truth for the UI.** Screens watch Drift streams through Riverpod.
- **Toolchain prerequisite:** Flutter SDK (which includes Dart) and the Android SDK must be installed and passing `flutter doctor` before M1 Task 1. Only `git` and Docker are present today.

---

## 5. Data Model (Drift, Local Only)

**Invariants**
1. Money is `int` pesewas, never `double`. Formatted as `GH₵` only in the UI.
2. Time is UTC epoch milliseconds, displayed in `Africa/Accra` (UTC+0, no DST).
3. Primary keys are client-generated UUID v7 strings.
4. Deletes are soft (`deleted_at`) so every destructive action can be undone.

**Tables**
- **`raw_messages`**: `id`, `sms_id` (nullable int, Android inbox `_id`), `sender`, `body`, `body_hash` (SHA-256 of whitespace-normalised body), `received_at`, `parse_status` (`PARSED` | `UNRECOGNISED` | `NOT_TRANSACTION` | `DISMISSED`), `parser_version`, `transaction_id` (nullable). Unique `(sender, body_hash)`.
- **`transactions`**: `id`, `provider` (`MTN_MOMO` | `MANUAL`), `provider_txn_id` (nullable), `dedup_key` (unique), `type` (the 8 fixture-backed SMS types `TRANSFER_IN` | `BANK_TRANSFER_IN` | `INTEREST` | `TRANSFER_OUT` | `BANK_TRANSFER_OUT` | `AIRTIME_DATA` | `BILL_PAYMENT` | `CASH_OUT`, plus `MANUAL` for quick-log and manual entries; a new SMS type needs a fixture first), `direction` (`IN` | `OUT`), `amount_pesewas` (> 0), `fee_pesewas`, `tax_pesewas`, `balance_after_pesewas` (nullable), `counterparty_name`, `counterparty_id`, `reference`, `occurred_at`, `category_id`, `note`, `source` (`SMS_LIVE` | `SMS_BACKFILL` | `QUICK_LOG` | `MANUAL`), `draw_from_cash_pool` (bool), `user_edited` (bool), `edited_at`, `created_at`, `updated_at`, `deleted_at`.
- **`categories`**: `id`, `name`, `slug`, `icon`, `color_hex`, `kind` (`SPEND` | `INCOME` | `TRANSFER` | `CASH` | `FEE`), `exclude_from_totals`, `is_default`, `sort_order`, `deleted_at`.
- **`category_rules`**: `id`, `match_field` (`COUNTERPARTY_ID` | `COUNTERPARTY_NAME`), `match_value` (normalised lowercase), `category_id`, `created_at`, `deleted_at`.
- **`budget_plan`** (single row): `cycle_start_day` (1–28, default 1), `budget_pesewas` (nullable).
- **`app_state`** (single row): `onboarding_done`, `sms_permission_state`, `last_inbox_scan_at`, `mascot_enabled`, `theme_mode`, `balance_blur`.

The MoMo wallet balance shown on Today is the `balance_after_pesewas` of the most recent transaction that states one, with an "as of" time.

---

## 6. Capture and Ingestion

### 6.1 The inbox is the source of truth
Completeness comes from scanning the inbox, not from catching every broadcast.
- **First run:** after permission is granted, a full scan of allowlisted senders, oldest first, 200 rows per page, with a progress screen ("Reading your MoMo messages: 340 of 1,210").
- **Catch-up:** on every app open and once a day (WorkManager), scan allowlisted messages newer than `last_inbox_scan_at − 24h`. Because the pipeline is idempotent, overlap is harmless.
- **Live receiver:** a manifest `BroadcastReceiver` for `SMS_RECEIVED` exists only to make the To Sort prompt fast (§6.3). If it misses a message, the next catch-up scan finds it.
- **Sender filtering happens inside the ContentResolver query** (`address = ? COLLATE NOCASE` per allowlisted sender), so OTPs and personal messages are never read. Allowlist seed: `MobileMoney`.
- Broadcast and inbox timestamps can differ for the same SMS. Never dedup on timestamp alone.

### 6.2 `IngestionPipeline` (Dart)
Every input passes through one idempotent pipeline, one Drift transaction per message:
1. **OTP/PIN/failed/promo guard.** Matching messages are dropped and never stored. (`NOT_TRANSACTION` in `raw_messages` is only for messages the MTN parser itself classifies as non-transactions.)
2. **Raw dedup.** If `(sender, body_hash)` exists, stop.
3. **Store raw message**, then parse with `ParserRegistry` (MTN MoMo exact parser only).
4. **Unrecognised** results stay in `raw_messages` as `UNRECOGNISED` and appear in Activity → Unrecognised.
5. **Categorise:** `user_edited` > `category_rules` (counterparty ID, then name) > type default > Not Sorted Yet.
6. **Dedup and upsert** on `dedup_key`: `MTN_MOMO|<provider_txn_id>`, or `MTN_MOMO|body:<body_hash>` when there is no ID; manual and quick-log entries get `manual|<uuid>` and never merge. Re-parsing never overwrites fields on a `user_edited` row.
7. **Link** the raw message to the transaction and set `parse_status`.

**Invariant:** ingesting the same SMS any number of times, through any path, produces at most one transaction.

### 6.3 Kotlin `SmsBridge` and the live prompt
- **Inbox query:** a `MethodChannel` call returns one page of `(sms_id, address, body, date)` from a cursor held open on the Kotlin side, so the Dart side drives paging and progress.
- **Live receiver:** rebuilds the message with `Telephony.Sms.Intents.getMessagesFromIntent`, joins multipart PDUs by sender, ignores non-allowlisted senders, and appends allowlisted messages to a small native pending queue. It does no parsing.
- **Live To Sort prompt (riskiest technical item).** To show "What was this GH₵45 send to Kwame for?" while the app is closed, the receiver schedules a WorkManager job that starts a headless Flutter engine, drains the pending queue through the real Dart pipeline, and posts a local notification for each new unruled `TRANSFER_OUT`. Tapping the notification opens the app on that item's sort sheet. M3 starts with a spike to prove this on a real low-end device.
  - **Fallback if the spike fails:** no live notification in V1. The pending queue is drained on app open, and the To Sort badge on Today does the job.
  - Category buttons inside the notification itself are deferred: they would need Dart to write to Drift from a background isolate.

### 6.4 Unrecognised messages and growing coverage
Unrecognised MoMo messages appear in Activity → Unrecognised. The user can open a **redacted preview** (`AlertRedactor`: known vocabulary, punctuation and number shapes kept; other words replaced by same-length `x`s; long digit runs masked), see exactly which spans were hidden, and share it through the Android share sheet. With no network permission, sharing is always an explicit user action. These shared samples become the fixtures for new formats and, later, new providers.

### 6.5 Manual entry and quick-log
- **Quick-log** parses plain text on-device with `QuickLogParser` (Ghana lexicon: waakye, trotro, Bolt, Yango, ECG, bundle, airtime, cash, and so on, plus the user's `category_rules`). It always shows a confirmation sheet before saving.
- **Low confidence** (no amount, several amounts, unknown words) opens the manual form with the typed text kept in the note and any extracted fields pre-filled. There is no cloud fallback.
- **Manual form:** amount, direction, category, date, note, "Paid from cash I withdrew" toggle.

---

## 7. Ledger Math

All figures are computed over transactions with `deleted_at IS NULL`, in exact integer pesewas.

### 7.1 Default categories
- *Spending:* Food & Market, Transport & Fuel, Utilities & Bills, Airtime & Data, Rent & Housing, Health & Pharmacy, Dining Out, Shopping, Entertainment, Family & Gifts, Savings & Investments, Loan Repayments.
- *Special:* **Cash** (`kind = CASH`), **Transfers** (`kind = TRANSFER`, `exclude_from_totals = true`), **Fees** (`kind = FEE`), **Income** (`kind = INCOME`), **Not Sorted Yet** (`kind = SPEND`).
- All categories are user-editable.

### 7.2 Type defaults
`AIRTIME_DATA` → Airtime & Data · `BILL_PAYMENT` → Utilities & Bills · `CASH_OUT` → Cash · `TRANSFER_IN` → Income · `INTEREST` → Income · **`BANK_TRANSFER_OUT` and `BANK_TRANSFER_IN` → Transfers** · `TRANSFER_OUT` → Not Sorted Yet · `MANUAL` → the category chosen at entry.

Bank ↔ MoMo movements default to Transfers (excluded from totals) because, without bank capture, Wally cannot tell a self-transfer from a payment. The user can recategorise any of them.

### 7.3 Totals
- **`fees`** = Σ(`fee_pesewas` + `tax_pesewas`) on `OUT` transactions, **including** transfers. Fees are always real money spent.
- **Cash pool (lifetime):**
  - `cash_withdrawn_lifetime` = Σ `amount` on `OUT` transactions in a `CASH` category.
  - `cash_drawdown_lifetime` = Σ `amount` on transactions with `draw_from_cash_pool = true`.
  - **`cash_pool_remaining`** = max(0, withdrawn − drawdown). (No cash-deposit SMS fixture exists yet. When one is added, deposits are subtracted here and excluded from `money_in`.) When it is above zero, quick-log offers "Paid from cash I withdrew", capped at the remaining amount.
- **Period totals:**
  - `cash_withdrawn_period` = Σ `amount` on `OUT` in a `CASH` category.
  - `categorized_spend` = Σ `amount` on `OUT` in non-`CASH` categories with `exclude_from_totals = false` (includes cash-funded purchases, so category charts are accurate).
  - `cash_drawdown_period` = Σ `amount` on `draw_from_cash_pool = true` transactions.
  - **`total_outflow`** = (`categorized_spend` − `cash_drawdown_period`) + `fees` + `cash_withdrawn_period`.
  - **`money_in`** = Σ `amount` on `IN` in categories with `exclude_from_totals = false`.
  - **`net`** = `money_in` − `total_outflow`.

**Cross-month check:** withdraw GH₵500 in November with a GH₵5 fee → November outflow GH₵505, pool GH₵500. On 2 December log GH₵50 waakye from cash → Food & Market shows GH₵50, December outflow is GH₵0, pool is GH₵450. Nothing is counted twice.

### 7.4 Budget and Safe-to-Spend
- **Cycle:** calendar month, or a payday cycle starting on `cycle_start_day`, in `Africa/Accra`.
- **`remaining`** = `budget_pesewas` − `total_outflow` in the current cycle.
- **`days_left`** = days from today to cycle end, inclusive (≥ 1).
- **Safe-to-Spend today** = `remaining ~/ days_left` when `remaining ≥ 0`. Otherwise show GH₵0 with "Over budget by GH₵X".
- With no budget set, Today shows money in, money out and fees for the cycle, and offers "Set a monthly budget".

### 7.5 To Sort triage
- An unruled `TRANSFER_OUT` lands in **To Sort**. The sort sheet offers the counterparty's last-used category plus the user's top two, and a full picker.
- Sorting sets `category_id` and `user_edited = true`, with a 5-second Undo.
- After sorting, the sheet offers **"Always use [category] for [counterparty]?"**. Accepting creates a `category_rules` row and re-categorises that counterparty's past unedited transactions, as one undoable batch.

---

## 8. Experience

### 8.1 Screens
1. **Onboarding:** welcome → disclosure → SMS permission (with the restricted-settings guide when needed) → first scan with progress → optional monthly budget → Today.
2. **Today:** Safe-to-Spend hero (or cycle summary), mascot, To Sort and Unrecognised badges (only when non-zero), MoMo balance with "as of", fees this cycle, recent transactions.
3. **Activity:** ledger grouped by day, search and filters, with tabs for All, To Sort and Unrecognised. Transaction detail sheet with edit, recategorise, delete (with Undo).
4. **Quick-log (`+`):** text box first, manual form one tap away.
5. **Settings:** budget and cycle, categories, theme, balance blur, mascot on/off, re-scan inbox, export CSV/JSON (share sheet), delete all data, privacy explanation.

### 8.2 Visual direction and mascot
- Crisp light and dark themes, high-contrast number surfaces, tabular figures for every amount, calm colours: emerald for in and under budget, coral for over budget, amber for fees and things to review.
- **Mascot:** a single character with a small set of states driven by app state:
  - *content* (under budget)
  - *concerned* (over budget)
  - *curious* (items waiting in To Sort)
  - *celebrating* (To Sort cleared, or a cycle ended under budget)
  - *sleepy* (no activity today)
  The mascot never shames the user and never covers a number. With reduced motion on, it shows a static pose. Rive or Lottie is the builder's call; Rive state machines suit state-driven reactions.
- `docs/hci-contract.md` governs all UI. Its `[check]` rules get widget tests in M4 and must pass before release (M5). It does not block M1–M3.

---

## 9. Privacy and Security
- No network permission in release builds (§3), so nothing can leave the phone except through the user's own share-sheet actions (export, redacted sample).
- Raw SMS bodies are stored only in `raw_messages` on the device, and are never logged. Release builds use a no-op logger.
- Only allowlisted senders are queried. OTP/PIN messages are dropped before storage.
- Optional biometric app lock (`local_auth`) and one-tap balance blur.
- **Data loss:** with no sync, losing the phone loses categories and edits. The ledger itself can be rebuilt by re-scanning the inbox on a new phone, as long as the SMS were kept. Export (CSV/JSON) is the user's backup.
- Delete all data wipes the Drift database and app preferences.

---

## 10. Milestones

Capture is proven on a real phone before any product UI is built.

- **M1 — Pure-Dart parser.** `Money`, models, `OtpPromoGuard`, `ParserRegistry`, `MtnMomoParser` passing all 103 Quail fixtures, `AlertRedactor`, `QuickLogParser`. Plan: `docs/superpowers/plans/2026-12-10-milestone-1-bootstrap-and-parser.md`.
- **M2 — Capture on a real phone.**
  - Work: Flutter app scaffold, Drift schema, `IngestionPipeline`, Kotlin `SmsBridge` (paged inbox query and live receiver into a pending queue), disclosure and permission onboarding, first scan with progress, catch-up scan on open and daily, a plain transaction list, and a debug-only Paste-SMS screen.
  - Exit: one week of dogfooding on the owner's phone with zero duplicates and zero missed messages (inbox count of parsed allowlisted messages equals transaction count plus Unrecognised count).
  - File the Play SMS declaration and Financial Features form now. This needs a privacy policy URL and a disclosure video.
- **M3 — Daily loop.** Spike first: live To Sort notification through a headless engine on a low-end device; take the §6.3 fallback if it fails. Then Today with Safe-to-Spend, Activity, To Sort with rules, Unrecognised with redacted sharing, quick-log and manual entry, the cash pool, budget setup, categories, and Undo everywhere.
- **M4 — Mascot and polish.** Mascot states, light and dark themes, motion with reduced-motion support, empty states, accessibility pass (text scaling, touch targets, screen reader labels), profiled on a Tecno, Infinix or Itel phone.
- **M5 — Release.** Export and delete, biometric lock, `INTERNET` stripped and verified in the release APK, Data Protection Commission registration, closed testing with real users, then production.

**Kill criterion:** if M2 dogfooding shows capture cannot be made complete, or the closed test's users are not still logging after two weeks, stop and reassess before adding scope.

---

## 11. Verification
- `packages/wally_parser`: 100% of Quail's MTN fixtures pass, plus quirk, OTP-guard, redactor and quick-log tests (`dart test`).
- Pipeline: re-ingesting the same SMS through live, backfill and catch-up paths yields one transaction; a `user_edited` row survives re-parse.
- Ledger math: unit and property tests for the cross-month cash pool, Transfers exclusion with fees kept, and Safe-to-Spend at cycle boundaries (day 1, last day, `cycle_start_day` 28).
- Capture: inbox count reconciliation on the owner's phone (M2 exit), the restricted-settings flow on a sideloaded build, permission-denied path stays usable.
- Release: `aapt dump permissions` (or equivalent) on the release APK shows no `INTERNET` permission.

---

## 12. Left to the Builder
- Rive or Lottie for the mascot, and the character design.
- Chart approach (`fl_chart` or `CustomPainter`).
- Exact colour tokens within the direction in §8.2.
- Riverpod provider structure and Drift DAO split.
- Native pending-queue storage for the live receiver (small SQLite table or file queue).
