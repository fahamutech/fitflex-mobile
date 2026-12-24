# FitFlex Rewards — device UAT build (proposal, D-UAT-1 / D-UAT-2)

Status: **proposal for review; not merged; nothing external created.** Revised 2026-12-22 (D-R76), and again 2026-12-22 for F-UAT-5 (approved) and the D-R76 isolation-proof amendment. Owner decisions of 2026-12-21: prepare a separate
Firebase UAT configuration and a workflow proposal (D-UAT-1); prefer the existing private local UAT approach, with a
restricted HTTPS alternative where needed (D-UAT-2). No production secret is read, changed or moved by this proposal.

## 1. What this PR adds (revised 2026-12-22 for D-R76)

- `.github/workflows/uat-rewards-apk.yml` — never runs on pull requests, tags or `main`; never deploys or distributes.
  Builds a **debug** APK with **`LOYALTY_REWARDS`, `LOYALTY_REDEMPTION` and `LOYALTY_PARTNER_REDEMPTION` all on** and
  **`UAT_BUILD=true`** (a "UAT" ribbon on every screen). Production defaults do not change: none of these are set in any
  other workflow. No other Rewards switch is needed in the app; server flags are set on the UAT backend only.
- **Isolation, checked three times, fail-safe:**
  1. *Destination policy (workflow):* the UAT API host must be in the owner-set variable `UAT_API_ALLOWED_HOSTS`; it may
     not be the live server or the repository `API_BASE`; it must be **https** to a **private LAN address or a `.local`
     name** (the Mac's UAT gateway; never public).
  2. *Firebase (workflow):* `GOOGLE_SERVICES_JSON_UAT` must name the project the owner declared separately in variable
     `UAT_FIREBASE_PROJECT_ID`, and its project id **and number** must differ from production (taken from the app code
     and from `GOOGLE_SERVICES_JSON`). It must contain an Android app for `com.fitflexafrica.mobile.uat` (F-UAT-5).
  3. *In the app, at start-up:* a UAT build stops (bilingual stop screen) if its API is the live server, its Firebase
     project is production's, it runs under a package other than `com.fitflexafrica.mobile.uat`, or its backend does
     not **prove** isolation on `GET /health` (see below).
- **Defect found and fixed in this revision:** the app passed hard-coded production Firebase options to
  `Firebase.initializeApp` on Android, so replacing `google-services.json` alone would **not** have moved sign-in to the
  UAT project. Android options can now be overridden at build time (`FIREBASE_ANDROID_*` dart-defines, written by the
  workflow from the UAT file); without them the production values are used exactly as before (unit-tested).
- **Configuration manifest:** `uat-build-manifest.json` (next to the APK in the artifact) lists commit, branch, run,
  APK SHA-256, package, API host, Firebase project id and the three switches. No key, token or URL path is printed; the
  Firebase API key is masked in the log.
- No existing workflow changes (`build-flutter.yml`, `distribute-android.yml`, `ios-testflight.yml`, `deploy-web.yml`,
  `release-play-store.yml` untouched).

### Backend identity: proof, not a label (D-R76 amendment, 2026-12-22)

`FITFLEX_ENVIRONMENT_LABEL=uat` (fitflex-functions#477) is **withdrawn**: a label alone is not proof of isolation. The
backend now reuses its existing UAT database guard (`src/infra/uat-database-guard.mjs`, owner-approved 2026-12-16).
A backend started with `FITFLEX_ENV=uat` answers `GET /health` with

```json
{ "status": "ok", "service": "fitflex-functions", "version": "1.0", "environment": "uat",
  "uat": { "database": "fitflex_uat_…", "databaseVerified": true, "integrations": "none", "data": "synthetic" } }
```

only when **all** of these hold at that moment:
1. the start-up check of the real connection passed: the expected local `fitflex_uat_*` database, through a
   `fitflex_uat_*` account that owns it and has no superuser, create-database, create-role, replication or row-security
   bypass rights;
2. a live connection still passes that check now;
3. the settings still pass the guard: local host only, not `NODE_ENV=production`, no CI switch, a UAT-only signing
   secret, and **no production integration** (Firebase service account, SMS/Beem, e-mail, AzamPay/Selcom, WhatsApp/Meta,
   alerts). So no live payment, settlement, SMS, e-mail or push can be processed;
4. **synthetic data:** every account e-mail is empty or at a reserved test domain (`.test`, `.invalid`, `.example`,
   `.localhost`, `example.com/.net/.org`).

Otherwise the answer has no `environment`, only `uatProblem: <code>`, and the UAT app shows its stop screen. Production
(`FITFLEX_ENV` unset) answers exactly as before. Automated evidence: `specs/health-uat-declaration.specs.mjs` (17
refusal cases plus a real throwaway database whose answer flips to refused when a real-looking e-mail is added).

The app accepts the backend only with that full proof (`uatHealthProvesIsolation`, 13 cases in
`test/uat_build_test.dart`).

### How the workflow can start without touching `main` (D-R76 branch prerequisite)

GitHub only offers **Run workflow** for workflows that exist on the default branch (`main`); this file is not on
`main` and must not be merged there for this purpose. Safe alternative built in: a push to the branch
**`uat/rewards-apk`** starts it, reading `UAT_API_BASE` from repository variables. The owner (or I, on the owner's
word) pushes the reviewed `release-candidate` commit to that branch; nothing else runs from it. Once the file reaches
`main` through a normal promotion, the button works too.

### Install identity (F-UAT-5, approved 2026-12-22)

| | Production (unchanged) | UAT |
|---|---|---|
| Package | `com.fitflexafrica.mobile` | `com.fitflexafrica.mobile.uat` |
| Name on the phone | FitFlex Af | **FitFlex UAT** |
| Icon | FitFlex icon | FitFlex icon with an amber `#B54708` (design token `warning700`) frame and a "UAT" band |
| In the app | — | "UAT" ribbon on every screen; stop screen if not isolated; refuses to run under the production package |
| Build | release, upload key, Play | **debug only** (Gradle refuses `fitflexUat=true` for release, profile or bundle builds) |
| Network | as before | **HTTPS only**; trusts the private UAT test certificate the owner installs (UAT network policy, UAT build only) |
| Firebase | production project, unchanged | the UAT project's Android app for `com.fitflexafrica.mobile.uat` |

How: `flutter build apk --debug --android-project-arg=fitflexUat=true …`. Without the property nothing changes, and
none of `android/app/src/uat/` is packaged. Both apps install side by side. The workflow checks the built APK's
package, label and debug flag (`aapt2 dump badging`) before uploading it.

## 2. Owner instructions (exact steps; nothing here has been done for you)

### 1. Create the Firebase UAT project (Firebase console, owner)
1. https://console.firebase.google.com → **Add project** → name **FitFlex UAT** (project id e.g. `fitflex-uat`; it must
   **not** be `fitflex-af-pilot`). Google Analytics: off. Plan: Spark (free). **Never add the UAT app to the production
   project.**
2. Note the **project id** exactly (Project settings → General).

### 2. Register `com.fitflexafrica.mobile.uat` (same console)
1. In the UAT project: **Add app → Android**. Package name **`com.fitflexafrica.mobile.uat`**, nickname "FitFlex UAT".
   No SHA certificate is needed for this test (PIN sign-in on the UAT backend; Firebase is not used to sign in).
2. **Download `google-services.json`**. Keep it off shared drives, chats and repositories.

### 3. Secret `GOOGLE_SERVICES_JSON_UAT` (GitHub, owner)
github.com/fahamutech/fitflex-mobile → Settings → Secrets and variables → Actions → **New repository secret**: name
`GOOGLE_SERVICES_JSON_UAT`, value = the whole file's contents. Then delete the downloaded file.

### 4. Variable `UAT_FIREBASE_PROJECT_ID` (same page, Variables tab)
**New repository variable**: `UAT_FIREBASE_PROJECT_ID` = the project id from step 1, typed by hand (independent check:
the workflow refuses if the secret names another project or production's id or number).

### 5. Variable `UAT_API_ALLOWED_HOSTS`
The Mac's private Wi-Fi address and/or `.local` name, comma-separated, e.g. `10.132.216.184,owners-mac.local` (from
`node scripts/uat/uat.mjs start`, which prints them). Only private addresses (10.x, 192.168.x, 172.16–31.x) or `.local`
names are accepted; anything public is refused.

### 6. Variable `UAT_API_BASE`
`https://<one of those hosts>:4310` (the Mac's HTTPS UAT gateway), e.g. `https://10.132.216.184:4310`. HTTPS only.
If the Mac's address changes, update both 5 and 6 and rebuild.

### 7. Start the isolated backend (on the Mac; existing approved local UAT, option B2)
In a `fitflex-functions` **release-candidate** checkout that includes the isolation-proof PR:
1. First time only: `node scripts/uat/uat.mjs setup --portal-repo=<fitflex-portal RC checkout>` (creates
   `~/.fitflex-uat`, the test CA, the `fitflex_uat_app` account and the made-up data).
2. Turn Rewards UAT on (once): add to `~/.fitflex-uat/uat.env`:
   ```
   UAT_REWARDS=true
   UAT_LOYALTY_CODE_HMAC_KEYS=uat1:<output of: openssl rand -hex 32>
   ```
3. `node scripts/uat/uat.mjs reset --yes`, then load the Rewards scenario data from `scripts/uat/README-rewards-demo.md`
   (made-up accounts only).
4. `node scripts/uat/uat.mjs start`. Every check must pass, including **"Backend proves it is an isolated UAT backend
   (/health)"** and **"Rewards UAT switches on in the backend"**. The backend listens on 127.0.0.1 only; phones reach
   it through the HTTPS gateway on the Wi-Fi. Nothing is exposed to the internet: no tunnel, no port forwarding.
5. On each test phone, install and trust the test certificate (parent repo `docs/gym-directory/47-uat-device-connection.md`
   §3 Android, §2 iPhone) and compare the fingerprint.

### 8. Build and install the APK
1. After this proposal is reviewed and steps 1–7 are done, and **only on your word**, the reviewed
   `release-candidate` commit (with #357) is pushed to branch `uat/rewards-apk`; the workflow builds a debug APK.
2. Actions → the run → **Artifacts** → download. Open `uat-build-manifest.json`: package
   `com.fitflexafrica.mobile.uat`, your API host, your UAT Firebase project, the three Rewards switches.
3. On a dedicated test phone: allow installing from that source, install `app-debug.apk`. "FitFlex UAT" appears beside
   FitFlex Af (if installed); nothing about the Play app changes.

### 9. Confirm the correct UAT environment (before any test)
- The icon is amber-framed "UAT"; the app shows the **UAT** ribbon on every screen.
- It opens past the start screen, which means the backend proved isolation. A **stop screen** ("UAT build stopped…") means
  stop: record its code, do not work around it.
- Sign in with a seeded test account only. Rewards screens are visible.
- On the Mac, `node scripts/uat/uat.mjs health` is all green.

### 10. Shutdown and cleanup
1. `node scripts/uat/uat.mjs revoke --all` (ends UAT sessions), then `node scripts/uat/uat.mjs stop`.
2. Uninstall **FitFlex UAT** from each phone; remove the test certificate (doc 47 §3/§2 "Remove").
3. Optional, when UAT is finished: delete the GitHub secret and variables (steps 3–6), and the Firebase UAT project; delete
   the `uat/rewards-apk` branch; `rm -rf ~/.fitflex-uat` on the Mac (destroys the test CA; phones then need nothing more).

## 3. iPhone

**Safari (now, no new resources):** the member and partner flows run in iPhone Safari against the same Mac gateway:
- **now:** the UAT portal at `https://<Mac IP>:4311/` (partner redemption, history and status on the portal);
- **proposed, not built:** the member app as a Flutter web UAT build served by the same gateway (a small addition to
  `uat.mjs`, like `build-portal`; needs your OK).

The test certificate must be installed and trusted (doc 47 §2). Camera access in Safari needs HTTPS, which the gateway
gives. This is evidence class **"iPhone Safari web"**, never native iOS (D-R79).

**Native iOS (proposal only; needs founder decisions and owner actions):** today the iOS Firebase options are compiled
into the app, TestFlight shares the production bundle id `com.fitflexafrica.app` and App Store Connect record, and the
app refuses to start a UAT build on iOS. A safe native path:

| Step | What | Who |
|---|---|---|
| i1 | Decide the route: (a) **development build installed from Xcode** to registered test iPhones (no App Store Connect change; needs the iPhones' UDIDs on the Apple developer team), or (b) a separate App Store Connect app `com.fitflexafrica.app.uat` on TestFlight (internal testers only) | founder |
| i2 | Register bundle id `com.fitflexafrica.app.uat` in the Apple developer account (team UT3M2LB58H) | owner (Apple admin) |
| i3 | In the Firebase **UAT** project add an iOS app for `com.fitflexafrica.app.uat`; download `GoogleService-Info.plist` (kept as a secret, never committed) | owner |
| i4 | Code (proposed, not made): iOS Firebase options overridable by `FIREBASE_IOS_*` defines as on Android; a UAT Xcode configuration with the `.uat` bundle id, "FitFlex UAT" display name, UAT icon, and App Transport Security allowing the Mac's private address over HTTPS with the test CA | me, after approval |
| i5 | Route (b) only: a separate workflow uploading to the UAT app's TestFlight (internal group) | me + owner secrets |

Production Firebase is never used for iOS UAT. Until i1–i5 exist, iPhone evidence is Safari only.

## 4. Evidence classes and what stays pending
Native Android (UAT app), iPhone Safari web, Android browser, desktop and tablet portal, real webcam, real USB scanner
and simulated browser are reported separately (D-R79). **Physical-device testing stays pending until real device
evidence exists.** Camera, push, background behaviour, app kill and real networks need real devices.

## 5. What this PR does not do
- Create the Firebase UAT project, apps, secret or variables, or push to `uat/rewards-apk` (owner, after review).
- Change any production secret, variable, workflow, signing, package, store listing or Firebase project.
- Expose the backend publicly.
- Merge: it is a reviewable proposal.

## Campaign-enabled profile (D-R137, optional)

The UAT build has two profiles. Nothing changes unless the person starting the build asks for the second one.

| | Baseline (M6f) | Campaign-enabled |
|---|---|---|
| App switches | `LOYALTY_REWARDS`, `LOYALTY_REDEMPTION`, `LOYALTY_PARTNER_REDEMPTION` | the same, plus `LOYALTY_PARTNER_CAMPAIGNS` |
| Android | default; a push to `uat/rewards-apk` always builds this | tick "rewards_campaigns" when starting the workflow by hand |
| iOS Simulator | default | `UAT_REWARDS_CAMPAIGNS=true scripts/uat/ios-uat.sh …` |
| UAT backend | baseline profile | its own campaign profile (`UAT_REWARDS_CAMPAIGNS=true` in the operator's `uat.env`) |
| Isolation checks, UAT package / bundle, Firebase rules | unchanged | unchanged |

The build manifest names the profile and lists the switches; it prints no keys, addresses beyond the host, or account details. Production defaults are untouched: with no defines every Rewards switch is off.
