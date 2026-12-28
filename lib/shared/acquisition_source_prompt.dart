import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_scope.dart';
import 'components/ff_alert.dart';
import 'components/ff_button.dart';
import 'components/ff_filter_chip.dart';
import 'components/ff_sheet.dart';
import 'components/ff_text_field.dart';
import 'design_tokens.dart';
import 'i18n.dart';
import 'install_referrer_attribution.dart';

/// Build-time switch for the optional "How did you hear about FitFlex?"
/// question. Off by default: `--dart-define=ACQUISITION_SOURCE_PROMPT=true`
/// turns it on. The backend also needs `ACQUISITION_GATEWAY`; with that off
/// it answers 404 and nothing is shown.
const bool kAcquisitionSourcePrompt = bool.fromEnvironment(
  'ACQUISITION_SOURCE_PROMPT',
);

bool? _debugOverride;

/// Whether the question is on in this build.
bool get acquisitionSourcePromptEnabled =>
    _debugOverride ?? kAcquisitionSourcePrompt;

/// Lets widget tests render both sides of the flag. Null: the build value.
@visibleForTesting
set debugAcquisitionSourcePromptOverride(bool? value) =>
    _debugOverride = value;

/// The `heardVia` values the backend accepts, in the order they are shown.
/// Each has a label under `acquisition.via.<value>`.
const kAcquisitionHeardVia = <String>[
  'instagram',
  'facebook',
  'whatsapp',
  'tiktok',
  'friend',
  'gym',
  'trainer',
  'vendor',
  'employer',
  'hotel',
  'event',
  'website',
  'other',
];

final _inviteCode = RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$');

/// The invite code as the backend takes it (trimmed, lower case), or null
/// when it is empty or not a valid code; a null is left out of the request.
String? normaliseInviteCode(String input) {
  final code = input.trim().toLowerCase();
  return _inviteCode.hasMatch(code) ? code : null;
}

/// What the member answered: one of [kAcquisitionHeardVia] and, if a valid
/// one was typed, the invite code.
typedef AcquisitionAnswer = ({String heardVia, String? ref});

/// Sends one answer; true once the server has it (or already had one).
typedef AcquisitionSend = Future<bool> Function(AcquisitionAnswer answer);

/// Mounted over the member home. Asks a signed-in member once, after the
/// home is showing, how they heard about FitFlex. Never during sign-up. A
/// failed or disabled (404) status request shows nothing and the member is
/// asked on a later visit instead.
///
/// Before that, on Android builds with `ACQUISITION_INSTALL_REFERRER` on,
/// the campaign codes of the link the app was installed from are saved once
/// ([sendInstallReferrerOnce]). The server keeps one answer per account,
/// whichever arrives first, so a member whose link was saved is told `set`
/// by the status request and is not asked the question.
///
/// "Asked on this device" is remembered when the member skips or closes the
/// sheet, or once their answer is saved. An answer that could not be saved
/// is not remembered as asked: the sheet stays open to retry or skip.
class AcquisitionSourceArrival extends StatefulWidget {
  const AcquisitionSourceArrival({
    super.key,
    required this.child,
    this.deepLink = false,
  });

  final Widget child;

  /// The home was opened from a link (a query or fragment): don't ask now.
  final bool deepLink;

  @override
  State<AcquisitionSourceArrival> createState() =>
      _AcquisitionSourceArrivalState();
}

class _AcquisitionSourceArrivalState extends State<AcquisitionSourceArrival> {
  @override
  void initState() {
    super.initState();
    final ask = acquisitionSourcePromptEnabled && !widget.deepLink;
    if (!ask && !acquisitionInstallReferrerEnabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    if (!mounted) return;
    final scope = AppScope.of(context);
    final api = scope.api;
    final auth = scope.auth;
    final user = auth.user;
    final id = user?['id'];
    if (user == null || id == null || !auth.isSignedIn) {
      return;
    }
    if ((user['userType']?.toString() ?? auth.role) != 'member') return;
    // First, so the status request below already knows about a saved link.
    if (acquisitionInstallReferrerEnabled) {
      await sendInstallReferrerOnce(api: api, auth: auth);
      if (!mounted) return;
    }
    if (!acquisitionSourcePromptEnabled || widget.deepLink) return;
    final key = 'ff.acquisition.asked.$id';
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(key) == true) return;
      final status = await api.myAcquisitionSource();
      if (status['set'] == true) {
        // Already answered (on another device): never ask here either.
        await prefs.setBool(key, true);
        return;
      }
      if (status['set'] != false) return;
      if (!mounted ||
          auth.user?['id'] != id ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      final saved = await showFFSheet<bool>(
        context,
        title: context.tr('acquisition.title'),
        child: AcquisitionSourceForm(
          onSend: (answer) async {
            try {
              // {saved: true}, or {saved: false, reason: 'already_set'}:
              // either way the server has an answer for this account.
              await api.saveAcquisitionSource(
                heardVia: answer.heardVia,
                ref: answer.ref,
              );
            } catch (error) {
              debugPrint('Acquisition source not saved: $error');
              return false;
            }
            try {
              await prefs.setBool(key, true);
            } catch (error) {
              // The server says `set` next time, which marks it then.
              debugPrint('Acquisition source saved, not remembered: $error');
            }
            return true;
          },
        ),
      );
      // Skipped or closed: their choice not to answer, so never ask again.
      if (saved != true) await prefs.setBool(key, true);
    } catch (error) {
      debugPrint('Acquisition source prompt unavailable: $error');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The sheet's content. Send hands the answer to [onSend] and pops with
/// `true` once it is saved; if it is not, the sheet stays open with what was
/// picked and a line saying so. Skip pops with nothing.
class AcquisitionSourceForm extends StatefulWidget {
  const AcquisitionSourceForm({super.key, required this.onSend});

  final AcquisitionSend onSend;

  @override
  State<AcquisitionSourceForm> createState() => _AcquisitionSourceFormState();
}

class _AcquisitionSourceFormState extends State<AcquisitionSourceForm> {
  final _code = TextEditingController();
  String? _heardVia;
  bool _sending = false;
  bool _failed = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _send(AcquisitionAnswer answer) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _failed = false;
    });
    var saved = false;
    try {
      saved = await widget.onSend(answer);
    } catch (error) {
      debugPrint('Acquisition source not saved: $error');
    }
    // Closed while it was being sent: nothing left to update.
    if (!mounted) return;
    if (saved) {
      Navigator.pop<bool>(context, true);
      return;
    }
    setState(() {
      _sending = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heardVia = _heardVia;
    final typed = _code.text.trim();
    final ref = normaliseInviteCode(typed);
    return Column(
      key: const Key('acquisition-source-form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('acquisition.body'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: FFTokens.spacingMd),
        Wrap(
          spacing: FFTokens.spacingSm,
          runSpacing: FFTokens.spacingXs,
          children: [
            for (final value in kAcquisitionHeardVia)
              FFFilterChip(
                key: Key('acquisition-via-$value'),
                label: context.tr('acquisition.via.$value'),
                selected: heardVia == value,
                selection: FFChipSelection.radio,
                tone: FFFilterChipTone.tint,
                onSelected: () => setState(() => _heardVia = value),
              ),
          ],
        ),
        const SizedBox(height: FFTokens.spacingMd),
        FFTextField(
          key: const Key('acquisition-code'),
          controller: _code,
          label: context.tr('acquisition.code'),
          // A code that can't be sent is left out; it never blocks Send.
          helperText: typed.isNotEmpty && ref == null
              ? context.tr('acquisition.codeHint')
              : null,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: FFTokens.spacingMd),
        if (_failed) ...[
          Semantics(
            liveRegion: true,
            child: FFAlert(
              key: const Key('acquisition-error'),
              message: context.tr('acquisition.saveFailed'),
              tone: FFAlertTone.error,
            ),
          ),
          const SizedBox(height: FFTokens.spacingMd),
        ],
        FFButton(
          key: const Key('acquisition-send'),
          label: context.tr('acquisition.send'),
          fullWidth: true,
          loading: _sending,
          onPressed: heardVia == null
              ? null
              : () => _send((heardVia: heardVia, ref: ref)),
        ),
        const SizedBox(height: FFTokens.spacingSm),
        FFButton(
          key: const Key('acquisition-skip'),
          label: context.tr('acquisition.skip'),
          variant: FFButtonVariant.ghost,
          fullWidth: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
