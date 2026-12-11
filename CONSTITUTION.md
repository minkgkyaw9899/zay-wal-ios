# ZayWal iOS Constitution

Scope: **this iOS workspace only.** Not shared with Android or server. Shared files live in the separate repo `../zaywal-docs/`: `BUSINESS_LOGIC.md` (what the app does) and `SDLC.md` (how we work). If this file conflicts with them on business rules, they win. On iOS design and engineering, this file wins.

Items marked **[DEFAULT]** are recommendations awaiting approval (see Open decisions).

Note: the asset names `BrandPrimary` and `Divider` avoid clashes with Apple's generated `primary` and `separator` symbols. In Swift use `Token.primary` and `Token.separator`.

## 1. Product in one line

ZayWal is a shared-household expense **ledger, not a wallet**. No money moves in the app. Collectors hold cash and the app records, calculates and notifies. Never write UI copy, code names or flows that imply in-app payment, wallet balance, or bank-grade guarantees.

## 2. Stack

- Native **SwiftUI** only. No UIKit unless a system capability has no SwiftUI API, and then wrap it narrowly.
- Xcode 27.2, Swift, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (already set). Strict concurrency: no data races, no `@unchecked Sendable` without a written reason.
- Observation (`@Observable`), `async/await`, `URLSession`. No Combine for new code, no `ObservableObject`, no `NavigationView`.
- **No automated tests for now** [DECIDED]: this is a small app and the focus is the app itself. This overrides the test requirements in `SDLC.md` for iOS only. If tests are added later, use Swift Testing. The server stays the authority for money numbers.
- No third-party dependency without approval. Each one is a supply-chain risk and needs SCA scanning.
- Deployment target is **iOS 27.2** [DECIDED].

## 3. Design: Liquid Glass

Goal: clean, calm, obvious. A first-time user should record an expense without instructions.

**Liquid Glass rules**
1. Glass is for the **navigation and control layer** floating above content: tab bar, toolbars, sheets, floating action buttons, chips. **Never** for content: no glass list rows, cards full of numbers, or text-heavy panels.
2. Use system containers first (`TabView`, `NavigationStack`, toolbars, sheets). They adopt glass automatically. Do not paint custom backgrounds behind them.
3. Custom glass: `.glassEffect(...)`, grouped in `GlassEffectContainer`. Buttons: `.buttonStyle(.glass)` and `.glassProminent` for the single primary action.
4. Never stack glass on glass. One glass layer per region.
5. Rely on system behaviour for Reduce Transparency, Increase Contrast and Reduce Motion. Do not override it. Test all three.
6. Text over glass must keep 4.5:1 contrast against the worst background it can scroll over.

**Colour tokens.** Defined once as semantic colour sets in the asset catalog with Light and Dark variants. Views use token names only, **never hex literals**. Contrast ratios below were computed against the stated background.

| Token | Light | Dark | Use |
|---|---|---|---|
| `BrandPrimary` | `#0A6CFF` (4.56 on white) | `#4C9AFF` (6.52 on surface) | Primary action, selected state, links |
| `OnPrimary` | `#FFFFFF` | `#000000` | Text on primary fills |
| `Background` | `#FFFFFF` | `#000000` | Screen base |
| `Surface` | `#F4F6FA` | `#111318` | Cards, grouped rows |
| `SurfaceRaised` | `#FFFFFF` | `#1A1D24` | Sheets, popovers |
| `TextPrimary` | `#0B0B0F` (19.6) | `#F5F7FA` (19.6) | Body and titles |
| `TextSecondary` | `#5B6270` (6.1) | `#9AA3B2` (7.3) | Captions, hints |
| `Divider` | `#E3E7EE` | `#262A33` | Dividers |
| `Within` (green) | `#0F7F44` (5.1) | `#3DD68C` (9.9) | Spent within available money |
| `Over` (red) | `#D92D20` (4.8) | `#FF6B60` (6.7) | Over by an amount, destructive |
| `Caution` (amber) | `#B45309` (5.0) | `#FBBF24` (11.1) | Reserved for the optional 90% warning (BUSINESS_LOGIC 16.3). Not used until decided. |

Why dark is `#4C9AFF` and not the light blue: the light primary only just passes AA on white and looks heavy on black, so dark mode lifts it for contrast and calm. Dark `Background` is true black to match the brief's black and white base and to save battery on OLED, with `Surface` steps for depth.

**Cost status (BUSINESS_LOGIC 7.5)** is the most important visual in the app.
- `Over`: red, icon `exclamationmark.triangle.fill`, words "Over by 20,000". `Within`: green, icon `checkmark.circle.fill`, words "20,000 left".
- **Colour is never the only signal.** Always icon plus words.
- Exactly equal counts as green with 0 left.

**Typography.** System font (SF) with Dynamic Type for all text, up to the largest accessibility sizes. No fixed font sizes. Money uses `.monospacedDigit()` so columns align. Myanmar script needs extra line height: never clip, never set fixed heights on text.

**Layout and UX**
- One primary action per screen. Everything else is secondary.
- Common tasks short: add an expense in 3 taps or fewer for the default case (FUND, SHARED, today, me as payer, since those are the defaults).
- Show **why** a number is what it is. Any amount a member must pay opens the breakdown from 7.5 (cost, paid in, over by, extra, please pay).
- Plain words, no accounting jargon. "Over by" and "Left", not "deficit" or "Advance outstanding". Explain Advance in one sentence where it appears.
- Every empty state says what this is and offers the next step. Every error says what happened and what to do.
- Destructive actions use a confirmation that names the thing. Expense delete offers undo.
- Touch targets at least 44 x 44 pt. Haptics for confirmations only, sparingly.
- Light and Dark both first-class. Test every screen in both, at the largest Dynamic Type, in Burmese, English and Vietnamese.

## 4. Money and domain rules (non-negotiable)

- Money is `Int` whole kyat (or the space currency's smallest unit). **Never `Double`, `Float` or `Decimal`.** Never stored or computed in floating point.
- The **server is authoritative** for shares, balances, dues, Fund, Advances and cycle snapshots (BUSINESS_LOGIC 13). The client may **preview** only, using one shared pure function, and must show the server's number once known. A preview that disagrees with the server is a bug in the client.
- No rounding up for cash. Amounts are exact. Shares use the largest-remainder rule in 7.2 and must sum exactly to the cost.
- One `MoneyFormatter` and one `SplitCalculator`. No ad hoc formatting or arithmetic in views.
- Days are evaluated in the **space timezone**, not the device timezone. Store and send UTC.
- Offline entries carry a client-generated UUID for idempotency (13). Retry must never duplicate.
- Edits send the record version. A stale edit shows the latest data and asks the user, never overwrites silently.
- Roles and collector status come from the server. UI hides actions the user cannot do, but the server is the enforcement (R-ROLE-3).
- Acceptance scenarios (BUSINESS_LOGIC section 17) are checked by hand in the simulator with the `verifier` agent, citing scenario numbers.

## 5. Security and privacy

- Tokens only in the **Keychain**. Never `UserDefaults`, files, logs or the repo.
- **No hardcoded secrets or API keys.** Environment config comes from build configuration files kept out of git, and secrets stay on the server.
- TLS always. **Never** add App Transport Security exceptions, disable certificate validation, or bypass auth, not even for local testing. Use a properly trusted dev certificate or a staging environment instead.
- Logs, analytics and crash reports must not contain names, amounts, attendance, invite tokens or photos. Redact by default.
- Receipt photos: strip location EXIF before upload, show via short-lived signed URLs, never cache publicly.
- Invite links and deep links are untrusted input. Validate, never act without the user's confirmation.
- Use fake data in previews, tests and screenshots. Before sharing any real household data outside the team (including to an AI tool), check with Legal or the Data Protection lead.
- If a secret is ever pasted into a chat or committed, stop and rotate it immediately.

## 6. Architecture **[DEFAULT]**

- Feature folders: `Features/<Feature>/{View, ViewModel, Model}`, shared code in `Core/{Design, Networking, Money, Storage}`.
- Views are dumb. Logic lives in `@Observable` view models, which depend on **protocols** (repositories) so tests inject fakes.
- Networking in one `APIClient` (async, typed errors, no force unwraps). Offline queue is persisted (SwiftData) and replays with UUIDs.
- Design tokens and reusable components (`PrimaryButton`, `StatusBanner`, `MoneyText`, `MemberRow`) live in `Core/Design`. A repeated view is extracted on its second use.
- Navigation with `NavigationStack` and typed routes. Deep links (invite) route through the same.
- Remove unused code. No dead flags, no commented-out blocks.

## 7. Localization

Burmese (Myanmar Unicode, never Zawgyi), English, Vietnamese. String Catalogs only, no hardcoded user-facing strings, no concatenated sentences (use format strings and plurals). Currency and number formatting via the formatter, locale-aware. Date and time shown in the space timezone.

## 8. How we work here

1. **Plan before code.** Start in plan mode with `intent.md` and `spec.md` (shared folder). The approved plan is committed as `docs/plans/<slug>.md`, citing the `zaywal-docs` commit SHA it was written against. No implementation without it. If the work departs from the plan, update it in the same commit.
2. **Verify before "done".** Run the build (see `CLAUDE.md`) and paste the real output, then run the app and exercise the change. For UI, screenshot Light and Dark and compare with the mock.
3. **Bugs:** reproduce in the simulator first, write the steps in the PR, then fix and confirm the same steps pass.
4. **Small PRs** that link intent and spec, with evidence attached. Money and permission code is always human-reviewed.
5. **Use the Swift skills** in `.claude/skills` (`swiftui-pro`, `swift-concurrency-pro`, `swiftdata-pro`, `swift-testing-pro`) when writing or reviewing the matching code.
6. **Use the subagents** in `.claude/agents`: `verifier` before reporting done, `ledger-reviewer` for any money, split or permission change, `ui-reviewer` for any screen change.
7. **Protected, ask first:** `*.xcodeproj` settings, entitlements, `Info.plist` privacy and ATS keys, signing, dependencies, and anything under `xcuserdata`.
8. When Claude makes the same mistake twice, add it to `CLAUDE.md`.

## 9. Open decisions

1. Architecture in section 6 is a recommendation. Confirm or replace in the first plan.
2. Git hygiene: `xcuserdata` is tracked and there is no `.gitignore` yet.
3. Amber warning at 90% spent (BUSINESS_LOGIC 16.3).
