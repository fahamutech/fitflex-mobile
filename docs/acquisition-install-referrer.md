# Campaign attribution from the Play install referrer (Android)

Status: **built, switched off**. Needs a real Android phone and a Play
install to verify (see the end).

## What it does

The website's `/join` page adds the visitor's campaign codes to the Google
Play link (`&referrer=utm_source=…&utm_campaign=…&ff_partner=…&ff_ref=…`).
Google Play keeps that text and hands it to the app after install. The app
reads it once and saves the codes for the signed-in member, so the Growth
report can count registrations per campaign and partner.

- Android only. iOS and the web never call it; nothing was added to the iOS
  app (no pub package, no pod). The Android side is
  `InstallReferrerReader.kt`, a method channel (`fitflex/install_referrer`)
  over Google's `com.android.installreferrer:installreferrer` library.
- Off unless the build has `--dart-define=ACQUISITION_INSTALL_REFERRER=true`.
  The backend also needs `ACQUISITION_GATEWAY`; while that is off it answers
  404, nothing is saved and the app tries again the next time it is opened.
- Runs after the member home is showing, for a signed-in member, at most once
  each time the app is opened. It stops for good on this install once the
  server saved the codes, the server already had an answer for the account,
  or the referrer carried no campaign (an install that did not come from a
  link).
- Sent to `POST /me/acquisition-source` as `method: "link"` with any of
  `source`, `medium`, `campaign`, `partner`, `ref`. Only the keys the `/join`
  page writes are read (`utm_source`, `utm_medium`, `utm_campaign`,
  `ff_partner`, `ff_ref`); each value must be a short lower-case code
  (`[a-z0-9][a-z0-9._-]{0,63}`) and must not look like a phone number or a
  mailbox, the same rules the backend applies. Anything else in the referrer
  is ignored. `utm_content` is not sent: the endpoint has no field for it.
- The server keeps one answer per account, whichever arrives first. A member
  whose link codes were saved is therefore not asked "How did you hear about
  FitFlex?" (`ACQUISITION_SOURCE_PROMPT`): the server reports a source as
  set. A member who answered the question first keeps that answer and the
  link codes are not stored.
- These values are what the app says, not proof. Marketing counts only;
  never partner credit, referral rewards or payouts (backend
  `ACQUISITION_GATEWAY.md`).

## Google Play data safety

What is read: the install referrer text from the Google Play Store app on
the phone (the campaign codes that were in the Play link). No advertising
ID, Android ID or other device identifier is read, and the click and install
times Play also offers are not read. Nothing is combined to recognise a
device.

What is sent: up to five short campaign codes (source, medium, campaign,
partner, invite ref), once, to the FitFlex backend over HTTPS, attached to
the signed-in account. The raw referrer text is not sent, not stored on the
phone and not logged. The saved row is deleted with the account.

For the Play Console form this is account-linked marketing attribution
data, collected for analytics, not shared with third parties and not used
for advertising. The library adds one entry to the Android manifest of every
build, whether or not the switch is on: the
`com.google.android.finsky.permission.BIND_GET_INSTALL_REFERRER_SERVICE`
permission (no prompt is shown to the person). The data-safety answers and
the privacy policy wording should be confirmed by the owner before the
switch is turned on in a Play release.

## Not verified without a phone

- The library compiling into the APK and the merged manifest.
- A real referrer arriving after an install from a `/join` link. Test with
  an install from the Play internal track; the old `adb` referrer broadcast
  does not reach this library, which asks the Play Store app.
- A phone without the Play Store: expected "unavailable", tried again at the
  next launch, nothing sent.
