# FitFlex Rewards — device UAT build (proposal, D-UAT-1 / D-UAT-2)

Status: **proposal for review; not merged; nothing external created.** Revised 2026-12-22 (D-R76). Owner decisions of 2026-12-21: prepare a separate
Firebase UAT configuration and a workflow proposal (D-UAT-1); prefer the existing private local UAT approach, with a
restricted HTTPS alternative where needed (D-UAT-2). No production secret is read, changed or moved by this proposal.

## 1. What this PR adds (revised 2026-12-22 for D-R76)

- `.github/workflows/uat-rewards-apk.yml` — never runs on pull requests, tags or `main`; never deploys or distributes.
  Builds a **debug** APK with **`LOYALTY_REWARDS`, `LOYALTY_REDEMPTION` and `LOYALTY_PARTNER_REDEMPTION` all on** and
  **`UAT_BUILD=true`** (a "UAT" ribbon on every screen). Production defaults do not change: none of these are set in any
  other workflow. No other Rewards switch is needed in the app; server flags are set on the UAT backend only.
- **Isolation, checked three times, fail-safe:**
  1. *Destination policy (workflow):* the UAT API host must be in the owner-set variable `UAT_API_ALLOWED_HOSTS`; it may
     not be the live server or the repository `API_BASE`; plain `http` is allowed only for a private LAN address or a
     `.local` name.
  2. *Firebase (workflow):* `GOOGLE_SERVICES_JSON_UAT` must name the project the owner declared separately in variable
     `UAT_FIREBASE_PROJECT_ID`, and its project id **and number** must differ from production (taken from the app code
     and from `GOOGLE_SERVICES_JSON`). Its Android app must match `com.fitflexafrica.mobile`.
  3. *In the app, at start-up:* a UAT build stops (bilingual stop screen) if its API is the live server, its Firebase
     project is production's, or its backend does not answer `GET /health` with `"environment":"uat"`.
- **Defect found and fixed in this revision:** the app passed hard-coded production Firebase options to
  `Firebase.initializeApp` on Android, so replacing `google-services.json` alone would **not** have moved sign-in to the
  UAT project. Android options can now be overridden at build time (`FIREBASE_ANDROID_*` dart-defines, written by the
  workflow from the UAT file); without them the production values are used exactly as before (unit-tested).
- **Configuration manifest:** `uat-build-manifest.json` (next to the APK in the artifact) lists commit, branch, run,
  APK SHA-256, package, API host, Firebase project id and the three switches. No key, token or URL path is printed; the
  Firebase API key is masked in the log.
- No existing workflow changes (`build-flutter.yml`, `distribute-android.yml`, `ios-testflight.yml`, `deploy-web.yml`,
  `release-play-store.yml` untouched).

### Backend identity (needs fitflex-functions#477)

The UAT backend declares itself by running with `FITFLEX_ENVIRONMENT_LABEL=uat`; `/health` then adds
`"environment":"uat"`. Production leaves it unset and its `/health` answer is unchanged. Until #477 is reviewed and
merged into the backend the UAT build uses, every UAT APK stops at start-up — by design.

### How the workflow can start without touching `main` (D-R76 branch prerequisite)

GitHub only offers **Run workflow** for workflows that exist on the default branch (`main`); this file is not on
`main` and must not be merged there for this purpose. Safe alternative built in: a push to the branch
**`uat/rewards-apk`** starts it, reading `UAT_API_BASE` from repository variables. The owner (or I, on the owner's
word) pushes the reviewed `release-candidate` commit to that branch; nothing else runs from it. Once the file reaches
`main` through a normal promotion, the button works too.

### Install identity (assessed, not changed)

The UAT APK has the production package `com.fitflexafrica.mobile` and the debug signature. On a phone that has the Play
version it **will not install over it** (signature mismatch); uninstalling the Play app first would lose that phone's
real sign-in. Recommendation: a separate install identity `com.fitflexafrica.mobile.uat` (Gradle
`applicationIdSuffix` for this build only, plus a matching Android app in the UAT Firebase project). That is a build
configuration change, so it is **proposed, not made** (founder decision F-UAT-5). Until then use phones without the
Play app.

## 2. Firebase UAT configuration (owner actions, in order — needs Firebase and GitHub admin)

1. In the Firebase console, create a **separate project** (e.g. "FitFlex UAT"); never add the UAT app to the production project.
2. Add an Android app with package **`com.fitflexafrica.mobile`** (or `com.fitflexafrica.mobile.uat` if F-UAT-5 is
   approved). Enable the same sign-in providers the test plan needs. Download its `google-services.json`.
3. GitHub → fitflex-mobile → Settings → Secrets and variables → Actions:
   - secret **`GOOGLE_SERVICES_JSON_UAT`** = that file's contents;
   - variable **`UAT_FIREBASE_PROJECT_ID`** = the UAT project id (typed separately, as an independent check);
   - variable **`UAT_API_ALLOWED_HOSTS`** = comma-separated approved UAT hosts (e.g. the Mac's LAN IP or `.local` name);
   - variable **`UAT_API_BASE`** = the UAT backend URL used by the `uat/rewards-apk` push.
4. (iOS, later) a separate proposal: TestFlight shares the production bundle and App Store Connect record, and iOS
   Firebase options are still compiled in (the app stops an iOS UAT build rather than reach production).
5. The UAT backend keeps Firebase sign-in out of the loop: `VERIFICATION_EMAIL_PROVIDER=fake`, `IDENTITY_V2`,
   `V2_PIN_LOGIN`, seeded PIN accounts only, plus `FITFLEX_ENVIRONMENT_LABEL=uat`.

## 3. Reaching the UAT backend from a phone (D-UAT-2)

| Option | Android | iPhone | External resource | Recommendation |
|---|---|---|---|---|
| **A. Private local (existing approach)**: backend on the Mac, isolated `fitflex_ci_*`/`fitflex_uat_*` DB, phone on the same Wi-Fi, `http://<mac-lan-ip>:4460` | works: the app manifest already permits cleartext | blocked by App Transport Security for a LAN IP unless the build allows local networking | none | **use for Android** |
| **B. Restricted HTTPS, local CA**: a local TLS proxy on the Mac (`https://<mac-name>.local:4461`) with a private CA certificate installed and trusted only on the test phones | needs a debug network-security config trusting user CAs (small, debug-only change; not in this PR) | works once the CA profile is installed and trusted | none (a local tool on the Mac; needs your OK as a new tool) | **use for iPhone** |
| C. Private tailnet HTTPS (e.g. Tailscale Serve, tailnet-only, never Funnel) | works | works | an account and an app on each phone | only if A/B are not workable |

In every option the backend runs against an isolated database with seeded accounts, and the Rewards switches are set only in
that process. Camera scanning, push, background behaviour and real network conditions still need the physical devices;
browser runs (Flutter web with a fake camera) are **not** device testing.

## 4. Running it (after the owner has done §2 and #477 is in the UAT backend)

1. Start the isolated UAT backend reachable from the phones (option A or B) with `FITFLEX_ENVIRONMENT_LABEL=uat`,
   Rewards server flags on, seeded with `scripts/uat/rewards-demo.mjs`.
2. Push the reviewed `release-candidate` commit to `uat/rewards-apk` (or, once on `main`, Actions → Run workflow).
3. Download the artifact; check `uat-build-manifest.json` (host, Firebase project, switches) before installing.
4. Sideload on dedicated test Android phones; the app must show the **UAT** ribbon. If it shows the stop screen, it
   is not isolated — do not work around it.
5. Run the M6f device plan (parent repo `docs/plans/rewards-m6f-device-uat-plan-2026-12-22.md`).

## 5. What this PR does not do

- Create the Firebase UAT project, app, secret or variables (owner).
- Change the app's install identity (proposed, F-UAT-5).
- Change any production secret, variable, workflow, store listing or Firebase project.
- Merge: it is a reviewable proposal.
