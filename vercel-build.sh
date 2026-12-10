#!/usr/bin/env bash
# Builds the Flutter web app on Vercel (vercel.json -> buildCommand).
# Config comes from the Vercel project's Environment Variables:
#   SUPABASE_URL, SUPABASE_ANON_KEY (required for real data), APP_DOWNLOAD_URL (optional).
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.29.0}"
RELEASES="https://storage.googleapis.com/flutter_infra_release/releases"

# Installs the official Flutter release archive (the same one CI uses).
# A shallow `git clone` does not work for 3.29: its startup script needs the
# full origin/master history to work out the engine version.
install_flutter() {
  local archive="flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
  local sha
  sha=$(curl -fsSL "$RELEASES/releases_linux.json" | node -e '
    let s = "";
    process.stdin.on("data", (d) => (s += d)).on("end", () => {
      const r = JSON.parse(s).releases.find((x) => x.archive.endsWith("/" + process.argv[1]));
      if (!r) { console.error("Flutter release not found: " + process.argv[1]); process.exit(1); }
      console.log(r.sha256);
    });' "$archive")
  command -v xz >/dev/null 2>&1 || dnf install -y xz >/dev/null
  echo "Downloading Flutter $FLUTTER_VERSION..."
  curl -fsSL -o "/tmp/$archive" "$RELEASES/stable/linux/$archive"
  echo "$sha  /tmp/$archive" | sha256sum -c -
  rm -rf flutter
  tar --no-same-owner -xJf "/tmp/$archive"
  rm -f "/tmp/$archive"
  git config --global --add safe.directory "$(pwd)/flutter"
}

if ! command -v flutter >/dev/null 2>&1; then
  [ -x flutter/bin/flutter ] || install_flutter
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
