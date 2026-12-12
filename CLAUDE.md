# ZayWal iOS

Native SwiftUI iOS app for ZayWal, a shared-household expense ledger. Workspace-only: do not copy this file to other platform repos.

@CONSTITUTION.md

## Read first
Shared docs live in the separate repo `../zaywal-docs/` (pull it before planning):
- `../zaywal-docs/BUSINESS_LOGIC.md`: what the app does (shared with Android and server)
- `../zaywal-docs/SDLC.md`: how we work (shared)

## Commands
Run from the repo root. Simulator: `iPhone 18 Pro Max`.

- Build: `xcodebuild -project ZayWalIOS.xcodeproj -scheme ZayWalIOS -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' build`
  Healthy: ends with `** BUILD SUCCEEDED **`, zero warnings from our code.
- Tests: **none for now** (decided: small app, focus on the app). Do not add a test target unless asked.
- Open: `open ZayWalIOS.xcodeproj`

## Verifying your work
Run the build and paste the output. Then run the app in the simulator and exercise the changed flow. For UI changes, screenshot Light and Dark and check the largest Dynamic Type size. Run the `verifier` agent before reporting done. State plainly that no automated tests exist.

## Layout
- `ZayWalIOS/` app source (`MyApp.swift` entry). Currently a starter template.
- `docs/plans/` per-feature `plan.md` for this repo (create when first needed). Shared docs are in `../zaywal-docs/`.
- `.claude/agents/` subagents. `.claude/skills/` Swift skills (symlinks into `.agents/skills/`).

## Things Claude gets wrong
(Add a line each time a mistake happens twice.)
- Using `Double` or `Decimal` for money. It is `Int`.
- Hardcoding colours or strings in views. Use tokens and String Catalogs.
- Glass on content or glass on glass.
- Adding an ATS exception or disabling TLS checks "to test". Never.
