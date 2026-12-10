# Wally — Models & Contracts Addendum (V1)

**Date:** 2026-12-10 (rewritten for the V1 rescope)
**Parent spec:** [2026-12-10-wally-design.md](2026-12-10-wally-design.md)
**UI contract:** [hci-contract.md](../../hci-contract.md)
**Method:** OOSAD rigor from *Software Development Inception and System Specification Handbook*: traceable requirements, state machines, sequence flows, a CRUDE matrix and method contracts.
**Original version:** `docs/archive/2026-12-10-original-scope/`.

V1 scope: Android-only, MTN MoMo-only, fully offline Flutter app. Where this file and the spec disagree, the spec wins and this file is corrected.

---

## Part 1 — Requirements

### 1.1 Functional Requirements

**Onboarding and capture**
- **FR-01:** The user shall see a full-screen disclosure that states what Wally reads, what it never reads, and that nothing leaves the phone. It appears immediately before the SMS permission request.
- **FR-02:** The user shall be able to grant `READ_SMS` and `RECEIVE_SMS` in onboarding. If the request is blocked on a sideloaded build, Wally shall show the "Allow restricted settings" guide, deep-link to app settings and re-check on return.
- **FR-03:** After permission is granted, Wally shall scan all allowlisted inbox messages oldest-first in pages of 200, showing progress, and land the user on Today with their history.
- **FR-04:** Wally shall run a catch-up scan of allowlisted messages newer than `last_inbox_scan_at − 24h` on every app open and once a day.
- **FR-05:** Wally shall receive new allowlisted SMS live and queue them natively for ingestion.
- **FR-06:** If SMS permission is denied or revoked, the user shall still be able to log transactions manually and grant the permission later from Settings.

**Parsing and ingestion**
- **FR-07:** `wally_parser` shall parse MTN MoMo SMS of the 8 fixture-backed types, reject OTP/PIN/failed/promo messages before storage, and return `Unrecognised` for anything else, never a partial parse.
- **FR-08:** `IngestionPipeline` shall produce at most one transaction per real SMS, whichever path ingested it (live, first scan, catch-up), and shall never overwrite fields on a `user_edited` transaction.
- **FR-09:** The user shall be able to view Unrecognised messages, preview a redacted version with hidden spans highlighted, share it through the Android share sheet, or dismiss it (with Undo).

**Ledger and budgeting**
- **FR-10:** Wally shall categorise each transaction by precedence: user edit, then counterparty rule, then type default, then Not Sorted Yet.
- **FR-11:** The user shall be able to sort unruled `TRANSFER_OUT` sends from the To Sort queue in one tap, and optionally save a counterparty rule that re-categorises past unedited transactions as one undoable batch.
- **FR-12:** If the M3 spike succeeds, Wally shall post a local notification for each new unruled `TRANSFER_OUT`, and tapping it shall open that item's sort sheet.
- **FR-13:** The user shall be able to quick-log by typing plain text, confirm a draft, or fall back to the manual form with their text kept.
- **FR-14:** Wally shall track a lifetime cash pool from MoMo cash-outs, and let cash-funded purchases draw from it without being counted twice.
- **FR-15:** The user shall be able to set one budget per cycle (calendar month or payday start day) and see a daily Safe-to-Spend figure.
- **FR-16:** The user shall be able to edit, recategorise and delete any transaction. Sort, delete, dismiss and rule batches each get a 5-second Undo.

**Experience and control**
- **FR-17:** Today shall show a mascot whose state reflects budget and To Sort status (Part 2, SM-4). The user can turn it off.
- **FR-18:** The user shall be able to export the ledger as CSV or JSON through the share sheet, re-scan the inbox, and delete all data.
- **FR-19:** The user shall be able to set theme mode, toggle balance blur and enable a biometric app lock.

### 1.2 Non-Functional Requirements

**Operational (`NFR-OP`)**
- **NFR-OP-01:** Android `minSdk 26`, Flutter stable, Drift.
- **NFR-OP-02:** `packages/wally_parser` has no Flutter, `dart:ui` or platform-channel imports, and runs under `dart test`.
- **NFR-OP-03:** The release APK declares no `INTERNET` permission, removed in the main manifest with `tools:node="remove"`.
- **NFR-OP-04:** Kotlin code only reads and receives SMS. All parsing and storage logic is Dart.

**Performance (`NFR-PF`)**
- **NFR-PF-01:** Cold start to an interactive Today screen in under 1.5 s on a mid-range Android phone.
- **NFR-PF-02:** First scan of 5,000 allowlisted SMS completes in under 60 s without dropping UI frames.
- **NFR-PF-03:** `QuickLogParser` returns in under 50 ms.
- **NFR-PF-04:** If the live prompt ships, SMS arrival to notification takes under 5 s.
- **NFR-PF-05:** Mascot and charts hold 60 fps on a Tecno, Infinix or Itel test phone, and go static under reduced motion.

**Security and privacy (`NFR-SC`)**
- **NFR-SC-01:** The inbox query filters by allowlisted sender inside the ContentResolver selection. Other SMS are never read into memory.
- **NFR-SC-02:** `OtpPromoGuard` drops OTP, PIN, verification, failed and promo messages before anything is stored.
- **NFR-SC-03:** Release builds log nothing derived from SMS (bodies, amounts, names, numbers).
- **NFR-SC-04:** All money is `int` pesewas. No `double` anywhere in money paths.
- **NFR-SC-05:** Data leaves the phone only through an explicit user share action (export, redacted sample).

**Compliance (`NFR-CP`)**
- **NFR-CP-01:** All amounts are formatted `GH₵`. All times are shown in `Africa/Accra`.
- **NFR-CP-02:** Wally never holds or moves money.
- **NFR-CP-03:** Google Play: SMS Permissions Declaration under the "SMS-based money management" exception, Financial Features declaration, a public privacy policy URL, and the FR-01 disclosure.
- **NFR-CP-04:** Ghana Data Protection Act 2012 (Act 843): Data Protection Commission registration before public release; export and delete available in-app.

---

## Part 2 — State Machines

### SM-1: `RawMessage.parseStatus`
Guard-rejected messages never enter this machine; they are not stored.

```mermaid
stateDiagram-v2
    [*] --> PARSED : ingest() [parser returns Parsed]
    [*] --> UNRECOGNISED : ingest() [parser returns Unrecognised]
    [*] --> NOT_TRANSACTION : ingest() [parser returns NotATransaction]

    UNRECOGNISED --> PARSED : reparseOnParserUpgrade()
    UNRECOGNISED --> DISMISSED : dismiss()
    DISMISSED --> UNRECOGNISED : undoDismiss()

    PARSED --> [*] : deleteAllData()
    UNRECOGNISED --> [*] : deleteAllData()
    NOT_TRANSACTION --> [*] : deleteAllData()
    DISMISSED --> [*] : deleteAllData()
```

### SM-2: `Transaction` lifecycle

```mermaid
stateDiagram-v2
    [*] --> UNSORTED : ingest() [unruled TRANSFER_OUT]
    [*] --> SORTED : ingest() [rule or type default] / quickLog() / manualEntry()

    UNSORTED --> SORTED : sort() / applyRule()
    SORTED --> UNSORTED : undoSort() [was unsorted]
    SORTED --> SORTED : recategorise()

    UNSORTED --> SOFT_DELETED : softDelete()
    SORTED --> SOFT_DELETED : softDelete()
    SOFT_DELETED --> UNSORTED : undoSoftDelete() [was unsorted]
    SOFT_DELETED --> SORTED : undoSoftDelete() [was sorted]

    SOFT_DELETED --> [*] : deleteAllData()
```
`UNSORTED` means `category = Not Sorted Yet`. Any user change sets `user_edited = true`.

### SM-3: SMS permission (`app_state.sms_permission_state`)

```mermaid
stateDiagram-v2
    [*] --> NOT_ASKED
    NOT_ASKED --> GRANTED : requestPermission() [allowed]
    NOT_ASKED --> DENIED : requestPermission() [denied]
    NOT_ASKED --> RESTRICTED : requestPermission() [blocked: sideloaded build]
    RESTRICTED --> GRANTED : returnFromSettings() [allowed]
    RESTRICTED --> DENIED : skip()
    DENIED --> GRANTED : grantFromSettings()
    GRANTED --> REVOKED : appOpen() [permission no longer held]
    REVOKED --> GRANTED : grantFromSettings()
```
`DENIED` and `REVOKED` both mean manual entry only, with a banner explaining how to turn capture on (FR-06).

### SM-4: Mascot state (derived on every Today render, never stored)
Evaluated top to bottom; the first match wins.

| Priority | State | Condition |
|---|---|---|
| 1 | `celebrating` (transient, about 3 s) | The To Sort count just reached 0, or a cycle just ended under budget |
| 2 | `concerned` | Budget set and `remaining < 0` |
| 3 | `curious` | To Sort count > 0 |
| 4 | `sleepy` | No transaction today and local time after 18:00 |
| 5 | `content` | Otherwise |

Mascot off, or reduced motion on: show the state's static pose, or nothing when the mascot is off.

---

## Part 3 — Sequence Flows

### SEQ-1: Onboarding and first scan

```mermaid
sequenceDiagram
    participant User
    participant UI as Onboarding (Dart)
    participant Bridge as SmsBridge (Kotlin)
    participant Pipe as IngestionPipeline
    participant DB as Drift

    User->>UI: Continue on disclosure screen
    UI->>Bridge: requestSmsPermission()
    Bridge-->>UI: GRANTED
    UI->>Bridge: openInboxCursor(allowlist, since = null)
    Bridge-->>UI: total count
    loop until page is empty
        UI->>Bridge: nextPage(200)
        Bridge-->>UI: [(smsId, address, body, date)]
        UI->>Pipe: ingest each (source = SMS_BACKFILL)
        Pipe->>DB: one Drift transaction per message
        UI->>User: progress "340 of 1,210"
    end
    UI->>DB: set last_inbox_scan_at, onboarding_done
    UI->>User: optional budget, then Today
```

### SEQ-2: Live SMS while the app is closed

```mermaid
sequenceDiagram
    participant OS as Android (SMS_RECEIVED)
    participant Rx as SmsReceiver (Kotlin)
    participant Q as Native pending queue
    participant WM as WorkManager
    participant Eng as Headless Flutter engine
    participant Pipe as IngestionPipeline
    participant N as Local notification

    OS->>Rx: onReceive(intent)
    Rx->>Rx: join multipart by sender, drop non-allowlisted
    Rx->>Q: append (address, body, receivedAt)
    Rx->>WM: enqueue drain job
    WM->>Eng: start Dart entrypoint
    Eng->>Q: read and remove pending items
    Eng->>Pipe: ingest each (source = SMS_LIVE)
    alt new unruled TRANSFER_OUT
        Eng->>N: "What was this GH₵45 send to Kwame for?"
    end
    Note over Rx,N: M3 spike. If it fails, drop WM and the engine. The queue drains on app open and the To Sort badge replaces the notification.
```

### SEQ-3: App open (catch-up)

```mermaid
sequenceDiagram
    participant App as Wally (Dart)
    participant Q as Native pending queue
    participant Bridge as SmsBridge
    participant Pipe as IngestionPipeline

    App->>Bridge: checkPermission()
    App->>Q: drain pending items -> Pipe.ingest (SMS_LIVE)
    App->>Bridge: scan(allowlist, since = last_inbox_scan_at - 24h)
    Bridge-->>App: pages
    App->>Pipe: ingest each (SMS_BACKFILL), duplicates are no-ops
    App->>App: update last_inbox_scan_at
```

### SEQ-4: Cross-month cash pool

```mermaid
sequenceDiagram
    participant User
    participant SMS as MTN Cash Out SMS (28 Nov)
    participant QL as QuickLogParser (2 Dec)
    participant Totals as LedgerTotals

    SMS->>Totals: CASH_OUT GH₵500 + GH₵5 fee -> Nov outflow GH₵505, pool GH₵500
    User->>QL: "waakye 50 cash"
    QL-->>User: draft Food & Market, GH₵50, drawFromCashPool = true
    User->>Totals: confirm
    Note over Totals: Dec categorized_spend 50, cash_drawdown_period 50
    Note over Totals: Dec total_outflow = (50 - 50) + 0 + 0 = GH₵0. Pool GH₵450.
```

---

## Part 4 — CRUDE Matrix

**C**reate, **R**ead, **U**pdate, **D**elete, **E**xecute.

| Store | User (UI) | IngestionPipeline | SmsReceiver (Kotlin) | Drain / catch-up | Delete all data | Check |
|---|---|---|---|---|---|---|
| Android SMS inbox *(OS-owned)* | — | — | — | R *(allowlisted only)* | — | Read-only by design |
| Native pending queue | — | — | C | R, D | D | Clean (C and D) |
| `raw_messages` | R, U *(dismiss)* | C, R, U | — | E *(via pipeline)* | D | Clean |
| `transactions` | C, R, U, D *(soft)* | C, R, U | — | E *(via pipeline)* | D | Clean |
| `categories` | C, R, U, D | R | — | — | D *(re-seed defaults)* | Clean |
| `category_rules` | C, R, D | R | — | — | D | Clean |
| `budget_plan` | C, R, U | — | — | — | D | Clean |
| `app_state` | R, U | — | — | U *(last_inbox_scan_at)* | D *(reset)* | Clean |

Every store has a create path and a delete path, so there are no dangling reads or zombie records. The SMS inbox is never written.

---

## Part 5 — Method Contracts

### 5.1 `IngestionPipeline.ingest(IncomingSms sms) : Future<IngestOutcome>`
- **Pre:** `sms.body.trim().isNotEmpty`. `sms.sender` is on the allowlist.
- **Post:**
  - Guard match → `IgnoredNonTransaction`, nothing written.
  - `(sender, bodyHash)` already in `raw_messages` → `DuplicateRaw`, nothing written.
  - Otherwise `raw_messages` is inserted and parsed. On `Parsed`, the transaction is categorised (FR-10) and upserted on `dedup_key`, the raw message is linked, and the result is `NewTransaction` or `MergedExisting`. On `Unrecognised` or `NotATransaction` the status is set and the result is `Unrecognised` or `NotATransaction`.
  - All of this runs in one Drift transaction.
- **Invariant:** ingesting the same SMS N times through any combination of paths yields at most one `transactions` row. A `user_edited = true` row is never modified by ingestion.

### 5.2 `InboxScanner.scan({required List<String> senders, int? sinceUtcMs, void Function(int done, int total)? onProgress}) : Future<ScanSummary>`
- **Pre:** SMS permission is `GRANTED`. `senders` is non-empty.
- **Post:** Every inbox SMS from `senders` with `date > sinceUtcMs` (or all of them when `null`) has passed through `ingest` oldest-first. `onProgress` is called after each page. Returns `(scanned, newTransactions, unrecognised)`.
- **Invariant:** no SMS from a non-allowlisted sender is read. The query's selection excludes them.

### 5.3 `LedgerTotals.computePeriod(DateRangeUtc range) : Future<PeriodTotals>`
- **Pre:** `range.startUtcMs < range.endUtcMs`.
- **Post:** returns integer `fees`, `cashWithdrawnPeriod`, `categorizedSpend`, `cashDrawdownPeriod`, `totalOutflow`, `moneyIn`, `net`, `cashPoolRemaining`, per spec §7.3.
- **Invariants:**
  - Soft-deleted rows contribute 0.
  - `totalOutflow == (categorizedSpend − cashDrawdownPeriod) + fees + cashWithdrawnPeriod`.
  - `cashPoolRemaining >= 0`.
  - Transfers-category amounts are excluded from both `moneyIn` and `categorizedSpend`, but their fees are included in `fees`.

### 5.4 `SafeToSpend.compute(BudgetPlan plan, DateTime nowAccra) : Future<SafeToSpendSnapshot>`
- **Pre:** `plan.cycleStartDay` in `1..28`.
- **Post:**
  - **No budget set:** `snapshot.mode == summaryOnly`, carrying the cycle's `moneyIn`, `totalOutflow` and `fees`.
  - **Budget set:** `remaining = budget − totalOutflow(cycle)`, `daysLeft >= 1`, and `safeToday = remaining ~/ daysLeft` when `remaining >= 0`. Otherwise `safeToday = 0` and `overBy = −remaining`.
- **Invariant:** the cycle boundary is computed in `Africa/Accra`. A `cycleStartDay` of 28 works in February.

### 5.5 `SortService.sort(String txnId, String categoryId, {bool saveRule = false}) : Future<UndoToken>`
- **Pre:** the transaction exists and is not deleted.
- **Post:**
  - The transaction gets `categoryId` and `user_edited = true`.
  - If `saveRule` is set, a `category_rules` row is created and every unedited, non-deleted transaction from the same counterparty is re-categorised.
  - The returned token captures the prior `(categoryId, user_edited)` of every affected row.
- **Undo:** `undo(token)` restores exactly the captured values, provided no captured row has changed since. If any has, it fails with `StaleUndo` and changes nothing.

### 5.6 `QuickLogParser.parse(String input, {bool hasCashPool, Map<String,String> counterpartyRules}) : QuickLogDraft`
- **Pre:** none. Any string is accepted.
- **Post:** returns a draft. `confidence < 0.75` whenever the input has no amount or two or more distinct amounts. `drawFromCashPool` is true only when `hasCashPool` is true and the input mentions cash.
- **Invariant:** pure and deterministic. No I/O.

---

## Part 6 — Traceability

| Requirements | State machines | Sequences | Contracts | Milestone and tests |
|---|---|---|---|---|
| FR-07, NFR-OP-02, NFR-SC-02, NFR-SC-04 | — | — | 5.6 | **M1:** `wally_parser` golden fixtures, guard, redactor and quick-log suites |
| FR-01–FR-06, FR-08, NFR-OP-03/04, NFR-SC-01/03, NFR-CP-03 | SM-1, SM-3 | SEQ-1, SEQ-3 | 5.1, 5.2 | **M2:** pipeline idempotency tests, on-device inbox reconciliation, permission-path tests, Play declaration filed |
| FR-09–FR-16 | SM-1, SM-2 | SEQ-2, SEQ-4 | 5.3, 5.4, 5.5 | **M3:** ledger-math property tests, undo and stale-undo tests, live-prompt spike result |
| FR-17, FR-19, NFR-PF-05 | SM-4 | — | — | **M4:** mascot state tests, HCI `[check]` widget tests, profiling on a low-end phone |
| FR-18, NFR-CP-01/02/04, NFR-SC-05 | — | — | — | **M5:** export and delete tests, release-APK permission check, Data Protection Commission registration |
