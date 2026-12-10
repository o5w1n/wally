# Wally HCI & UX Contract

The house rules for designing and building Wally's mobile interfaces, adapted from *Oswin's HCI Handbook* (Shneiderman's Eight Golden Rules + Human-Centered Design) for Ghana's daily financial reality and Flutter (Android + iOS).

Every rule carries an ID (`CON-1`, `REV-2`, `A11Y-4`, etc.) so PRs, reviews, and widget tests can cite it directly. Rules marked **`[check]`** are verified mechanically via Flutter widget tests or theme/layout assertions; the remainder are design-review gates.

---

## 0. Who We Design For

| User Archetype | Context That Shapes the UI |
|---|---|
| **Ghanaian salaried workers, students, freelancers & traders** | Hybrid spending across MTN MoMo, Telecel Cash, AT Money, Ghanaian banks, and physical cash; Tecno/Infinix/Xiaomi/Samsung Android phones and iPhones; outdoor Accra glare + low-light night checks; patchy 3G/4G mobile data; mix of fixed payday and irregular daily inflows. |

When a decorative style choice conflicts with clarity, legibility, or error recovery, **the user wins**.

---

## 1. Visual Language & Consistency (`CON`)

Sleek Modern Fintech inspired by Copilot Money and Monarch Money: crisp high-contrast Light & Dark surfaces, scannable financial cards, smooth sparklines, and category rings.

- **CON-1 (Tabular Money):** Every monetary figure across cards, lists, charts, and inputs uses `FontFeature.tabularFigures()` and formats strictly as `GH₵` (`GH₵1,250.50`, `GH₵0` when exact whole cedi hero, consistent decimal rules per surface). **[check]**
- **CON-2 (Canonical Vocabulary):** Use one exact term everywhere in copy, notifications, and labels: *MoMo*, *Cash Withdrawn*, *Fees*, *To Sort*, *Needs Review*, *Safe-to-Spend*, *Liquid Runway*, *50/30/20*, *Self-Transfer*. Never mix synonyms (e.g., "P2P Pending" vs "To Sort").
- **CON-3 (One Primary Action Per Screen):** Every screen/sheet has a single clear primary button; secondary actions use outlined/tonal or text treatments. **[check]**
- **CON-4 (Text-Safe Semantic Tokens):** Emerald (positive/income/under-pace), coral-red (over-budget/alert), amber (fees/needs-review/warning), and muted slate text must use verified WCAG AA text-safe tokens in both Light and Dark themes (never raw pastel fills as text colors). **[check]**
- **CON-5 (Same Action, Same Place):** Navigation bar order (**Today · Activity · `+` · Plan · Accounts**) and sheet action placement (Cancel/Back top-left or bottom-secondary, Primary Confirm bottom) stay invariant across flows.

---

## 2. Visibility: Recognition Over Recall (`VIS`)

- **VIS-1 (Balance Freshness):** Every synced account balance displays its exact **`"as of <time>"`** (`Africa/Accra`) alongside the figure so stale listeners are never mistaken for live truth.
- **VIS-2 (System & Sync State):** Explicitly show offline/syncing/synced status (`"Offline · saved locally"`, `"Synced"`, `"Capture paused"`) in Accounts and Activity headers without modal interruptions.
- **VIS-3 (Actionable Queue Counters):** `To Sort`, `Needs Review`, and `Capture Health` (Balance-Gap) pills appear on **Today** *only when count > 0*, showing the exact count and opening directly to the filtered queue.
- **VIS-4 (No Cross-Screen Memory):** Confirmation sheets (Quick-Log, Statement Import, `"Apply to all"`, Delete Account) always repeat the counterparty name, amount, and affected count inline.
- **VIS-5 (Locked / Gated Guidance):** Missing permissions (Android Notification Access, Tecno/Infinix Phone Master Autostart, iOS Shortcuts) explain *why* and link straight to the step that unlocks them.

---

## 3. Content Over Chrome (`CHR`)

- **CHR-1 (Numbers Lead):** Hero balances, Safe-to-Spend/Runway figures, and transaction amounts sit on clean, high-contrast surfaces with zero decorative patterns or gradients behind text.
- **CHR-2 (Data Alongside Visuals):** Sparklines and 50/30/20 rings always print exact `GH₵` / `%` values beside them or on focus/tap so color/shape never carries data alone.
- **CHR-3 (Motion Discipline):** Animations serve spatial orientation and numeric transitions (e.g., sheet entry, month switch) — never continuous distracting pulse loops on financial figures.

---

## 4. Accessibility & Diversity (`A11Y`)

- **A11Y-1 (Typography Floors):** Minimum `12sp` for secondary timestamps/badges, `14sp` for labels/chips/body metadata, and `16sp` for primary prompts, body inputs, and editable fields. **[check]**
- **A11Y-2 (Touch Targets):** Every interactive button, chip, list action, and tab meets `≥ 48×48dp` on Android and `≥ 44×44pt` on iOS (`MaterialTapTargetSize.padded` / explicit minimum constraints). **[check]**
- **A11Y-3 (WCAG AA Contrast):** Both Light (outdoor Accra glare) and Dark themes meet `4.5:1` for normal text, `3.0:1` for large text (`≥ 24sp` or `≥ 18.66sp` bold), and `3.0:1` for interactive borders/icons/focus indicators against painted surfaces. **[check]**
- **A11Y-4 (Reduced-Motion Support):** Every Flutter animation, sparkline sweep, and route transition checks `MediaQuery.of(context).disableAnimations`, replacing slides/springs with instant state changes or subtle crossfades when enabled. **[check]**
- **A11Y-5 (200% Text Scaling):** All 5 primary screens and Quick-Log/Detail sheets render cleanly at `MediaQuery.textScalerOf(context)` up to `2.0x` with zero clipped text or horizontal overflow (`RenderFlex` overflow tests fail CI). **[check]**
- **A11Y-6 (No Color-Only Meaning):** Over-budget, fees, positive inflows, and linked transfers always pair color with an icon, sign (`+`/`-`), or text label.
- **A11Y-7 (Screen Reader Semantics):** Transaction rows and hero cards merge semantics (`MergeSemantics`) so TalkBack/VoiceOver reads a coherent phrase (*"Paid Ama Mensah, 45 cedis, Food & Market, today at 2:14 PM"*) rather than fragmented tokens. **[check]**

---

## 5. Customization (`CUS`)

- **CUS-1 (Theme Mode):** System / Light / Dark mode switch persisted locally.
- **CUS-2 (Privacy Balance Blur):** 1-tap eye toggle on Today and Accounts masks sensitive balances/amounts (`GH₵ ••••`) for public transit/trotro use.
- **CUS-3 (Budgeting Mode Switch):** 1-tap switch between `FIXED_CYCLE` (monthly/payday) and `LIQUID_RUNWAY` (irregular income) on Plan/Today.
- **CUS-4 (Editable Categories & 50/30/20):** Users can add/rename categories, toggle `exclude_from_totals`, and remap `NEEDS` / `WANTS` / `SAVINGS_DEBT`.

---

## 6. Task Frequency Drives Placement (`TSK`)

| Frequency | Surface Depth | Tasks |
|---|---|---|
| **Daily** | ≤ 1 tap from launch | Glance Safe-to-Spend / Liquid Runway, tap `+` for Text Quick-Log, 1-tap `To Sort` P2P triage (or lock-screen action). |
| **Weekly** | 1–2 taps | Review `Needs Review` / truncated alerts, check 50/30/20 & category caps, inspect recurring bills & savings goals, read Insight Cards. |
| **Rare / Setup** | Nested under **Accounts → Capture & Sync Health / Settings** | Optional Bank Email Forwarding Power Setup, MyMTN PDF / CSV wizard import, OEM battery survival guide, CSV/JSON export, Delete Account. |

---

## 7. Feedback (`FB`)

- **FB-1 (Immediate Response):** Every tap triggers ripple/ink feedback + light haptic (`HapticFeedback.selectionClick` on quick sort/save) within `< 100ms`.
- **FB-2 (Non-Blocking Skeletons):** Initial data loads use shaped skeleton placeholders; offline writes never block behind indefinite spinners.
- **FB-3 (Explicit Async Outcome):** Every save/import/sync action confirms outcome clearly (*"Saved · will sync when online"*, *"32 imported · 4 duplicates skipped"*).
- **FB-4 (Useful Empty States):** Empty **To Sort**, **Review**, **Bills**, and **Goals** screens explain what belongs there and give one concrete action (e.g., `"Import MoMo statement"` or `"Add first goal"`).

---

## 8. Closure (`CLO`)

- **CLO-1 (Clear Start → Middle → End):** Onboarding, Statement Import, Quick-Log Confirmation, and Redacted Report sharing all show explicit progress and a clear completion state.
- **CLO-2 (Pre-Commit Previews):** Statement Import previews exact `New / Duplicate / Needs Review` counts before writing; Redacted Report highlights masked vs. preserved spans before opening OS Share (`"Nothing leaves this phone unless you share it"`).
- **CLO-3 (End-of-Flow Exit):** Every completed modal returns cleanly to the caller or offers one obvious next action.

---

## 9. Error Prevention & Recovery (`ERR`)

- **ERR-1 (Constrain Numeric Inputs):** Amount fields accept digits + single `.` + max 2 decimal places (`pesewas`-safe formatter), rejecting letters or 3+ decimals before submit. **[check]**
- **ERR-2 (Disable Invalid Submit With Reason):** Save/Confirm buttons explain what is missing inline (e.g., `"Enter an amount above GH₵0.00"`).
- **ERR-3 (Plain Ghana English Errors):** Never expose raw Dart exceptions, SQLite errors, or Postgres/Supabase error strings in UI copy; state what happened and the concrete next step. **[check]**
- **ERR-4 (Graceful Offline Fallback):** If cloud `ai-quick-log` fails or is offline after local NLP misses, keep the user's typed text intact inside the manual Quick-Log form instead of clearing it.
- **ERR-5 (Draft Preservation):** Accidentally swiping down a partially filled Quick-Log sheet preserves the draft for the current session.

---

## 10. Easy Reversal of Actions (`REV`)

- **REV-1 (Write Immediately + 5-Second Undo Snackbar):** Never delay local DB/PowerSync writes with fake timers; commit immediately and show a 5-second **Undo** snackbar backed by real inverse mutations for:
  1. 1-tap `To Sort` categorization (`undoCategorize()` restores previous `category_id` & `user_edited`).
  2. Transaction `softDelete()` (`undoSoftDelete()` clears `deleted_at`).
  3. Dismissing an unparsed/review raw alert (`undoDismiss()` restores `UNRECOGNISED` / `NEEDS_REVIEW`).
  4. Unlinking/linking a self-transfer pair (`unlinkTransferPair()` / `linkTransferPair()`).
  5. `"Apply to all"` batch recategorization (captures affected transaction IDs & prior categories in memory so Undo reverts the exact batch).
- **REV-2 (Stale-Undo Guard):** If another edit mutated a record after the snackbar appeared, tapping Undo fails gracefully (*"This transaction changed — edit it in Activity"*).
- **REV-3 (Explicit Impact Dialogs for Irreversible Destructive Actions):** `Delete Account & All Data` requires an accessible confirmation dialog naming exact impact (*"Permanently deletes X transactions, Y accounts, and your email forwarding alias from this phone and Supabase"*) with a non-primary destructive action button. **[check]**
- **REV-4 (Destructive Button Separation):** Delete buttons never sit adjacent to primary Save/Confirm buttons.

---

## 11. Mobile, Context & Connectivity (`MOB` & `NET`)

- **MOB-1 (Selective Alerting):** Never notify for OTPs, promos, or silent background syncs; reserve live notifications for unruled P2P `TRANSFER_OUT` sends, `80%`/`100%` budget cap hits, upcoming recurring bills, and Balance-Gap alerts.
- **NET-1 (Offline-First Parity):** Every core daily screen (**Today**, **Activity**, **Quick-Log**, **Plan**, **Accounts**) reads from Drift SQLite and works 100% offline on patchy Ghanaian mobile data.
- **NET-2 (Low-Bandwidth AI):** Offline local NLP handles standard quick-logs locally; cloud fallbacks use tiny JSON text payloads (no audio uploads in V1).

---

## 12. Copy & Ethics (`WRT` & `ETH`)

- **WRT-1 (Action-Named Controls):** Buttons state exact outcomes (*"Save GH₵35 expense"*, *"Confirm 28 transactions"*, *"Link transfer"*) — never *"OK"* or *"Submit"*.
- **WRT-2 (Calm, Non-Judgmental Tone):** Over-pace and fee cards inform objectively (*"Over pace by GH₵40 · GH₵18 in MoMo fees this month"*) without shaming copy or streak guilt.
- **ETH-1 (Transparency & Act 843):** Privacy disclosures explain clearly what stays on-device (`raw_messages`), what syncs (structured ledger), and how to export/delete anytime.
- **ETH-2 (Accessibility Bugs Are Real Bugs):** Failing any `[check]` rule blocks milestone sign-off.

---

## 13. Keeping the Contract Alive — The Four E's (`GOV`)

- **GOV-1 (Education):** Repo `CLAUDE.md` points to `docs/hci-contract.md`; every UI task reads it before writing widgets.
- **GOV-2 (Enforcement):** Every frontend milestone runs widget tests verifying `[check]` rules (`200%` text scale, `disableAnimations`, `48dp`/`44pt` touch targets, `tabularFigures`, contrast tokens, Undo reversals).
- **GOV-3 (Exemption):** Any deliberate exception must be documented inline with `"Exempt from <RULE-ID> because …"`.
- **GOV-4 (Enhancement):** Revisit and prune/add rules after Phase 6 Ghana real-device dogfooding.
