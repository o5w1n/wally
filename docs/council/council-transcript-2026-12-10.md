# LLM Council Transcript: Wally V1 scope

Date: 2026-12-10. Advisors: Contrarian, Expansionist, Outsider on Gemini (Antigravity CLI); First Principles, Executor on Claude. Reviewers: 3 Gemini, 2 Claude. Chairman: Claude (Opus).

## Original question

> go through the project and give me your feedback and criticism on what the plans and idea says against what is realistic and is actually achievable ... pass the idea through it [the council]

## Framed question (sent to every advisor and reviewer)

QUESTION FOR THE COUNCIL

A solo developer has written a detailed plan for "Wally", a personal-finance and daily-spending mobile app for Ghana. The decision: should they build Wally V1 as currently specified, or cut and re-sequence the scope? If cut, to what? Judge the plan against what is realistically achievable.

WHAT THE PLAN SAYS V1 WILL SHIP
- Platforms: Android (minSdk 26) and iOS 16+, in Flutter. Local SQLite via Drift, sync via PowerSync to Supabase (Postgres, Auth, Storage, Deno Edge Functions). Native Kotlin and Swift code for capture.
- Providers: one unified GH₵ ledger across MTN MoMo, Telecel Cash, AT Money and 10 Ghanaian banks (GCB, Ecobank, Stanbic, Fidelity, Absa, CalBank, Access, GTBank, UBA, Zenith).
- Five capture channels: (1) Android NotificationListenerService reading SMS/bank-app notifications, with OEM battery-killer guides for Tecno/Infinix/Xiaomi, truncation detection and a "balance gap" detector for missed alerts; (2) iOS Shortcuts personal automation "When Message Received" passing SMS text to an AppIntent that writes JSON files for the app to drain; (3) PDF/CSV statement import with a universal column-mapping wizard; (4) optional forwarding of bank alert emails to a per-user alias, parsed by an Edge Function; (5) offline text quick-log ("35 waakye cash") with an LLM fallback.
- Parsing tiers: exact parsers backed by real fixtures; over-the-air JSON regex rule packs; a generic debit/credit fallback that marks everything "needs review"; an unrecognised queue with an on-device redactor.
- Three-tier dedup across channels, auto-linking of bank-to-MoMo self-transfers, a persistent "cash withdrawn" pool so cash spending isn't double counted, two budgeting modes (fixed monthly cycle and "liquid runway" for irregular earners), category caps, 50/30/20 rollup, recurring-bill detection, virtual savings goals, net worth with manual assets.
- AI: LLM quick-log fallback, opt-in merchant categorisation, weekly LLM digest from precomputed metrics. Server-enforced quotas.
- Privacy: raw SMS never leaves the phone; emails parsed in memory and discarded. Export and full account deletion. Polished Copilot/Monarch-style UI with a 60-rule HCI contract (WCAG AA, 200% text scaling, undo on everything), several rules enforced by widget tests that block milestone sign-off.
- Six milestones: M1 bootstrap + pure-Dart parser; M2 database, sync, ledger math; M3 auth + native capture + imports + email; M4 full UI; M5 AI; M6 hardening and beta release. Free beta, no billing.

VERIFIED FACTS ABOUT THE CURRENT STATE
- About 1,300 lines of specs, models, an HCI contract and a detailed plan for M1 exist. Zero code exists. The repo is not yet a git repo.
- Flutter, Dart and the Supabase CLI are not installed. Docker is.
- The developer previously built "Quail", an offline Android-only MTN MoMo SMS tracker in Kotlin. It has about 103 real, redacted MTN MoMo SMS fixtures across 8 transaction types. Quail read SMS via the READ_SMS/RECEIVE_SMS permissions, not NotificationListenerService. Whether Quail was released or widely used is not stated.
- No verified message fixtures exist for Telecel Cash, AT Money, or any of the 10 banks. The plan's own rule is "never ship unverified regexes", so those providers would land in the generic "needs review" fallback until real samples are collected.
- The developer is solo and works across roughly a dozen active projects (including an ed-tech platform, a biometric SaaS and a RAG assistant). No timeline, budget or target user count is stated.
- Ghana has no consumer open-banking API usable by a PFM app today; MTN's MoMo API is merchant-only. Client-side capture is the only route.
- iOS: Apple's support docs list the Message trigger among automations that cannot run without asking; community reports conflict for iOS 17+. Whether a Message automation can silently pass the full SMS body to a third-party AppIntent is unverified.
- Google Play: SMS permissions are tightly restricted to apps whose core function needs them, with a declaration form and extended review. Whether NotificationListenerService triggers the same review for a finance app is unverified. Apps with financial features must also file a Financial Features declaration.

WHAT'S AT STAKE
Months of a solo developer's time split across many projects; the risk of never reaching real users; and, for a finance app, user trust if totals are wrong or capture silently misses transactions.

## Advisor responses

### contrarian

This plan is structured procrastination disguised as rigor. You have 1,300 lines of specs, a 60-rule HCI contract, zero code, no git repo, uninstalled tooling, and roughly a dozen competing projects. Building V1 as specified guarantees Wally dies in M3.

Three fatal flaws sink it immediately:

1. **Backwards sequencing around existential risks.** The product depends on two unverified platform hacks: Google Play approving `NotificationListenerService` to scrape financial alerts (while Tecno, Infinix, and Xiaomi aggressively kill background listeners, silently breaking balances), and iOS Shortcuts silently passing SMS text to an AppIntent—which Apple’s docs say cannot run without asking. Yet capture sits in M3, *after* months spent on Drift, PowerSync, Supabase, and ledger math.
2. **The 13-provider mirage.** You hold zero fixtures for Telecel Cash, AT Money, or any of the 10 banks. Under your own "never ship unverified regexes" rule, 12 of 13 providers dump users straight into a "needs review" chore queue.
3. **Enterprise plumbing for zero users.** Cloud sync, email aliases, PDF wizards, three-tier dedup, two budgeting modes, AI digests, and widget-tested HCI gates are indefensible for a free beta when even Quail’s traction is unverified.

**Cut and re-sequence ruthlessly:**
- **Spike the kill-switches first:** Before installing Supabase or designing UI, prove `NotificationListenerService` survives on real Tecno/Infinix hardware and clears Play Store financial/listener policy. If either fails, stop.
- **Cut V1 to the bone:** Kill iOS (Shortcuts is broken consumer UX), cloud sync, PowerSync, Auth, email, PDF imports, AI, net worth, and all 12 unverified providers. Ship an offline Android app covering MTN MoMo (your 103 Quail fixtures) and quick-log. Earn 30 days of user trust before adding banks or sync.

### firstprinciples

The question is not "which scope." It is "what is the smallest thing that proves strangers will trust this app with their money, and who is that stranger?" The plan never names one user, one phone, or one provider that someone actually uses. It describes a product category, not a problem.

Strip it down. The only asset with evidence behind it is the MTN MoMo parser: 103 real fixtures across 8 transaction types, from Quail. Everything else is assumed. That covers Telecel, AT Money, ten banks, the iOS Shortcuts capture, email forwarding, PDF import with a mapping wizard, OTA rule packs, and an LLM digest. The plan's own rule, "never ship unverified regexes", means those parsers can't ship anyway. Most of the headline "13 providers" collapses into a "needs review" fallback. Shipping that is a worse Quail with more surface.

Platforms are the second assumption. The iOS capture path is unverified, and Apple's own docs say Message automations ask before running. A core feature that may not work is not a V1 feature. It is a research spike. Cutting iOS removes Swift, App Intents, and half the sync and QA matrix.

Flutter, Drift, PowerSync and Supabase are the third assumption. The developer's proven capture code is Kotlin, and the tools aren't even installed. Sync is unneeded until a second device exists.

What V1 actually is: Android only, MTN MoMo only, local only, with one trustworthy number. That number is the ledger total, which dedup and the balance-gap detector must keep correct. Add quick-log for cash. Ship to ten real Ghanaians. Everything else is earned by their feedback. The 60-rule HCI contract blocking milestones is polish applied before there is anything to polish.

Decision: do not build V1 as specified. Cut it to Quail plus cash and gap detection, then let real fixtures and real users sequence every addition. Whether this is even a separate app or a Quail v2 should be settled first.

### expansionist

Everyone else will tell you to shrink Wally into a modest MTN MoMo budget tracker. That misses the goldmine sitting inside your spec.

Ghana has no consumer open-banking API. That is a massive market vacuum, not just a constraint. The most valuable asset in your plan isn't the budgeting UI—it is the **privacy-preserving client-side capture layer paired with OTA JSON rule packs and the on-device redactor**. Build that right and you aren't shipping another PFM app; you are building **Plaid for Ghana**, and eventually West Africa.

Re-sequence without shrinking the ambition. Keep the multi-provider ledger model, OTA rule engine, on-device redactor, and unrecognized queue in V1. Cut non-compounding drag (iOS Shortcuts, email aliases, net worth, 60-rule HCI gating). Ship Android first using your 103 verified MTN MoMo fixtures, offline quick-log ("35 waakye cash"), and cash-pool math, then turn every beta user into a fixture contributor. Real usage crowdsources the exact Telecel Cash, AT Money, and 10-bank message corpus nobody else owns.

Look at what unlocks once you hold that verified transaction graph:

- **Proof-of-Income & Credit:** Millions of irregular earners in Ghana are credit-invisible across fragmented MoMo, cash, and bank flows. Your unified ledger and "liquid runway" math become user-consented cashflow proof for lenders and landlords.
- **Micro-Merchant Bookkeeping:** Ghanaian sole traders mix personal and business MoMo daily. Simple business tagging converts a free consumer tracker into paid SMB accounting.
- **B2B Parser SDK:** African fintechs need reliable client-side SMS and statement parsing; license the pure-Dart engine separately.
- **Pan-African Expansion:** Because parsing lives in OTA rule packs, expanding into Kenya, Nigeria, and Francophone West Africa requires new rules, not a rewrite.

Don't build a smaller app. Build the data flywheel first.

### outsider

Cut almost everything. Reading this cold, the plan looks like an engineering fantasy designed to avoid finding out whether anyone actually wants the product.

You have 1,300 lines of specs, a 60-rule UI contract, and six milestones—yet Flutter isn't installed, there is no git repo, and you only have real message samples for one of your thirteen promised providers. Because your own rule bans unverified parsers, twelve of those providers are fake scope that will dump users into a "needs review" queue.

Worse, this plan is full of the curse of knowledge. Because the plumbing makes sense to you, you assume normal people will configure iOS Shortcuts automations (which Apple's own docs say cannot run without asking), fight Tecno, Infinix, and Xiaomi battery killers, forward bank emails to custom aliases, and map CSV columns just to track daily spending. Regular users will quit on screen two. Meanwhile, you haven't verified whether Google Play will even allow `NotificationListenerService` for a finance app, or whether anyone ever used your previous MoMo tracker, Quail.

You are also one person splitting attention across roughly a dozen active projects. Building cloud sync, PowerSync, Edge Functions, three-tier deduplication, net worth, two budgeting modes, and LLM digests before proving basic capture works is completely backwards.

Cut V1 to the only thing grounded in reality: **an offline, Android-only MTN MoMo and manual cash quick-log tracker** built on your 103 existing fixtures. Before building anything else, answer two questions: does `NotificationListenerService` pass Play Store review and reliably capture transactions without silently dropping them, and do strangers still use the app two weeks later? Cut iOS, the other twelve providers, cloud sync, email, imports, AI, and the 60-rule gate until both answers are yes.

### executor

Cut it hard. Monday morning, you have zero code, no Flutter, and a dozen competing projects. The plan as written is a 6-milestone, two-platform, five-channel build for one part-time person. It will not ship.

Here is what you do:

1. Install Flutter. Better, reconsider Flutter entirely. You already have a working Kotlin parser and 103 real MTN fixtures from Quail. Port that code. Don't rewrite it in Dart.

2. V1 is Android only, MTN MoMo only, with one capture channel. Use READ_SMS or the notification listener, whichever Quail already proved. The ledger, a monthly budget, category caps and undo are the only features. Ship the Play Store SMS declaration early, because that review can take weeks. Start it now.

3. Cut iOS completely. The Message-trigger automation is unverified and probably can't run silently. Building on it is a bet against Apple's own docs.

4. Cut PowerSync and Supabase sync, the email alias, the LLM features, the weekly digest, runway mode, net worth, goals and the 60-rule widget-test gate. None of them help you reach a first real user.

5. Cut the 10 banks and Telecel/AT. You have no fixtures for them, and your own rule says never ship unverified regexes. Add a "needs review" generic fallback plus a one-tap "send us this sample" flow. That is how you collect fixtures from beta users, one provider at a time.

6. Hand 10 real Ghanaians the app within 4 to 6 weeks. If Quail never got real users, Wally won't either, so fix that first.

The one real danger is wrong totals or silently missed transactions. Keep the balance-gap detector. It's cheap and it protects user trust.

Re-sequence after that: add Telecel and AT once you have fixtures, then banks, then sync, then iOS if there's demand. Don't write one more spec line until a user has the V1 in their hands.

## Anonymization mapping

- A=expansionist
- B=executor
- C=contrarian
- D=outsider
- E=firstprinciples

## Peer reviews

### Reviewer (g1, Gemini)

1. **Strongest: Response C.** It catches the fatal flaw—backwards sequencing that delays existential capture risks until M3, after months of backend plumbing—and mandates a kill-switch spike proving `NotificationListenerService` survives Tecno/Infinix OEM killers and clears Play Store policy before building anything else. (Response E is a close second for questioning Flutter and proposing Quail v2, but it misses the Play Store and OEM risks.)

2. **Biggest blind spot: Response A.** Pitching "Plaid for Ghana," credit scoring, and a B2B SDK ignores every verified constraint: zero code, uninstalled tooling, ~12 competing projects, unverified Play Store/OEM viability, and zero proven demand. A solo part-time dev cannot build a regulated data flywheel before proving strangers keep using the app.

3. **What all five missed:**
- **Fixture mismatch:** Quail's 103 fixtures come from `READ_SMS`, not `NotificationListenerService`. Android notifications get truncated or grouped ("3 new messages"), so even MTN MoMo parsing is unverified on the new channel.
- **The "shelve it" option:** All five assume a smaller Wally should be built; none challenge pausing it entirely given ~12 active projects and no stated users, timeline, or business model.

### Reviewer (g2, Gemini)

**1. Strongest: Response C.**
C uniquely exposes the sequencing trap: burying unverified kill-switches (Play Store `NotificationListenerService` approval and Tecno/Infinix/Xiaomi background-killing) in M3 *after* months of database and sync plumbing. Spiking policy and real hardware first is the highest-leverage move. By contrast, B casually suggests reusing `READ_SMS` (routinely rejected by Google Play for finance apps), and E misses Play Store and OEM risks entirely.

**2. Biggest blind spot: Response A.**
A pitches "Plaid for Ghana" to a solo developer with zero code, uninstalled tooling, and ~12 competing projects. It ignores Play Store policy, OEM battery killers, and whether strangers will ever redact and submit SMSes—compounding the exact over-scoping trap Wally is already in.

**3. What all five missed:**
- **Fixture and trust mismatch:** Quail's 103 fixtures used `READ_SMS`, not `NotificationListenerService` (which truncates and groups alerts). Asking strangers for system-wide Notification Access—exposing WhatsApp and bank OTPs—is a severe trust barrier.
- **Portfolio triage:** All five assume Wally should be built; with ~12 active projects and unknown Quail traction, pausing other projects or killing Wally comes first.
- **Compliance:** None flag Ghana's Data Protection Act or PII leakage when crowdsourcing SMS samples.

### Reviewer (g3, Gemini)

**1. Strongest: C**
C nails the fatal sequencing flaw: burying existential Android risks (Play Store approval for `NotificationListenerService` and Tecno/Infinix/Xiaomi battery killers) in M3 behind months of Drift, PowerSync, and Supabase plumbing. Unlike E (which overlooks Android’s Play Store and OEM risks) and B (which risks Play Store rejection via `READ_SMS`), C spikes hardware and policy *first*, then cuts V1 to offline Android MTN MoMo plus cash quick-log.

**2. Biggest blind spot: A**
A pitches a zero-code solo project as "Plaid for Ghana." It ignores every execution constraint (uninstalled tooling, ~12 competing projects, Play Store and OEM kill-switches, unverified Quail traction) while expanding V1 scope (OTA rule engine, redactor, submission queue) and ignoring privacy and regulatory risks of crowdsourced financial SMS and credit-scoring.

**3. What all five missed**
- **Cold-start gap:** Unlike Quail’s `READ_SMS`, `NotificationListenerService` cannot backfill past SMS, giving new users an empty ledger with no starting balance.
- **No-build option:** With ~12 active projects, none ask whether Wally should wait until other projects ship or are cut.
- **Data-loss risk:** Cutting sync without lightweight local backup risks wiping users’ ledgers on phone reset or theft.

### Reviewer (c4, Claude)

1. Strongest: B. It is the most actionable. It keeps the cheap balance-gap detector, starts the Play SMS declaration early, and says to port the Kotlin parser instead of rewriting it in Dart. It also sets a 4-6 week target for putting the app in front of 10 real users, and it ties fixture collection to a "send us this sample" flow. D and C are close. Both want a spike on NotificationListenerService and Play review before building anything.

2. Biggest blind spot: A. It reads the 13-provider ledger as a platform ("Plaid for Ghana") when there are no fixtures for 12 of the 13 providers. It calls the cuts "non-compounding" but keeps the OTA rule engine, redactor and unrecognised queue in V1. It treats credit scoring, B2B SDKs and pan-African expansion as unlocked, but there is no user, no code and no evidence of demand. It also ignores the trust and privacy risk of crowdsourcing financial SMS from beta users.

3. Missed by all five:
- Nobody asks whether the developer should build Wally at all. The question is Wally against finishing Quail, or against the dozen other projects. E touches this but only as "Quail v2".
- Nobody considers a 1-2 week spike or prototype of capture on real Tecno and Infinix phones before cutting scope.
- Nobody sets a kill criterion or timebox, such as a cap on weeks of effort or a retention number that triggers stopping.
- Nobody asks if Quail's Play Store status (released or not, or any SMS declaration history) already answers the permission question.
- Nobody weighs distribution or a monetisation path for a free beta.

### Reviewer (c5, Claude)

1. Strongest: B. It gives an actionable sequence: port the Kotlin parser instead of rewriting it in Dart, start the Play SMS declaration now, ship to 10 users in 4-6 weeks, and keep the balance-gap detector to protect trust. E is a close second for naming the open question of whether Wally is a Quail v2 and for treating the ledger total as the one number that must be right.

2. Biggest blind spot: A. It treats the missing open-banking API as a goldmine and pitches "Plaid for Ghana", credit scoring and a B2B SDK. It has no evidence of demand and ignores the zero code, the solo developer and the unverified Play and iOS paths. Its "beta users as fixture contributors" idea has merit but needs users first. It also keeps the OTA rule engine and redactor in V1, which is the scope bloat the question asks about.

3. All five missed:
- Whether this should be a separate app at all. Only E asks, and it doesn't resolve it.
- Wally's actual edge over Quail, and whether Quail ever had users.
- Any time-boxed kill criteria and an explicit weekly time budget across the dozen projects.
- The Play Store SMS and Financial Features declarations take weeks, and the plan puts capture in M3, after the plumbing.
- Privacy and legal exposure: Ghana's Data Protection Act registration and handling of real financial data.
- Fixture privacy: real SMS carry names and numbers, so the redaction needs care before beta users send samples.

## COUNCIL VERDICT

### Where the Council Agrees
- **Do not build V1 as specified.** Four of five advisors say cut hard. The fifth (Expansionist) also cuts iOS, email, net worth and the HCI gate.
- **"13 providers" is really 1.** Only MTN MoMo has verified fixtures (103, from Quail). By the plan's own "no unverified regexes" rule, Telecel, AT and all 10 banks would ship as a "needs review" queue.
- **iOS capture is a research spike, not a feature.** Apple's own docs list Message triggers as ones that ask before running. Cut iOS from V1.
- **Sync, PowerSync, Supabase, email ingest, the LLM features, net worth, goals and runway mode do not help reach the first real user.** Defer them all.
- **Keep the balance-gap detector.** Silently missed transactions are the one failure that destroys trust in a finance app, and the detector is cheap.
- **Get the app to real Ghanaian users within weeks, not milestones.**

### Where the Council Clashes
- **Spike first, or ship first?** The Contrarian wants a hard gate first: prove NotificationListenerService survives Tecno/Infinix battery killers and clears Play review, or stop. The Executor wants to port Quail and ship to 10 users in 4–6 weeks, with the Play declaration filed in parallel. Gemini reviewers backed the spike and Claude reviewers backed shipping. Both are right about different risks: the spike de-risks the platform, shipping de-risks demand.
- **Flutter or Kotlin?** The Executor and First Principles say reuse Quail's working Kotlin instead of rewriting it in Dart. The others are silent. The only reason for Flutter in the plan is iOS, which the whole council is cutting.
- **Small app or platform?** The Expansionist sees "Plaid for Ghana": a crowdsourced fixture corpus that leads to proof-of-income, SMB bookkeeping and a parser SDK. Every reviewer called this the biggest blind spot, because it has no user, no code and no demand evidence. Its one durable idea is to turn beta users into fixture contributors, and the Executor adopted that too.

### Blind Spots the Council Caught (from peer review)
- **Quail's fixtures don't transfer automatically.** They are SMS bodies read via `READ_SMS`. NotificationListenerService sees notification text, which can be truncated or grouped ("3 new messages"). Even MTN parsing is unverified on Wally's chosen channel.
- **No backfill.** NotificationListenerService only sees alerts from install onward. Quail could scan the inbox, but a new Wally user starts with an empty ledger and no opening balance unless they import a statement.
- **READ_SMS vs NotificationListenerService on Play is unresolved.** One reviewer claims READ_SMS is routinely rejected for finance apps. Play's SMS policy is restricted to core functionality, but the exact standing of SMS-based money management apps, and NotificationListenerService's own review treatment, is **unverified**. It must be checked against the current Play policy pages, not assumed.
- **System-wide Notification Access is a trust barrier.** It exposes WhatsApp, OTPs and everything else, which strangers may refuse.
- **Local-only means data loss.** Cutting sync without a local backup or export means a lost phone wipes the ledger.
- **Privacy law.** Ghana Data Protection Act (Act 843) registration, and PII risk when crowdsourcing SMS samples, even redacted ones.
- **The "don't build it now" option.** With about 12 active projects and no stated timeline, no advisor asked whether Wally should wait, or whether it should simply be Quail v2.
- **No kill criteria.** No timebox or retention bar that would tell the developer to stop.

### The Recommendation
Shrink Wally V1 to **Android-only, MTN MoMo-only, local-first: an accurate ledger, cash quick-log with the cash pool, the balance-gap detector, statement import for backfill, and local export/backup**. The one number that must be right is the ledger total. Build it in **Kotlin as Quail v2**, or justify Flutter explicitly. Flutter's only payoff is iOS, and iOS capture is unproven. Every other provider, sync, iOS, email and AI must be earned by real fixtures and real users. The chairman sides with the Contrarian on order: run a **1–2 week capture spike before writing product code**, because it decides the stack, the capture channel and whether the product is viable at all. Set a kill criterion now: if the spike shows notifications are unreliable on Tecno/Infinix, or 10 beta users aren't still logging after 2 weeks, stop and put the time elsewhere.

### The One Thing to Do First
Add a debug-only NotificationListenerService to Quail, which already reads the same SMS via `READ_SMS`. Run it for one week on a Tecno or Infinix phone, then diff what the notification channel captured against the SMS inbox. That gives you a measured capture rate on Wally's real channel, using ground truth you already have.

### Chairman's Post-Review Addendum (fact-checked after the council ran)
- **Play does have an exception for this case.** Google Play's "Use of SMS or Call Log permission groups" policy lists **"SMS-based money management (for example, apps that track and manage budget)"** as an exception eligible for READ_SMS/RECEIVE_SMS. It is temporary, subject to Play review via the Permissions Declaration Form, and requires that there be "no alternative method" and no sharing of non-financial SMS. A reviewer's claim that READ_SMS is "routinely rejected for finance apps" is therefore overstated. The page says nothing about NotificationListenerService. The spike should compare the two channels rather than assume NotificationListenerService. READ_SMS keeps inbox backfill and matches Quail's fixtures, which closes two of the blind spots above.
- **Errata:** the brief said "60-rule HCI contract". `docs/hci-contract.md` has 51 rule IDs. Advisors repeated the brief's number; the substance of their point is unchanged.

