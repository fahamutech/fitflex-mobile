# FitFlex Rewards — device UAT build (proposal, D-UAT-1 / D-UAT-2)

Status: **proposal for review; not merged; nothing external created.** Owner decisions of 2026-12-21: prepare a separate
Firebase UAT configuration and a workflow proposal (D-UAT-1); prefer the existing private local UAT approach, with a
restricted HTTPS alternative where needed (D-UAT-2). No production secret is read, changed or moved by this proposal.

## 1. What this PR adds

- `.github/workflows/uat-rewards-apk.yml` — **manual only** (`workflow_dispatch`). Builds a debug APK with
  `LOYALTY_REWARDS=true` that talks to the backend URL you type, with a separate Firebase UAT client config.
  It refuses to build when the URL is the live server or the repository's `API_BASE`, when `GOOGLE_SERVICES_JSON_UAT`
  is missing, or when that config names the **same Firebase project** as `GOOGLE_SERVICES_JSON`. It never deploys,
  distributes, tags or uploads to a store; the APK is a 7-day workflow artifact.
- This document. No existing workflow changes (`build-flutter.yml`, `distribute-android.yml`, `ios-testflight.yml`,
  `deploy-web.yml`, `release-play-store.yml` are untouched).

## 2. Firebase UAT configuration (owner actions, in order)

1. In the Firebase console, create a **separate project** (e.g. "FitFlex UAT"); do not add an app to the production project.
2. Add an Android app with package **`com.fitflexafrica.mobile`** (the app's `applicationId`; a different project may use
   the same package). Download its `google-services.json`.
3. In GitHub → fitflex-mobile → Settings → Secrets → Actions, create **`GOOGLE_SERVICES_JSON_UAT`** with that file's contents.
4. (iOS, later) add an iOS app with the app's bundle id to the same UAT project; an iOS UAT lane is a separate proposal
   because TestFlight builds share the production bundle and App Store Connect record.
5. The UAT backend keeps Firebase sign-in out of the loop: `VERIFICATION_EMAIL_PROVIDER=fake`, `IDENTITY_V2`,
   `V2_PIN_LOGIN`, seeded PIN accounts only (see memory rule "UAT: avoid Firebase prod sign-in"). Push to UAT phones would
   go through the UAT Firebase project only once the UAT backend is given that project's server credentials — not part
   of this proposal.

## 3. Reaching the UAT backend from a phone (D-UAT-2)

| Option | Android | iPhone | External resource | Recommendation |
|---|---|---|---|---|
| **A. Private local (existing approach)**: backend on the Mac, isolated `fitflex_ci_*`/`fitflex_uat_*` DB, phone on the same Wi-Fi, `http://<mac-lan-ip>:4460` | works: the app manifest already permits cleartext | blocked by App Transport Security for a LAN IP unless the build allows local networking | none | **use for Android** |
| **B. Restricted HTTPS, local CA**: a local TLS proxy on the Mac (`https://<mac-name>.local:4461`) with a private CA certificate installed and trusted only on the test phones | needs a debug network-security config trusting user CAs (small, debug-only change; not in this PR) | works once the CA profile is installed and trusted | none (a local tool on the Mac; needs your OK as a new tool) | **use for iPhone** |
| C. Private tailnet HTTPS (e.g. Tailscale Serve, tailnet-only, never Funnel) | works | works | an account and an app on each phone | only if A/B are not workable |

In every option the backend runs against an isolated database with seeded accounts, and the Rewards switches are set only in
that process. Camera scanning, push, background behaviour and real network conditions still need the physical devices;
browser runs (Flutter web with a fake camera) are **not** device testing.

## 4. Running it (after the owner has done §2)

1. Start the isolated UAT backend reachable from the phones (option A or B), seeded with `scripts/uat/rewards-demo.mjs`.
2. Actions → "UAT Rewards APK" → Run workflow: `uat_api_base` = that URL, `uat_rewards` = true.
3. Download the artifact, sideload on the test Android phones (not the owner's personal phone without asking).
4. Run the device scenarios D1–D11 from the parent `docs/plans/rewards-m5-device-uat-readiness-2026-12-20.md`.

## 5. What this PR does not do

- Create the Firebase UAT project, app or secret (owner).
- Change any production secret, variable, workflow, store listing or Firebase project.
- Merge: it is a reviewable proposal.
