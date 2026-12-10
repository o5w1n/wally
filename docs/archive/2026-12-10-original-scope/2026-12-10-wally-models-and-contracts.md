# Wally — Models & Contracts Addendum (V1)

**Date:** 2026-12-10  
**Parent Spec:** [2026-12-10-wally-design.md](file:///c:/Users/O%20M%20E%20N/Desktop/projects/wally/docs/superpowers/specs/2026-12-10-wally-design.md)  
**Companion UI Contract:** [hci-contract.md](file:///c:/Users/O%20M%20E%20N/Desktop/projects/wally/docs/hci-contract.md)  
**Methodology:** High-leverage OOSAD rigor from *Software Development Inception and System Specification Handbook* (traceable requirements, state machines, sequence diagrams, CRUDE matrix, and method contracts).

---

## Part 1 — Hierarchical Traceable Requirements

### 1.1 Functional Requirements

- **1.1 Authentication, Onboarding & Account Management**
  - **FR-01:** The User shall be able to authenticate via Google, Apple, or Email at onboarding Step 1 before any local financial records are created, in order to anchor every synced row to a verified `user_id`. `[Priority: Release 1]`
  - **FR-20:** The User shall be able to export all ledger data (CSV/JSON) and trigger full local + cloud account deletion (`delete-account`), in order to maintain data portability and privacy compliance. `[Priority: Release 1]`

- **1.2 Multi-Channel Capture & Parsing**
  - **FR-02:** Android Users shall be able to enable allowlisted `NotificationListenerService` capture with truncation/bundling detection (`EXTRA_BIG_TEXT` / `EXTRA_TEXT_LINES`) and OEM battery-killer guidance (Tecno/Infinix/Itel/Xiaomi), in order to record live MoMo and bank alerts reliably. `[Priority: Release 1]`
  - **FR-03:** iOS Users shall be able to capture incoming MoMo/bank SMS via `AppIntents` (`LogWallyAlertIntent`) writing atomic JSON files (`AppGroup/pending_alerts/<uuid>.json`) and import alerts/files via the Share Sheet Extension without SQLite locking crashes. `[Priority: Release 1]`
  - **FR-04:** The User shall be able to import MyMTN PDF/CSV statements and any Ghanaian bank CSV via a universal column-mapping wizard with a pre-commit duplicate preview, in order to backfill historical activity. `[Priority: Release 1]`
  - **FR-05:** The User shall be able to optionally configure bank alert email forwarding to a private `email_ingest_alias` processed ephemerally by `ingest-email` (including 15-minute TTL forwarding verification links), in order to capture bank alerts automatically without storing raw emails. `[Priority: Release 1]`
  - **FR-06:** `packages/wally_parser` shall parse verified MTN MoMo templates, SHA-256-verified OTA JSON rule packs, and Tier-C generic Ghana debit/credit fallbacks (`needs_review = true`), while routing unrecognized alerts to `AlertRedactor` review. `[Priority: Release 1]`
  - **FR-07:** `IngestionPipeline` shall deduplicate across raw `(sender, body_hash)`, `dedup_key`, and Tier-3 cross-channel matching (`account_id + direction + amount_pesewas` within `±5 minutes` or same `Africa/Accra` date) without overwriting `user_edited` fields. `[Priority: Release 1]`

- **1.3 Ghana Accounting, Cash Flow & Budgeting**
  - **FR-08:** `SelfTransferLinker` shall automatically link opposite-direction transactions across distinct owned accounts with matching `amount_pesewas` within `±15 minutes` (and allow manual link/unlink), excluding principal from `money_in`/`money_out` while preserving fees. `[Priority: Release 1]`
  - **FR-09:** `LedgerTotalsService` shall track a persistent lifetime Cash-on-Hand pool (`cash_pool_remaining = MAX(0, lifetime_cash_withdrawn - lifetime_cash_deposited - lifetime_cash_drawdown_spend)`), excluding `CASH_IN` from income and preventing cross-month double-counting when `draw_from_cash_pool = true`. `[Priority: Release 1]`
  - **FR-10:** The User shall be able to categorize unruled live `TRANSFER_OUT` sends via private 1-tap notification actions (`SendPrompter` + `SortActionReceiver`) or in-app `To Sort` queue, and optionally create counterparty `category_rules` via *"Apply to all"*. `[Priority: Release 1]`
  - **FR-11:** `SafeToSpendEngine` shall compute daily spendable guidance in either `FIXED_CYCLE` mode (`remaining_discretionary ~/ days_remaining_inclusive`) or `LIQUID_RUNWAY` mode (`safe_right_now` and `runway_days`), switchable in 1 tap. `[Priority: Release 1]`
  - **FR-12:** The User shall be able to set optional per-category `category_budgets` and receive local threshold alerts at `80%` and `100%`. `[Priority: Release 1]`
  - **FR-13:** The System shall roll up settled spending, fees, and linked transfers into `SAVINGS` / `INVESTMENT` / `is_liability` accounts into a NerdWallet-style `50/30/20` (`NEEDS` / `WANTS` / `SAVINGS_DEBT`) breakdown. `[Priority: Release 1]`
  - **FR-14:** The System shall detect recurring payments (`SUGGESTED`), let users confirm/pause them (`CONFIRMED` / `PAUSED`), reserve unpaid confirmed bills in Safe-to-Spend, and send due reminders. `[Priority: Release 1]`
  - **FR-15:** The User shall be able to create non-custodial virtual `savings_goals` and link savings transactions/transfers via `savings_goal_id` to update progress and offset Safe-to-Spend goal reserves without double-deduction. `[Priority: Release 1]`
  - **FR-16:** The System shall compute unified account balances monotonically by `balance_as_of`, flag unexplained balance gaps via `BalanceGapDetector`, and compute Net Worth across synced accounts and manual assets/liabilities (T-Bills, Achieve, loans). `[Priority: Release 1]`

- **1.4 Practical AI & Bi-Directional Sync**
  - **FR-17:** The User shall be able to quick-log expenses in plain Ghana text offline via `GhanaNlpQuickLogParser` (<50ms), falling back to text-only `ai-quick-log` when confidence `< 0.75`, always confirmed via a 1-tap sheet before save. `[Priority: Release 1]`
  - **FR-18:** The User shall be able to opt into sanitized merchant categorization (`ai-categorize`), view zero-cost on-device deterministic Insight Cards, and generate optional `ai-weekly-digest` summaries grounded strictly in deterministic `metrics_json`. `[Priority: Release 1]`
  - **FR-19:** PowerSync + Drift (`SqliteAsyncDriftConnection` with `transformTableUpdates`) shall sync user-scoped buckets bi-directionally while keeping `raw_messages` and `ota_rule_packs` strictly `Table.localOnly`. `[Priority: Release 1]`
  - **FR-BL-01:** The User shall be able to log expenses via on-device Speech-to-Text (`SFSpeechRecognizer` / `SpeechRecognizer`) feeding `GhanaNlpQuickLogParser`. `[Priority: Backlog — Post-V1]`

### 1.2 Non-Functional Requirements

- **2.1 Operational (`NFR-OP`)**
  - **NFR-OP-01:** Mobile builds shall target Android `minSdk 26+` and iOS `16+` using Flutter stable + Drift + PowerSync. `[Priority: Release 1]`
  - **NFR-OP-02:** `packages/wally_parser` shall contain zero Flutter, UI, or `dart:io` platform-channel imports so golden suites execute via pure `dart test`. `[Priority: Release 1]`
  - **NFR-OP-03:** Development shall run on local Supabase CLI + PowerSync Docker Compose (`$0`) with zero app-code changes required to target hosted Supabase Pro + PowerSync Cloud or self-hosted Postgres + PowerSync Docker. `[Priority: Release 1]`
  - **NFR-OP-04:** `raw_messages` and `ota_rule_packs` shall be declared `Table.localOnly` in PowerSync so raw SMS/notifications never leave the device. `[Priority: Release 1]`

- **2.2 Performance (`NFR-PF`)**
  - **NFR-PF-01:** Cold start to interactive Today screen shall complete in `< 1.5s` on mid-range Android devices. `[Priority: Release 1]`
  - **NFR-PF-02:** Live notification ingestion to Drift persistence + P2P prompt shall complete in `< 5.0s`. `[Priority: Release 1]`
  - **NFR-PF-03:** On-device `GhanaNlpQuickLogParser` shall resolve text quick-logs in `< 50ms` offline. `[Priority: Release 1]`
  - **NFR-PF-04:** Statement import / backfill of `5,000` transactions shall complete in `< 60s` without blocking UI frames. `[Priority: Release 1]`
  - **NFR-PF-05:** Sparklines and category rings shall render at 60/120fps and degrade gracefully when `MediaQuery.disableAnimations` is true. `[Priority: Release 1]`

- **2.3 Security (`NFR-SC`)**
  - **NFR-SC-01:** Every synced Postgres table shall enforce RLS `auth.uid() = user_id` (`100%` cross-user isolation verified by automated tests). `[Priority: Release 1]`
  - **NFR-SC-02:** `OtpPromoGuard` shall drop OTP, PIN, verification code, and failed/declined messages prior to `raw_messages` storage. `[Priority: Release 1]`
  - **NFR-SC-03:** `ingest-email` shall parse forwarded bank emails strictly in-memory and discard raw subject/body without persisting to Postgres or logs. `[Priority: Release 1]`
  - **NFR-SC-04:** `forwarding_verifications` rows shall auto-expire after `15 minutes` or single consumption. `[Priority: Release 1]`
  - **NFR-SC-05:** Release builds shall strip all amounts, raw alert bodies, and phone numbers from logs, and store auth tokens in Keychain/Keystore with optional `local_auth` biometric app lock. `[Priority: Release 1]`
  - **NFR-SC-06:** Every monetary value shall be stored as 64-bit integer pesewas (`int` / `BIGINT`), never floating point. `[Priority: Release 1]`

- **2.4 Cultural, Political & Compliance (`NFR-CP`)**
  - **NFR-CP-01:** All currency formatting shall use `GH₵` (`GHS`) and all timestamps shall render in `Africa/Accra` (UTC+0). `[Priority: Release 1]`
  - **NFR-CP-02:** Wally shall remain strictly non-custodial (never holding or transferring funds), staying outside Bank of Ghana PSP/DEDEMI licensing scope. `[Priority: Release 1]`
  - **NFR-CP-03:** Wally shall comply with Ghana Data Protection Act, 2012 (Act 843) via explicit disclosure, full data export, and full account deletion. `[Priority: Release 1]`
  - **NFR-CP-04:** Android onboarding shall display a Google Play-compliant prominent disclosure prior to `NotificationListenerService` access. `[Priority: Release 1]`
  - **NFR-CP-05:** iOS builds shall offer Sign in with Apple alongside Google and Email sign-in (App Store Guideline 4.8). `[Priority: Release 1]`

---

## Part 2 — Behavioral State Machines (Verified Zero Black-Hole / Miracle States)

### SM-1: `RawMessage.parseStatus`
Every state has valid entry and exit paths; terminal `[*]` is reached only via account deletion or expired dismissed-record purge.

```mermaid
stateDiagram-v2
    [*] --> RECEIVED : captureAlert()
    RECEIVED --> PARSED : matchExactOrOta()
    RECEIVED --> NEEDS_REVIEW : matchGenericOrTruncated()
    RECEIVED --> UNRECOGNISED : parseFailed()
    RECEIVED --> NOT_TRANSACTION : matchOtpPromoOrFailed()

    UNRECOGNISED --> PARSED : reparseOnVersionBump()
    UNRECOGNISED --> NEEDS_REVIEW : reparseOnVersionBump()
    UNRECOGNISED --> DISMISSED : dismiss()
    NEEDS_REVIEW --> PARSED : confirmReview()
    NEEDS_REVIEW --> DISMISSED : dismiss()

    DISMISSED --> UNRECOGNISED : undoDismiss()
    DISMISSED --> [*] : purgeExpiredDismissed()
    PARSED --> [*] : purgeOnAccountDelete()
    NOT_TRANSACTION --> [*] : purgeOnAccountDelete()
    UNRECOGNISED --> [*] : purgeOnAccountDelete()
    NEEDS_REVIEW --> [*] : purgeOnAccountDelete()
```

### SM-2: `Transaction` Lifecycle
```mermaid
stateDiagram-v2
    [*] --> NEEDS_REVIEW : ingestFallbackOrTruncated()
    [*] --> UNSORTED : ingestUnruledTransferOut()
    [*] --> SORTED : ingestRuledOrManual()

    NEEDS_REVIEW --> UNSORTED : confirmReview()[transferOutNoRule]
    NEEDS_REVIEW --> SORTED : confirmReview()[categoryAssigned]

    UNSORTED --> SORTED : categorize() / tapSortAction()
    SORTED --> UNSORTED : undoCategorize()[wasUnsorted]

    UNSORTED --> LINKED_TRANSFER : linkTransferPair()
    SORTED --> LINKED_TRANSFER : linkTransferPair()
    LINKED_TRANSFER --> UNSORTED : unlinkTransferPair()[wasUnsorted]
    LINKED_TRANSFER --> SORTED : unlinkTransferPair()[wasSorted]

    NEEDS_REVIEW --> SOFT_DELETED : softDelete()
    UNSORTED --> SOFT_DELETED : softDelete()
    SORTED --> SOFT_DELETED : softDelete()
    LINKED_TRANSFER --> SOFT_DELETED : softDelete()

    SOFT_DELETED --> UNSORTED : undoSoftDelete()[wasUnsorted]
    SOFT_DELETED --> SORTED : undoSoftDelete()[wasSorted]
    SOFT_DELETED --> [*] : hardPurgeOnAccountDelete()
```

### SM-3: `RecurringBill.status`
```mermaid
stateDiagram-v2
    [*] --> SUGGESTED : detectRecurringPattern()
    [*] --> CONFIRMED : createManualBill()

    SUGGESTED --> CONFIRMED : confirmBill()
    SUGGESTED --> DELETED : dismissSuggestion()

    CONFIRMED --> PAUSED : pauseBill()
    PAUSED --> CONFIRMED : resumeBill()
    CONFIRMED --> DELETED : deleteBill()
    PAUSED --> DELETED : deleteBill()

    DELETED --> [*] : hardPurgeOnAccountDelete()
```

---

## Part 3 — Critical End-to-End Sequence Flows

### SEQ-1: Android Live Alert → Balance-Gap Check → P2P Sort Prompt
```mermaid
sequenceDiagram
    participant OS as Android NotificationListener
    participant Ring as Native Ring Buffer
    participant Pipe as IngestionPipeline (Dart)
    participant Parser as MtnMomoParser
    participant DB as Drift + PowerSync
    participant Gap as BalanceGapDetector
    participant Notif as SendPrompter / SortActionReceiver

    OS->>OS: Allowlist check + extract EXTRA_BIG_TEXT / TEXT_LINES
    OS->>Ring: Enqueue raw payload (sender, body, receivedAt)
    Ring->>Pipe: Drain pending payload(s)
    Pipe->>Parser: parse(sender, body, receivedAt)
    Parser-->>Pipe: ParsedTransaction (TRANSFER_OUT, amt, fee, balAfter)
    Pipe->>DB: Atomic local write (raw_messages + transactions + ps_crud)
    Pipe->>Gap: checkGap(accountId, newTxn)
    Gap-->>DB: Flag Capture Health gap if prevBal + delta != balAfter
    alt Unruled TRANSFER_OUT
        Pipe->>Notif: Post private lock-screen prompt (3 category actions)
        Notif-->>DB: On tap -> set categoryId, userEdited = true (5s Undo in-app)
    end
```

### SEQ-2: iOS `AppIntents` Atomic JSON Dropbox Drain
```mermaid
sequenceDiagram
    participant Shortcut as iOS Shortcuts Automation
    participant Intent as LogWallyAlertIntent (Swift)
    participant Box as AppGroup/pending_alerts/*.json
    participant App as Wally Main Isolate (Dart)
    participant Pipe as IngestionPipeline

    Shortcut->>Intent: perform(sender, body, receivedAt)
    Note over Intent,Box: Never opens Drift/PowerSync SQLite (prevents 0xdead10cc)
    Intent->>Box: Write atomic <uuid>.json + post lightweight local banner
    App->>Box: On launch / resume -> list pending *.json sorted by receivedAt
    loop Each file
        App->>Pipe: ingest(JSON payload)
        Pipe-->>App: Committed to Drift
        App->>Box: Unlink <uuid>.json
    end
```

### SEQ-3: Forwarded Bank Email → PowerSync WAL → Client Reconciliation
```mermaid
sequenceDiagram
    participant Mail as Inbound Mail Webhook
    participant Edge as ingest-email (Deno)
    participant PG as Supabase Postgres
    participant PS as PowerSync Service
    participant Client as Drift + Post-Pull Hook

    Mail->>Edge: Forwarded bank email to w.<alias>@ingest.wally.app
    Edge->>Edge: Lookup user_id by alias; reject/handle forwarding verification (15m TTL)
    Edge->>Edge: Parse with OTA rule pack -> discard raw subject/body from memory
    Edge->>PG: Call sync_upsert_transaction() + update_account_balance_monotonic()
    PG-->>PS: Stream WAL changes for user_id bucket
    PS-->>Client: Apply delta to local SQLite + transformTableUpdates -> Drift watch()
    Client->>Client: Post-pull hook runs category_rules + SelfTransferLinker
```

### SEQ-4: Cross-Month Cash Pool (Zero Double-Counting)
```mermaid
sequenceDiagram
    participant User
    participant MoMo as MTN MoMo Alert (Nov 28)
    participant NLP as GhanaNlpQuickLogParser (Dec 2)
    participant Totals as LedgerTotalsService

    MoMo->>Totals: CASH_OUT GH₵500 + GH₵5 fee -> Nov outflow = GH₵505, cash_pool_remaining = GH₵500
    User->>NLP: Types "waakye 50 cash" on Dec 2
    NLP-->>User: Draft (Food & Market, GH₵50, draw_from_cash_pool = true)
    User->>Totals: Confirm save
    Note over Totals: Dec categorized_spend = 50, cash_drawdown_in_period = 50
    Note over Totals: Dec total_cashflow_outflow = (50 - 50) + 0 + 0 = GH₵0; cash_pool_remaining = GH₵450
```

---

## Part 4 — CRUDE Consistency Matrix

Operations: **C**reate, **R**ead, **U**pdate, **D**elete, **E**xecute.

| Store / Queue | User (UI) | IngestionPipeline | PowerSyncConnector | `ingest-email` | AI Edge Fns | Delete-Account / TTL Jobs | Anomaly Check |
|---|---|---|---|---|---|---|---|
| `raw_messages` *(local)* | R, U *(dismiss)* | C, R, U | — | — | — | D *(cascade / expired dismissed)* | Clean (has C & D) |
| `ota_rule_packs` *(local)* | R | R, E | C, U *(from Storage)* | R *(mirrored rules)* | — | D *(superseded versions / wipe)* | Clean (has C & D) |
| Android Ring Buffer *(local)* | — | R, D *(drain)* | — | — | — | D *(on wipe)* | Clean (has C by listener & D) |
| `pending_alerts/*.json` *(iOS)* | — | R, D *(drain)* | — | — | — | D *(on wipe)* | Clean (has C by Intent & D) |
| `forwarding_verifications` *(PG)* | R, D *(confirm)* | — | — | C | — | D *(15-min TTL purge / wipe)* | Clean (has C & D) |
| `email_ingest_events` *(PG)* | R, D *(dismiss)* | — | — | C | — | D *(30-day TTL / wipe)* | Clean (has C & D) |
| `user_profiles` | R, U | — | R, U | R *(alias)* | R, U *(quotas)* | D *(delete-account)* | Clean |
| `accounts` | C, R, U, D | C, R, U | C, R, U, D | C, R, U | — | D *(delete-account)* | Clean |
| `categories` | C, R, U, D | R | C, R, U, D | — | R *(slugs)* | D *(delete-account)* | Clean |
| `transactions` | C, R, U, D | C, R, U | C, R, U, D | C, R, U | — | D *(delete-account)* | Clean |
| `category_rules` | C, R, U, D | R | C, R, U, D | — | — | D *(delete-account)* | Clean |
| `budget_plans` | C, R, U | — | C, R, U | — | — | D *(delete-account)* | Clean |
| `category_budgets` | C, R, U, D | — | C, R, U, D | — | — | D *(delete-account)* | Clean |
| `recurring_bills` | C, R, U, D | C, R *(detector)* | C, R, U, D | — | — | D *(delete-account)* | Clean |
| `savings_goals` | C, R, U, D | U *(goal link)* | C, R, U, D | — | — | D *(delete-account)* | Clean |
| `insight_digests` | R | — | R | — | C *(digest)* | D *(delete-account)* | Clean |

**Result:** Zero Dangling Reads/Updates (every store has a `C` path) and zero Zombie Records (every temporary queue/log has a deterministic `D` / TTL purge path).

---

## Part 5 — Concrete Domain Method Contracts

### 5.1 `IngestionPipeline.ingest(RawCaptureInput input) : Future<IngestionOutcome>`
- **Preconditions:**
  - `input.body.trim().isNotEmpty` (or structured row for CSV/manual).
  - Active authenticated `userId` exists (FR-01).
- **Postconditions:**
  - If OTP/PIN/failed/promo pattern matches → returns `IgnoredNonTransaction`, **nothing written** to `raw_messages` or `transactions`.
  - If `(sender, bodyHash)` already exists in `raw_messages` → returns `DuplicateRaw`, idempotent no-op.
  - Otherwise stores `raw_messages`, runs `ParserRegistry` (Tier A → B → C), reconciles Tier-2 `dedup_key` & Tier-3 cross-channel match, updates `accounts.balance_pesewas` monotonically if `occurredAt > balanceAsOf`, triggers `SelfTransferLinker.tryLink`, and runs `BalanceGapDetector`.
- **Class Invariant:** Re-ingesting the same `RawCaptureInput` N times produces **at most 1** `transactions` row and **never** overwrites fields on a transaction where `user_edited = true`.

### 5.2 `SelfTransferLinker.tryLink(TransactionRecord txn) : Future<TransferLinkResult>`
- **Preconditions:**
  - `txn.deletedAt == null`, `txn.needsReview == false`, `txn.accountId != null`, and `txn.transferPairId == null`.
- **Postconditions:**
  - Scans unlinked opposite-direction transactions on **other** owned accounts (`accountId != txn.accountId`) with exact `amountPesewas == txn.amountPesewas` within `occurredAt ± 15 minutes`.
  - On match, sets a shared UUID `transferPairId` on both rows inside one local DB transaction.
- **Invariant:** A transaction pair `(A, B)` linked by `transferPairId` always has `A.direction != B.direction`, `A.accountId != B.accountId`, and `A.amountPesewas == B.amountPesewas`.

### 5.3 `LedgerTotalsService.computePeriodTotals(DateRangeUtc range) : Future<PeriodTotals>`
- **Preconditions:**
  - `range.startUtcMs < range.endUtcMs`.
- **Postconditions:**
  - Returns exact integer-pesewa `PeriodTotals` (`fees`, `cashWithdrawnPeriod`, `categorizedSpend`, `cashDrawdownInPeriod`, `moneyOut`, `totalCashflowOutflow`, `moneyIn`, `netCashflow`, `cashPoolRemaining`).
- **Invariants:**
  - All excluded rows (`deleted_at != null`, `needs_review == true`) contribute `0`.
  - `totalCashflowOutflow == (categorizedSpend - cashDrawdownInPeriod) + fees + cashWithdrawnPeriod`.
  - `cashPoolRemaining >= 0` across all time (`MAX(0, lifetimeCashWithdrawn - lifetimeCashDeposited - lifetimeCashDrawdownSpend)`).

### 5.4 `SafeToSpendEngine.compute(BudgetPlan plan, DateTime nowAccra) : Future<SafeToSpendSnapshot>`
- **Preconditions:**
  - `plan.cycleStartDay` in `1..28`; `nowAccra` normalized to `Africa/Accra`.
- **Postconditions:**
  - In `FIXED_CYCLE`: computes `remainingDiscretionary` and `safeToSpendToday = remainingDiscretionary ~/ daysRemainingInclusive` (floored to `0` for display with `overPacePesewas` when negative).
  - In `LIQUID_RUNWAY`: computes `safeRightNow = liquidBalances - upcoming30dBills - activeGoalsReserve` and `runwayDays`.
- **Invariant:** Paid `recurring_bill_id` transactions and `savings_goal_id` contributions are subtracted from `discretionarySpentSoFar` / `reservedGoals` so neither is deducted twice.

### 5.5 `sync_upsert_transaction(p_payload jsonb) : jsonb` (Supabase Postgres RPC)
- **Preconditions:**
  - Caller JWT resolves to `auth.uid()`; `p_payload->>'user_id' == auth.uid()::text`; `amount_pesewas > 0`.
- **Postconditions:**
  - Performs `INSERT ... ON CONFLICT (user_id, dedup_key) DO UPDATE` preserving existing user-owned fields (`category_id`, `note`, `draw_from_cash_pool`, `transfer_pair_id`, `recurring_bill_id`, `savings_goal_id`) whenever existing row has `user_edited = true` and incoming has `user_edited = false` (or incoming `edited_at < existing.edited_at`).
  - Returns explicit JSON `{ "status": "upserted", "id": ..., "affected": 1 }` (throws exception if RLS blocks, never silent 0-row `200 OK`).
- **Invariant:** Cross-user writes are impossible (`auth.uid() = user_id` enforced inside `SECURITY INVOKER` + RLS).

---

## Part 6 — Cross-Model Balancing Traceability Matrix

| Requirement IDs | State Machine(s) | Sequence(s) | Contract(s) | Milestone & Test Suite |
|---|---|---|---|---|
| `FR-06`, `NFR-OP-02`, `NFR-SC-02` | `SM-1` | `SEQ-1`, `SEQ-2`, `SEQ-4` | `IngestionPipeline.ingest` | **M1** (`wally_parser` golden & NLP suites) |
| `FR-07`, `FR-08`, `FR-09`, `FR-19` | `SM-1`, `SM-2` | `SEQ-1`, `SEQ-3`, `SEQ-4` | `IngestionPipeline`, `SelfTransferLinker`, `LedgerTotalsService`, `sync_upsert_transaction` | **M2** (Drift + PowerSync + RLS + math property tests) |
| `FR-11`, `FR-12`, `FR-13`, `FR-14`, `FR-15`, `FR-16` | `SM-2`, `SM-3` | `SEQ-4` | `SafeToSpendEngine`, `LedgerTotalsService` | **M2 & M4** (Budget/Runway + UI widget tests) |
| `FR-01`..`FR-05`, `FR-10`, `FR-20` | `SM-1`, `SM-2` | `SEQ-1`, `SEQ-2`, `SEQ-3` | `IngestionPipeline`, `sync_upsert_transaction` | **M3 & M6** (Native Kotlin/Swift + Edge Function tests) |
| `FR-17`, `FR-18` | `SM-2` | `SEQ-4` | `GhanaNlpQuickLogParser` | **M1 & M5** (Offline NLP + AI Edge Function tests) |
