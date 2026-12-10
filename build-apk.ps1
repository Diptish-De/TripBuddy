# Builds the TripBuddy Android APK for sharing with friends.
# Usage (from the project folder):  powershell -ExecutionPolicy Bypass -File .\build-apk.ps1
# Checks that .env points at a live Supabase project with the database set up, then builds
# and copies the result to dist\TripBuddy.apk.

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Fail($msg) { Write-Host "`n$msg" -ForegroundColor Red; exit 1 }
function Warn($msg) { Write-Host $msg -ForegroundColor Yellow }
function Ok($msg) { Write-Host $msg -ForegroundColor Green }

# ── 1. Read .env ────────────────────────────────────────────────────────────
if (-not (Test-Path .env)) { Fail "Missing .env file. See README, step 1 (Set up the backend)." }
$cfg = @{}
foreach ($line in Get-Content .env) {
    if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*?)\s*$') { $cfg[$Matches[1]] = $Matches[2].Trim('"', "'") }
}
$url = "$($cfg['SUPABASE_URL'])".TrimEnd('/')
$key = $cfg['SUPABASE_ANON_KEY']
if (-not $url -or -not $key -or $url -match 'your_project|YOUR-PROJECT') {
    Fail "SUPABASE_URL / SUPABASE_ANON_KEY are not set in .env. See README, step 1."
}
Write-Host "Supabase project: $url"

# ── 2. Check the project is reachable and the SQL has been run ──────────────
$headers = @{ apikey = $key; Authorization = "Bearer $key"; 'Content-Type' = 'application/json' }
$healthy = $true
try {
    Invoke-RestMethod -Uri "$url/auth/v1/health" -Headers $headers -TimeoutSec 20 | Out-Null
    Ok "  [ok] Project is online"
} catch {
    $healthy = $false
    Warn "  [!!] Can't reach the project. It may be paused or deleted, or you're offline."
    Warn "       Open supabase.com, then restore the project or create a new one and update .env."
}

if ($healthy) {
    try {
        Invoke-RestMethod -Uri "$url/rest/v1/trips?select=id&limit=1" -Headers $headers -TimeoutSec 20 | Out-Null
        Ok "  [ok] Database tables exist"
    } catch {
        Warn "  [!!] Tables not found. Run supabase/migrations/20261022000000_initial_schema.sql in the SQL Editor."
        $healthy = $false
    }
}

if ($healthy) {
    # Calling the join function without signing in should be refused once the
    # security update (second SQL file) is installed.
    try {
        Invoke-RestMethod -Method Post -Uri "$url/rest/v1/rpc/join_trip_by_code" -Headers $headers `
            -Body '{"p_invite_code":"ZZZZZZ"}' -TimeoutSec 20 | Out-Null
        Warn "  [!!] Security update missing. Run supabase/migrations/20261206000000_security_and_sync_fixes.sql."
        $healthy = $false
    } catch {
        $body = ''
        try { $body = $_.ErrorDetails.Message } catch {}
        if ($body -match '42501|permission denied') {
            Ok "  [ok] Security update installed"
        } elseif ($body -match 'PGRST202|Could not find the function') {
            Warn "  [!!] Functions missing. Run both SQL files in supabase/migrations (in order)."
            $healthy = $false
        } else {
            Warn "  [!!] Security update missing. Run supabase/migrations/20261206000000_security_and_sync_fixes.sql."
            $healthy = $false
        }
    }
}

if (-not $healthy) {
    $answer = Read-Host "`nThe app won't be able to sign in or sync until this is fixed. Build anyway? (y/N)"
    if ($answer -notmatch '^[yY]') { exit 1 }
}

# ── 3. Build ────────────────────────────────────────────────────────────────
if (-not (Test-Path android\key.properties)) {
    Warn "No android\key.properties: the APK will be signed with the debug key."
}
# Settings are compiled in from .env (nothing is hard-coded in the app).
$defines = @('--dart-define-from-file=.env')
if (-not $cfg['APP_DOWNLOAD_URL']) {
    # Link for invite messages: this repo's latest GitHub release.
    $remote = (git remote get-url origin 2>$null)
    if ($remote -match 'github\.com[:/](.+?)(\.git)?$') {
        $defines += "--dart-define=APP_DOWNLOAD_URL=https://github.com/$($Matches[1])/releases/latest/download/TripBuddy.apk"
    }
}

Write-Host "`nBuilding release APK (this takes a few minutes)..."
flutter build apk --release @defines
if ($LASTEXITCODE -ne 0) { Fail "Build failed." }

New-Item -ItemType Directory -Force dist | Out-Null
Copy-Item build\app\outputs\flutter-apk\app-release.apk dist\TripBuddy.apk -Force
$size = [math]::Round((Get-Item dist\TripBuddy.apk).Length / 1MB, 1)
Ok "`nDone: dist\TripBuddy.apk ($size MB). Send this file to your friends."
