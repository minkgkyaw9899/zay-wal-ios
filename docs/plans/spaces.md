# Plan: Phase 2, Home and Spaces (create, invite, join by QR or link)

Docs commit: `e466ce4` (zaywal-docs `develop`: `features/spaces/{intent,spec}.md`, `api/CONVENTIONS.md` 0.3, `BUSINESS_LOGIC.md` 0.6).
Rules: BUSINESS_LOGIC 3, 5.1, 8, 14. Scenarios S1 to S11 in `features/spaces/spec.md`.

## Decided
- Invite link `zaywal://join/<token>`, same text in the QR. Universal Links later (needs a domain).
- Create form: name and currency. **Currencies: MMK and USD only** (VND dropped by the user on 2026-12-11, the spec still lists VND and needs a one-line follow-up). Timezone comes from the device. Cycle 7 days and Sunday are server defaults.
- New members join as Editor, join needs a tap after a preview, max 20 members.
- Server has no Spaces yet, so iOS runs on a DEBUG-only fake repository. `LiveSpaceRepository` follows the spec and stays unverified until the server ships.

## Screens
Home (list, empty state, `+` menu, profile menu with Log out), Create space sheet, Join sheet (scan or paste, then preview and Join), minimal Space detail, Invite sheet (QR, share, copy, new invite).

## Code (under `ZayWalIOS/`)
- `Core/Networking`: `APIClient` gains `GET`. New `AuthenticatedClient` adds the bearer token, on a 401 refreshes once through `SessionStore.refreshSession()` (single flight) and retries once, otherwise ends the session. HTTP 401 with `token_*` becomes `AuthError.unauthorized`, 410 stays `sessionExpired`. Unknown error codes become `AuthError.rejected(code)`.
- `Features/Spaces/Model`: `SpaceSummary` (named so it does not clash with the `Space` spacing scale), `SpaceRole`, `Currency`, `Invite`, `InvitePreview`, `JoinResult`, `InviteLink` (strict parser), `SpaceError`.
- `Features/Spaces/Data`: `SpaceRepository`, `LiveSpaceRepository`, `FakeSpaceRepository` (DEBUG), `makeSpaceRepository`.
- `Features/Spaces/ViewModel`: `HomeViewModel`, `CreateSpaceViewModel`, `JoinViewModel`, `InviteViewModel`.
- `Features/Spaces/View`: screens above, `QRCodeView` (CoreImage), `QRScannerView` (VisionKit `DataScannerViewController`, the one narrow UIKit wrapper, with paste fallback).
- `Core/Session/InviteInbox`: pending token in memory only, kept across login, cleared on logout.
- `Localizable.xcstrings`: en and my.

## Protected changes (approved with the plan)
`NSCameraUsageDescription` (build setting) and `CFBundleURLTypes` for `zaywal` (`Config/Info.plist`). No entitlement, no ATS change, no dependency.

## Fake tokens for manual tests (43 characters each)
`A` x43 valid, `B` x43 expired, `C` x43 space full, `D` x43 already a member, anything else invalid.

## Risks
Invite token is a bearer secret and a custom scheme can be claimed by another app, so a token alone grants nothing (preview, then tap). Never log or persist tokens. The simulator has no camera, so scanning is tested on the iPhone 17. Live path unverified until the server ships.

## Out of scope
Expenses, member list and roles, approve new members, join notifications, invite revoke UI, Universal Links, leaving and removal.

## Verification
Build (simulator and device) with zero warnings from our code. No automated tests (decided). Simulator on the fake: empty state, create, list, invite, join (valid, expired, invalid, member, full), `xcrun simctl openurl booted zaywal://join/<token>` signed in and signed out, Light and Dark, largest text, Burmese. iPhone 17: camera prompt, scan a QR from the Mac screen, deny camera and paste. `verifier` and `ui-reviewer` agents (at most 5 in total).

## UI revisions after device testing
- Navigation: system tab bar with Home and Profile (Liquid Glass). Home header is the "ZayWal" wordmark, no "My spaces" title.
- Profile: cards with a value and `>` open detail screens (Profile, Language, Theme). Language and Theme use radio lists. Log out sits at the bottom and its confirmation is anchored to the button.
- Theme: System, Light, Dark, stored in `AppStorage`, applied with `preferredColorScheme`.
- Join: Telegram-style scanner. A big frame searches, then springs onto the QR, turns green and follows it. Flashlight button. Paste button removed.
- Home shows a skeleton while the list loads.
- Language change rebuilds the tabs so titles never keep the old language.
