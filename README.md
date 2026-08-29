# Budget Guard

A real-time grocery budget tracker for iPhone. Set a ceiling before you walk in, log items as
they go into the cart, and see what's left at a glance — with the total turning amber and then
red as you approach the limit.

Built for Indian grocery shopping: prices are MRP and already include GST, so the total is
simply the sum of what's in the cart. There is no tax estimator.

## Status

**Phase 1 complete** — single-trip tracker with manual and weight-based entry.

| Phase | Scope | State |
|---|---|---|
| 1 | Trip ceiling, manual entry, weight-priced produce, running total, warning states, undo | ✅ Done |
| 2 | Live Activity + Dynamic Island running total | Next |
| 3 | Price-tag OCR, barcode scanning | Planned |

Beyond Phase 3, three things are on the roadmap but deliberately uncommitted until the app has
earned them: history and spending trends; CloudKit sync with shared family carts (which needs a
paid Apple Developer membership even to develop against); and receipt reconciliation, scanning
the paper receipt after checkout to match it against what was logged.

## Requirements

- Xcode 26+, iOS 17+ deployment target
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) — the
  `.xcodeproj` is generated, not committed

## Getting started

```bash
xcodegen generate && open BudgetGuard.xcodeproj
```

Re-run `xcodegen generate` after adding or removing source files.

## Layout

- `BudgetGuardCore/` — a local Swift package holding all pure logic (`Money`, `BudgetStatus`).
  It imports neither UIKit nor SwiftData, so its tests run in under a second without a
  simulator. Phase 3's price-tag parser lands here too.
- `BudgetGuard/` — the app: SwiftData models under `Domain/`, screens under `Features/`.
- `BudgetGuardTests/` — SwiftData model tests against an in-memory container.
- `BudgetGuardUITests/` — a thin smoke suite over the start → add → finish flow.

## Design notes

**Money is never a `Double`.** Every amount is integer paise in `Money`. A cart of
floating-point prices drifts, and a budget app that quietly disagrees with the register is
worse than no app.

**The running total is always derived**, never stored. `Trip.spent` sums its line items on
every read, so the number on screen cannot fall out of step with the list beneath it.

**Manual entry is the primary flow**, not a fallback. The price field opens focused on a
decimal pad; adding an item is about three seconds one-handed. Scanning arrives in Phase 3 as
an accelerator on top of this, never a replacement for it.

**Weight mode is first-class.** Loose vegetables and fruit are a large share of an Indian
grocery trip, so entering `₹47.50/kg` and `730 g` is a built-in path rather than mental
arithmetic done in the aisle.

**Models are sync-ready even though nothing syncs yet.** Client-generated `UUID`s, `modifiedAt`
timestamps, integer money, and no `@Attribute(.unique)` cost nothing now and keep the CloudKit
roadmap open without a migration.

## Tests

```bash
cd BudgetGuardCore && swift test
```

```bash
xcodebuild test -project BudgetGuard.xcodeproj -scheme BudgetGuard -destination 'platform=iOS Simulator,name=iPhone 17'
```

The camera features in Phase 3 will need a physical iPhone — `DataScannerViewController` is
unavailable in the simulator.
