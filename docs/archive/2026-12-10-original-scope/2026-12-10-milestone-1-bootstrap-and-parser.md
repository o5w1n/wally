# Wally Milestone 1 (Phase 0 + Phase 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bootstrap the Wally monorepo, local Supabase CLI + PowerSync Docker Compose stack, and a 100%-tested pure-Dart `packages/wally_parser` package covering exact pesewa math, verified MTN MoMo parsing, OTA rule packs, Tier-C generic fallback, on-device alert redaction, offline Ghana NLP quick-logging, and MyMTN/universal CSV statement imports.

**Architecture:** Wally is split into 6 independently shippable milestones: **M1 Bootstrap & Pure-Dart Parser** (this plan), M2 Drift + PowerSync + Ledger Math, M3 Auth + Native Capture + Imports, M4 Sleek Modern Fintech UI, M5 Practical AI & Insights, and M6 Hardening & Beta Release. Keeping `packages/wally_parser` pure Dart (zero Flutter/UI/native imports) lets every financial parser, redactor, and NLP rule run via `dart test` in seconds and guarantees identical behavior across Android, iOS, and statement importers.

**Tech Stack:** Dart (stable SDK via Flutter toolchain), `crypto` (SHA-256), `csv` (RFC-4180 CSV parsing), `test` (unit + golden-fixture runner), Git, Supabase CLI, Docker Compose (local PowerSync + Postgres dev stack).

**Spec:**
- Design Spec: [2026-12-10-wally-design.md](file:///c:/Users/O%20M%20E%20N/Desktop/projects/wally/docs/superpowers/specs/2026-12-10-wally-design.md)
- Models & Contracts: [2026-12-10-wally-models-and-contracts.md](file:///c:/Users/O%20M%20E%20N/Desktop/projects/wally/docs/superpowers/specs/2026-12-10-wally-models-and-contracts.md)
- UI/HCI Contract: [hci-contract.md](file:///c:/Users/O%20M%20E%20N/Desktop/projects/wally/docs/hci-contract.md)

## Global Constraints

- `packages/wally_parser` MUST have zero `flutter`, `dart:ui`, or platform-channel imports (`NFR-OP-02`).
- Money MUST be stored and computed strictly as signed/unsigned 64-bit integer **pesewas** (`int`), parsed via exact decimal arithmetic — never `double` (`NFR-SC-06`).
- Timestamps MUST be stored as **UTC epoch milliseconds** (`int`) and parsed/rendered using **`Africa/Accra`** (UTC+0, no DST) (`NFR-CP-01`).
- No invented regexes: exact provider templates exist ONLY where verified redacted fixtures exist; unknown formats use OTA rule packs or Tier-C generic fallback (`needsReview: true`).
- `OtpPromoGuard` MUST reject OTP, PIN, verification-code, and failed/declined messages prior to storage (`NFR-SC-02`).
- Development targets local Supabase CLI + PowerSync Docker Compose (`$0`, `NFR-OP-03`), keeping `raw_messages` and `ota_rule_packs` strictly `Table.localOnly` (`NFR-OP-04`).
- Windows 11 PowerShell primary shell: always quote paths containing spaces (`"C:\Users\O M E N\..."`).

## Review Focus

1. **Sub-pesewa, negative, and malformed money strings** (`"10.555"`, `"-5.00"`, `"1,250.50"`, `"100"`, `""`, `"abc"`): `Money.parsePesewas` must throw `FormatException` on sub-pesewa/negative/garbage inputs rather than silently rounding via `double` (tested in **Task 2**).
2. **MTN MoMo punctuation quirks & truncated/grouped Android notifications**: MTN's `Payment received` has a space before the period (`GHS 100.00 .`), `CASH_OUT` omits the period before `Available Balance:`, and Tecno/Infinix/Samsung group or truncate notifications (`"Payment made for GHS 50.00..."`, `"2 new messages"`). Exact parsers must never half-parse truncated alerts, and Tier-C must flag truncation via `isTruncated` (`needsReview: true`) (tested in **Tasks 4 & 7**).
3. **OTP / PIN / failed attempts containing `GHS` amounts** (e.g., `"Your OTP to approve GHS 500.00 is 491202"` or `"Your payment of GHS 50.00 failed due to insufficient balance"`): `OtpPromoGuard` must classify these as `ParseResult.notATransaction` before `raw_messages` storage (tested in **Task 3**).
4. **`AlertRedactor` masking edge cases**: 10-digit `024...`, 12-digit `23324...`, all-zero `233000000000` (masks to `'1'`s so redacted text differs from all-zero input), preserved comma/decimal amounts, and exact `hiddenRanges` character offsets for UI highlight spans (tested in **Task 5**).
5. **Offline Ghana NLP multi-clause & currency edge cases**: `"35 waakye cash"`, `"12.50 trotro"`, `"200 ECG prepaid"`, `"50 cedis momo to Ama"` must parse locally with `confidence >= 0.75`; multi-clause/ambiguous `"paid 240 dinner and 20 parking split with Kojo"` or zero-amount `"paid for food"` MUST return `confidence < 0.75` to hand off safely to cloud fallback or manual entry (tested in **Task 8**).

---

### Task 1: Toolchain Check, Git Init, Monorepo Skeleton, `CLAUDE.md` & Local Docker Dev Stack

**Files:**
- Create: `CLAUDE.md`
- Create: `.gitignore`
- Create: `packages/wally_parser/pubspec.yaml`
- Create: `packages/wally_parser/analysis_options.yaml`
- Create: `packages/wally_parser/lib/wally_parser.dart`
- Create: `supabase/config.toml`
- Create: `docker/powersync/docker-compose.yml`
- Create: `docker/powersync/powersync.yaml`
- Create: `docker/powersync/sync-rules.yaml`
- Test: `packages/wally_parser/test/smoke_test.dart`

**Interfaces:**
- Consumes: Windows PowerShell environment (`git`, `dart`, `flutter`, `supabase`, `docker`).
- Produces: Initialized git repository, pure-Dart package `wally_parser` (`^3.5.0` Dart SDK floor), `CLAUDE.md` pointing to specs + `docs/hci-contract.md`, and local Supabase + PowerSync Docker Compose config.

- [ ] **Step 1: Verify local toolchain (`dart`, `flutter`, `supabase`, `docker`)**

Run in PowerShell:
```powershell
foreach ($t in @('git','dart','flutter','supabase','docker')) { Get-Command $t -ErrorAction SilentlyContinue | Select-Object Name,Source }
```
If `dart`/`flutter`/`supabase`/`docker` are missing from `PATH`, install Flutter SDK (includes Dart), Supabase CLI, and Docker Desktop before running `dart test` in Step 4.

- [ ] **Step 2: Initialize Git and create monorepo scaffold**

Initialize git in `c:\Users\O M E N\Desktop\projects\wally` (`git init -b main`), create `.gitignore` (ignoring `.dart_tool/`, `build/`, `.env`, `supabase/.temp/`, `*.g.dart` exclusion notes if desired, local DBs, IDE files), and create `CLAUDE.md` pointing agents to `docs/superpowers/specs/2026-12-10-wally-design.md`, `docs/superpowers/specs/2026-12-10-wally-models-and-contracts.md`, and `docs/hci-contract.md` (strictly referencing `GOV-1` Four E's and integer pesewas / `Africa/Accra` invariants).

- [ ] **Step 3: Write `packages/wally_parser/pubspec.yaml`, `analysis_options.yaml`, and smoke test**

Include runtime dependencies `crypto: ^3.0.3` and `csv: ^6.0.0`, dev dependencies `lints: ^5.0.0` and `test: ^1.25.0`. Write `packages/wally_parser/test/smoke_test.dart` importing `package:wally_parser/wally_parser.dart` and asserting `wallyParserPackageReady == true`.

- [ ] **Step 4: Run `dart pub get` & `dart test` to verify failing smoke test, then export `wallyParserPackageReady`**

Run: `dart pub get; dart test test/smoke_test.dart` inside `packages/wally_parser`.
Expected: FAIL first (symbol undefined), then create `lib/wally_parser.dart` exporting `const bool wallyParserPackageReady = true;` and re-run → PASS.

- [ ] **Step 5: Add `supabase/config.toml` and `docker/powersync/` config**

Write minimal `supabase/config.toml` (project_id `wally`, WAL `logical` enabled) and `docker/powersync/docker-compose.yml` + `powersync.yaml` (Postgres bucket storage `storage.type: postgres`, pointing at local Supabase Postgres host/port via `.env.example`, no MongoDB dependency) + `sync-rules.yaml` with `bucket_definitions` filtering `user_id = token_parameters.user_id` across the 10 synced tables from Spec Section 5.2 (excluding `raw_messages` and `ota_rule_packs`).

- [ ] **Step 6: Verify `dart analyze` and commit**

Run: `dart analyze; dart test` in `packages/wally_parser` (Expected: 0 issues, 1/1 passing).
```powershell
git add CLAUDE.md .gitignore packages/wally_parser supabase/config.toml docker/powersync
git commit -m "chore: bootstrap wally monorepo, wally_parser package, and local PowerSync config"
```

---

### Task 2: Exact Integer `Money` Parser & Formatter

**Files:**
- Create: `packages/wally_parser/lib/src/money.dart`
- Modify: `packages/wally_parser/lib/wally_parser.dart`
- Test: `packages/wally_parser/test/money_test.dart`

**Interfaces:**
- Consumes: none.
- Produces:
  - `Money.parsePesewas(String raw) -> int`
  - `Money.tryParsePesewas(String raw) -> int?`
  - `Money.formatGhs(int pesewas, {bool showSign = false, bool trimZeroDecimals = false}) -> String`

- [ ] **Step 1: Write the failing test (`test/money_test.dart`)**

Test:
- `"1,250.50"` -> `125050`, `"0.05"` -> `5`, `"100"` -> `10000`, `"GHS 45.20"` / `"GH₵ 1,000.00"` / `"GHC45.2"` -> `4520`, `100000`, `4520`.
- Review Focus #1: `"10.555"`, `"-5.00"`, `""`, `"abc"`, `"12.3.4"` throw `FormatException` on `Money.parsePesewas` and return `null` on `Money.tryParsePesewas`.
- `Money.formatGhs(125050)` -> `"GH₵1,250.50"`, `Money.formatGhs(10000, trimZeroDecimals: true)` -> `"GH₵100"`, `Money.formatGhs(-4500, showSign: true)` -> `"-GH₵45.00"`.

- [ ] **Step 2: Run test to verify it fails**

Run: `dart test test/money_test.dart`
Expected: FAIL (`Money` not found).

- [ ] **Step 3: Implement `Money` in `packages/wally_parser/lib/src/money.dart` and export in `wally_parser.dart`**

Strip optional `GHS`/`GH₵`/`GHC` prefix and commas; validate `^\d+(?:\.\d{1,2})?$` via string splitting (pad fractional part to 2 digits, compute `whole * 100 + frac`, never touch `double`). Format with thousand-separating commas and `GH₵`.

- [ ] **Step 4: Run test & analyzer to verify pass**

Run: `dart analyze; dart test test/money_test.dart`
Expected: PASS (all assertions green).

- [ ] **Step 5: Commit**

```powershell
git add packages/wally_parser/lib/src/money.dart packages/wally_parser/lib/wally_parser.dart packages/wally_parser/test/money_test.dart
git commit -m "feat(parser): add exact integer pesewas Money parser and GH₵ formatter"
```

---

### Task 3: Parser Contracts, `OtpPromoGuard` & `ParserRegistry`

**Files:**
- Create: `packages/wally_parser/lib/src/models.dart`
- Create: `packages/wally_parser/lib/src/otp_promo_guard.dart`
- Create: `packages/wally_parser/lib/src/parser_registry.dart`
- Modify: `packages/wally_parser/lib/wally_parser.dart`
- Test: `packages/wally_parser/test/otp_promo_guard_test.dart`
- Test: `packages/wally_parser/test/parser_registry_test.dart`

**Interfaces:**
- Consumes: `Money` (Task 2).
- Produces:
  - Enums: `Provider` (`mtnMomo`, `telecelCash`, `atMoney`, `gcb`, `ecobank`, `stanbic`, `fidelity`, `absa`, `calbank`, `access`, `gtbank`, `uba`, `zenith`, `unknown`), `TransactionType` (`transferOut`, `transferIn`, `merchantPayment`, `airtimeData`, `billPayment`, `cashOut`, `cashIn`, `bankTransferOut`, `bankTransferIn`, `cardPayment`, `interest`, `fee`, `adjustment`), `Direction` (`inflow`, `outflow`).
  - `ParsedTransaction` immutable class (`provider`, `type`, `direction`, `amountPesewas`, `feePesewas`, `taxPesewas`, `balanceAfterPesewas`, `counterpartyName`, `counterpartyId`, `reference`, `providerTxnId`, `occurredAtUtcMs`, `needsReview`, `isTruncated`).
  - Sealed `ParseResult`: `Parsed(ParsedTransaction txn)`, `NotATransaction(String reason)`, `Unrecognised()`.
  - Abstract `MessageParser` (`Provider get provider`, `int get version`, `bool accepts(String sender)`, `ParseResult parse(String sender, String body, int receivedAtUtcMs)`).
  - `OtpPromoGuard.check(String body) -> String?` (returns rejection reason or `null`).
  - `ParserRegistry({required List<MessageParser> exactParsers, MessageParser? fallbackParser})` with `ParseOutcome parseMessage({required String sender, required String body, required int receivedAtUtcMs})`.

- [ ] **Step 1: Write failing tests (`test/otp_promo_guard_test.dart` and `test/parser_registry_test.dart`)**

Test:
- Review Focus #3: `"Your OTP to approve GHS 500.00 is 491202"`, `"Verification code: 839201"`, `"Do not share your MoMo PIN"`, `"Your payment of GHS 50.00 failed due to insufficient balance"`, `"Transaction declined"`, and promo `"Enjoy 50% bonus airtime today"` return `ParseResult.notATransaction(...)` in `ParserRegistry` before any parser runs.
- `ParserRegistry` prioritizes matching `exactParsers` in order and falls back to `fallbackParser` only if exact parsers return `Unrecognised` (never if an exact parser returned `NotATransaction`).

- [ ] **Step 2: Run tests to verify failure**

Run: `dart test test/otp_promo_guard_test.dart test/parser_registry_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `models.dart`, `otp_promo_guard.dart`, and `parser_registry.dart`**

Implement immutable types, `OtpPromoGuard` regexes (word-boundary `OTP`, `PIN`, `verification code`, `one-time password`, `failed`, `declined`, `unsuccessful`, `insufficient balance`, `bonus`, `promo`), and `ParserRegistry` returning `ParseOutcome(ParseResult result, Provider resolvedProvider, int parserVersion)`.

- [ ] **Step 4: Run tests & analyzer to verify pass**

Run: `dart analyze; dart test test/otp_promo_guard_test.dart test/parser_registry_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add packages/wally_parser/lib packages/wally_parser/test
git commit -m "feat(parser): add core parser models, OtpPromoGuard, and ParserRegistry"
```

---

### Task 4: Port Quail's Verified MTN MoMo Golden Fixtures & `MtnMomoParser`

**Files:**
- Create: `packages/wally_parser/lib/src/mtn_momo_parser.dart`
- Create: `packages/wally_parser/test/fixtures/momo/...` (ported redacted `.txt` + `.json` fixtures from `C:\Users\O M E N\Desktop\projects\Quail\parser\src\test\resources\momo\`)
- Modify: `packages/wally_parser/lib/wally_parser.dart`
- Test: `packages/wally_parser/test/mtn_momo_parser_test.dart`

**Interfaces:**
- Consumes: `Money`, `models.dart` (`MessageParser`, `ParsedTransaction`, `ParseResult`).
- Produces: `MtnMomoParser implements MessageParser` (`provider: Provider.mtnMomo`, `version: 1`, `accepts("MobileMoney")` case-insensitive).

- [ ] **Step 1: Port Quail's verified redacted MTN MoMo fixtures into `test/fixtures/momo/`**

Inspect `C:\Users\O M E N\Desktop\projects\Quail\parser\src\test\resources\momo\` and copy/mirror all redacted `.txt` + `.json` fixture pairs into `packages/wally_parser/test/fixtures/momo/<type>/`. Verify zero unredacted numbers/names enter the repo.

- [ ] **Step 2: Write parameterized golden-fixture test + Review Focus #2 quirk tests (`test/mtn_momo_parser_test.dart`)**

Test:
- Every `.txt`/`.json` fixture under `test/fixtures/momo/` parses and matches expected `type`, `direction`, `amountPesewas`, `feePesewas`, `taxPesewas`, `balanceAfterPesewas`, `counterpartyName`, `reference`, `providerTxnId`, and `occurredAtUtcMs`.
- Review Focus #2: space-before-period in `Payment received` (`Current Balance: GHS 100.00 .`), no period before `Available Balance:` in `Cash Out`, `BILL_PAYMENT` `"completed at yyyy-MM-dd HH:mm:ss"` converted as `Africa/Accra` UTC+0, `Reference: -.` mapped to `null`, `@mmibkpush` -> `bankTransferOut`, `MTN AIRTIME`/`MTN BUNDLE` -> `airtimeData`, `Interest Payments` -> `interest`, `from ... Bank` -> `bankTransferIn`, and truncated `"Payment made for GHS 50.00 to..."` -> `Unrecognised` (not half-parsed!).

- [ ] **Step 3: Run test to verify it fails**

Run: `dart test test/mtn_momo_parser_test.dart`
Expected: FAIL.

- [ ] **Step 4: Implement `MtnMomoParser` in `packages/wally_parser/lib/src/mtn_momo_parser.dart`**

Port the exact 4 whole-message regexes from Quail's `MtnMomoParser.kt` (`RECEIVED`, `BILL_PAYMENT`, `PAYMENT_MADE`, `CASH_OUT`), normalizing whitespace `\s+` -> `" "` before matching. Parse `completed at` strictly as `DateTime.utc(y, m, d, h, min, s)` because `Africa/Accra` is fixed UTC+0 year-round.

- [ ] **Step 5: Run golden suite & analyzer to verify pass**

Run: `dart analyze; dart test test/mtn_momo_parser_test.dart`
Expected: PASS (100% of golden fixtures + quirk tests).

- [ ] **Step 6: Commit**

```powershell
git add packages/wally_parser/lib packages/wally_parser/test
git commit -m "feat(parser): port Quail verified MTN MoMo fixtures and MtnMomoParser"
```

---

### Task 5: On-Device `AlertRedactor` & 35-Word MTN Vocabulary

**Files:**
- Create: `packages/wally_parser/lib/src/momo_vocabulary.dart`
- Create: `packages/wally_parser/lib/src/alert_redactor.dart`
- Modify: `packages/wally_parser/lib/wally_parser.dart`
- Test: `packages/wally_parser/test/alert_redactor_test.dart`

**Interfaces:**
- Consumes: none.
- Produces:
  - `kMtnMomoVocabulary` (`Set<String>` — exact 35-word set from Quail `momo-vocabulary.txt`, extensible with optional extra vocabulary).
  - `RedactedRange(int start, int end)`
  - `RedactedAlert(String text, List<RedactedRange> hiddenRanges)`
  - `AlertRedactor({Set<String>? vocabulary})` with `RedactedAlert redactWithRanges(String body)` and `String redact(String body)`.

- [ ] **Step 1: Write failing tests (`test/alert_redactor_test.dart`)**

Test Review Focus #4:
- Preserves decimal/comma amounts (`GHS 1,250.50`, `10.00`), dates/times, punctuation, and the 35 vocabulary words (`payment`, `received`, `balance`, `fee`, `tax`, etc.).
- Replaces unknown names (`KWAME MENSAH` -> `xxxxx xxxxxx`, Unicode `Kofi Adjei-Mensah` -> `xxxx xxxxx-xxxxxx`) with equal-length `x`s and records exact `[start, end)` `hiddenRanges`.
- Masks 6+ digit numbers: `0241234567` -> `0000000000`, `233241234567` -> `233000000000`, and all-zero `233000000000` -> `233111111111` (so mask always differs from all-zero input); leaves `< 6` digit numbers like `2026` unmasked.

- [ ] **Step 2: Run test to verify failure**

Run: `dart test test/alert_redactor_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `momo_vocabulary.dart` and `alert_redactor.dart`**

Port Quail's `SmsRedactor.kt` logic verbatim using Dart `RegExp` Unicode property `\p{L}+` (`unicode: true`) and exact offset tracking for `hiddenRanges`.

- [ ] **Step 4: Run tests & analyzer to verify pass**

Run: `dart analyze; dart test test/alert_redactor_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add packages/wally_parser/lib packages/wally_parser/test
git commit -m "feat(parser): add on-device AlertRedactor with hiddenRanges and 35-word vocabulary"
```

---

### Task 6: Declarative OTA JSON Rule-Pack Engine

**Files:**
- Create: `packages/wally_parser/lib/src/rule_pack_parser.dart`
- Modify: `packages/wally_parser/lib/wally_parser.dart`
- Test: `packages/wally_parser/test/rule_pack_parser_test.dart`

**Interfaces:**
- Consumes: `Money`, `models.dart`, `package:crypto/crypto.dart`.
- Produces:
  - `RulePackManifest` (`int version`, `Provider provider`, `String sha256Hex`, `List<String> senderPatterns`, `List<RulePackTemplate> templates`).
  - `RulePackLoader.verifyAndParse({required String rawJson, required String expectedSha256Hex}) -> RulePackManifest` (throws `FormatException` on checksum mismatch or invalid regex/schema).
  - `RulePackParser(RulePackManifest manifest) implements MessageParser`.

- [ ] **Step 1: Write failing tests (`test/rule_pack_parser_test.dart`)**

Test:
- Valid SHA-256 + valid JSON rule pack extracts named capture groups (`amt`, `fee`, `tax`, `bal`, `name`, `ref`, `id`, `at`) into a `ParsedTransaction` (`needsReview: false`).
- Tampered JSON (SHA-256 mismatch) throws `FormatException` and refuses to load.
- Invalid/missing required fields (`amount` or `direction`) reject the pack during validation.

- [ ] **Step 2: Run test to verify failure**

Run: `dart test test/rule_pack_parser_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `RulePackLoader` and `RulePackParser` in `rule_pack_parser.dart`**

Verify SHA-256 over canonical UTF-8 bytes before decoding JSON; validate every template compiles as `RegExp` and binds to valid `TransactionType` and `Direction`.

- [ ] **Step 4: Run tests & analyzer to verify pass**

Run: `dart analyze; dart test test/rule_pack_parser_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add packages/wally_parser/lib packages/wally_parser/test
git commit -m "feat(parser): add SHA-256 verified OTA JSON rule-pack engine"
```

---

### Task 7: Tier-C Generic Ghana Debit/Credit Fallback & Truncation Guard

**Files:**
- Create: `packages/wally_parser/lib/src/generic_ghana_alert_parser.dart`
- Modify: `packages/wally_parser/lib/wally_parser.dart`
- Test: `packages/wally_parser/test/generic_ghana_alert_parser_test.dart`

**Interfaces:**
- Consumes: `Money`, `models.dart`, `OtpPromoGuard`.
- Produces:
  - `GenericGhanaAlertParser({Set<String> allowlistedSenders}) implements MessageParser` (`provider: Provider.unknown` or inferred Ghana bank/wallet provider from sender/body, always emitting `needsReview: true`).

- [ ] **Step 1: Write failing tests (`test/generic_ghana_alert_parser_test.dart`)**

Test:
- Unfamiliar GCB / Ecobank / Telecel Cash alert containing `GHS 250.00` + `"debited"` + `"Bal: GHS 1,400.00"` returns `ParseResult.parsed` with `direction: Direction.outflow`, `amountPesewas: 25000`, `balanceAfterPesewas: 140000`, `needsReview: true`, `isTruncated: false`.
- Credit alert (`"credited with GH₵ 800.00"`) returns `direction: Direction.inflow`, `needsReview: true`.
- Review Focus #2: Truncated/grouped notification (`"Payment made for GHS 50.00 to..."` or `"2 new messages"`) from an allowlisted sender returns `isTruncated: true`, `needsReview: true` (when amount exists) or `ParseResult.unrecognised` (for `"2 new messages"` with no amount).
- Non-allowlisted random sender without financial context returns `ParseResult.unrecognised`.

- [ ] **Step 2: Run test to verify failure**

Run: `dart test test/generic_ghana_alert_parser_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `GenericGhanaAlertParser` in `generic_ghana_alert_parser.dart`**

Check sender/body against Ghana financial allowlist (`Telecel`, `ATMoney`, `GCB`, `Ecobank`, `Stanbic`, `Fidelity`, `Absa`, `CalBank`, `Access`, `GTBank`, `UBA`, `Zenith`, `MobileMoney`); detect truncation markers (`...`, `…`, `\d+ new messages`); extract first `GHS/GH₵/GHC` amount + optional `Bal/Balance` amount; infer `inflow` vs `outflow` only when unambiguous debit/credit verbs exist, otherwise `Unrecognised`.

- [ ] **Step 4: Run tests & analyzer to verify pass**

Run: `dart analyze; dart test test/generic_ghana_alert_parser_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add packages/wally_parser/lib packages/wally_parser/test
git commit -m "feat(parser): add Tier-C generic Ghana alert fallback with truncation guard"
```

---

### Task 8: Offline Deterministic Ghana NLP Text Quick-Log Parser

**Files:**
- Create: `packages/wally_parser/lib/src/ghana_nlp_quick_log_parser.dart`
- Modify: `packages/wally_parser/lib/wally_parser.dart`
- Test: `packages/wally_parser/test/ghana_nlp_quick_log_parser_test.dart`

**Interfaces:**
- Consumes: `Money`, `models.dart`.
- Produces:
  - `QuickLogDraft({required int? amountPesewas, required Direction direction, required String? categorySlug, required String note, required bool drawFromCashPool, required double confidence, required bool needsCloudFallback})`
  - `GhanaNlpQuickLogParser` with `QuickLogDraft parse(String input, {bool hasCashPool = false, Map<String, String> customRules = const {}})`.

- [ ] **Step 1: Write failing tests (`test/ghana_nlp_quick_log_parser_test.dart`)**

Test Review Focus #5:
- `"35 waakye cash"` (`hasCashPool: true`) -> `amountPesewas: 3500`, `categorySlug: "food_market"`, `drawFromCashPool: true`, `confidence >= 0.85`, `needsCloudFallback: false`.
- `"12.50 trotro"` -> `amountPesewas: 1250`, `categorySlug: "transport_fuel"`, `confidence >= 0.85`.
- `"bought 200 ECG prepaid"` -> `amountPesewas: 20000`, `categorySlug: "utilities_bills"`.
- `"received 500 freelance"` -> `direction: Direction.inflow`, `amountPesewas: 50000`, `categorySlug: "income"`.
- Multi-clause `"paid 240 dinner and 20 parking split with Kojo"` -> multiple currency amounts detected -> `confidence < 0.75`, `needsCloudFallback: true`.
- Missing amount `"paid for waakye"` -> `amountPesewas: null`, `confidence < 0.5`, `needsCloudFallback: true`.

- [ ] **Step 2: Run test to verify failure**

Run: `dart test test/ghana_nlp_quick_log_parser_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `GhanaNlpQuickLogParser` in `ghana_nlp_quick_log_parser.dart`**

Tokenize input; detect multiple distinct amount tokens (`>= 2` amounts triggers `confidence = 0.4`, `needsCloudFallback = true`); match Ghana lexicon (`waakye`, `gob3`, `jollof`, `fufu`, `banku`, `trotro`, `bolt`, `uber`, `yango`, `fuel`, `ecg`, `gwcl`, `prepaid`, `airtime`, `bundle`, `mtn`, `telecel`, `pharmacy`, `rent`, `cash`, `received`, `salary`, `freelance`) plus `customRules`; set `drawFromCashPool = hasCashPool && mentionsCash`.

- [ ] **Step 4: Run tests & analyzer to verify pass**

Run: `dart analyze; dart test test/ghana_nlp_quick_log_parser_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add packages/wally_parser/lib packages/wally_parser/test
git commit -m "feat(parser): add offline deterministic Ghana NLP text quick-log parser"
```

---

### Task 9: MyMTN Statement Parser & Universal CSV Column-Mapping Engine

**Files:**
- Create: `packages/wally_parser/lib/src/statement_import_parser.dart`
- Modify: `packages/wally_parser/lib/wally_parser.dart`
- Test: `packages/wally_parser/test/statement_import_parser_test.dart`

**Interfaces:**
- Consumes: `Money`, `models.dart`, `package:csv/csv.dart`.
- Produces:
  - `CsvColumnMapping({required int dateCol, required int amountCol, int? debitCol, int? creditCol, int? directionCol, int? feeCol, int? balanceCol, int? counterpartyCol, int? referenceCol, int? txnIdCol, String dateFormat = 'yyyy-MM-dd', bool hasHeaderRow = true})`
  - `StatementParseRow({required ParsedTransaction? transaction, required int rowNumber, required String? error})`
  - `StatementImportParser`:
    - `List<StatementParseRow> parseCsv({required String csvContent, required Provider provider, required CsvColumnMapping mapping})`
    - `List<StatementParseRow> parseMyMtnStatementText(String extractedPdfText)`
    - `CsvColumnMapping get myMtnCsvPreset`

- [ ] **Step 1: Write failing tests (`test/statement_import_parser_test.dart`)**

Test:
- Universal CSV mapper handles single signed/amount+direction columns as well as split Debit/Credit columns (e.g., GCB/Ecobank style CSV), skips blank/header rows, preserves `providerTxnId` for Tier-2/Tier-3 dedup, and flags unparseable rows with `rowNumber` + `error` without crashing the batch.
- MyMTN CSV preset and MyMTN PDF-extracted text lines parse amounts, fees, timestamps (`Africa/Accra`), and balances accurately.

- [ ] **Step 2: Run test to verify failure**

Run: `dart test test/statement_import_parser_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `StatementImportParser` in `statement_import_parser.dart`**

Use `CsvToListConverter(eol: '\n')` (normalizing `\r\n` -> `\n`), parse dates strictly as `Africa/Accra` UTC+0, support split `debitCol`/`creditCol` or `amountCol` + `directionCol`, and parse structured MyMTN statement lines.

- [ ] **Step 4: Run full `packages/wally_parser` test suite & analyzer**

Run: `dart analyze; dart test` inside `packages/wally_parser`.
Expected: 0 analyzer warnings/errors; 100% of all task test suites passing.

- [ ] **Step 5: Commit**

```powershell
git add packages/wally_parser/lib packages/wally_parser/test
git commit -m "feat(parser): add MyMTN statement parser and universal CSV column-mapping engine"
```

---

## Self-Review Check (Completed Inline)
- **Spec Coverage:** Covers Phase 0 (toolchain check, git, monorepo, local Supabase + PowerSync Docker Compose) and all of Phase 1 (`Money`, `OtpPromoGuard`, `ParserRegistry`, ported MTN MoMo fixtures + `MtnMomoParser`, `AlertRedactor`, OTA JSON rule-pack engine, Tier-C generic fallback + truncation guard, offline Ghana NLP quick-log parser, MyMTN + universal CSV statement parser).
- **Type Consistency:** `Provider`, `TransactionType`, `Direction`, `ParsedTransaction`, `ParseResult`, `MessageParser`, `Money.parsePesewas`, `RedactedAlert`, `QuickLogDraft`, and `StatementImportParser` match `2026-12-10-wally-models-and-contracts.md` across all 9 tasks.
- **Review Focus:** All 5 Review Focus failure modes are explicitly pinned to unit tests in Tasks 2, 3, 4, 5, 7, and 8.
