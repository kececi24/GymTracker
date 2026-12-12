# Resend authentication email setup

GymVia sends email verification and password reset emails from the ASP.NET Core
API (`POST /api/auth/verification-email` and `POST /api/auth/password-reset`).
Firebase Auth still creates and validates the one-time action codes through the
Firebase Admin SDK for .NET; Resend delivers the branded messages, and the
static web handler at `https://gymvia.app/auth/action.html` completes the flow.

## 1. Resend domain & sender setup

1. In the **Resend Dashboard → Domains**, add and verify `gymvia.app`.
2. Add the DNS records Resend provides (SPF, DKIM, and DMARC) in **Cloudflare DNS** for `gymvia.app`.
3. Authorize `noreply@gymvia.app` as the sending address (`GymVia <noreply@gymvia.app>`).
4. Create a sending-only Resend API key (`re_...`) for the backend.

## 2. Landing site action page (`https://gymvia.app/auth/action.html`)

1. The GymVia Launch Site (`GymTracker Landing Website`) exports `/auth/action/`
   and copies `out/auth/action/index.html` → `out/auth/action.html`, served with
   `Referrer-Policy: no-referrer` via Cloudflare Pages Functions
   (`functions/auth/action.html.js` + `public/_routes.json`).
2. [`action.html`](action.html) is a standalone fallback copy of the same flow.
3. Deploy the GymVia Launch Site so `https://gymvia.app/auth/action.html` is live
   before enabling auth emails in production.

## 3. Firebase Console configuration (`gymtracker-dd0d6`)

1. In **Firebase Console → Authentication → Settings → Authorized domains**, add
   `gymvia.app`.
2. In **Firebase Console → Project settings → Service accounts**, generate a
   service account JSON (with Firebase Authentication Admin permissions) and
   store it securely in your deployment secret store as
   `FCM_SERVICE_ACCOUNT_JSON` (reused automatically) or
   `AuthEmail__FirebaseServiceAccountJson`.
3. In **Firebase Console → App Check**, register the Android app (Play Integrity)
   and Web app (reCAPTCHA v3), then enable `AUTH_EMAIL_ENFORCE_APP_CHECK=true`
   in production so both endpoints require a valid `X-Firebase-AppCheck` header.

## 4. Backend environment variables

Configure these secrets in your local `.env` or production secret manager (never
commit them to Git or embed them in the Flutter app or landing site):

- `RESEND_API_KEY` — Resend API key (`AuthEmail__ResendApiKey`).
- `PASSWORD_RESET_HMAC_KEY` — random 32+ byte secret used to HMAC-SHA256 hash
  email addresses and client IPs in the `auth_email_rate_limits` PostgreSQL
  table (`AuthEmail__PasswordResetHmacKey`).
- `FCM_SERVICE_ACCOUNT_JSON` (or `AuthEmail__FirebaseServiceAccountJson`) —
  minified Firebase service account JSON for `FirebaseAdmin`.
- `AUTH_EMAIL_ENFORCE_APP_CHECK` — `true` in production (`false` for local dev).
- `FIREBASE_PROJECT_NUMBER` — `671038346556` (`AuthEmail__FirebaseProjectNumber`).
- `FirebaseAuth__ProjectId` — `gymtracker-dd0d6` in production.

## 5. Post-deployment verification

1. Register a new email/password account in the GymVia app, open the Resend
   verification email, click **Verify email**, confirm on
   `https://gymvia.app/auth/action.html`, and verify the app detects verification
   and refreshes the ID token.
2. Tap **Forgot password?**, submit a registered email, set a new password on
   `https://gymvia.app/auth/action.html`, and sign in with the new password.
3. Submit an unknown email on **Forgot password?** and confirm the response,
   navigation to `EmailSentScreen`, and cooldown timer behave identically to a
   known email (anti-enumeration).
