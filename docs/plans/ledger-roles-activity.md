# Plan: Roles without collector, Owner-only top-up and delete, Activity log tab

Docs commit: `e0b51b6` (zaywal-docs). Status: **APPROVED 2026-12-14.** Step 1 built. Steps 2 to 4 built and under review.
Source: server owner decisions relayed by the server session (cross-session message, 2026-12-14). A handoff file with the full API contract is still to come.

## Blocking dependencies (must clear before the matching step starts)
1. **CLEARED (BUSINESS_LOGIC 0.11 now has the owner decisions, uncommitted in zaywal-docs).** Was: `BUSINESS_LOGIC.md` out of date. It still defines collectors (3.2, R-EXP-2, permissions table at 3.3) and the role name Viewer. The constitution says shared docs win on business rules, so the docs must change first (or the owner confirms in writing that they have). Needed edits: remove 3.2, Owner-only top-up, Editor delete needs approval, Owner deletes directly, FUND payer rule, role names.
2. **CLEARED: the wire value stays `viewer`, only the label is Reader.** Was: the server says "Reader". iOS uses `viewer` (`SpaceRole`). Confirm the JSON string from the handoff file before renaming.
3. **Activity API contract:** now in `features/ledger/activity.md` and `handoff/MOBILE_LEDGER_API_INTEGRATION.md` (server branch, dev only). Was provisional. Shape below is provisional.

## Decided (from the server owner)
- Roles are Owner, Editor, Reader only. Collector is removed everywhere.
- Only the Owner records a top-up.
- Owner deletes an expense directly (recorded in the activity log). Editor delete needs approval from another Editor or the Owner, but the requests API for that ships later. Until then, Delete is shown to the Owner only.
- Editors add, edit, set any member's attendance and pay on someone's behalf. Readers edit nothing.
- Status "over" is red when Advances are above the Fund.
- Activity log: one screen per Space, new tab before Settings, readable by every member including Reader. It shows who did what kind of action and when. No title, amount or note.

## Steps (each is a small PR, in order)

### Step 1: Activity log tab (additive, can start first)
- API (provisional): `GET /v1/spaces/{id}/activity?limit=30&cursor=`, limit 1 to 50, newest first, last 12 months. `data: { items: [{ id, actor: { id, displayName }, action, at }], nextCursor }`.
- Actions (closed list): expense.create, expense.update, expense.delete, expense.restore, topup.create, attendance.set, balance.reset, space.rename, member.join, member.leave, member.remove, member.role_change, space.transfer_ownership, request.create, request.approve, request.reject, request.cancel. Any other code decodes to `.unknown` and shows a generic "did something" line.
- Code:
  - `Features/Ledger/Model/Activity.swift`: `ActivityItem`, `ActivityAction` (with `.unknown`), `ActivityPage`. Decoding must never throw on an unknown action.
  - `LedgerRepository`: `activity(spaceID:limit:cursor:)`. Live and DEBUG fake (fake data only).
  - `Features/Ledger/ViewModel/ActivityViewModel.swift`: `@Observable`, cursor paging, load more at the end of the list, refresh bumps with `refreshCount`.
  - `Features/Ledger/View/ActivityTab.swift`: plain list, one row per item, "Aye added an expense" style sentence built from format strings per action (no concatenation), time in the Space timezone via `LedgerCalendar`. Empty state says what the log is. Error says what happened and what to do. Pull to refresh.
  - `LedgerTab`: add `.activity` before `.settings`; `LedgerTabStrip` unchanged otherwise (already scrolls).
- Privacy: log rows carry names only. No amounts or titles on screen, none in logs or previews beyond fake data.
- Strings: en and my in `Localizable.xcstrings`, one key per action sentence, plural-safe.

### Step 2: Verify over is red
- `StatusLabel` already uses `Token.over` and `LedgerSummary.Status.isOver` is `over > 0`. Re-check against the server's final field semantics in the handoff file. Likely no code change. Screenshot Light and Dark with a seeded over case.

### Step 3: Remove collector (blocked on docs and wire value)
- Delete `isCollector` from `Member` and `SpaceMember`, the "Collector" mark in `MemberIdentity`, and `isCollector` plumbing in `FakeLedgerRepository`.
- `ExpenseEditorViewModel`: remove `collectors`, `payerMustBeCollector`, collector auto-pick. The payer choice follows the new server rule (to confirm in the handoff: any member, for Editors paying on behalf). Remove `LedgerError.collectorRequired` and its message once the server drops `collector_required`.
- Copy cleanup: `PeopleTab`, `TopUpsView`, `BreakdownView`, `TransferOwnershipView` ("You stay a collector"), `LedgerError+Message` forbidden text. Rewrite as Owner-only top-up wording.
- Rename `SpaceRole.viewer` to `reader` (case, label "Reader", `MemberDetailView`, `FakeMembershipRepository`, `MembershipViewModel`) with the wire value from the handoff.

### Step 4: Permissions in the UI
- `SpaceRole`: add `canRecordTopUp` (Owner only) and `canDeleteExpense` (Owner only for now, with a comment that it widens when the requests API ships). Keep `canEditExpenses` (Owner, Editor).
- `LedgerViewModel`: replace `isCollector` with `space.role.canRecordTopUp`. Gate the top-up buttons in `PeopleTab` and `TopUpsView`.
- `DayView` and `DailyTab`: hide swipe delete and Undo-offer for non-Owners. Editors can still add and edit.
- Confirm attendance for any member and pay-on-behalf are enabled for Editors, disabled for Readers. The server still enforces everything (R-ROLE-3).

## Out of scope
Requests flow for Editor delete (later server step). Offline queue changes. Any server code.

## Verification
Build with the CLAUDE.md command and paste output. In the simulator, check as Owner, Editor and Reader: activity tab (empty, paged, unknown action, error), top-up and delete visibility per role, over status red. Light and Dark, largest Dynamic Type, English and Burmese. Run `verifier`, `ledger-reviewer` (steps 3 and 4) and `ui-reviewer` (steps 1, 3, 4). No automated tests exist for this app.

## Risks
Money and permission code, human review required. Provisional API shape could drift, so keep decoding tolerant. Removing `isCollector` is a breaking decode change if the server still sends it (ignore extra keys, make sure none is required). Owner-only delete is stricter than the final rule, so Editors lose delete temporarily by design.
