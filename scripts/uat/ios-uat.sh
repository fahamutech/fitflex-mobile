#!/usr/bin/env bash
# FitFlex Rewards — isolated iOS UAT build for the iOS Simulator (D-R118).
#
# Builds a DEBUG Simulator app as its own app, com.fitflexafrica.app.uat, with a "UAT" ribbon, the three Rewards
# app switches on, the UAT backend and the UAT Firebase iOS app. Nothing here signs for a device, talks to Apple,
# creates a Firebase resource, uploads anything or changes a production setting. A physical iPhone needs a signed
# build under a new App ID: that is a founder decision (see docs/uat/rewards-ios-uat.md §4), not this script.
#
# Usage:
#   scripts/uat/ios-uat.sh check  <UAT_API_BASE> <GoogleService-Info-UAT.plist>
#   scripts/uat/ios-uat.sh build  <UAT_API_BASE> <GoogleService-Info-UAT.plist>
#   scripts/uat/ios-uat.sh run    <UAT_API_BASE> <GoogleService-Info-UAT.plist> [simulator name or UDID]
#   scripts/uat/ios-uat.sh clean
# Partner Commercial Centre UAT (P6.1 §12): add UAT_PARTNER_COMMERCIAL_CENTRE=true to the environment to also turn on the
# app's PARTNER_COMMERCIAL_CENTRE entry point (client switch only: the UAT backend decides what it serves).
# Rewards campaign profile (D-R137): add UAT_REWARDS_CAMPAIGNS=true to the environment to also turn on partner campaign
# management in the app (LOYALTY_PARTNER_CAMPAIGNS). Unset or false = the M6f baseline, unchanged. The isolated UAT
# backend must run its own campaign profile (UAT_REWARDS_CAMPAIGNS=true in its uat.env) for the screens to show anything.
# The plist is the one the founder downloads for the UAT project's iOS app; keep it OUTSIDE the repository.
set -euo pipefail

UAT_BUNDLE='com.fitflexafrica.app.uat'
LIVE_API='https://fitflex-faas.bfast.smartstock.co.tz'
PROD_PROJECT='fitflex-af-pilot'
PROD_SENDER='318978253903'
OUT_DIR='build/ios-uat'
cd "$(dirname "$0")/../.." || exit 1
[ -f pubspec.yaml ] && grep -q '^name: fitflexmobile' pubspec.yaml || { echo "Run from the fitflexmobile repository." >&2; exit 1; }

die() { echo "ios-uat: $*" >&2; exit 1; }
cmd="${1:-}"; api="${2:-}"; plist="${3:-}"

if [ "$cmd" = clean ]; then rm -rf "$OUT_DIR"; echo "Removed $OUT_DIR."; exit 0; fi
case "$cmd" in check|build|run) ;; *) sed -n 2,16p "$0"; exit 2 ;; esac
[ -n "$api" ] && [ -n "$plist" ] || die "give the UAT API base and the UAT GoogleService-Info plist."

# 1. Destination: never the live server; https, or plain http only to this Mac (the Simulator shares its network).
norm() { printf '%s' "$1" | tr 'A-Z' 'a-z' | sed -E 's#/+$##'; }
[ "$(norm "$api")" != "$(norm "$LIVE_API")" ] || die "the API is the live FitFlex server."
case "$(norm "$api")" in
  https://*) ;;
  http://127.0.0.1:*|http://localhost:*) ;;
  *) die "the API must be https (the Mac UAT gateway) or http://127.0.0.1:<port> on this Mac." ;;
esac

# 2. Firebase: the plist must be a different project from production and must belong to the UAT bundle.
[ -f "$plist" ] || die "no plist at $plist."
case "$(cd "$(dirname "$plist")" && pwd)/" in "$(pwd)/"*) die "keep the UAT plist outside the repository." ;; esac
pv() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2>/dev/null || true; }
p_id=$(pv PROJECT_ID); p_num=$(pv GCM_SENDER_ID); app_id=$(pv GOOGLE_APP_ID); key=$(pv API_KEY); bucket=$(pv STORAGE_BUCKET); bundle=$(pv BUNDLE_ID)
# D-P70-01: the Firebase SDK reads this plist natively at launch, before any app code, and aborts on a malformed
# value; so the whole file is validated HERE, before it is bundled or launched. Format and consistency checks: these
# prove the plist is well formed, internally consistent and not production's. They cannot prove Google accepts the key
# (that would be a live call); the Simulator run against the UAT backend is that check. Values are never printed.
plutil -lint "$plist" >/dev/null 2>&1 || die "the plist is not a valid property list."
[ -n "$p_id" ] && [ -n "$p_num" ] && [ -n "$app_id" ] && [ -n "$key" ] && [ -n "$bucket" ] && [ -n "$bundle" ] \
  || die "the plist lacks one of PROJECT_ID, GCM_SENDER_ID, GOOGLE_APP_ID, API_KEY, STORAGE_BUCKET, BUNDLE_ID."
[ "$p_id" != "$PROD_PROJECT" ] || die "the plist is the production Firebase project."
[ "$p_num" != "$PROD_SENDER" ] || die "the plist's project number is production's."
grep -q "$p_id" lib/firebase_options.dart && die "the plist's project appears in the production options."
grep -rqF -- "$key" lib android/app/google-services.json ios/Runner/GoogleService-Info.plist 2>/dev/null && die "the plist's API key is one the production app already uses."
[ "$bundle" = "$UAT_BUNDLE" ] || die "the plist is for bundle '$bundle', not $UAT_BUNDLE."
printf '%s' "$p_id" | grep -Eq '^[a-z][a-z0-9-]{4,28}[a-z0-9]$' || die "PROJECT_ID is not a Firebase project id."
printf '%s' "$p_num" | grep -Eq '^[0-9]{6,15}$' || die "GCM_SENDER_ID is not a project number."
printf '%s' "$key" | grep -Eq '^AIza[0-9A-Za-z_-]{35}$' || die "API_KEY is not a Google API key (AIza prefix, 39 characters of A-Z a-z 0-9 _ -)."
printf '%s' "$app_id" | grep -Eq "^1:${p_num}:ios:[0-9a-f]{6,}\$" || die "GOOGLE_APP_ID is not an iOS app id of this plist's project number."
case "$bucket" in "$p_id.appspot.com"|"$p_id.firebasestorage.app") ;; *) die "STORAGE_BUCKET does not belong to this plist's project." ;; esac
echo "Isolation checks passed: API $(printf '%s' "$api" | sed -E 's#^(https?://[^/]+).*#\1#'), Firebase project $p_id, bundle $UAT_BUNDLE."
[ "$cmd" = check ] && exit 0

# 3. Build. The dart-defines go to a private temporary file (the API key is never printed).
umask 077
bundled='ios/Runner/GoogleService-Info.plist'
# The Xcode project bundles this (git-ignored) file. Never overwrite one that is already there: it may be production's.
[ ! -e "$bundled" ] || die "$bundled already exists (it may be the production file). Build from a clean worktree."
defs=$(mktemp -t fitflex-ios-uat); trap 'rm -f "$defs" "$bundled"' EXIT
case "${UAT_PARTNER_COMMERCIAL_CENTRE:-}" in true) pcc=',"PARTNER_COMMERCIAL_CENTRE":"true"'; pccs=',"PARTNER_COMMERCIAL_CENTRE"' ;; ''|false) pcc=''; pccs='' ;; *) die "UAT_PARTNER_COMMERCIAL_CENTRE must be true or false." ;; esac
case "${UAT_REWARDS_CAMPAIGNS:-}" in true) rcm=',"LOYALTY_PARTNER_CAMPAIGNS":"true"'; rcms=',"LOYALTY_PARTNER_CAMPAIGNS"' ;; ''|false) rcm=''; rcms='' ;; *) die "UAT_REWARDS_CAMPAIGNS must be true or false." ;; esac
cp "$plist" "$bundled"
cat > "$defs" <<JSON
{"API_BASE":"$api","UAT_BUILD":"true",
 "LOYALTY_REWARDS":"true","LOYALTY_REDEMPTION":"true","LOYALTY_PARTNER_REDEMPTION":"true"$rcm$pcc,
 "FIREBASE_IOS_PROJECT_ID":"$p_id","FIREBASE_IOS_SENDER_ID":"$p_num","FIREBASE_IOS_APP_ID":"$app_id",
 "FIREBASE_IOS_API_KEY":"$key","FIREBASE_IOS_STORAGE_BUCKET":"$bucket","FIREBASE_IOS_BUNDLE_ID":"$UAT_BUNDLE"}
JSON
# FLUTTER_XCODE_<setting> is passed by Flutter to xcodebuild for this build only; the Xcode project is not edited.
# (A command-line PRODUCT_BUNDLE_IDENTIFIER would also rename every embedded framework, so the identity is set below,
# on the built app's own Info.plist only.)
export FLUTTER_XCODE_CODE_SIGNING_ALLOWED=NO
# Flutter ships an arm64-only Simulator framework; build for this Mac's architecture only.
export FLUTTER_XCODE_ARCHS="$(uname -m)" FLUTTER_XCODE_ONLY_ACTIVE_ARCH=YES
flutter build ios --simulator --debug --dart-define-from-file="$defs"
mkdir -p "$OUT_DIR"; rm -rf "$OUT_DIR/Runner.app"; cp -R build/ios/iphonesimulator/Runner.app "$OUT_DIR/Runner.app"
app="$OUT_DIR/Runner.app"
# Its own app beside the App Store app: UAT bundle identifier and name, then an ad-hoc signature (Simulator only).
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $UAT_BUNDLE" -c 'Set :CFBundleDisplayName FitFlex UAT' -c 'Set :CFBundleName FitFlex UAT' "$app/Info.plist"
codesign --force --sign - --timestamp=none "$app" >/dev/null 2>&1 || die "could not ad-hoc sign the Simulator app."
got=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
[ "$got" = "$UAT_BUNDLE" ] || die "built bundle is '$got', expected $UAT_BUNDLE."
for fw in "$app"/Frameworks/*.framework; do
  [ -f "$fw/Info.plist" ] || continue
  [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$fw/Info.plist" 2>/dev/null)" != "$UAT_BUNDLE" ] || die "a framework carries the app identifier: $fw"
done
cat > "$OUT_DIR/uat-build-manifest.json" <<JSON
{"commit":"$(git rev-parse HEAD)","branch":"$(git rev-parse --abbrev-ref HEAD)","built":"$(date -u +%FT%TZ)",
 "platform":"ios-simulator","bundle":"$UAT_BUNDLE","apiHost":"$(printf '%s' "$api" | sed -E 's#^https?://([^/]+).*#\1#')",
 "firebaseProject":"$p_id","switches":["LOYALTY_REWARDS","LOYALTY_REDEMPTION","LOYALTY_PARTNER_REDEMPTION"$rcms$pccs],"uatBuild":true}
JSON
echo "Built $OUT_DIR/Runner.app ($UAT_BUNDLE). Manifest: $OUT_DIR/uat-build-manifest.json"
[ "$cmd" = build ] && exit 0

# 4. Install and launch on a Simulator (installs beside the App Store app; never replaces it).
sim="${4:-}"
if [ -z "$sim" ]; then sim=$(xcrun simctl list devices booted | grep -oE '[0-9A-F-]{36}' | head -1); fi
[ -n "$sim" ] || die "no booted Simulator; boot one in Xcode or pass its name/UDID."
xcrun simctl bootstatus "$sim" -b >/dev/null
xcrun simctl install "$sim" "$OUT_DIR/Runner.app"
xcrun simctl terminate "$sim" "$UAT_BUNDLE" >/dev/null 2>&1 || true
xcrun simctl launch "$sim" "$UAT_BUNDLE"
# A Flutter debug app waits on a blank screen until the Flutter tool attaches. Ctrl-C (or q) ends the session.
echo "Launched $UAT_BUNDLE on $sim; attaching Flutter (q to quit)."
flutter attach -d "$sim" --app-id "$UAT_BUNDLE"
