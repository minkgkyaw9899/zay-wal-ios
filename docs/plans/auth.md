# Plan: Phase 1, Auth flow (iOS)

Docs commit SHA: b50a584 (zaywal-docs).
Business rules: BUSINESS_LOGIC section 4 (Account and Authentication), section 14 (Security).

## Context
The app is still the starter template (`MyApp.swift`, `ContentView.swift`). Every later feature needs a signed-in user, so auth is phase 1. The server has no auth endpoints yet (`ZayWalServer/routes/api.go` has nothing), so the API contract must be written first.

## Decided
- Email + password login. OTP (email) verifies the email at register and forgot password only. Login is email + password, no OTP.
- **OTP expires after 2 minutes.**
- No Apple or Google sign-in in phase 1 (BUSINESS_LOGIC 4: Apple is required only if another third-party login is offered).
- Contract goes into `zaywal-docs/features/auth/{intent,spec}.md` first. iOS codes against a protocol and a fake repository until the server ships.

## Flagged concerns (resolve in spec.md before coding)
1. **Security, server-enforced:** OTP is single-use, stored hashed, max 5 wrong attempts then locked, resend cooldown, rate limit per email and per IP. The client shows the messages but is not the enforcement.
2. **Account enumeration:** forgot-password and register-start must respond the same whether or not the email exists.
3. **Expiry source of truth:** the server returns `expiresIn` (seconds) with each OTP send. The client counts down from that, never from a hardcoded 120, so the 2 minutes lives in one place (server config).
4. **Token model:** short-lived access token plus rotating refresh token, both in Keychain only (Constitution 5). Needs server confirmation.
5. **Personal data:** email is personal data. Never log it. Use fake emails in previews and screenshots.
6. **[DEFAULT] values to approve:** password minimum 8 characters, OTP is 6 digits, resend cooldown 60 s, 5 attempts.

## Proposed API (to be written into spec.md, base path `/v1/auth`)
| Endpoint | Purpose | Success |
|---|---|---|
| `POST /register/start` {email} | Send OTP | {expiresIn, resendAfter} |
| `POST /register/verify` {email, otp} | Check OTP | {registrationToken} |
| `POST /register/complete` {registrationToken, displayName, password, language} | Create account | session tokens |
| `POST /login` {email, password} | Sign in | session tokens |
| `POST /password/forgot` {email} | Send OTP | {expiresIn, resendAfter} (same reply for unknown email) |
| `POST /password/verify` {email, otp} | Check OTP | {resetToken} |
| `POST /password/reset` {resetToken, newPassword} | Set new password | 204, all old sessions revoked |
| `POST /token/refresh` {refreshToken} | Rotate tokens | session tokens |
| `POST /logout` | Revoke refresh token | 204 |

Typed errors: `otpExpired`, `otpInvalid(attemptsLeft)`, `otpLocked`, `rateLimited(retryAfter)`, `invalidCredentials`, `emailTaken` (only after verified ownership), `weakPassword`, `network`, `server`.

## Screens and flow (NavigationStack, typed `AuthRoute`)
- **Welcome**: Log in (primary), Create account.
- **Login**: email, password, "Forgot password?".
- **Register**: Email > OTP > Name and password. Language picker (Burmese, English, Vietnamese) on the last step, saved to profile.
- **Forgot password**: Email > OTP > New password > back to Login with a success banner.
- **OTP screen (shared by register and forgot)**: 6 boxes, `.textContentType(.oneTimeCode)` for autofill, visible countdown "Code expires in 1:48", Resend disabled until `resendAfter`, on expiry shows "Code expired. Send a new code." with Resend as the primary action.
- Liquid Glass: system containers only. `.glassProminent` for the single primary button per screen. No glass on form content.
- Every error says what happened and what to do. Colour never the only signal. Touch targets 44 pt. Dynamic Type up to the largest, Burmese line height safe (no fixed heights).

## Files (create under `ZayWalIOS/ZayWalIOS/`)
- `Core/Design/`: colour tokens in the asset catalog (Primary, OnPrimary, Background, Surface, SurfaceRaised, TextPrimary, TextSecondary, Separator, Over, Within, Caution) with Light and Dark values from CONSTITUTION 3. Components: `PrimaryButton`, `StatusBanner`, `OTPField`, `SecureFieldRow`.
- `Core/Networking/APIClient.swift`: async/await `URLSession`, typed errors, no force unwraps, base URL from a build-config file kept out of git, TLS default, no ATS exceptions.
- `Core/Storage/KeychainStore.swift`: narrow wrapper for tokens (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).
- `Features/Auth/Model/`: `AuthSession`, `AuthError`, `AuthRoute`, `Email` and `Password` validators.
- `Features/Auth/AuthRepository.swift`: protocol, plus `LiveAuthRepository` (APIClient) and `FakeAuthRepository` (previews and simulator until the server ships, fake data only).
- `Features/Auth/ViewModel/`: `@Observable` `LoginViewModel`, `RegisterViewModel`, `ForgotPasswordViewModel`, `OTPViewModel` (owns the countdown and resend cooldown).
- `Features/Auth/View/`: the screens above.
- `Core/Session/SessionStore.swift`: `@Observable`, holds signed-in state, restores from Keychain at launch, refreshes tokens once on 401 then signs out.
- `MyApp.swift`: root switches between `AuthFlow` and a placeholder signed-in home. Remove `ContentView.swift` and the `Playgrounds` import.
- `Localizable.xcstrings`: every string in en, my, vi. Format strings, no concatenation.

## Order of work
1. Docs: initial commit in `zaywal-docs`, then `features/auth/intent.md` and `spec.md` (server and Android read these too).
2. Repo hygiene: `.gitignore`, untrack `xcuserdata` (needs your OK, protected item).
3. Design tokens and components.
4. Keychain, APIClient, error types, `AuthRepository` and the fake.
5. View models, then screens: Login, Register, Forgot, OTP.
6. `SessionStore` and root routing.
7. Localization pass (en, my, vi).
8. Swap fake for live once the server contract is deployed to staging.

## Protected items I will not touch without asking
`*.xcodeproj` settings (adding the xcconfig reference), `Info.plist` keys, entitlements, any dependency. Zero third-party dependencies are planned.

## Risks
- Server not ready: mitigated by the protocol and fake, but the live path stays unverified until staging exists.
- Single point of failure: email delivery. If the OTP email is late, users are locked out of register and reset. Server should use a managed provider with retry, and the UI must always allow Resend.
- Vendor lock-in and cost: the email provider is a server decision. Flag it in spec.md.
- Money and permission code: none in this phase, so `ledger-reviewer` is not needed. Auth code is still human-reviewed.

## Verification
- Build: `xcodebuild -project ZayWalIOS.xcodeproj -scheme ZayWalIOS -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' build`, paste output, expect `** BUILD SUCCEEDED **` and zero warnings from our code.
- Simulator, using the fake repository with controllable expiry: register happy path, wrong OTP, expired OTP (wait 2 minutes), resend cooldown, forgot password happy path, login wrong password, relaunch keeps session, logout clears Keychain.
- Screenshots in Light and Dark at the largest Dynamic Type, in en, my and vi. Test Reduce Transparency, Increase Contrast, Reduce Motion.
- Confirm no tokens or emails in logs, and no ATS exception in Info.plist.
- Run `ui-reviewer` and `verifier` agents before reporting done. No automated tests exist for iOS (decided), state this plainly.
- Acceptance scenario 1 (invite and join) depends on this flow but is out of scope until the Spaces phase.

## Out of scope
Apple or Google sign-in, biometric unlock, account deletion (BUSINESS_LOGIC 4, later phase), spaces, invites and deep links.

## Update 2026-12-11: scope changes and design refresh
- **Language dropdown only on Welcome** (`LanguageMenu`, `LanguageStore` in `Core/Localization`). It switches the app language live via the environment locale and is saved in UserDefaults. Removed from the register details step, which now sends the chosen language to the profile.
- **Languages:** English and Burmese only for now (Vietnamese deferred). `Localizable.xcstrings` added, supported languages set in `project.xcproj`.
- **Mock data first:** no server yet, so the app runs on `FakeAuthRepository` (DEBUG only). A Release build without `ZAYWAL_API_BASE_URL` fails fast on purpose, so the fake can never ship. Resend cooldown is 60 s.
- **Design refresh** (user request: more modern, clean, minimalist):
  - New shared constants in `Core/Design`: `Space`, `Radius`, `Typeface`, `Motion`.
  - New components: `BrandMark`, `AuthBackdrop`, `AuthHeader`, `StepIndicator`, `FieldSurface`. Reworked: `TextFieldRow`, `SecureFieldRow`, `OTPField`, `StatusBanner`, `PrimaryButton`.
  - Screens rebuilt on them: Welcome (Create account is now the primary action), Login, Register and Forgot password (3-step indicator, sliding steps, Reduce Motion fades), signed-in placeholder (avatar).
  - Colour palette unchanged. Asset names `BrandPrimary` and `Divider` replace `Primary` and `Separator` (Apple symbol clash), Constitution table updated.
- **Shared with Android:** `../zaywal-docs/design/DESIGN_SYSTEM.md` and `tokens.json` (uncommitted until reviewed).
- **UI review fixes applied:** VoiceOver access to the code field, announced banners, locale-aware countdown, wrapping code boxes at accessibility sizes, tint token, keyboard handling.
- **Verified in simulator** (idb, fake repository, fake emails): register, wrong and expired OTP, resend cooldown, forgot password, login errors, relaunch persistence, Light and Dark, Burmese at the largest text size. **Not tested:** Reduce Transparency, Increase Contrast, Reduce Motion, landscape at the largest size. No automated tests exist for iOS (decided).

## Update 2026-12-11 (bind to the real server)
Docs: `api/CONVENTIONS.md` 0.2 and `handoff/MOBILE_AUTH_API_INTEGRATION.md`.
- Base URL from build settings: `Config/Info.plist` holds `ZAYWAL_API_BASE_URL = $(ZAYWAL_API_BASE_URL)`. Debug is `https://localhost:8443`, Release is empty, so Release fails fast. Clearing the Debug value falls back to the fake repository. No ATS exception. Dev CA is trusted per simulator with `xcrun simctl keychain booted add-root-cert`.
- `APIClient`: `Content-Type` with charset, `Accept-Language` from the app language, 20 s timeout, any non-envelope reply is a network error.
- New errors `conflict` and `unavailable`. `rate_limited` shows a live countdown (`ErrorBanner`), blocks the button until it ends, never retries by itself.
- `SessionStore`: Keychain holds refresh token and user only (key `session.v2`), access token in memory, single-flight refresh, session kept on network, unavailable, server and rate-limit failures, cleared on `token_invalid` and `token_expired`.
- Register and reset only restart the flow on an expired or used token, not on `validation_failed`.
- Client limits: email ASCII and at most 254 characters, password at most 128 bytes.
