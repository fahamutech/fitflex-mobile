# FitFlex Rewards — isolated native iOS UAT (D-R118)

Status: **proposal for founder review; not merged.** Nothing external is created by this PR: no Apple Developer
resource (App ID, profile, certificate, device registration), no Firebase resource, no TestFlight or App Store upload,
no GitHub secret or variable, no change to signing or provisioning settings in the Xcode project.

## 1. What this adds

- `scripts/uat/ios-uat.sh` — builds a **debug iOS Simulator** app as its own app, **`com.fitflexafrica.app.uat`**
  ("FitFlex UAT"), beside (never replacing) the App Store app `com.fitflexafrica.app`. The Xcode project file is not
  edited, so every other build (TestFlight workflow, local runs) is unchanged: after the build the script sets the
  identifier and name on the copied app's own `Info.plist` only (a build-setting override would also rename every
  embedded framework, which the Simulator refuses) and ad-hoc signs it. No Apple signing identity is used.
- The Xcode project bundles the git-ignored `ios/Runner/GoogleService-Info.plist`, and Firebase's native SDK reads it
  before any Dart code runs. The script copies the **UAT** plist there for the build and deletes it afterwards; if a
  file is already there (it may be production's) it refuses instead of overwriting it.
- Flutter's Simulator engine is arm64-only, so the build is limited to the Mac's architecture.
- The same three Rewards app switches as the Android UAT build (`LOYALTY_REWARDS`, `LOYALTY_REDEMPTION`,
  `LOYALTY_PARTNER_REDEMPTION`) and `UAT_BUILD=true` (the amber "UAT" ribbon on every screen).
- `lib/firebase_options.dart` — the iOS options can be overridden at build time (`FIREBASE_IOS_*` dart-defines), as the
  Android ones already are (#357). Without them the production values are used exactly as before (unit-tested). The
  Dart options and the bundled plist both come from the same UAT plist, so native and Dart Firebase agree.
- `lib/shared/uat/uat_build.dart` — a UAT build on iOS runs only as `com.fitflexafrica.app.uat` (`'package'` stop
  otherwise), mirroring F-UAT-5 on Android. App Store builds never set `UAT_BUILD`, so nothing changes for them.

## 2. Isolation, checked three times

1. **Destination (script):** the API may not be the live server; it must be `https` (the Mac UAT gateway, §M6f guide)
   or `http://127.0.0.1:<port>` / `http://localhost:<port>` on the same Mac (the Simulator shares the Mac's network).
2. **Firebase (script):** the UAT `GoogleService-Info.plist` must sit outside the repository, name a project other than
   `fitflex-af-pilot` with a different project number, belong to bundle `com.fitflexafrica.app.uat`, and carry an iOS
   app id. The API key goes only into a private temporary file that is deleted after the build; it is never printed.
3. **In the app at start-up (shared with Android):** a UAT build stops on its bilingual stop screen when its API is the
   live server, its Firebase project is production's, its bundle is not the UAT bundle, or its backend does not
   **prove** isolation on `GET /health` (`environment: uat` with the verified `fitflex_uat_*` database, no
   integrations, synthetic data).

A `uat-build-manifest.json` is written beside the app (`build/ios-uat/`): commit, branch, bundle, API host, Firebase
project, switches. No key or URL path.

## 3. Use (Simulator)

```bash
scripts/uat/ios-uat.sh check https://<mac-gateway-host>:<port> ~/.fitflex-uat/ios/GoogleService-Info-UAT.plist
scripts/uat/ios-uat.sh run   https://<mac-gateway-host>:<port> ~/.fitflex-uat/ios/GoogleService-Info-UAT.plist "iPhone 18 Pro"
scripts/uat/ios-uat.sh clean
```

`check` validates only. `build` produces `build/ios-uat/Runner.app`. `run` installs and launches it on a booted
Simulator (or the one named), then attaches the Flutter tool (a debug app waits on a blank screen until it does). The UAT data reset and the gateway start/stop are in the M6f founder guide.

## 4. A physical iPhone — needs a separate founder decision

A physical iPhone needs a **signed** build. The UAT bundle `com.fitflexafrica.app.uat` has no App ID yet, so the first
signed build would make Xcode's automatic signing **create an App ID and a development profile and register the
device** in the Apple Developer team `UT3M2LB58H`. D-R118 forbids all of that without separate approval. Options for
the founder, none taken here:

- **A. Approve a UAT App ID + device registration** (free within the paid team): the founder, in Xcode, signs in with
  the team, opens `ios/Runner.xcworkspace`, and runs with the bundle override on the plugged-in iPhone. Firebase also
  needs an iOS app for `com.fitflexafrica.app.uat` in the UAT Firebase project (founder action).
- **B. Personal team ("free provisioning")**: a 7-day signed install with the founder's own Apple ID; no change to the
  company team, but push notifications and some capabilities do not work.
- **C. Stay on Simulator + iPhone Safari** (`/m` web and the gateway) until a device round is approved.

Push, camera QR scanning, step counting and native payments are "needs a real device" (CLAUDE.md UAT rule).

## 5. What was verified in this PR

See the PR description for the run log: unit tests (`test/uat_build_test.dart`), `flutter analyze`, the script's
refusal matrix with throwaway non-production plists, and a Simulator build with a throwaway configuration (made-up
project `fitflex-uat-x`, format-valid fake key, no backend). On the iPhone 18 Pro Simulator (iOS 27) it installed as
`com.fitflexafrica.app.uat` beside `com.fitflexafrica.app` and stopped on the bilingual stop screen with reason
`backend`, because nothing proved an isolated UAT backend: `evidence/ios-sim-uat-stop-backend-2026-12-23.png`.
A run against a real UAT backend and a real UAT Firebase iOS app is pending the founder's Firebase step.
**No physical device was used.**

## 6. Housekeeping

The Flutter tool may rewrite `ios/Runner.xcodeproj/project.pbxproj` and add Swift Package Manager files while it
builds. Do not commit those changes from a UAT build (`git checkout -- ios/Runner.xcodeproj/project.pbxproj`).
`scripts/uat/ios-uat.sh clean` removes `build/ios-uat`; uninstall the app with
`xcrun simctl uninstall booted com.fitflexafrica.app.uat`.
