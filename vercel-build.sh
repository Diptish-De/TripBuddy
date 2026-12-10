#!/usr/bin/env bash
# Builds the Flutter web app on Vercel (vercel.json -> buildCommand).
# Config comes from the Vercel project's Environment Variables:
#   SUPABASE_URL, SUPABASE_ANON_KEY (required for real data), APP_DOWNLOAD_URL (optional).
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.29.0}"

if ! command -v flutter >/dev/null 2>&1; then
  if [ "$(git -C flutter describe --tags 2>/dev/null || true)" != "$FLUTTER_VERSION" ]; then
    rm -rf flutter
    git clone https://github.com/flutter/flutter.git -b "$FLUTTER_VERSION" --depth 1
  fi
  export PATH="$PATH:$(pwd)/flutter/bin"
fi

# Default the invite link to this repo's latest APK release.
if [ -z "${APP_DOWNLOAD_URL:-}" ] && [ -n "${VERCEL_GIT_REPO_OWNER:-}" ] && [ -n "${VERCEL_GIT_REPO_SLUG:-}" ]; then
  APP_DOWNLOAD_URL="https://github.com/${VERCEL_GIT_REPO_OWNER}/${VERCEL_GIT_REPO_SLUG}/releases/latest/download/TripBuddy.apk"
fi

if [ -z "${SUPABASE_URL:-}" ] || [ -z "${SUPABASE_ANON_KEY:-}" ]; then
  echo "WARNING: SUPABASE_URL / SUPABASE_ANON_KEY are not set in Vercel - the web app will run in demo mode."
fi

flutter --version
flutter build web --release \
  --dart-define=SUPABASE_URL="${SUPABASE_URL:-}" \
  --dart-define=SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-}" \
  --dart-define=APP_DOWNLOAD_URL="${APP_DOWNLOAD_URL:-}"
