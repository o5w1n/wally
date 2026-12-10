# Wally Milestone 1: Bootstrap and Pure-Dart Parser

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Set up the Wally repo and a fully tested pure-Dart `packages/wally_parser` that reproduces Quail's MTN MoMo parsing exactly. Quail's 103 fixtures are the proof. The package also adds exact pesewa money, an OTP/PIN guard, the on-device redactor and the offline quick-log parser.

**Spec:** [2026-12-10-wally-design.md](../specs/2026-12-10-wally-design.md) (V1: Android-only, MTN MoMo-only, offline).

**Reference implementation:** Quail, `C:\Users\O M E N\Desktop\projects\Quail\parser\`:
- `src/main/kotlin/com/ossy/quail/parser/`: `Money.kt`, `ParseResult.kt` (enums, `ParsedTransaction`, `ParseResult`, `MessageParser`, `ParserRegistry`), `MtnMomoParser.kt`, `SmsRedactor.kt`.
- `src/main/resources/momo-vocabulary.txt`.
- `src/test/kotlin/com/ossy/quail/parser/`: `MoneyTest.kt`, `MtnMomoFixtureTest.kt`, `ParserRegistryTest.kt`, `SmsRedactorTest.kt`.
- `src/test/resources/momo/<type>/NNN.txt` + `NNN.json`: 103 redacted fixtures across `airtime_data`, `bank_transfer_in`, `bank_transfer_out`, `bill_payment`, `cash_out`, `interest`, `transfer_in`, `transfer_out`, `unrecognised`.

**Porting rule:** where Quail has behaviour, port it and its tests. Do not redesign. Where this plan adds something Quail lacks (`OtpPromoGuard`, `QuickLogParser`), it is new code with new tests.

**Tech:** Dart (stable, from the Flutter SDK), `test`, `lints`. Add dependencies with `dart pub add` so current stable versions resolve. Don't hand-pin versions.

## Global Constraints
- `packages/wally_parser` has zero `flutter`, `dart:ui`, `dart:io`-platform-channel or Android imports. `dart:io` is allowed in tests only, to read fixture files.
- Money is `int` pesewas, parsed by string arithmetic. `double` never touches money.
- Time is UTC epoch milliseconds. `Africa/Accra` is UTC+0 with no DST, so `DateTime.utc(...)` is the correct conversion.
- No invented formats: a parser pattern exists only where a real fixture exists.
- Never log message bodies, amounts, names or phone numbers, including in test output beyond assertion failures.
- Windows: quote every path containing spaces.

## Review Focus
1. **Money edge cases.** `"10.555"`, `"-5.00"`, `""`, `"abc"`, `"12.3.4"` throw `FormatException` and never round.
2. **Exact parity with Quail.** Every one of the 103 fixtures produces the same `expected` JSON in Dart as in Kotlin, including `null` vs `0` for fees and tax.
3. **MTN punctuation quirks:**
   - the space before the period in `Payment received` (`GHS 100.00 .`)
   - no period before `Available Balance:` in Cash Out
   - `Reference: -.` maps to `null`
   - `completed at yyyy-MM-dd HH:mm:ss` read as UTC
4. **OTP/PIN/failed messages** that contain `GHS` amounts are rejected before parsing.
5. **Redactor offsets.** `hiddenRanges` are exact `[start, end)` character offsets over the original string. All-zero digit runs are masked to `1`s.
6. **Quick-log uncertainty.** Several amounts or no amount gives `confidence < 0.75`, and the UI falls back to the manual form.

---

### Task 1: Toolchain, Git, Skeleton and Project `CLAUDE.md`

**Files:**
- Create: `CLAUDE.md`, `.gitignore`
- Create: `packages/wally_parser/pubspec.yaml`, `analysis_options.yaml`, `lib/wally_parser.dart`
- Test: `packages/wally_parser/test/smoke_test.dart`

- [ ] **Step 1: Install and verify the toolchain**

Install the Flutter SDK (stable), which includes Dart, and the Android SDK through Android Studio. Then run in PowerShell:
```powershell
flutter doctor
dart --version
```
Expected: `flutter doctor` reports Flutter and the Android toolchain without errors. iOS and web entries can be ignored. Do not install Supabase, PowerSync or anything Docker-based. V1 has no backend.

- [ ] **Step 2: Initialise git and the skeleton**

```powershell
cd "C:\Users\O M E N\Desktop\projects\wally"
git init -b main
mkdir packages
cd packages
dart create --template=package wally_parser
```
Then:
- Remove the generated example code.
- Write `.gitignore` covering `.dart_tool/`, `build/`, `.idea/`, `*.iml`, `local.properties`, `**/android/key.properties`, `*.jks` and `graphify-out/cache/`.
- `apps/mobile` is created in M2, not now.

- [ ] **Step 3: Write the project `CLAUDE.md`**

It must state:
- **Definition of Done for this project overrides the global npm/Next.js one:**
  - `dart analyze` passes with zero issues
  - `dart test` passes in every touched package
  - from M2, `flutter analyze` and `flutter test` in `apps/mobile` pass too
- **Hard rules, carried from Quail:**
  - money is `int` pesewas
  - never invent message formats
  - never log SMS bodies, amounts, names or numbers
  - filter senders inside the ContentResolver query
  - user edits win
  - unredacted SMS never enter the repo
  - no `INTERNET` permission in release builds
- **Read first:** the spec (`docs/superpowers/specs/2026-12-10-wally-design.md`) before any milestone, and `docs/hci-contract.md` as design guidance for UI work.
- **V1 scope is the spec's §2.** Anything under "Not in V1" needs a spec change first.

- [ ] **Step 4: Failing smoke test, then make it pass**

`test/smoke_test.dart` imports `package:wally_parser/wally_parser.dart` and asserts `wallyParserReady == true`.

Run: `dart pub get; dart test test/smoke_test.dart`. Expected: FAIL (undefined symbol).

Add `const bool wallyParserReady = true;` to `lib/wally_parser.dart` and re-run. Expected: PASS.

- [ ] **Step 5: Analyze and commit**

```powershell
dart analyze; dart test
git add CLAUDE.md .gitignore docs packages tasks
git commit -m "chore: bootstrap wally repo and wally_parser package"
```

---

### Task 2: Exact Integer `Money`

**Files:** create `lib/src/money.dart`; test `test/money_test.dart`; export from `lib/wally_parser.dart`.

**Produces:** `Money.parsePesewas(String) -> int`, `Money.tryParsePesewas(String) -> int?`, `Money.formatGhs(int pesewas, {bool showSign = false, bool trimZeroDecimals = false}) -> String`.

- [ ] **Step 1: Port `MoneyTest.kt` cases and add these**
  - Parsing:
    - `"1,250.50"` → `125050`
    - `"0.05"` → `5`
    - `"100"` → `10000`
    - `"GHS 45.20"` → `4520`
    - `"GH₵ 1,000.00"` → `100000`
    - `"GHC45.2"` → `4520`
  - Review Focus 1: `"10.555"`, `"-5.00"`, `""`, `"abc"`, `"12.3.4"` throw `FormatException`, and `tryParsePesewas` returns `null` for each.
  - Formatting:
    - `formatGhs(125050)` → `"GH₵1,250.50"`
    - `formatGhs(10000, trimZeroDecimals: true)` → `"GH₵100"`
    - `formatGhs(-4500, showSign: true)` → `"-GH₵45.00"`
- [ ] **Step 2: Run, expect FAIL.** `dart test test/money_test.dart`
- [ ] **Step 3: Implement**
  - Strip an optional `GHS`/`GH₵`/`GHC` prefix, whitespace and commas.
  - Validate `^\d+(\.\d{1,2})?$`.
  - Split on `.`, pad the fraction to 2 digits, and return `whole * 100 + frac`.
- [ ] **Step 4: Run, expect PASS.** `dart analyze; dart test test/money_test.dart`
- [ ] **Step 5: Commit.** `feat(parser): exact integer pesewas Money`

---

### Task 3: Models, `ParserRegistry` and `OtpPromoGuard`

**Files:**
- Create `lib/src/models.dart`, `lib/src/parser_registry.dart` and `lib/src/otp_promo_guard.dart`.
- Tests: `test/parser_registry_test.dart` and `test/otp_promo_guard_test.dart`.

**Produces:**
- **Port of `ParseResult.kt`:**
  - `enum Provider { mtnMomo }`
  - `enum Direction { inflow, outflow }`
  - `enum TransactionType` with the 8 Quail values and their directions
  - immutable `ParsedTransaction` with Quail's fields, where `feePesewas`, `taxPesewas` and `balanceAfterPesewas` stay nullable as in Quail
  - `sealed class ParseResult` with `Parsed`, `NotATransaction(reason)` and `Unrecognised`
  - `abstract interface class MessageParser`
  - `ParserRegistry.parserFor(sender)`
- **New:** `OtpPromoGuard.check(String body) -> String?`, which returns a rejection reason or `null`.

- [ ] **Step 1: Port `ParserRegistryTest.kt` and write the guard tests**
  - Review Focus 4: each of these returns a reason:
    - `"Your OTP to approve GHS 500.00 is 491202"`
    - `"Verification code: 839201"`
    - `"Do not share your MoMo PIN"`
    - `"Your payment of GHS 50.00 failed due to insufficient balance"`
    - `"Transaction declined"`
    - `"Enjoy 50% bonus airtime today"`
  - Every MTN fixture in `transfer_*`, `cash_out`, `bill_payment`, `airtime_data`, `bank_transfer_*` and `interest` returns `null`, so the guard must not reject a real transaction. Write this test against the fixture loader from Task 4. Until then, mark it skipped with a pointer to Task 4.
- [ ] **Step 2: Run, expect FAIL.**
- [ ] **Step 3: Implement**
  - Guard: case-insensitive word-boundary patterns for `OTP`, `one-time password`, `verification code`, `PIN`, `failed`, `declined`, `unsuccessful`, `insufficient balance`, `bonus` and `promo`.
  - Keep the list in one constant so it is reviewable.
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit.** `feat(parser): parser models, registry and OTP/PIN guard`

---

### Task 4: Quail Fixtures and `MtnMomoParser`

**Files:**
- Copy `test/fixtures/momo/**` from Quail.
- Create `test/support/fixture_loader.dart` and `lib/src/mtn_momo_parser.dart`.
- Test: `test/mtn_momo_parser_test.dart`.

**Produces:** `MtnMomoParser implements MessageParser` (`provider: mtnMomo`, `version: 1`, `accepts` matches `MobileMoney` case-insensitively).

- [ ] **Step 1: Copy the fixtures unchanged**

```powershell
Copy-Item -Recurse "C:\Users\O M E N\Desktop\projects\Quail\parser\src\test\resources\momo" "C:\Users\O M E N\Desktop\projects\wally\packages\wally_parser\test\fixtures\momo"
```
Keep Quail's layout and JSON schema exactly: `sender`, `receivedAt`, and `expected` with `result`, `type` (`TRANSFER_OUT`-style names), `direction` (`IN`/`OUT`) and the amount fields.

Confirm 103 `.txt` files arrived. Spot-check that names and numbers are the redacted placeholders Quail already uses.

- [ ] **Step 2: Write the loader and the parameterised golden test**
  - The loader reads each `NNN.txt` + `NNN.json` pair and maps Quail's enum names to Dart (`TRANSFER_OUT` → `TransactionType.transferOut`, `OUT` → `Direction.outflow`). Fixtures are never rewritten.
  - The test port of `MtnMomoFixtureTest.kt` runs every pair and compares every field (Review Focus 2).
  - Add the Review Focus 3 quirk cases, plus a truncated body (`"Payment made for GHS 50.00 to"`) that must return `Unrecognised`, never a half-parsed transaction.
  - Un-skip the Task 3 guard test that runs over all fixtures.
- [ ] **Step 3: Run, expect FAIL.**
- [ ] **Step 4: Port `MtnMomoParser.kt`**
  - Port the four whole-message regexes (`RECEIVED`, `BILL_PAYMENT`, `PAYMENT_MADE`, `CASH_OUT`) character for character, plus `FROM_BANK`, the whitespace normalisation (`\s+` → `" "`) and the `-` → `null` rule.
  - Dart `RegExp` supports named groups with `(?<name>...)`. Check any Kotlin-only syntax (possessive quantifiers, inline flags) and translate it explicitly.
  - Parse `completed at` with `DateTime.utc(...)`.
- [ ] **Step 5: Run, expect PASS on all 103 fixtures.** `dart analyze; dart test test/mtn_momo_parser_test.dart`
- [ ] **Step 6: Commit.** `feat(parser): port MtnMomoParser with all Quail fixtures passing`

---

### Task 5: `AlertRedactor`

**Files:**
- Create `lib/src/momo_vocabulary.dart` and `lib/src/alert_redactor.dart`.
- Test: `test/alert_redactor_test.dart`.

**Produces:**
- `kMomoVocabulary`, a `Set<String>` holding the contents of Quail's `momo-vocabulary.txt` as a Dart constant
- `RedactedRange(int start, int end)`
- `RedactedAlert(String text, List<RedactedRange> hiddenRanges)`
- `AlertRedactor({Set<String>? extraVocabulary})` with `redact(String)` and `redactWithRanges(String)`

- [ ] **Step 1: Port `SmsRedactorTest.kt` and add the Review Focus 5 cases**
  - Words: vocabulary words, punctuation, dates and amounts (`GHS 1,250.50`) are kept.
  - Names: unknown words become same-length `x`s (`KWAME MENSAH` → `xxxxx xxxxxx`, `Adjei-Mensah` → `xxxxx-xxxxxx`).
  - Long digit runs (6 or more):
    - `0241234567` → `0000000000`
    - `233241234567` → `233000000000`
    - `233000000000` → `233111111111`
  - Short numbers like `2026` stay unmasked.
  - `hiddenRanges` match exact offsets.
- [ ] **Step 2: Run, expect FAIL.**
- [ ] **Step 3: Port `SmsRedactor.kt` verbatim**, using `RegExp(r'\p{L}+', unicode: true)` for letter runs and tracking offsets over the original string.
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit.** `feat(parser): port on-device AlertRedactor`

---

### Task 6: Offline `QuickLogParser`

**Files:** create `lib/src/quick_log_parser.dart`; test `test/quick_log_parser_test.dart`.

**Produces:**
- `QuickLogDraft` with these fields:
  - `int? amountPesewas`
  - `Direction direction`
  - `String? categorySlug`
  - `String note`
  - `bool drawFromCashPool`
  - `double confidence`
- `QuickLogParser.parse(String input, {bool hasCashPool = false, Map<String, String> counterpartyRules = const {}})`

There is no cloud fallback. Low confidence means the app opens the manual form, keeping the typed text in `note` and any extracted fields pre-filled.

- [ ] **Step 1: Write the tests (Review Focus 6)**

| Input | Expected |
|---|---|
| `"35 waakye cash"`, `hasCashPool: true` | `3500`, `food_market`, `drawFromCashPool: true`, `confidence >= 0.85` |
| `"35 waakye cash"`, `hasCashPool: false` | `drawFromCashPool: false` |
| `"12.50 trotro"` | `1250`, `transport_fuel` |
| `"bought 200 ECG prepaid"` | `20000`, `utilities_bills` |
| `"5 cedis bundle"` | `500`, `airtime_data` |
| `"received 500 freelance"` | `Direction.inflow`, `50000`, `income` |
| `"paid 240 dinner and 20 parking"` | `confidence < 0.75` (two amounts) |
| `"paid for waakye"` | `amountPesewas: null`, `confidence < 0.5` |
| `"45 kofi"` with `counterpartyRules: {'kofi': 'family_gifts'}` | `family_gifts` |
- [ ] **Step 2: Run, expect FAIL.**
- [ ] **Step 3: Implement**
  - Tokenise the input and extract amount tokens with `Money.tryParsePesewas`. Two or more distinct amounts set `confidence = 0.4`.
  - Match lexicon entries to category slugs:
    - `food_market`: waakye, gob3, jollof, fufu, banku, kenkey, market
    - `transport_fuel`: trotro, bolt, uber, yango, taxi, fuel
    - `utilities_bills`: ecg, gwcl, prepaid
    - `airtime_data`: airtime, bundle, data
    - `health_pharmacy`: pharmacy
    - `rent_housing`: rent
    - `income`: received, salary, freelance
  - `counterpartyRules` take precedence over the lexicon.
  - `drawFromCashPool = hasCashPool && mentions "cash"`.
  - `note` is the input with the amount token removed.
- [ ] **Step 4: Run the full suite.** `dart analyze; dart test`. Expected: zero analyzer issues, all tests passing.
- [ ] **Step 5: Commit.** `feat(parser): offline quick-log parser`

---

## Exit Criteria for M1
- `dart analyze` reports zero issues. `dart test` passes every suite, including all 103 Quail fixtures.
- `packages/wally_parser` has no Flutter or platform imports (grep `lib/` for `package:flutter` and `dart:ui`, expect none).
- `tasks/todo.md` is updated, and the M2 plan is written next. M2 is Flutter app, Drift, `IngestionPipeline` and Kotlin `SmsBridge`, dogfooded on the owner's phone.
