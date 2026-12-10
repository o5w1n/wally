# Wally — Project Task Tracker

## Specification (Done)
- [x] V1 design spec, rescoped 2026-12-10 after the LLM Council review: Android-only, MTN MoMo-only, offline, Flutter (`docs/superpowers/specs/2026-12-10-wally-design.md`)
- [x] Council report and transcript (`docs/council/`)
- [x] Original larger scope archived (`docs/archive/2026-12-10-original-scope/`)
- [x] Milestone 1 plan (`docs/superpowers/plans/2026-12-10-milestone-1-bootstrap-and-parser.md`)
- [x] Models addendum and HCI contract rewritten to the V1 scope

## Milestone 1: Bootstrap & Pure-Dart Parser
- [x] Task 1: Toolchain, git, skeleton, project `CLAUDE.md`
- [ ] Task 2: Exact integer `Money`
- [ ] Task 3: Models, `ParserRegistry`, `OtpPromoGuard`
- [ ] Task 4: Quail fixtures + `MtnMomoParser` (all 103 passing)
- [ ] Task 5: `AlertRedactor`
- [ ] Task 6: Offline `QuickLogParser`

## Later Milestones (planned one at a time)
- [ ] M2: Capture on a real phone (Flutter app, Drift, `IngestionPipeline`, Kotlin `SmsBridge`, onboarding). Dogfood for one week. File the Play SMS declaration and Financial Features form.
- [ ] M3: Daily loop (headless live-prompt spike, Today, Activity, To Sort, quick-log, cash pool, budget)
- [ ] M4: Mascot and polish
- [ ] M5: Release (privacy policy, Data Protection Commission registration, closed testing, production)
