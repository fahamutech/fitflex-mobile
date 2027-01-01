# Update notice

When a newer build is out, the app says so over Home: a sheet with "Update now" and "Later" (`lib/shared/app_update/`).
It looks on arriving at Home and on coming back to the app, at most once an hour, and a build that has been offered
stays quiet for 24 hours. With no answer (offline, an error) nothing is shown.

| Build | `APP_UPDATES` | How it knows | "Update now" opens |
| --- | --- | --- | --- |
| Android testers (`distribute-android.yml`) | `testers` | `testers.json` on the `app-version` branch, written by the workflow after each build is sent | That build's page in Firebase App Distribution |
| Google Play (`release-play-store.yml`) | `play` | Google Play's In-App Updates library, so only once Play offers the build to this person | Play's own full-screen update, else the Play page |
| iPhone (`ios-testflight.yml`) | `app_store` | The App Store's public lookup for app 6828055385; no answer until the app is listed | The App Store page |
| Web, debug, UAT | not set | No check | |

- **Builds made before this have no notice.** People on them update the old way once.
- **TestFlight** tells its own testers about each new build; the app adds nothing to that.
- The tester list is read from this repository without signing in, so it works only while the repository is public.
- To leave the notice out of a build, set `TESTERS_APP_UPDATES`, `PLAY_APP_UPDATES` or `IOS_APP_UPDATES` to `off`. To
  stop it in testers' builds already out, delete the `app-version` branch (the next testers' build makes it again).
- The App Store compares version names, so each release there needs a higher `version:` in `pubspec.yaml`.
