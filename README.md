# TripBuddy ✈️

Plan a group trip together: a shared day-by-day plan, expense splitting with
"who owes whom", a packing checklist, notes, polls and a group chat. Everything
syncs live between everyone in the trip.

## 📲 Download (Android)

**[⬇️ Download TripBuddy.apk](https://github.com/Diptish-De/TripBuddy/releases/latest/download/TripBuddy.apk)**
· [All releases](https://github.com/Diptish-De/TripBuddy/releases)

1. Open the downloaded file and allow **"Install unknown apps"** when Android asks.
   Play Protect may warn about an unknown developer. Tap **Install anyway**.
2. Create an account (name, email, password).
3. Tap **Join trip** and scan your friend's trip QR (or type the 6-letter code),
   or create a trip and show your QR to friends.
4. Open **Profile → My UPI QR** and upload a screenshot of your UPI QR, so friends
   can pay you back.

To update, install the new APK over the old one. Your account and trips stay.

> The link starts working once the first build has been published. GitHub
> Actions builds and publishes a new APK on every push to `main`. See
> [Releasing](#3-release-the-apk-github-actions).

## Features

- **Trips & invites**: create a trip and show its QR code. Friends scan it in the app (or type the 6-letter code). A phone camera without the app opens the download link.
- **Money, two clear sections**:
  - *Group expenses*: add a bill, tick who was part of it, and everyone sees their share.
  - *My expenses*: personal spending that only you can see, plus your share of every group bill.
  - My total = personal + group share. An optional group budget shows how much is left.
- **Pay back by UPI**: everyone can add their UPI QR (upload a screenshot or type the UPI ID). Friends who owe you open your QR, or tap *Pay* to open GPay / PhonePe / Paytm with the amount filled in, then mark it paid.
- **Plan**: day-by-day itinerary with times, places that open in Google Maps, and categories.
- **Packing**: shared checklist with "who brings what" and progress.
- **Notes & Polls**: pinned notes (hotel details, booking refs) and polls.
- **Chat**: group chat for the trip.
- **Activity**: what everyone added, with a red dot for new things.
- Light theme from the Figma design, pull-to-refresh, and a friendly message for every error.

---

## 1. Set up the backend (Supabase), once

The app needs a free [Supabase](https://supabase.com) project for accounts and syncing.

1. Create a project at **supabase.com → New project** (free tier is fine).
2. Open **SQL Editor → New query**, paste the whole of [`supabase/setup.sql`](supabase/setup.sql) and **Run**.
   It contains every file in `supabase/migrations/`, in order.
   Already set up an older version? Run only the newest migration,
   [`20261211000000_payments_personal_expenses_budget.sql`](supabase/migrations/20261211000000_payments_personal_expenses_budget.sql)
   (UPI IDs, personal expenses, trip budgets). It is safe to run twice.
3. **Authentication → Sign In / Providers → Email**: turn **"Confirm email" off**.
   Leave it off. Supabase's free email service only sends a few emails per hour,
   so a group signing up at once would otherwise get stuck waiting for confirmation emails.
4. **Project Settings → API**: copy the **Project URL** and the **anon / publishable key**.

The anon key is meant to be public. Row-level security in the SQL protects the data.

## 2. Configuration: nothing is hard-coded

The app reads its settings at **build time** (`--dart-define`). There are no
keys or URLs in the source code.

| Key | What |
| --- | --- |
| `SUPABASE_URL` | Supabase Project URL |
| `SUPABASE_ANON_KEY` | Supabase anon / publishable key |
| `APP_DOWNLOAD_URL` | *(optional)* link added to invite messages; CI sets it to the latest release |

- **GitHub Actions**: repository secrets (see below).
- **Local builds**: copy `.env.example` to `.env` (git-ignored) and fill it in. Then use
  `--dart-define-from-file=.env`. VS Code's launch config already passes it.
- **Vercel (web)**: Project → Settings → Environment Variables, using the same names.
  [`vercel-build.sh`](vercel-build.sh) builds the Flutter web app with them. It defaults
  `APP_DOWNLOAD_URL` to this repo's latest release.

## 3. Release the APK (GitHub Actions)

The workflow [`.github/workflows/android-release.yml`](.github/workflows/android-release.yml)
does the following:
1. runs the tests;
2. builds a signed APK;
3. publishes it as the latest GitHub Release, which is where the download link above points.

One-time setup (**Settings → Secrets and variables → Actions → New repository secret**):

| Secret | Value |
| --- | --- |
| `SUPABASE_URL` | from step 1 |
| `SUPABASE_ANON_KEY` | from step 1 |
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | release signing key (already added) |

Then open **Actions → Android APK → Run workflow**. Pushes to `main` that change the app
also trigger it. A build takes about 8–10 minutes. To test the build without publishing anything, run it with **Dry run** ticked.

## 4. Build locally (optional)

You need the Flutter SDK (3.29+) and the Android SDK with JDK 17.

**Windows script:** checks that `.env` points at a live Supabase project with the SQL set up,
then builds `dist\TripBuddy.apk`:

```powershell
powershell -ExecutionPolicy Bypass -File .\build-apk.ps1
```

**Manually:**

```bash
flutter build apk --release --dart-define-from-file=.env
# → build/app/outputs/flutter-apk/app-release.apk
```

### Signing key: back it up

Release builds are signed with `android/app/tripbuddy-release.jks`, using the
passwords in `android/key.properties`. Both files are git-ignored, and GitHub
Actions has encrypted copies as secrets. **Keep a copy of both somewhere safe.**
Android only installs an update over the existing app if it is signed with the
same key. If the files are missing, a local build falls back to the debug key.

## Development

```bash
flutter analyze
flutter run --dart-define-from-file=.env       # on a connected device / emulator
```

Project layout: `lib/core` holds config, the design kit (`core/design/tb.dart`),
shared widgets and utilities. `lib/features/<feature>` holds `domain`
(models/logic) and `presentation` (providers, screens, widgets). The app icon
artwork is in `assets/branding/`.

---

## Web UI (React + Tailwind CSS + Vite)

A separate web UI lives in `web-ui/`. From the project root:

```bash
npm run dev        # or: pnpm dev, or run ./run-web.bat
```

Then open **http://localhost:5173**. Other commands:

- `npm run build:web` - Build the Web UI production bundle
- `npm run preview:web` - Preview the production build
- `npm run install:web` - Install web UI dependencies
