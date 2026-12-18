# Plan: Ledger slice 1 (cost status, daily spend, add and edit expense, my total)

Docs commit: `e4e5555` (zaywal-docs branch `docs/spaces-server-handoff`: `features/ledger/{intent,spec}.md`, approved 2026-12-12).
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

## Slice 2 (2026-12-14): top tabs, daily filter, quick add, history
Spec: `features/ledger/spec.md` "Slice 2". Rules: BUSINESS_LOGIC 0.8 sections 6.6, 6.7.
Decided with the product owner: filter = period plus who paid. History weekly = billing cycles, monthly and yearly = calendar in the Space timezone, month and year are totals only.

### Screen
`SpaceDetailView` keeps the cost status card on top, then a scrollable top tab strip with four tabs (Daily, People, History, Settings; a horizontal strip so Burmese labels and large Dynamic Type never clip), then the tab content. Invite lives in the Settings tab. Toolbar `+` (add expense) stays the single primary action.
1. **Daily spend:** filter bar (Period menu, Paid by menu, active filters shown as chips with a clear button), "Open a day" date picker, one row per day with total and a trailing `+` (44 pt, Owner and Editor only) that opens the add sheet for that day. Filtered total shown above the rows.
2. **Top-ups and people:** Fund (collected, Record top-up for collectors), my breakdown link, people rows (cost, paid in, over or left with icon plus words), top-ups list.
3. **History:** Weeks / Months / Years switch, rows with total cost, top-ups, expense count, red or green status for cycles. Cycle rows open `CycleDetailView` (status and each member's share). Pagination by `nextCursor`.

4. **Settings:** Space info (name, currency, timezone, cycle length, collection day, my role), Members (name, role, Collector mark, no email), Invite members (reuses `InviteView`), Leave space (hidden for the Owner, who sees why), Delete space (Owner only): loads `delete-check`, lists every blocking reason, confirmation names the Space and needs its name typed. Later: rename, roles and collectors, ownership transfer, archive.

### Code
- `Features/Ledger/Model`: `DayFilter` (period, payer), `HistoryPeriod`, `HistoryRow`, `DayList` (items, total).
- `Features/Ledger/Data`: `LedgerRepository` gains `days(spaceID:from:to:payerID:)`, `history(spaceID:period:cursor:)`, `cycleDetail(spaceID:cycleID:)`, `deleteCheck(spaceID:)`, `deleteSpace(spaceID:confirmName:)`, `leaveSpace(spaceID:)` (these three live on `SpaceRepository` since they act on the Space; fake and live). Live and fake. The fake seeds six closed cycles across months and one year back, generated from fake data only.
- `Features/Ledger/ViewModel`: `LedgerViewModel` tab state, `DailyViewModel` (filter, rows, quick add target), `HistoryViewModel`.
- `Features/Ledger/View`: `LedgerTabs`, `DailyTab`, `PeopleTab`, `HistoryTab`, `FilterBar`, `HistoryRow` view, `CycleDetailView`, `SettingsTab`, `DeleteSpaceView`, `DeleteBlockedReason+Message`. After delete or leave the app pops to Home and refreshes the list. Existing sections move out of `SpaceDetailView` into these.
- Strings: en and my. Reuse `MoneyText`, `StatusLabel`, `MoneyFormatter`. No new colours.

### Risks
- Server has none of these endpoints, same as before: fake only, live unverified.
- A filter shows partial totals next to the unfiltered status card. The filtered total is labelled so it is never read as the week total.
- Month totals can differ from the sum of cycles (R-HIST-4). The History footer says so.
- Large history lists: paged, no client math on money.
- Delete is destructive and hard to undo: server is the gate, UI only mirrors `delete-check`. Fake never really deletes anything outside memory. Real data must not be used to test it.
- Leave and delete have no server yet (fake only).

### Verification
Build with zero warnings, paste output. No automated tests (decided). Simulator on the fake: four tabs, filter by period and payer, empty days, quick add on yesterday, History weeks, months, years, cycle detail, Settings (info, members, invite, leave, delete blocked and allowed), Viewer view. Light and Dark, largest text, Burmese. Agents: `ledger-reviewer`, `ui-reviewer`, then `verifier` (told not to disturb the user's simulator).

## Slice 3 (2026-12-14): calendar months, running balance, reset, History range filter
Spec: `zaywal-docs/features/ledger/spec.md` "Slice 3", BUSINESS_LOGIC 0.9 (docs commit `412d0f9`). Supersedes every cycle part above.
- **Decided by the product owner:** no weekly cycles. Calendar month is the unit. The balance is the running total of all top-ups against all spending since the last reset, red when over. Manual Owner-only Reset balance (forgives credits and debts). Edit window is this month and last month, never before the last reset. History is a date range with Group by week, month or year.
- **Code:** `LedgerSummary` replaces `CycleSnapshot`. `LedgerRepository` now has `summary(month:)`, `members(month:)`, `history(from:to:group:)` and `resetBalance`. New views: `DateRangeSheet` (shared by Daily and History), `MonthDetailView`, `ResetBalanceView`. Removed `CycleDetailView`, `cycleLengthDays` and `collectionDay`. Errors `period_locked` and `date_in_future` replace the cycle ones.
- **Fake:** real entries from last month on, an invented stable pattern for about three years before it (History only). Reset hook: any non-empty name.
- **Risks:** server contract is new, so the Live repository is unverified. A reset forgives money and cannot be undone. The "Last month" Daily view and month detail for old months are read-only. Burmese strings need native review. No Vietnamese.
- **Verification:** build, then hand-check scenarios 17.24 to 17.28 in the simulator. No automated tests (decided).

## Slice 4 (2026-12-14): rename, roles, removal, requests, ownership transfer
Spec: `zaywal-docs/features/spaces/spec.md` "Slice 4", BUSINESS_LOGIC 0.10 (docs commits `819be8a` to `1b61fb0`). Built.
- **Decided by the product owner:** Owner renames and changes others' roles without approval. Any member lowers their own role without approval, nobody raises their own. The Owner cannot lower their own role, only transfer ownership. Removal needs a strict majority of voters (Owner can block). Deleting a space needs the Owner's request plus every other member's approval within 7 days. A Requests list in Settings shows what needs my vote.
- **Code:** new `Features/Spaces/Model/SpaceRequest.swift` (request, vote, status), `SpaceRepository` gains `rename`, `setRole`, `createRequest`, `requests`, `vote`, `cancelRequest`. New views `MemberDetailView` (change role, remove), `RequestsView` and row, `RenameSpaceView`, `TransferOwnershipView`. `DeleteSpaceView` now sends a request instead of deleting. Fake repository mimics voters, majority, Owner block and expiry (fake people, no real data).
- **Risks:** server contract is new and unverified. Removal and deletion are consequential, so every confirmation names the person or space. A rename changes the name the delete confirmation needs. Burmese needs native review, no Vietnamese.
- **Verification:** build, then hand-check scenarios 17.29 to 17.33. No automated tests (decided).

**As built (differences from the first plan):**
- `MembershipRepository` also owns `deleteCheck` and `leave`, because the server has none of these yet. Debug uses `FakeMembershipRepository`, `ZAYWAL_LIVE_MEMBERSHIP=1` tries live. `SpaceAdminViewModel` was removed, `MembershipViewModel` replaces it.
- Deleting a space no longer asks to type the name. The button opens an alert that names the Space. In a space with one member nobody needs to approve (BUSINESS_LOGIC 9.2a). Reset balance still asks for the typed name.
- Leave, transfer, lower role, removal and approve confirmations are centered alerts, not confirmation dialogs (a dialog anchored to the wrong row on large phones).
- Request ids are kept only across a lost connection and freed after any server answer.
- Expense-delete approvals refresh the ledger using the server's summary and member totals. Handle both a local approval and one discovered when reloading requests. Reopening the list with the same approval should not cause another refresh. Contract: `MOBILE_LEDGER_API_INTEGRATION.md` at docs commit `8b750c6`.
- During live verification the ledger and request lists exposed a shared URL construction issue. Keep the query separate from the route path, preserving percent-encoded pagination cursors.
- Languages: English and Burmese only (no Vietnamese).
- Handoff prompts for the other teams: `zaywal-docs/handoff/SERVER_LEDGER_PROMPT.md`, `ANDROID_LEDGER_PROMPT.md`.
