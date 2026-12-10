# Wally HCI & UX Contract

The house rules for designing and building Wally's interface, adapted from *Oswin's HCI Handbook* (Shneiderman's Eight Golden Rules and Human-Centered Design) for Ghana's daily money reality and Flutter on Android. Rewritten 2026-12-10 for the V1 rescope; the original is in `docs/archive/2026-12-10-original-scope/`.

Every rule has an ID (`CON-1`, `REV-2`, `A11Y-4`, …) so PRs, reviews and tests can cite it. Rules marked **`[check]`** are verified by Flutter widget tests or theme assertions. They are written in M4 and must pass before release (M5). The remaining rules are design-review gates.

---

## 0. Who We Design For

| User | Context that shapes the UI |
|---|---|
| **Ghanaians who pay with MTN MoMo:** salaried workers, students, traders, freelancers | Tecno, Infinix, Itel, Samsung and Xiaomi Android phones, many low-end; outdoor Accra glare and night-time checks; mixed fixed and irregular income; frequent cash use alongside MoMo; often unfamiliar with budgeting apps and wary of apps that "read messages". |

When a decorative choice conflicts with clarity, legibility or recovery from mistakes, **the user wins**.

---

## 1. Visual Language & Consistency (`CON`)

Calm, high-contrast fintech surfaces with a friendly mascot. The numbers are serious; the character is warm.

- **CON-1 (Tabular money):** every amount on cards, lists, charts and inputs uses `FontFeature.tabularFigures()` and is formatted as `GH₵` (`GH₵1,250.50`; whole-cedi heroes may show `GH₵1,250`). **[check]**
- **CON-2 (Canonical vocabulary):** one term everywhere in copy, notifications and labels. Never mix synonyms.
  - *MoMo*
  - *Cash Withdrawn*
  - *Fees*
  - *To Sort*
  - *Unrecognised*
  - *Safe-to-Spend*
  - *Transfers*
  - *Budget*
  - *Cycle*
- **CON-3 (One primary action per screen):** each screen or sheet has one clear primary button. Secondary actions are tonal, outlined or text. **[check]**
- **CON-4 (Text-safe semantic tokens):** emerald (in, under budget), coral (over budget), amber (fees, To Sort, Unrecognised) and muted slate text use tokens verified for WCAG AA in both themes. Pastel fills are never used as text colours. **[check]**
- **CON-5 (Same action, same place):** the bottom navigation order is **Today · Activity · `+` · Settings**. In sheets, Cancel sits top-left or as the secondary action and Confirm sits at the bottom, on every flow.

---

## 2. Visibility (`VIS`)

- **VIS-1 (Balance freshness):** the MoMo balance always shows "as of <time>" in `Africa/Accra`.
- **VIS-2 (Capture status):** Activity's header shows capture state without interrupting: "Reading messages: 340 of 1,210", "Up to date", or "Capture off: tap to turn on".
- **VIS-3 (Actionable counts):** the To Sort and Unrecognised badges appear on Today only when their count is above 0. They show the exact number and open the filtered list.
- **VIS-4 (No cross-screen memory):** confirmation sheets (quick-log, "Always use this category", delete all data) repeat the counterparty, amount and number of affected items inline.
- **VIS-5 (Permission guidance):** when SMS permission is denied, revoked or blocked by restricted settings, the screen explains why Wally needs it and links straight to the step that fixes it.

---

## 3. Content Over Chrome (`CHR`)

- **CHR-1 (Numbers lead):** the Safe-to-Spend hero, balances and amounts sit on clean, high-contrast surfaces with no gradients or patterns behind the text.
- **CHR-2 (Data beside visuals):** any chart or ring prints the exact `GH₵` or `%` value beside it or on tap. Colour and shape never carry data alone.
- **CHR-3 (Motion discipline):** animation serves orientation and number transitions (sheet entry, cycle switch, a value changing). No continuous pulsing on financial figures.

---

## 4. Mascot (`MAS`)

- **MAS-1 (State-driven, never random):** the mascot's state comes only from the SM-4 rules in the models addendum (content, concerned, curious, celebrating, sleepy). It never reacts to something the user can't see.
- **MAS-2 (Never covers a number):** the mascot never overlaps the Safe-to-Spend figure, balances or amounts at any text scale or screen size. **[check]**
- **MAS-3 (Kind, not judgmental):** *concerned* looks attentive, not disappointed. No crying, scolding or guilt. Over-budget copy stays factual (WRT-2).
- **MAS-4 (Quiet by default):** the mascot animates on a state change or a tap, then settles into an idle loop of under 3 s that does not repeat-attract attention. No sound.
- **MAS-5 (User control):** a Settings toggle hides the mascot completely, and Today's layout reflows without a gap.
- **MAS-6 (Accessible):** the mascot has a screen-reader label describing its state ("Wally looks curious: 3 sends to sort"), or is excluded from semantics when purely decorative. Under reduced motion it shows a static pose. **[check]**

---

## 5. Accessibility & Diversity (`A11Y`)

- **A11Y-1 (Type floors):** at least `12sp` for timestamps and badges, `14sp` for labels, chips and metadata, and `16sp` for body text, prompts and input fields. **[check]**
- **A11Y-2 (Touch targets):** every interactive element is at least `48×48dp`. **[check]**
- **A11Y-3 (Contrast):** both themes meet `4.5:1` for normal text, `3:1` for large text (≥ `24sp`, or ≥ `18.66sp` bold), and `3:1` for icons, borders and focus indicators. **[check]**
- **A11Y-4 (Reduced motion):** every animation, the mascot included, checks `MediaQuery.disableAnimationsOf(context)` and replaces motion with an instant change or a short crossfade. **[check]**
- **A11Y-5 (200% text):** Onboarding, Today, Activity, Quick-log, the sort sheet and Settings render at 2.0× text scale with no clipping or overflow. **[check]**
- **A11Y-6 (No colour-only meaning):** over-budget, fees, money in and Transfers always pair colour with an icon, a sign (`+`/`−`) or a label.
- **A11Y-7 (Screen reader phrasing):** transaction rows and hero cards merge semantics so TalkBack reads one coherent phrase ("Sent to Ama Mensah, 45 cedis, Food and Market, today at 2:14 PM"). **[check]**

---

## 6. Customisation (`CUS`)

- **CUS-1 (Theme):** System, Light or Dark, persisted locally.
- **CUS-2 (Balance blur):** a one-tap eye toggle on Today masks amounts (`GH₵ ••••`) for use in public, e.g. on a trotro.
- **CUS-3 (Budget cycle):** the user chooses a calendar month or a payday start day (1–28), and can change it later without losing history.
- **CUS-4 (Editable categories):** the user can add, rename, recolour and hide categories, and turn "count in totals" on or off.
- **CUS-5 (Mascot):** on or off (MAS-5).

---

## 7. Task Frequency Drives Placement (`TSK`)

| Frequency | Depth | Tasks |
|---|---|---|
| **Daily** | ≤ 1 tap from launch | Glance at Safe-to-Spend, tap `+` to quick-log, sort a send from the To Sort badge or a notification. |
| **Weekly** | 1–2 taps | Browse Activity, review Unrecognised, adjust categories. |
| **Rare** | Under Settings | Budget and cycle, re-scan inbox, export, app lock, delete all data, privacy explanation. |

---

## 8. Onboarding & Permission (`ONB`)

- **ONB-1 (Disclosure before ask):** a full-screen disclosure comes before the system permission dialog. It says, in plain words:
  - Wally reads only MoMo messages from MTN's MoMo sender
  - it never reads personal messages or codes
  - nothing leaves the phone

  The primary button names the outcome ("Allow Wally to read MoMo messages"). This is also the Play prominent-disclosure requirement.
- **ONB-2 (Honest alternative):** the disclosure offers "Not now". Declining leads to a usable app with manual entry, not a dead end.
- **ONB-3 (Restricted settings guide):** on a sideloaded build where Android blocks the permission, show numbered steps with the exact setting names, deep-link to app settings, and re-check automatically on return.
- **ONB-4 (Visible first scan):** the first scan shows real progress ("Reading your MoMo messages: 340 of 1,210") and a count of what was found at the end, never an indefinite spinner.
- **ONB-5 (Short):** from install to Today takes at most four screens (welcome, disclosure, scan, optional budget). Budget setup can be skipped.

---

## 9. Feedback (`FB`)

- **FB-1 (Immediate response):** every tap gives ripple feedback within `100ms`, plus `HapticFeedback.selectionClick` on sort and save.
- **FB-2 (Skeletons, not spinners):** first loads use shaped skeletons. Local writes never wait behind a spinner.
- **FB-3 (Explicit outcome):** every save, scan, export and rule application confirms what happened ("Saved GH₵35 expense", "Up to date: 4 new transactions", "12 past sends moved to Family & Gifts").
- **FB-4 (Useful empty states):** empty To Sort, Unrecognised and Activity screens explain what belongs there and give one concrete action, or a reassuring line ("Nothing to sort. Wally will ask when a new send arrives").

---

## 10. Closure (`CLO`)

- **CLO-1 (Clear start, middle and end):** Onboarding, quick-log confirmation, the "Always use this category" batch and the redacted-sample share each show where the user is and a clear finish.
- **CLO-2 (Preview before commit):** "Always use this category" shows how many past transactions will change before applying. The redacted preview highlights masked spans before the share sheet opens ("Only what you share leaves this phone").
- **CLO-3 (Clean exit):** every completed sheet returns to where it was opened, or offers one obvious next step.

---

## 11. Error Prevention & Recovery (`ERR`)

- **ERR-1 (Constrained amounts):** amount fields accept digits and a single `.` with at most 2 decimals, and reject anything else as it is typed. **[check]**
- **ERR-2 (Disabled submit explains why):** a disabled Save or Confirm says what is missing inline ("Enter an amount above GH₵0.00").
- **ERR-3 (Plain errors):** no raw Dart, SQLite or platform error text in the UI. Say what happened and what to do next. **[check]**
- **ERR-4 (Low-confidence quick-log):** when the quick-log parser isn't confident, open the manual form with the typed text kept and any extracted fields filled in. Never discard what the user typed.
- **ERR-5 (Draft preservation):** swiping away a partly filled quick-log sheet keeps the draft for the session.

---

## 12. Easy Reversal (`REV`)

- **REV-1 (Write now, 5-second Undo):** commit immediately (no fake delays) and show a 5-second Undo backed by a real inverse change for:
  1. sorting a To Sort item
  2. recategorising a transaction
  3. soft-deleting a transaction
  4. dismissing an Unrecognised message
  5. an "Always use this category" batch, which reverts exactly the affected rows
- **REV-2 (Stale Undo):** if the record changed after the snackbar appeared, Undo fails gracefully ("This transaction changed. Edit it in Activity").
- **REV-3 (Irreversible means explicit):** "Delete all data" opens a confirmation naming the impact ("Permanently deletes 1,214 transactions and your categories from this phone. Your SMS messages are not touched"), with a non-primary destructive button. **[check]**
- **REV-4 (Separation):** delete buttons never sit next to Save or Confirm.

---

## 13. Mobile Context (`MOB`)

- **MOB-1 (Selective notifications):** notify only for a new unruled send to sort (if the M3 live prompt ships). Never notify for scans, syncs, promotions or OTPs.
- **MOB-2 (Offline is normal):** Wally has no network. No screen may show a connectivity error, a retry button or a "you're offline" state.
- **MOB-3 (Low-end first):** motion, the mascot and lists are profiled on a Tecno, Infinix or Itel phone before release. Anything that drops frames there is simplified.

---

## 14. Copy & Ethics (`WRT`, `ETH`)

- **WRT-1 (Action-named controls):** buttons say the outcome ("Save GH₵35 expense", "Sort as Food & Market", "Allow Wally to read MoMo messages"), never "OK" or "Submit".
- **WRT-2 (Calm tone):** over-budget and fee messages state facts ("Over budget by GH₵40 · GH₵18 in fees this cycle"). No shaming, streak guilt or alarm language.
- **WRT-3 (Plain Ghanaian English):** short sentences, local terms users already use (MoMo, cash out, trotro), and no finance jargon without an explanation.
- **ETH-1 (Transparency, Act 843):** a Settings privacy page explains:
  - what is read
  - what is stored on the phone
  - that nothing is sent anywhere
  - how to export or delete everything
- **ETH-2 (Accessibility bugs are real bugs):** any failing `[check]` rule blocks release.

---

## 15. Keeping the Contract Alive (`GOV`)

- **GOV-1 (Education):** the repo `CLAUDE.md` points here, and every UI task reads this file first.
- **GOV-2 (Enforcement):** M4 adds widget tests for every `[check]` rule (text scale, reduced motion, touch targets, tabular figures, contrast tokens, mascot overlap, Undo). They run in CI from then on.
- **GOV-3 (Exemption):** a deliberate exception is documented inline as `Exempt from <RULE-ID> because …`.
- **GOV-4 (Enhancement):** revisit after the closed test with real users. Add rules for what confused them and remove rules that didn't matter.
