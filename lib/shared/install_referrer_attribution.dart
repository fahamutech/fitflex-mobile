import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'auth_state.dart';

/// Build-time switch for campaign attribution from the Google Play install
/// referrer. Off by default: `--dart-define=ACQUISITION_INSTALL_REFERRER=true`
/// turns it on. Android only. The backend also needs `ACQUISITION_GATEWAY`;
/// with that off it answers 404, nothing is saved and the app tries again
/// the next time it is opened.
const bool kAcquisitionInstallReferrer = bool.fromEnvironment(
  'ACQUISITION_INSTALL_REFERRER',
);

bool? _debugOverride;

/// Whether install-referrer attribution is on in this build.
bool get acquisitionInstallReferrerEnabled =>
    _debugOverride ?? kAcquisitionInstallReferrer;

/// Lets tests run both sides of the flag. Null: the build value.
@visibleForTesting
set debugAcquisitionInstallReferrerOverride(bool? value) =>
    _debugOverride = value;

/// Set on this device once the referrer has been dealt with: saved by the
/// server, already answered there, or found to carry no campaign.
const kInstallReferrerDoneKey = 'ff.acquisition.referrer.done';

/// Longest referrer text that is looked at. The /join page writes at most
/// six short codes; anything longer is not one of ours.
const kInstallReferrerMaxLength = 1024;

/// Most `key=value` pairs that are looked at.
const kInstallReferrerMaxPairs = 24;

// The referrer keys the /join page writes (fitflex-website join.js
// `withReferrer`) and the field of POST /me/acquisition-source each one
// becomes. `utm_content` is written too, but the endpoint has no field for
// it, so it is not sent.
const _referrerKeys = <String, String>{
  'utm_source': 'source',
  'utm_medium': 'medium',
  'utm_campaign': 'campaign',
  'ff_partner': 'partner',
  'ff_ref': 'ref',
};

// The same rules as the backend's `cleanAttribution`
// (fitflex-functions src/shared/acquisition.mjs).
final _attributionValue = RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$');
final _separators = RegExp(r'[._-]');
final _phoneLike = RegExp(r'^\d{9,15}$');
final _mailboxLike = RegExp(
  r'(^|[._-])(gmail|googlemail|yahoo|ymail|hotmail|outlook|icloud|protonmail)'
  r'\.(com|me|net|co\.[a-z]{2}|[a-z]{2})$',
);

/// A value that fits the charset but looks like a phone number or a
/// mailbox. The backend never stores one, so it is never sent.
@visibleForTesting
bool looksPersonalAttribution(String value) =>
    _phoneLike.hasMatch(value.replaceAll(_separators, '')) ||
    _mailboxLike.hasMatch(value);

/// One campaign value as the backend takes it (trimmed, lower case, 1 to 64
/// of `a-z 0-9 . _ -` starting with a letter or digit, and not a phone
/// number or mailbox), else null.
@visibleForTesting
String? cleanAttributionValue(String input) {
  final value = input.trim().toLowerCase();
  if (!_attributionValue.hasMatch(value)) return null;
  return looksPersonalAttribution(value) ? null : value;
}

/// The campaign codes in a Play install referrer, keyed by the request field
/// they are sent as (`source`, `medium`, `campaign`, `partner`, `ref`).
///
/// The text is whatever was written into the Play link, so it is treated as
/// untrusted: only the known keys are read, the first of each, and a value
/// that is not a valid code is dropped. Empty when there is nothing to send:
/// no referrer, an install that did not come from a link (Play's
/// `utm_source=google-play&utm_medium=organic`), or nothing but a medium,
/// which the backend refuses on its own.
Map<String, String> parseInstallReferrer(String? raw) {
  const nothing = <String, String>{};
  if (raw == null || raw.isEmpty || raw.length > kInstallReferrerMaxLength) {
    return nothing;
  }
  var text = raw;
  // Play hands the text over already decoded. If it is still encoded as a
  // whole (no "=" in it at all), decode it once; never more than once.
  if (!text.contains('=') && text.contains('%')) {
    try {
      text = Uri.decodeQueryComponent(text);
    } catch (_) {
      return nothing;
    }
    if (text.length > kInstallReferrerMaxLength) return nothing;
  }
  final seen = <String>{};
  final found = <String, String>{};
  var pairs = 0;
  for (final pair in text.split('&')) {
    if (++pairs > kInstallReferrerMaxPairs) break;
    final at = pair.indexOf('=');
    if (at <= 0) continue;
    final field = _referrerKeys[pair.substring(0, at)];
    // Unknown key, or a second copy of one already read.
    if (field == null || !seen.add(field)) continue;
    // Valid codes need no escaping, so the value is taken as written: an
    // escaped one fails the check and is dropped.
    final value = cleanAttributionValue(pair.substring(at + 1));
    if (value != null) found[field] = value;
  }
  final named =
      found.containsKey('campaign') ||
      found.containsKey('partner') ||
      found.containsKey('ref');
  // What Play reports for an install that did not come from a link.
  if (!named &&
      found['source'] == 'google-play' &&
      found['medium'] == 'organic') {
    return nothing;
  }
  // The backend needs a source, campaign, partner or ref.
  if (!named && !found.containsKey('source')) return nothing;
  return found;
}

/// What the phone answered. [confirmed] false: Play could not be asked this
/// time (not Android, no Play Store, no answer), so nothing is known yet.
typedef InstallReferrerRead = ({bool confirmed, String referrer});

/// Asks the platform for the install referrer.
abstract class InstallReferrerReader {
  Future<InstallReferrerRead> read();
}

/// Google Play's Install Referrer service, through a method channel to
/// MainActivity. Android only: on iOS and the web the channel is never
/// called and the answer is "not confirmed".
class PlatformInstallReferrerReader implements InstallReferrerReader {
  const PlatformInstallReferrerReader();

  static const _channel = MethodChannel('fitflex/install_referrer');
  static const _unknown = (confirmed: false, referrer: '');

  @override
  Future<InstallReferrerRead> read() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return _unknown;
    }
    try {
      final answer = await _channel
          .invokeMapMethod<String, Object?>('read')
          .timeout(const Duration(seconds: 5));
      if (answer == null || answer['status'] != 'ok') return _unknown;
      final referrer = answer['referrer'];
      return (confirmed: true, referrer: referrer is String ? referrer : '');
    } catch (_) {
      return _unknown;
    }
  }
}

/// How one attempt ended.
enum InstallReferrerOutcome {
  /// The flag is off, or this is not an Android app.
  off,

  /// Nobody is signed in.
  notSignedIn,

  /// Already dealt with on this device.
  done,

  /// Already tried since the app was opened; the next try is the next time.
  triedThisLaunch,

  /// Play could not be asked. Tried again the next time the app is opened.
  unread,

  /// No campaign in the referrer. Remembered; never read again.
  nothingToSend,

  /// The server saved it. Remembered.
  saved,

  /// The server already had an answer for this account. Remembered.
  alreadySet,

  /// Not saved (backend switched off, offline, refused). Tried again the
  /// next time the app is opened.
  notSaved,
}

bool _triedThisLaunch = false;

/// Forgets that an attempt was made since the app was opened.
@visibleForTesting
void debugResetInstallReferrerAttempt() => _triedThisLaunch = false;

/// Reads the Play install referrer and, if it names a campaign, saves it for
/// the signed-in account as `method: 'link'`. Never throws.
///
/// At most one attempt each time the app is opened, and none once it is
/// marked done on this device: after the server saved it or already had an
/// answer (first write wins there), or when the referrer has no campaign.
/// While the backend answers 404 (`ACQUISITION_GATEWAY` off) or cannot be
/// reached, nothing is marked and the next launch tries again. The referrer
/// is not kept on the device and is never logged.
Future<InstallReferrerOutcome> sendInstallReferrerOnce({
  required ApiClient api,
  required AuthState auth,
  InstallReferrerReader reader = const PlatformInstallReferrerReader(),
}) async {
  try {
    if (!acquisitionInstallReferrerEnabled ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return InstallReferrerOutcome.off;
    }
    final id = auth.user?['id'];
    if (id == null || !auth.isSignedIn) {
      return InstallReferrerOutcome.notSignedIn;
    }
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(kInstallReferrerDoneKey) == true) {
      return InstallReferrerOutcome.done;
    }
    if (_triedThisLaunch) return InstallReferrerOutcome.triedThisLaunch;
    _triedThisLaunch = true;

    final read = await reader.read();
    if (!read.confirmed) return InstallReferrerOutcome.unread;
    final attribution = parseInstallReferrer(read.referrer);
    if (attribution.isEmpty) {
      await prefs.setBool(kInstallReferrerDoneKey, true);
      return InstallReferrerOutcome.nothingToSend;
    }
    // Signed out, or another account signed in, while Play was answering.
    if (!auth.isSignedIn || auth.user?['id'] != id) {
      return InstallReferrerOutcome.notSignedIn;
    }
    final answer = await api.saveLinkAcquisitionSource(
      source: attribution['source'],
      medium: attribution['medium'],
      campaign: attribution['campaign'],
      partner: attribution['partner'],
      ref: attribution['ref'],
    );
    if (answer['saved'] == true) {
      await prefs.setBool(kInstallReferrerDoneKey, true);
      return InstallReferrerOutcome.saved;
    }
    if (answer['saved'] == false && answer['reason'] == 'already_set') {
      await prefs.setBool(kInstallReferrerDoneKey, true);
      return InstallReferrerOutcome.alreadySet;
    }
    return InstallReferrerOutcome.notSaved;
  } catch (error) {
    // Only the kind of error: never the referrer or the request.
    debugPrint('Install referrer not saved (${error.runtimeType})');
    return InstallReferrerOutcome.notSaved;
  }
}
