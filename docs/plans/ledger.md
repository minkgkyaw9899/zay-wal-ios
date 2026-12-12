# Plan: Ledger slice 1 (cost status, daily spend, add and edit expense, my total)

Docs commit: `3931f45` (zaywal-docs branch `docs/spaces-server-handoff`: `features/ledger/{intent,spec}.md`, approved 2026-12-12).
Rules: BUSINESS_LOGIC 5.2, 5.3, 6, 7.2, 7.4, 7.5, 7.9, 13. Scenarios L1 to L11 in `features/ledger/spec.md`.

## Decided
- Slice 1 only: view and add/edit/delete expense, daily totals, my total, member list. Top-up recording is slice 2.
- No server API exists, so iOS runs on a DEBUG-only fake repository, as Spaces did. `LiveLedgerRepository` follows the spec and stays unverified until the server ships.
- Shares, Fund, Advances and status come only from the server (fake computes them with 7.2 and 7.4 to mimic it). The client never splits money in this slice, so no `SplitCalculator` yet.
- `SPECIFIC` allocation, categories, photos, attendance and an offline queue are out. Writes still send a client `id`.

## Screens
Space detail becomes the ledger home: cost status card (red or green, icon plus words, tap opens "why"), my total card (cost, paid in, over by), daily totals list, members list, Invite row (as today). Day screen: that day's expenses, tap to edit, swipe to delete with Undo. Add and edit expense sheet: amount (focused, numeric), "Paid from" Fund or my own pocket, date (default today in the Space timezone), payer (only when needed), note. One glass prominent Save button. Floating add button on the ledger home.

## Code (under `ZayWalIOS/`), as built
- `Core/Money`: `MoneyFormatter` (also holds `MoneyInput`, text to Int, no floating point) and `LedgerCalendar` (Space timezone days). `Currency.minorDigits`.
- `Core/Design`: `MoneyText`, `StatusLabel` (the one place red and green with icon plus words are chosen).
- `Features/Ledger/Model`: `Expense`, `FundingSource`, `ExpenseDraft`, `CycleSnapshot` (cycle, status, me, days), `Member`, `LedgerError`.
- `Features/Ledger/Data`: `LedgerRepository`, `LiveLedgerRepository`, `FakeLedgerRepository` (DEBUG, seeded top-up of 100,000), `makeLedgerRepository`. Debug always uses the fake until the server ships the endpoints, `ZAYWAL_LIVE_LEDGER=1` switches to live.
- `Features/Ledger/ViewModel`: `LedgerViewModel` (also holds members), `DayViewModel`, `ExpenseEditorViewModel`.
- `Features/Ledger/View`: `CostStatusCard`, `DayView`, `ExpenseEditorView`, `ExpenseRow`, `MembersView`, `LedgerError+Message`. The my-total and daily-spend sections live inside `SpaceDetailView` (no separate `LedgerHomeView`), the add button is a toolbar `+`.
- Version conflict: the client refetches the day to get the latest expense (APIClient drops `details`).
- `Localizable.xcstrings`: en and my. Vietnamese is not shipped in the app yet.

## Protected changes
None expected. No entitlement, ATS, Info.plist key or dependency.

## Risks
Money code, human review required. API shape is unverified against a server and could drift from Android. Real data is always red until slice 2. Amount input must never go through `Double`. USD as cents is a `[DEFAULT]` in the spec.

## Out of scope
Top-up, attendance, SPECIFIC split, categories, photos, close and reopen, offline queue, notifications, audit feed.

## Verification
Build with zero warnings from our code, paste output. No automated tests (decided), say so plainly. Simulator on the fake: L1 to L11 as applicable (L4, L7, L9 on fake behaviours), empty state, add in 3 taps, edit, stale edit, delete and Undo, Viewer sees no add button. Light and Dark, largest Dynamic Type, Burmese. Agents: `ledger-reviewer` (money), `ui-reviewer`, then `verifier`.

## Slice 1.1 (added 2026-12-12 on the product owner's request, spec section "Slice 1.1")
- **Date picker** on Daily spend: a compact `DatePicker` limited to the open cycle opens that day, even with no expenses.
- **Top-up (collector only):** `TopUp`, `TopUpDraft`, repository `topUps` and `recordTopUp`, `TopUpEditorViewModel`, `TopUpsView` (list) and `TopUpEditorView` (member, amount, date). A "Fund" section on the Space screen shows what was collected and a Record top-up button for collectors. The fake replays top-ups and expenses in time order (R-FUND-3).
- **Day detail:** `DaySummary` (total, present count, per person, per-member share and presence), `DayView` shows the summary, the expenses and a "Who was there" list with a present toggle (Owner and Editor). Per-person is informational, the cycle share stays person-days (7.2). The fake now splits the cycle by person-days with largest remainder.
- Risks: per-person for a day differs from the cycle share by design, the footer says so. Attendance changes move everyone's share, always show the server's new numbers.
