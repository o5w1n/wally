# Wally — V1 Design Specification

**Date:** 2026-12-10  
**Status:** Draft for approval  
**Workspace:** `c:\Users\O M E N\Desktop\projects\wally`  
**Target Platforms:** Android (minSdk 26) & iOS (16+)  
**Stack:** Flutter (Dart) + Drift (SQLite) + PowerSync + Supabase (Postgres, Auth, Storage, Deno Edge Functions) + Thin Native Channels (Kotlin / Swift)

---

## 1. Intent, Context & Product Positioning

**Wally** is a standalone, public cross-platform personal finance and daily spending app built specifically for Ghana. It brings the financial health clarity of **NerdWallet** (cash flow, 50/30/20 allocation, net worth, recurring bills) and the crisp, high-craft daily UX of **Copilot Money** and **Monarch Money** to Ghana's fragmented mobile-money-plus-banking landscape.

### Lineage from Quail
Wally is built fresh (not a fork), carrying forward verified domain and parsing lessons from the author's prior offline MTN MoMo Android tracker **Quail** (`C:\Users\O M E N\Desktop\projects\Quail`):
- **Integer pesewas math** (`int` / `BIGINT`) parsed via exact decimal arithmetic — never floating point.
- **Verified MTN MoMo SMS templates & fixtures** (no invented regexes).
- **UTC storage rendered in `Africa/Accra`** (UTC+0).
- **Separated `Cash Withdrawn` & first-class `Fees`** so cash withdrawals and MoMo fees never distort category spending.
- **P2P Send "To Sort" triage** with private one-tap sort notifications rather than hiding person-to-person sends inside a generic Transfers bucket.
- **`user_edited` protection** so re-parsing or sync never overwrites user edits.
- **On-device alert redaction** before sharing unrecognized message formats.

### Ghana Market Context (2026)
- **Hybrid Spending Reality:** Daily spending in Ghana spans **MTN MoMo** (~90% of MoMo share), **Telecel Cash**, **AT Money**, **commercial banks** (interconnected via GhIPSS MMI/GIP), and **physical cash** (trotro, markets, local vendors).
- **Fees After E-Levy Repeal:** Although Ghana abolished the 1% E-Levy in April 2025, telco transfer fees, cash-out charges, and bank transfer fees remain meaningful budget leaks and must be tracked explicitly.
- **No Plaid Equivalent Today:** Bank of Ghana's Open Banking initiative has progressed from PoC and Draft Directive toward a National Open Banking Platform, but is not yet open to consumer PFM apps. Third-party aggregators like Mono cover only a handful of Ghanaian banks and zero MoMo wallets, and MTN MoMo's public Open API is merchant-only (Collections/Disbursements) with no consumer read or statement endpoint. Consequently, Wally must capture data client-side and via user-consented statements/email alerts.

---

## 2. Goals, Non-Goals & Anti-Goals

### V1 Goals
1. **Unified GH₵ Daily Spending Ledger:** Track spending across **MTN MoMo, Telecel Cash, AT Money**, and **10 major Ghanaian commercial banks** (GCB, Ecobank, Stanbic, Fidelity, Absa, CalBank, Access, GTBank, UBA, Zenith).
2. **Tiered Hybrid Capture:** Passive live capture on Android (`NotificationListenerService` with Ghana OEM battery guides, truncation guard, and balance-gap detection), crash-safe iOS Shortcuts (`AppIntents` atomic JSON dropbox), PDF/CSV statement imports, optional post-onboarding bank email forwarding, and offline-first text quick-logging.
3. **Zero Double-Counting Ghana Math:** Automatic Bank ↔ MoMo self-transfer linking, separated `Cash Withdrawn` pool with optional cash-expense draw-down, first-class fee tracking, and rapid P2P send triage.
4. **Proactive Daily Cash Flow:** Dual-mode daily **Safe-to-Spend** (**Fixed Budget Cycle** or **Liquid Runway** for irregular/mixed earners), flexible per-category caps with overspend alerts, **NerdWallet-style 50/30/20** rollup, recurring bills & subscriptions, virtual savings goals, and unified balances + **Net Worth** (including optional manual assets/liabilities like T-Bills, Achieve, or loans).
5. **Focused Practical AI:** On-device Ghana NLP text quick-log (with text-only LLM fallback), opt-in unknown-merchant categorization fallback, and deterministic Insight Cards plus optional weekly/monthly plain-English digests grounded strictly in deterministic SQL/Dart math.
6. **Local-First Reliability & On-Device Privacy:** Instant offline usage on patchy mobile data with PowerSync + Supabase sync, while keeping raw SMS/notifications strictly on the phone.

### Explicit V1 Non-Goals & Post-V1 Backlog
- **Post-V1 Backlog — Voice Quick-Logging:** Deferred past V1 (planned later using OS on-device Speech-to-Text `SFSpeechRecognizer` / `SpeechRecognizer` feeding the local Ghana NLP parser).
- IOUs, shared wallets, or split-bill tracking with friends.
- NerdWallet-style affiliate financial product comparison marketplace.
- Foreign / multi-currency wallets (USD, GBP, EUR) — V1 is strictly **GH₵ (`GHS`)**.
- Open-ended conversational AI chatbot ("Ask Wally" Q&A).
- Custodial savings pots or initiating real money transfers (non-custodial ledger only).
- Web or desktop companion app.
- In-app paid subscription billing (V1 launches as a **Free V1 Beta** with server-enforced AI rate limits and Pro-ready feature flags).

### Anti-Goals (Failure Conditions Even If Code Compiles)
- Uploading raw SMS or raw notification bodies to any server or third-party AI API.
- Persisting raw bank alert email bodies in Postgres or Edge Function logs.
- Double-counting Bank ↔ MoMo self-transfers or double-counting cash-outs alongside quick-logged cash purchases.
- Shipping unverified regexes without real fixtures that silently corrupt ledger totals.
- Letting an LLM compute, estimate, or hallucinate any balance, sum, or percentage.
- Triggering Bank of Ghana PSP/DEDEMI custody licensing requirements by holding or moving user funds.

---

## 3. Architectural Approaches Considered & Decision

| Approach | Summary | Trade-offs | Decision |
| :--- | :--- | :--- | :--- |
| **A. PowerSync + Drift SQLite + Supabase** | Managed/open-source bi-directional SQLite sync layer streaming Postgres WAL buckets into Drift via `SqliteAsyncDriftConnection` (`transformTableUpdates`), with custom `uploadData()` RPCs for `dedup_key` idempotency and `user_edited` protection. | Eliminates custom outbox clock-skew, FK push-ordering, and RLS silent-200 failure bugs while preserving Flutter/Drift offline reactivity and backend portability (hosted cloud or self-hosted Postgres/PowerSync Docker). | **Selected** |
| **B. Pure Drift SQLite + Custom Outbox Sync** | Drift local source of truth with custom `sync_outbox` push/pull cursor loop against Supabase RPCs. | Zero extra sync service, but requires ~300+ lines of fragile outbox ordering, monotonic `server_seq` cursoring, and RLS echo validation. | Rejected |
| **C. Supabase-Primary + Local Drift Cache** | Online Postgres queries for screens; Drift only caches views and queues offline captures. | Simpler initial queries, but sluggish offline editing/triage on unreliable Ghanaian mobile connections. | Rejected |
| **D. Cloudflare Workers + D1 (SQLite) + Custom Outbox** | Edge SQLite (`D1`) + Workers + Email Workers + Firebase Auth with hardened `server_seq` outbox. | Very low scaling cost (\$0 beta → \$5/mo), but replaces Supabase/Postgres/PowerSync ecosystem familiarity. Kept as a future cost-fallback option if moving off Postgres/PowerSync. | Not Selected |

---

## 4. Tech Stack & Workspace Structure

### Application & Package Stack
- **Mobile Framework:** Flutter (Dart, stable channel) — chosen for Impeller rendering, smooth fintech animations/sparklines, and compile-time SQL safety via Drift.
- **Local Persistence & Sync:** Drift (SQLite) + `sqlite3_flutter_libs` + `powersync` + `drift_sqlite_async`
- **State Management & DI:** Riverpod (`flutter_riverpod`)
- **Routing:** GoRouter
- **Charts & Visuals:** `fl_chart` or custom `CustomPainter` for sparklines, pace lines, and 50/30/20 rings (Builder call)
- **Biometrics:** `local_auth`
- **Backend & Hosting Path:** Supabase (Postgres + WAL + RLS, Supabase Auth with Google / Apple / Email, Supabase Storage for signed OTA rule packs, Deno Edge Functions) + PowerSync.
  - **Local-First Dev Setup:** Develop against **local Supabase CLI + PowerSync Docker** (`\$0`), avoiding Supabase Free Tier's 2-project org cap (`ChowDash` and `Khijani` already occupy the two Free slots), 500 MB WAL disk-bloat risk, and 7-day inactivity pause (which breaks PowerSync replication slots).
  - **Portable Production Hosting:** Zero Flutter code changes needed to deploy either to **Managed Supabase Pro + PowerSync Cloud** or **Self-Hosted Postgres/Supabase + Open-Source PowerSync (Docker)** on a VPS using Postgres bucket storage. Note: hosted Supabase requires IPv6-capable PowerSync/Docker networking (or Supavisor IPv4 pooler configuration) and `max_wal_size` / `max_slot_wal_keep_size` tuning if ever run on constrained disks.

### Monorepo Layout
```text
wally/
├── apps/
│   └── mobile/                  # Flutter app (Riverpod, GoRouter, Drift DB, UI)
│       ├── android/             # Kotlin NotificationListenerService + SortActionReceiver
│       └── ios/                 # Swift AppIntents (LogWallyAlertIntent) + Share Extension
├── packages/
│   └── wally_parser/            # Pure Dart package (NO Flutter/UI/platform imports)
│       ├── lib/                 # ParserRegistry, MtnMomoParser, GenericParser, AlertRedactor, Money
│       └── test/fixtures/       # Golden redacted .txt + expected .json fixtures
├── supabase/
│   ├── migrations/              # Postgres DDL, indexes, RLS policies, RPCs
│   └── functions/               # ingest-email, ai-quick-log, ai-categorize, ai-weekly-digest, delete-account
└── docs/
    └── superpowers/specs/
```

**Why `packages/wally_parser` is pure Dart:** Keeping zero Flutter or platform imports lets golden-file parser tests execute via `dart test` in seconds and guarantees identical parsing behavior across Android, iOS, and statement importers.

**Toolchain Prerequisite (Phase 0):** A check of the local environment showed `git` is installed while `flutter`, `dart`, and `supabase` CLI are not yet on `PATH`. Installing and verifying those tools is the first step of Phase 0 before scaffolding.

---

## 5. Data Model (Local-Only vs. Synced)

### Core Invariants
1. **Money:** Always stored as 64-bit integer **pesewas** (`int` in Dart, `BIGINT` in Postgres). Parsed from strings via exact decimal arithmetic (`"1,250.50"` → `125050`), never `double`. Formatted as `GH₵` exclusively in the UI layer.
2. **Time:** Stored as UTC epoch milliseconds (`BIGINT` locally; `BIGINT` or `TIMESTAMPTZ` in Postgres) and formatted in **`Africa/Accra`** (UTC+0).
3. **Primary Keys:** Client-generated **UUID v7** strings for all synced tables so offline creation never requires server ID allocation.

### 5.1 Local-Only Tables (PowerSync `Table.localOnly` in Drift — NEVER Synced)
- **`raw_messages`** — Declared `Table.localOnly` in the PowerSync schema so raw message text stays strictly on-device and OTA parser updates can re-process `UNRECOGNISED` items without re-reading notifications.
  - `id` (UUID PK), `source_channel` (`ANDROID_NOTIFICATION` | `IOS_SHORTCUT` | `PASTE_SHARE` | `PDF_STATEMENT` | `CSV_STATEMENT`), `provider_hint` (nullable text), `sender` (text), `body` (text — **strictly local, never synced**), `body_hash` (SHA-256 of whitespace-normalized body), `received_at` (int UTC ms), `parse_status` (`PARSED` | `NEEDS_REVIEW` | `UNRECOGNISED` | `NOT_TRANSACTION` | `DISMISSED`), `parser_version` (int), `rule_pack_version` (int), `transaction_id` (nullable UUID FK).
  - Unique index: `(sender, body_hash)`.
- **`ota_rule_packs`** — Declared `Table.localOnly`: `version` (int PK), `provider` (text), `rules_json` (text), `sha256` (text), `installed_at` (int).
- *(Sync bookkeeping is handled automatically by PowerSync's internal `ps_crud` queue and sync buckets — no manual `sync_outbox` or `sync_state` tables needed.)*

- **`forwarding_verifications`** *(Supabase-only ephemeral helper, 15-min TTL)* — Stores **only** extracted auto-forward confirmation code/link (`user_id`, `provider_hint`, `verification_url_or_code`, `expires_at`) when Gmail/Outlook sends a forwarding confirmation email to `email_ingest_alias`, auto-purged after 15 minutes or consumption. Never stores email body.
- **`email_ingest_events`** *(Supabase-only minimal status)* — When `ingest-email` cannot parse a forwarded alert even via Tier-C fallback, records **only** `user_id`, `sender_domain`, `received_at`, and `status = UNPARSED` (zero subject/body stored) so the app can prompt the user to paste or import a statement.

### 5.2 Synced Tables (Drift SQLite ↔ Supabase Postgres)
Every synced table includes `user_id` (UUID FK → `auth.users`), `updated_at` (int UTC ms), and (except `user_profiles`, `budget_plans`, `insight_digests`) soft-delete tombstone `deleted_at` (nullable int UTC ms). Every table enforces Supabase RLS: `auth.uid() = user_id`. **Mandatory Onboarding Auth:** Sign-in via Supabase Auth (Google, Apple, or Email) is required as Step 1 of onboarding before any local `accounts`, `transactions`, or `category_rules` rows are created (no pre-auth guest mode), ensuring every local row always has a real `user_id`.

- **`user_profiles`**:
  - `user_id` (UUID PK), `email_ingest_alias` (unique random address e.g. `w.<12-alnum>@ingest.wally.app`), `plan_tier` (`free_beta` | `pro`), `ai_quicklog_used_month` (int), `ai_categorize_used_month` (int), `ai_digest_used_month` (int), `quota_reset_at` (int UTC ms), `currency` (`GHS`), `timezone` (`Africa/Accra`), `onboarding_done` (bool), `updated_at` (int).
- **`accounts`**:
  - `id` (UUID PK), `user_id`, `provider` (`MTN_MOMO` | `TELECEL_CASH` | `AT_MONEY` | `GCB` | `ECOBANK` | `STANBIC` | `FIDELITY` | `ABSA` | `CALBANK` | `ACCESS` | `GTBANK` | `UBA` | `ZENITH` | `MANUAL`), `account_type` (`MOMO` | `BANK` | `INVESTMENT` | `SAVINGS` | `LOAN` | `CREDIT`), `display_name` (text), `identifier_mask` (nullable text, e.g. `•••4821`), `balance_pesewas` (int, default 0), `balance_as_of` (nullable int), `is_manual_net_worth` (bool, default false), `is_liability` (bool, default false), `include_in_net_worth` (bool, default true), `created_at`, `updated_at`, `deleted_at`.
- **`categories`**:
  - `id` (UUID PK), `user_id`, `name` (text), `slug` (text), `icon` (text), `color_hex` (text), `kind` (`SPEND` | `INCOME` | `TRANSFER` | `CASH` | `FEE`), `budget_bucket` (`NEEDS` | `WANTS` | `SAVINGS_DEBT` | `EXCLUDED`), `exclude_from_totals` (bool), `is_default` (bool), `sort_order` (int), `updated_at`, `deleted_at`.
- **`transactions`**:
  - `id` (UUID PK), `user_id`, `account_id` (nullable UUID FK → `accounts`), `provider` (text), `provider_txn_id` (nullable text), `dedup_key` (text), `type` (`TRANSFER_OUT` | `TRANSFER_IN` | `MERCHANT_PAYMENT` | `AIRTIME_DATA` | `BILL_PAYMENT` | `CASH_OUT` | `CASH_IN` | `BANK_TRANSFER_OUT` | `BANK_TRANSFER_IN` | `CARD_PAYMENT` | `INTEREST` | `FEE` | `ADJUSTMENT`), `direction` (`IN` | `OUT`), `amount_pesewas` (int > 0), `fee_pesewas` (int, default 0), `tax_pesewas` (int, default 0), `balance_after_pesewas` (nullable int), `counterparty_name` (nullable text), `counterparty_id` (nullable text), `reference` (nullable text), `occurred_at` (int UTC ms), `category_id` (UUID FK → `categories`), `note` (nullable text), `source` (`ANDROID_NOTIFICATION` | `IOS_SHORTCUT` | `EMAIL_ALERT` | `PDF_STATEMENT` | `CSV_STATEMENT` | `AI_QUICK_LOG` | `MANUAL`), `draw_from_cash_pool` (bool, default false), `transfer_pair_id` (nullable UUID), `recurring_bill_id` (nullable UUID FK → `recurring_bills`), `savings_goal_id` (nullable UUID FK → `savings_goals`), `needs_review` (bool, default false), `user_edited` (bool, default false), `edited_at` (nullable int), `created_at` (int), `updated_at` (int), `deleted_at`.
  - Unique constraints: `(user_id, dedup_key)` and partial unique `(user_id, provider, provider_txn_id) WHERE provider_txn_id IS NOT NULL AND deleted_at IS NULL`.
  - Indexes: `(user_id, occurred_at)`, `(user_id, category_id)`, `(user_id, account_id, occurred_at)`, `(user_id, transfer_pair_id)`.
- **`category_rules`**:
  - `id` (UUID PK), `user_id`, `match_field` (`COUNTERPARTY_ID` | `COUNTERPARTY_NAME` | `REFERENCE_CONTAINS`), `match_value` (normalized lowercase text), `category_id` (UUID FK), `priority` (int), `updated_at`, `deleted_at`.
- **`budget_plans`**:
  - `id` (UUID PK), `user_id` (unique), `budget_mode` (`FIXED_CYCLE` | `LIQUID_RUNWAY`, default `FIXED_CYCLE`), `cycle_type` (`CALENDAR_MONTH` | `CUSTOM_PAYDAY`), `cycle_start_day` (int 1–28, default 1), `period_budget_pesewas` (nullable int), `expected_income_pesewas` (nullable int), `needs_target_pct` (int, default 50), `wants_target_pct` (int, default 30), `savings_target_pct` (int, default 20), `updated_at` (int).
- **`category_budgets`**:
  - `id` (UUID PK), `user_id`, `category_id` (UUID FK), `limit_pesewas` (int > 0), `alert_threshold_pct` (int, default 80), `updated_at`, `deleted_at`.
- **`recurring_bills`**:
  - `id` (UUID PK), `user_id`, `name` (text), `amount_pesewas` (int > 0), `cadence` (`WEEKLY` | `BIWEEKLY` | `MONTHLY` | `QUARTERLY` | `YEARLY`), `next_due_at` (int UTC ms), `category_id` (UUID FK), `account_id` (nullable UUID FK), `counterparty_pattern` (nullable text), `auto_detected` (bool), `status` (`CONFIRMED` | `SUGGESTED` | `PAUSED`), `reminder_days_before` (int, default 2), `updated_at`, `deleted_at`.
- **`savings_goals`**:
  - `id` (UUID PK), `user_id`, `name` (text), `target_pesewas` (int > 0), `current_pesewas` (int, default 0), `monthly_contribution_pesewas` (int, default 0), `target_date` (nullable int), `linked_account_id` (nullable UUID FK — display reference only), `icon` (text), `color_hex` (text), `include_in_safe_to_spend` (bool, default true), `updated_at`, `deleted_at`.
- **`insight_digests`**:
  - `id` (UUID PK), `user_id`, `cadence` (`WEEKLY` | `MONTHLY`), `period_start` (int), `period_end` (int), `metrics_json` (JSONB/text), `summary_bullets_json` (JSONB/text), `created_at` (int).

---

## 6. Multi-Channel Ingestion, Parsing & Deduplication

### 6.1 Unified `IngestionPipeline`
Every local capture source (`ANDROID_NOTIFICATION`, `IOS_SHORTCUT`, `PASTE_SHARE`, `PDF_STATEMENT`, `CSV_STATEMENT`, `AI_QUICK_LOG`, `MANUAL`) runs through a single idempotent local Dart `IngestionPipeline` inside a Drift transaction:

1. **OTP / PIN / Non-Financial Rejection Guard:** Before storing any raw text, immediately drop messages matching OTP, PIN, verification code, or marketing-only heuristics so sensitive auth codes are never stored or parsed.
2. **Raw Dedup & Storage (alert/share channels):** Compute `body_hash = sha256(normalizeWhitespace(body))`. If `(sender, body_hash)` already exists in `raw_messages`, stop immediately.
3. **Provider Parsing (`ParserRegistry`):**
   - **Tier A — Fixture-Backed Exact Parsers:** Port Quail's verified MTN MoMo parser (`MobileMoney` sender: `Payment received for GHS …`, `Payment made for GHS …`, `Your payment of GHS … has been completed at …`, `Cash Out made for GHS …`, handling `@mmibkpush`, `TELECEL PUSH`, `MTN AIRTIME` / `MTN BUNDLE`, `Interest Payments`, `from … Bank`). Add verified parsers for Telecel Cash, AT Money, and Ghanaian banks as redacted fixtures are collected.
   - **Tier B — OTA Rule Packs:** Declarative JSON regex/field-mapping packs downloaded from Supabase Storage, checksum-verified (`sha256`), and cached in `ota_rule_packs` so new Ghana bank/MoMo formats roll out without waiting for app store reviews.
   - **Tier C — On-Device Generic Ghana Debit/Credit Fallback:** If no exact parser matches an allowlisted financial sender/subject, extract `GHS`/`GH₵`/`GHC` amount + debit/credit/paid/received/withdrawn signal + optional balance. Emit transaction with `needs_review = true` (excluded from Safe-to-Spend & totals until user confirms or edits in the **Review** queue).
   - **Tier D — Unrecognized Queue & Redacted Reporting:** If Tier A–C fail, mark `raw_messages.parse_status = UNRECOGNISED` and surface it in **Activity → Review/Unparsed**. Users can inspect a **Quail-style `AlertRedactor` preview** (keeps known financial vocabulary, punctuation, and numeric shapes; replaces unknown letter tokens with same-length `x`s and 6+ digit / `233`/`0` phone numbers with masked digits) and voluntarily share the redacted template via OS Share or a redacted-format report endpoint to grow verified fixtures.
4. **3-Tier Deduplication & Cross-Channel Reconciliation:**
   - **Tier 1 (Raw):** Unique `(sender, body_hash)` drops repeated notifications/pastes.
   - **Tier 2 (`dedup_key`):**
     - With provider transaction ID: `provider|providerTxnId`.
     - Without provider transaction ID: `provider|body:<body_hash>` (MoMo/bank bodies carry new balances or timestamps, keeping same-minute identical spends distinct while merging duplicate scans).
     - Manual / AI quick-log: `manual|<uuid_v7>` (never merges automatically).
   - **Tier 3 (Cross-Channel Match):** When a notification, email alert, and PDF/CSV statement row describe the same real-world transaction (e.g., bank email lacks `providerTxnId` while PDF statement has it), check unmerged transactions on the same `account_id` + `direction` + `amount_pesewas` within `±5 minutes` (or same `Africa/Accra` calendar date for date-only PDF rows). Merge missing metadata (`provider_txn_id`, `balance_after_pesewas`, `fee_pesewas`) onto the existing transaction, link `raw_messages.transaction_id`, and **never overwrite `user_edited` fields**.

### 6.2 Platform-Specific Capture Channels
- **Android (`NotificationListenerService` in Kotlin — Ghana-Hardened):**
  - Strictly allowlists SMS/RCS messaging packages + official Ghana MoMo/bank app packages and known financial sender titles (`MobileMoney`, `TelecelCash`, `ATMoney`, GCB, Ecobank, Stanbic, Fidelity, Absa, CalBank, Access, GTBank, UBA, Zenith).
  - Writes captured payloads to a lightweight native SQLite/SharedPreferences ring buffer if the Flutter isolate is asleep, draining immediately on app resume or headless background engine wake.
  - **Truncation & Bundling Guard:** Reads `Notification.EXTRA_BIG_TEXT` and `Notification.EXTRA_TEXT_LINES` (handling grouped SMS alerts). Detects ellipsized/truncated payloads (e.g., `"2 new messages"` or trailing `…`) and routes them to **Review / Unparsed** rather than silently dropping them.
  - **OEM Battery-Killer Onboarding:** Detects `Build.MANUFACTURER` (`tecno`, `infinix`, `itel`, `xiaomi`, `redmi`, `poco`) and surfaces OEM-specific 2-step background survival instructions (*Phone Master → Auto-start* on Transsion HiOS/XOS; *Autostart + No battery restrictions* on Xiaomi MIUI/HyperOS) alongside `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, Google Play `NotificationListenerService` prominent disclosure, and `POST_NOTIFICATIONS` (Android 13+).
  - **Balance-Gap Detector:** After parsing any balance-bearing alert (MTN MoMo / Ghana bank), checks `prev_balance + signed_amount - fee - tax == balance_after` (accounting for known seconds-level timestamp inversions). Whenever an unexplained gap persists (e.g., OEM killed the listener briefly), displays a subtle **Capture Health** banner (*"Possible missed alert(s): GH₵X gap on MTN MoMo — tap to paste or import statement"*).
- **iOS (`AppIntents` + Share Sheet Extension in Swift — Atomic JSON Dropbox):**
  - Exposes `LogWallyAlertIntent` (`openAppWhenRun = false`) to Apple Shortcuts.
  - **Atomic JSON Dropbox Pattern (Prevents `0xdead10cc` Crashes):** The Swift `AppIntents` extension **never** opens or locks the live Drift/PowerSync SQLite database inside the App Group container. Instead, it writes each alert as an atomic standalone file (`AppGroup/pending_alerts/<uuid>.json`) and optionally runs a tiny ~30-line Swift amount/sender extractor to post a clean local banner. The main Flutter app drains and deletes queued JSON files through `IngestionPipeline` on launch/resume.
  - Guided 4-step onboarding walks iPhone users through creating a Shortcuts Personal Automation (`When Message Received` → `Run Immediately` + `Show When Run: Off`).
  - iOS Share Sheet Extension accepts forwarded alert text, PDF statements, and CSV exports directly into Wally (also writing to the atomic dropbox / inbox).
- **PDF & CSV Statement Import (Both Platforms):**
  - *(Builder call)* V1 ships exact on-device parsers for **MyMTN PDF/CSV statements** (plus any verified bank statement samples provided before build) alongside a **universal CSV column-mapping wizard** (with saveable per-bank column presets) and a generic text-PDF table/line extractor feeding `needs_review = true` — rather than blocking V1 on 11+ proprietary bank PDF layouts. Accepts files via `file_picker` or OS Share Sheet and shows a pre-commit summary (`X new, Y duplicates skipped, Z need review`).
- **Forwarded Bank Email Alerts (`ingest-email` Edge Function — Optional Post-Onboarding Power Setup):**
  - Positioned inside **Accounts → Capture & Sync Health** as an optional post-onboarding Power Setup (kept out of initial <60s mobile onboarding because Gmail's mobile app cannot create auto-forwarding filters; requires desktop browser Gmail/Outlook setup).
  - Each user gets a unique private alias (`user_profiles.email_ingest_alias`). Users set a Gmail/Outlook auto-forward filter exclusively for bank transaction alert emails.
  - Consumes the same declarative **OTA JSON rule packs** (plus mirrored core rules) so Dart and Deno parsing stay aligned without duplicating separate regex suites.
  - *(Builder call — forwarding verification & unparseable emails)* When Gmail/Outlook sends a forwarding setup confirmation email, `ingest-email` extracts **only** the confirmation code/URL into `forwarding_verifications` (15-min TTL) so the user can complete setup inside Wally without ever storing raw emails. If a bank alert fails Tier-A/B/C parsing, `ingest-email` records only `{sender_domain, received_at}` in `email_ingest_events` and discards the raw email.
  - *(Builder call — post-insert reconciliation)* `ingest-email` parses the transaction into Postgres (`needs_review = true` if Tier-C fallback) and immediately discards the raw email subject/body without logging it. PowerSync replicates the row down to the client, where `category_rules` matching, self-transfer auto-linking, and monotonic `balance_as_of` reconciliation run on sync pull (avoiding duplicated rule logic or FCM/APNs push infrastructure in V1).
- **Account Resolution During Passive Capture:**
  - *(Builder call)* When an alert or email arrives for a `(provider, identifier_mask)` (or a provider with no matching `accounts` row yet), `IngestionPipeline` auto-creates a matching `accounts` row on first sight (e.g., `MTN MoMo`, `GCB •••4821`) so Tier-3 dedup, self-transfer linking, and balances work immediately without pre-configuration. Users can rename, merge, or reassign transactions if they hold multiple accounts at the same provider.

---

## 7. Ghana Financial Ledger Math, Categorization & Budgeting

### 7.1 Self-Transfer Auto-Linking
- On commit of any `OUT` or `IN` transaction on owned Account A, scan for an unlinked opposite-direction transaction on a **different** owned Account B with exact matching `amount_pesewas` within `±15 minutes` (prioritizing MoMo/bank transfer signals such as `@mmibkpush`, `TELECEL PUSH`, `from … Bank`, `GIP`).
- Link both transactions with a shared `transfer_pair_id`.
- Linked self-transfers are **excluded** from `money_out`, `money_in`, category spend charts, and Safe-to-Spend; their `fee_pesewas + tax_pesewas` **remain** inside `fees` and `money_out`. **Exception for 50/30/20:** When the destination account has `account_type IN ('SAVINGS', 'INVESTMENT')` (or `is_liability = true` for loan payoff), the linked transfer amount counts toward the **20% `SAVINGS_DEBT`** slice in the 50/30/20 rollup even though it stays excluded from `money_out`. Users can manually link or unlink any pair from transaction detail.

### 7.2 Single Canonical Totals Definitions (Integer Pesewas)
All dashboard, budget, and insight numbers must compute from these exact SQL/Dart aggregates over non-deleted (`deleted_at IS NULL`), settled (`needs_review = false`) transactions:

- **`fees`** = `SUM(fee_pesewas + tax_pesewas)` on `OUT` transactions where category `exclude_from_totals = false` (includes cash-out fees and self-transfer fees).
- **Persistent Cash-on-Hand Pool (Lifetime Carrying Balance):**
  - `lifetime_cash_withdrawn` = `SUM(amount_pesewas)` across all time on `OUT` transactions whose category `kind = CASH` and `transfer_pair_id IS NULL`.
  - `lifetime_cash_deposited` = `SUM(amount_pesewas)` across all time on `CASH_IN` transactions (depositing physical cash onto MoMo at an agent — **excluded from `money_in` income**).
  - `lifetime_cash_drawdown_spend` = `SUM(amount_pesewas)` across all time on `OUT` transactions where `draw_from_cash_pool = true`.
  - **`cash_pool_remaining`** = `MAX(0, lifetime_cash_withdrawn - lifetime_cash_deposited - lifetime_cash_drawdown_spend)`. When `cash_pool_remaining > 0`, Quick-Log defaults/offers `draw_from_cash_pool = true` (capped by `cash_pool_remaining`; any excess falls back to regular cashflow spend).
- **Period Totals (Scoped to Current Cycle / Selected Period):**
  - **`cash_withdrawn_period`** = `SUM(amount_pesewas)` in period on `OUT` transactions with category `kind = CASH` and `transfer_pair_id IS NULL` and `exclude_from_totals = false`.
  - **`categorized_spend`** = `SUM(amount_pesewas)` in period on `OUT` transactions where category `kind != CASH`, `transfer_pair_id IS NULL`, and `exclude_from_totals = false` (includes `draw_from_cash_pool = true` purchases in their true category such as Food or Transport).
  - **`cash_drawdown_in_period`** = `SUM(amount_pesewas)` in period on `OUT` transactions where `draw_from_cash_pool = true` (already counted in the Cash Pool at withdrawal time, regardless of which month the withdrawal happened).
  - **`money_out`** = `categorized_spend + fees`.
  - **`total_cashflow_outflow`** = `(categorized_spend - cash_drawdown_in_period) + fees + cash_withdrawn_period`.
    - *Cross-month double-count check:* User withdraws GH₵500 cash in November (GH₵5 fee) → November `total_cashflow_outflow = GH₵505`, `cash_pool_remaining = GH₵500`. On Dec 2, user logs GH₵50 waakye with `draw_from_cash_pool = true` → `categorized_spend` in Dec includes GH₵50 (so Food & Market chart is accurate), `cash_drawdown_in_period = GH₵50`, so December `total_cashflow_outflow` stays **GH₵0** and `cash_pool_remaining` drops to **GH₵450**. Zero double-counting across month boundaries!
  - **`money_in`** = `SUM(amount_pesewas)` in period on `IN` transactions where `type != CASH_IN`, `transfer_pair_id IS NULL`, and `exclude_from_totals = false`.
  - **`net_cashflow`** = `money_in - total_cashflow_outflow`.

### 7.3 Categorization Precedence & P2P Triage
1. `user_edited = true` on the transaction (always wins).
2. `category_rules` first match in order: `COUNTERPARTY_ID` → `COUNTERPARTY_NAME` → `REFERENCE_CONTAINS`.
3. Opt-in AI categorization fallback (`ai-categorize`) for unknown merchants (never runs automatically on P2P person names unless user opts in).
4. Transaction type default (`AIRTIME_DATA` → Airtime & Data, `BILL_PAYMENT` → Bills, `CASH_OUT` → Cash, `BANK_TRANSFER_OUT`/`IN` → Transfers, `TRANSFER_IN` → Income, **`TRANSFER_OUT` → `Not sorted yet`**).
5. `Not sorted yet` (Uncategorized).

**Live P2P Send Loop:** When an unruled `TRANSFER_OUT` arrives live, fire a private local notification (*"What was this GH₵45 send to Kwame for?"*) with 3 one-tap category actions (counterparty's last used category + user's top 2 send categories). Tapping sets `category_id` and `user_edited = true`. Editing a transaction in-app offers *"Apply to all from [counterparty]?"* to create a `category_rules` rule and backfill unedited past transactions.

**Default Seed Categories (with 50/30/20 `budget_bucket`):**
- *Needs:* Food & Market, Transport & Fuel, Utilities & Bills, Airtime & Data, Rent & Housing, Health & Pharmacy.
- *Wants:* Dining Out & Cafes, Shopping, Entertainment & Streaming, Family & Gifts.
- *Savings/Debt:* Savings & Investments, Loan Repayments.
- *Special:* Cash (`kind = CASH`, `EXCLUDED`), Transfers (`kind = TRANSFER`, `exclude_from_totals = true`, `EXCLUDED`), Fees (`kind = FEE`, `NEEDS`), Income (`kind = INCOME`, `EXCLUDED`), Not Sorted Yet (`kind = SPEND`, `WANTS`).
All categories and `budget_bucket` mappings are user-editable.

### 7.4 Dual-Mode Daily Safe-to-Spend (`FIXED_CYCLE` & `LIQUID_RUNWAY`), Category Caps & 50/30/20
Users choose between **Fixed Budget Cycle** (salaried/monthly ceiling) and **Liquid Runway** (freelancers, traders, students, irregular/mixed Ghanaian income) with a 1-tap switch on Plan/Today:

- **Mode 1 — Fixed Budget Cycle (`FIXED_CYCLE`):**
  - **Budget Cycle:** Calendar month or custom payday cycle (`cycle_start_day` 1–28) in `Africa/Accra`.
  - `income_or_ceiling` = `budget_plans.period_budget_pesewas ?? budget_plans.expected_income_pesewas ?? rolling_3_month_avg_money_in`.
  - `reserved_unpaid_bills` = `SUM(amount_pesewas)` of `CONFIRMED` `recurring_bills` due inside the current period that do not yet have a linked transaction (`recurring_bill_id`) in this period.
  - `reserved_goals` = `SUM(MAX(0, monthly_contribution_pesewas - contributed_this_period_pesewas))` across `savings_goals` where `include_in_safe_to_spend = true`, where `contributed_this_period_pesewas` is the sum of transactions in the current period linked to `transactions.savings_goal_id`.
  - `discretionary_spent_so_far` = `total_cashflow_outflow` in current period **minus** `SUM(amount_pesewas)` of transactions already linked to a `CONFIRMED` `recurring_bill_id` **or** `savings_goal_id` (where `include_in_safe_to_spend = true`) in this period (prevents double-deducting paid bills or goal contributions against the pool; linked transfers into `SAVINGS`/`INVESTMENT` accounts tagged with `savings_goal_id` also reduce `reserved_goals` directly).
  - `remaining_discretionary` = `income_or_ceiling - reserved_unpaid_bills - reserved_goals - discretionary_spent_so_far`.
  - `days_remaining_inclusive` = calendar days from today through period end inclusive (`>= 1`).
  - **Display:** When `remaining_discretionary >= 0`, `safe_to_spend_today = remaining_discretionary ~/ days_remaining_inclusive`. When `< 0`, display `GH₵0` safe today with an amber/coral `"Over pace by GH₵X"` indicator.
- **Mode 2 — Liquid Runway (`LIQUID_RUNWAY`):**
  - `liquid_balances` = `SUM(accounts.balance_pesewas)` where `account_type IN ('MOMO', 'BANK')` and `deleted_at IS NULL`.
  - `upcoming_30d_bills` = `SUM(amount_pesewas)` of `CONFIRMED` `recurring_bills` due within the next 30 days without a linked paid transaction.
  - `active_goals_reserve` = `reserved_goals` (same formula above).
  - **`safe_right_now`** = `liquid_balances - upcoming_30d_bills - active_goals_reserve` (available liquid cushion after upcoming obligations).
  - `rolling_daily_burn` = average daily `total_cashflow_outflow` over the trailing 30 days excluding confirmed recurring bill payments (when `rolling_daily_burn > 0`, compute **`runway_days = MAX(0, safe_right_now) ~/ rolling_daily_burn`**).
  - **Display:** Hero card shows **`safe_right_now`** (`"Safe right now after bills & goals"`) plus **`"~N days runway"`** at your current daily pace.
- **Category Caps:** Optional `category_budgets` per category, triggering local threshold notifications at `80%` (default) and `100%`.
- **50/30/20 Rollup:** Aggregates `categorized_spend` + `fees` by category `budget_bucket` (`NEEDS`, `WANTS`, `SAVINGS_DEBT`), **plus** linked self-transfers into `SAVINGS` / `INVESTMENT` accounts (or `is_liability = true` loan payoff) in `SAVINGS_DEBT`, vs `income_or_ceiling` (or current period inflow in `LIQUID_RUNWAY` mode), comparing actual % against target % (50/30/20 default, customizable).

### 7.5 Unified Balances, Net Worth, Recurring Bills & Savings Goals
- **Synced Account Balances:** Taken from `balance_after_pesewas` on the most recent transaction stating one (noting MoMo's known occasional seconds-level out-of-order ledger timestamp quirk from Quail), plus any subsequent `ADJUSTMENT` rows, shown with an `"as of"` timestamp.
- **Net Worth:** `SUM(accounts.balance_pesewas where include_in_net_worth AND NOT is_liability) - SUM(accounts.balance_pesewas where include_in_net_worth AND is_liability)`. Manual Net Worth rows let users track T-Bills, Achieve, mutual funds, or loans.
- **Recurring Bills Detection:** Local periodic detector flags ≥2 settled `OUT` transactions sharing normalized counterparty/reference with consistent cadence (`WEEKLY` ±1 day, `MONTHLY` ±3 days) and amount (`±15%`) as `SUGGESTED` bills; user confirms with 1 tap to reserve in Safe-to-Spend and enable local due-date reminders (`reminder_days_before`).
- **Virtual Savings Goals:** Track earmarked progress (`current_pesewas / target_pesewas`) purely in Wally's ledger — non-custodial, zero real money movement. Users can either adjust `current_pesewas` manually or link outbound savings transactions / `SAVINGS`/`INVESTMENT` transfers via `transactions.savings_goal_id` to auto-increment `current_pesewas` and offset the goal's Safe-to-Spend reservation.

---

## 8. Local-First Sync Protocol (PowerSync + Drift + Supabase)

- **PowerSync + Drift Wiring:** Drift connects to PowerSync via `SqliteAsyncDriftConnection`, declaring explicit **`transformTableUpdates`** mappings so Drift `.watch()` reactive streams fire immediately whenever PowerSync syncs updates into underlying SQLite tables.
- **Downstream Replication (Postgres WAL → SQLite):** PowerSync Sync Rules isolate each user cleanly (`WHERE user_id = token_parameters.user_id` bucket parameters derived from Supabase Auth JWT). New cloud-ingested transactions (e.g., from `ingest-email`) stream down automatically, triggering a post-pull client reconciliation hook for `category_rules`, self-transfer auto-linking, and local notifications.
- **Upstream Uploads (`PowerSyncBackendConnector.uploadData`):**
  - Client mutations write instantaneously to local SQLite; PowerSync queues changes in `ps_crud` and flushes them in batches while respecting FK dependency order (`accounts` / `categories` / `recurring_bills` / `savings_goals` before `transactions`).
  - **Conflict & RLS Safety:** Transaction mutations invoke an idempotent Postgres RPC (`sync_upsert_transaction`) enforcing `ON CONFLICT (user_id, dedup_key)` and `user_edited` precedence (`user_edited = true` preserves `category_id`, `note`, `draw_from_cash_pool`, `transfer_pair_id`, `recurring_bill_id`, `savings_goal_id` over `user_edited = false`; latest `edited_at` wins if both edited) and returning explicit row confirmation (eliminating Supabase RLS silent-`200 OK` phantom-row bugs).
  - **`accounts.balance_pesewas` Guard:** Account balance updates invoke a monotonic RPC comparing `balance_as_of` timestamps so older alerts or stale emails never overwrite newer balances, with manual adjustments layered on top.
  - Other synced tables use Last-Write-Wins on `updated_at`, honoring `deleted_at` tombstones.
- **Strict Local-Only Boundary:** `raw_messages` and `ota_rule_packs` are declared `Table.localOnly` in the PowerSync schema and never leave the device.

---

## 9. Practical AI Architecture & Cost Guardrails

All cloud AI calls go through authenticated Supabase Edge Functions (`Authorization: Bearer <jwt>`). LLMs **never** compute totals or access raw SMS/notification logs.

1. **Offline-First Text Quick-Log (No Voice in V1):**
   - **Step 1 (On-Device, <5ms, \$0):** A local deterministic **Ghana NLP parser** extracts amount, direction, cash-pool flag, and category using a curated Ghana lexicon (*waakye, trotro, Bolt, Uber, ECG, bundle, airtime, MoMo, cash*) plus the user's `category_rules` — working 100% offline for ~80–90% of typical entries (`"35 cedis waakye cash"`).
   - **Step 2 (Cloud Fallback, `ai-quick-log` text-only):** Invoked **only** when the local parser cannot confidently parse multi-clause or ambiguous phrasing. Returns a structured JSON draft rendered in a **1-tap Confirmation Sheet** before saving. *(Voice quick-logging is deferred to the post-V1 backlog.)*
2. **Unknown-Merchant Categorization Fallback (`ai-categorize`):**
   - Opt-in only; triggered exclusively when `category_rules` miss.
   - Sends **only** sanitized `counterparty_name` (business/merchant string), `direction`, coarse `amount_bucket` (e.g., `<20 GHS`, `20-100 GHS`, `100-500 GHS`, `>500 GHS`), and user's category slugs. Never sends raw alert text, phone numbers, balances, or references.
3. **Deterministic Insight Cards + Optional LLM Digests (`ai-weekly-digest`):**
   - On-device SQL computes instant, zero-cost **Insight Cards** (fee totals, pace variance, top category movers, balance-gap alerts).
   - Optional weekly/monthly LLM digest sends ONLY deterministic `metrics_json` (`total_outflow_pesewas`, `previous_period_outflow_pesewas`, `delta_pct`, `top_3_categories`, `fees_pesewas`, `cash_pool_remaining_pesewas`, `bills_upcoming`, `over_cap_categories`) and generates 3–4 concise GH₵ takeaways persisted in `insight_digests`.
4. **Rate Limits & Pro-Ready Flags (`user_profiles.plan_tier`):**
   - `free_beta` monthly caps enforced atomically in Edge Functions (defaults: 60 AI quick-log fallbacks, 100 categorizations, 5 digests per month, resetting on `quota_reset_at`). `pro` tier flags ready for post-V1 monetization.

---

## 10. Visual System & Information Architecture (Sleek Modern Fintech)

- **Design Language:** Inspired by **Copilot Money** and **Monarch Money** — crisp high-contrast Light & Dark themes, refined slate/ink surfaces, emerald positive (`income` / under-pace), coral-red over-budget, and amber fee/review accents. Every monetary figure uses `FontFeature.tabularFigures()`.
- **5 Primary Destinations:**
  1. **Today (Home):** Safe-to-Spend (`FIXED_CYCLE` or `LIQUID_RUNWAY`) hero card + pace/runway sparkline, `To Sort` / `Needs Review` / `Capture Health` (balance-gap) pill badges (only when active), upcoming bills strip, 50/30/20 mini-bar, monthly fees callout, recent transactions.
  2. **Activity:** Grouped-by-day unified ledger, search, multi-facet filters (account, provider, category, type), segmented sub-views for **All**, **To Sort** (P2P sends), and **Review / Unparsed** (generic fallback + truncated alerts + redacted reporter), plus transaction detail/edit bottom sheet (with self-transfer link/unlink & *"Apply to all"* rule prompt).
  3. **Quick-Log (`+` Center Action):** Instant modal supporting offline-first text natural-language quick-log (with cloud text fallback) and clean manual form, surfacing the **`Draw from Cash Withdrawn pool`** toggle automatically when `cash_pool_remaining > 0`.
  4. **Plan:** Mode switch (`Fixed Budget Cycle` / `Liquid Runway`), NerdWallet-style 50/30/20 actual-vs-target breakdown, per-category budget caps with progress bars, recurring bills list/calendar (confirmed + auto-detected suggestions), virtual savings goals, and deterministic Insight Cards + weekly/monthly AI digest cards.
  5. **Accounts (Net Worth):** Net Worth hero + trend sparkline, grouped **Mobile Money** & **Ghanaian Banks** cards (balance + `"as of"` timestamp), manual assets/liabilities, **Capture & Sync Health** panel (Android Notification Access + OEM battery survival check, iOS Shortcuts setup guide, optional Email Alias Power Setup, PDF/CSV statement import, balance-gap alerts), and **Settings** (Google/Apple/Email account, biometric app lock, balance privacy blur, CSV/JSON export, Delete All Data & Account).

---

## 11. Security, Privacy & Store Compliance

- **Data Minimization:** Raw SMS/notification text stays strictly on-device; bank alert emails are parsed in-memory and discarded immediately.
- **No Credentials / No OTPs:** Never request, read, store, or log MoMo PINs, bank passwords, or OTP codes.
- **Database & Transport Security:** Supabase RLS enforced on every table; TLS everywhere; OS Keychain/Keystore session storage; release builds strip all transaction/payload debug logs.
- **App Lock & Privacy:** Optional biometric/PIN lock (`local_auth`) and 1-tap balance privacy blur on Today/Accounts.
- **User Control & Compliance (Ghana Act 843, Google Play, Apple App Store):**
  - Full CSV and JSON ledger export via OS Share Sheet.
  - Full local + cloud deletion (`delete-account` Edge Function wipes Postgres rows and deletes `auth.users` record).
  - Prominent in-app disclosure for Android `NotificationListenerService` explaining local-only parsing.
  - Sign in with Apple offered alongside Google & Email on iOS (App Store Guideline 4.8).

---

## 12. High-Level Delivery Phases & Verification Strategy

*(Detailed file-by-file task plans will be produced in `writing-plans` after this design doc is approved.)*

- **Phase 0 — Toolchain, Local Supabase/PowerSync Docker & Monorepo Bootstrap:** Install/verify Flutter, Dart, Supabase CLI, and Docker; scaffold `apps/mobile`, `packages/wally_parser`, `supabase/`, and local `powersync` Docker Compose; set up CI (`dart test`, `flutter test`, `flutter analyze`).
- **Phase 1 — Pure-Dart Parser & Golden Fixtures (`packages/wally_parser`):** Port Quail's verified MTN MoMo fixtures + `Money` + `AlertRedactor`, implement `ParserRegistry`, Tier-C generic fallback, OTA rule-pack schema, and offline Ghana NLP quick-log parser.
- **Phase 2 — Drift + PowerSync Schema, Ledger Math & Supabase RPCs:** Implement Drift tables + `SqliteAsyncDriftConnection` (`transformTableUpdates`), `Table.localOnly` isolation, `IngestionPipeline`, 3-tier dedup, self-transfer auto-linker, Balance-Gap Detector, `FIXED_CYCLE` & `LIQUID_RUNWAY` Safe-to-Spend math, PowerSync sync rules, and Supabase migrations + RLS + `sync_upsert_transaction` / monotonic balance RPCs.
- **Phase 3 — Auth, Native Capture Channels & Statement/Email Ingestion:** Google/Apple/Email auth, Android `NotificationListenerService` (truncation guard + OEM battery guides) + `SortActionReceiver`, iOS `AppIntents` (atomic JSON dropbox) + Share Extension, MyMTN + universal CSV wizard importers, optional `ingest-email` Edge Function, and debug Paste-Alert test harness.
- **Phase 4 — Sleek Modern Fintech UI (Today, Activity, Quick-Log, Plan, Accounts):** Build all 5 destinations, Light/Dark themes, P2P sorting loop, recurring bill detector, and virtual savings goals.
- **Phase 5 — Practical AI & Insights:** Wire text-only `ai-quick-log` fallback, `ai-categorize`, deterministic Insight Cards, and optional `ai-weekly-digest` Edge Function with rate limits.
- **Phase 6 — Hardening, Compliance & Beta Release:** RLS verification suite, biometric lock, export/delete-account verification, Google Play `NotificationListenerService` & Apple App Review prep, and real-device Ghana dogfooding across MTN/Telecel/AT/banks (including Tecno/Infinix/Xiaomi battery tests).

### Verification Criteria
- `packages/wally_parser`: 100% pass rate on all ported MTN MoMo + added Telecel/AT/bank golden fixtures, offline Ghana NLP quick-log tests, and redaction tests.
- Ledger math property tests: prove `total_cashflow_outflow` invariance across cross-month cash withdrawals + cash-pool draw-downs, `CASH_IN` exclusion, `SAVINGS_DEBT` linked transfers, and `LIQUID_RUNWAY` calculations.
- Sync & PowerSync tests: verify `transformTableUpdates` triggers Drift `.watch()` streams, `sync_upsert_transaction` enforces `dedup_key` idempotency + `user_edited` protection + explicit row confirmation (no RLS silent-200), and monotonic `balance_as_of` ordering holds.
- Native capture tests: Balance-Gap Detector unit tests, truncation detection tests, and iOS atomic JSON dropbox drain tests (zero direct SQLite locking from extensions).
- Security tests: automated Supabase RLS cross-user isolation tests (`user_b` cannot read/write `user_a` rows) + verify `Table.localOnly` (`raw_messages`) never replicates to Supabase.

---

## 13. What's Left to the Builder

The following implementation details are intentionally left to the builder's judgment during planning/implementation:
- Specific Flutter package choices for charts (`fl_chart` vs custom `CustomPainter`).
- Specific LLM provider/model wired behind `ai-quick-log`, `ai-categorize`, and `ai-weekly-digest` Edge Functions (e.g., Gemini Flash vs OpenAI).
- Specific inbound email webhook provider forwarding into `ingest-email` (e.g., Cloudflare Email Workers, Postmark Inbound, or Resend Inbound).
- Exact Light/Dark hex palette tokens calibrated within the Copilot/Monarch Sleek Modern Fintech direction.
- Internal Riverpod provider structure and Drift DAO decomposition.
