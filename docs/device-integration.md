# Device integration: preparation notes

Status: **phone step counting is built (Android)**, and **Health Connect is
built but switched off** (`HEALTH_CONNECT`). Apple Health and the wearables'
own APIs are still to do; this page is the checklist for them.

## Android: the phone's own step counter (built)

- `pedometer` reads Android's hardware step counter (`TYPE_STEP_COUNTER`,
  steps since the phone last started); `permission_handler` asks for
  `ACTIVITY_RECOGNITION` ("Physical activity"). Both are imported only in
  `lib/shared/activity/providers/phone_step_counter.dart`.
- Off until the member turns it on (Home, Activity tab, or Privacy & data).
  Counting starts then — steps from before aren't credited.
- `StepLedger` turns readings into daily totals: the difference between
  two readings goes to the day of the later one; a lower reading means the
  phone restarted; jumps over 100,000 are ignored; a day is capped at
  100,000.
- Readings: when the app opens or resumes, every minute while it's open,
  and about every 15 minutes in the background (`workmanager`).
- Each day is synced to `POST /me/device-activities` as
  `source: device`, `devicePlatform: phone_sensor`,
  `externalId: steps:yyyy-mm-dd`, dated at local midnight. The server keeps
  the higher total, so a day only goes up.
- Sign-out turns counting off and forgets the phone's days.
- Web and iPhone: not offered (no step sensor access / no iOS build yet).

## Three kinds of activity data

Every `Activity` has a `source`. The app groups them into three
`DataOrigin`s and labels each row with one of them:

| Origin | `source` values | Who creates it |
|---|---|---|
| **Device** | `device` + `devicePlatform` + `externalId` | Only a device provider, from a platform reading |
| **FitFlex** | `fitflex` | FitFlex itself, e.g. the server when a workout is completed |
| **Manual** | `manual`, `trainer`, `gym` | A person: the member, their trainer or gym |

Sample data (debug builds, `ACTIVITY_SAMPLE_DATA`) is marked `isSample`
and is always labelled **Sample**, never Device.

## Never fabricate device data

These rules are already enforced:

- `POST /me/activities` accepts only `source: manual`. Device and FitFlex
  records can't be typed in (`source_not_loggable`), and a manual entry
  can't carry `devicePlatform`, `externalId` or `deviceName`.
- A `device` record without a `devicePlatform` is shown as manual, not as
  measured.
- `genuineDeviceRecords()` drops anything a device provider returns that
  isn't `source: device` with that provider's platform and a record id.
- Health platform packages may only be imported under
  `lib/shared/activity/providers/` (see
  `test/device_data_architecture_test.dart`).

A provider must never estimate, interpolate or pad: no reading means no
record. Missing days stay at zero.

Device data is still reported by the member's phone, so the server can't
prove it came from a sensor. The sync endpoint should keep the plausibility
limits the log endpoint uses.

## Android: Health Connect (built, off)

Watch apps (Samsung Health, Garmin Connect, Zepp, Mi Fitness, Fitbit…) keep
steps and workouts in Health Connect on the phone. FitFlex reads them there,
so one link covers every watch whose app shares with it.

**Switch:** `--dart-define=HEALTH_CONNECT=true`. It decides both what the app
shows and what Gradle packages. Without it the Android app has no Health
Connect library, no health permission and no native code for it
(`src/healthConnectOff` stands in), and the build workflow checks that.

**How it works**

- `HealthConnectBridge.kt` reads; `HealthConnectSource` carries it to Dart;
  `HealthSync` decides what to send; the card is on Activity → Progress and
  the switch in Privacy & data.
- Reads `READ_STEPS`, `READ_DISTANCE`, `READ_EXERCISE`. No writing, no heart
  rate, no sleep, no background or history permission.
- Android 9 and up. 9 to 13 need the Health Connect app from Google Play; from
  14 it's part of Android. Older phones can still install FitFlex and don't
  see the card, so `minSdk` stays as it was (Google's library asks for 26;
  the manifest overrides it and the bridge checks first).
- Starts from the day the member connects. Reads when the app opens, when it
  comes back and every 5 minutes while open, the last 7 days each time,
  because a watch can hand over its data late.
- Daily steps are Health Connect's own totals, which count steps seen by two
  apps once. They go to `POST /me/device-activities` as `steps:yyyy-mm-dd`.
- **One record a day.** The phone's own counter usually saw the same steps.
  The server keeps one record per day across both, the higher count, and the
  app lays its own count over it by the same rule.
- Workouts carry their minutes and, when measured, distance. That distance is
  taken out of the day's distance so it counts once. They are private.
  (If the phone's own counter had the higher count that day, its distance is
  an estimate from all its steps and still overlaps the workout's, as it does
  today with a run recorded in FitFlex.)
- The same workout from two apps (Garmin and Strava) is kept once. One that
  overlaps a run recorded in FitFlex is left out by the server.
- A workout deleted in FitFlex isn't put back by the next pass.

**The server goes first.** The app needs the matching fitflex-functions change
(one record a day; workouts in `/me/device-activities`). Against a server
without it, a day counted by both sources would be added up, and a batch with
a workout in it would be refused.

**Before it's switched on for anyone**

- [ ] The server change is live.
- [ ] Tried on a real phone with a real watch: connect, steps, a workout,
      refuse, withdraw access, sign out. Android 14+ and one of 9 to 13.
- [ ] The privacy policy says FitFlex reads steps, distance and workouts from
      Health Connect and why, and that they aren't used for adverts. It must be
      the page `health_policy_url` opens.
- [ ] Play Console: the Health apps declaration for the three permissions, and
      the Data safety form.
- [ ] `HEALTH_CONNECT` added to the release workflows (it's in none of them).
- [ ] A Swahili speaker has read the new texts.

## Strava: runs out, not in (built, switched off)

`--dart-define=STRAVA_SEND=true` shows "Connect Strava" and then "Send to
Strava" on a run FitFlex recorded, and a switch under Privacy & data while it
is connected. The server does the talking to Strava and has a switch of the
same name; how it works, its settings and what to do before turning it on are
in fitflex-functions `docs/strava-send.md`.

Nothing is read from Strava: its API policy lets a member's Strava data be
shown only to that member. On Android a run from Strava can still arrive
through Health Connect, which Strava writes to by itself.

## iOS: Apple Health (HealthKit)

- [ ] Enable the HealthKit capability (adds `Runner.entitlements` with
      `com.apple.developer.healthkit`).
- [ ] Add `NSHealthShareUsageDescription` to `Info.plist`. Add
      `NSHealthUpdateUsageDescription` only if we ever write to Health.
- [ ] Read `stepCount`, `distanceWalkingRunning`, `appleExerciseTime` and
      workouts.
- [ ] Daily steps: use `HKStatisticsCollectionQuery`, which removes
      duplicates between iPhone and Watch.
- [ ] Check `HKHealthStore.isHealthDataAvailable()` first; some iPads don't
      have it.
- [ ] App Store: health data can't be used for advertising or stored in
      iCloud. The review notes should explain the feature.

## Fitbit, Garmin and other wearables

These connect server to server: OAuth, then the vendor pushes data to our
webhook. Garmin's Health API also needs partner approval. The server
would write `source: device` records with `devicePlatform: fitbit | garmin`
and the vendor's record id. Most watches already write to Apple Health or
Health Connect, so start there.

## Server work when a provider is built

- [ ] A sync endpoint (e.g. `POST /me/device-activities`) that upserts a
      batch by `(userId, devicePlatform, externalId)`. The unique index
      already exists.
- [ ] It requires `devicePlatform` and `externalId`, and applies the same
      plausibility limits as manual logging.
- [ ] Decide what disconnecting a platform does to records already synced.

## Why nothing is declared yet

Both stores review health permissions. Play requires a declaration and
expects every declared health permission to be used, and App Review
questions a HealthKit entitlement the app doesn't use. So the permissions,
entitlement and usage strings get added in the same change as the provider
that needs them.

## Recording runs with GPS (built, Android)

- Activity tab → **Record a run**: Start, Pause/Resume, Finish, then Save
  or Discard. `geolocator` runs as a location foreground service with an
  ongoing notification, so it keeps recording with the screen off; only
  "while in use" location permission is needed (the member starts it).
- Live numbers (`run_metrics.dart`) and the saved ones (the server's
  `run-metrics.mjs`, worked out from the uploaded track) use the same rules:
  points with accuracy worse than 30 m or implying more than 12 m/s are
  dropped; time and distance count only between pauses; climb is smoothed
  with a 3 m threshold; calories are estimated from weight (ACSM), none
  without a weight.
- A run in progress is saved on the phone as it goes and comes back paused
  if the app is closed.
- Saved as `type: running, source: fitflex` with `movingSeconds`,
  `elevationGainM`, `splits`; no steps (they're in the phone's daily count).
- The route (`ActivityRoute`) is private to the member: only
  `GET /me/activities/:id/route` returns it.
