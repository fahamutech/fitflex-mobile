import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app_scope.dart';
import '../../shared/api_error_message.dart';
import '../../shared/check_in/payment_qr.dart';
import '../../shared/components/components.dart';
import '../../shared/design_tokens.dart';
import '../../shared/events/event_ticket.dart';
import '../../shared/api_client.dart';
import '../../shared/i18n.dart';
import '../../shared/pass_visits.dart';
import 'member_gyms_tab.dart' show haversineKm;
import 'rewards/reward_entry_points.dart';
import 'widgets/pass_level_visits.dart';

/// Member-scans-gym check-in (Tech Brief §5): the member scans the static QR
/// posted at the gym entrance. The backend runs the same BL-012 checks as a
/// staff scan, so failures come back with a specific reason.
///
/// With [paymentQrCheckinEnabled] the member can also scan the payment QR the
/// gym already has. That QR says which gym it was linked to, not where the
/// member is, so the app always asks "Are you at this gym?" first.
class MemberScanGymPage extends StatefulWidget {
  const MemberScanGymPage({
    super.key,
    this.warnFirst = false,
    this.locate = whereAmI,
  });

  /// Where the phone is, or null; replaced in tests.
  final Future<({double lat, double lng})?> Function() locate;

  /// The member's pass opens every gym level: ask before a visit here takes
  /// one from a higher level.
  final bool warnFirst;

  @override
  State<MemberScanGymPage> createState() => _MemberScanGymPageState();
}

class _MemberScanGymPageState extends State<MemberScanGymPage> {
  final MobileScannerController _camera = MobileScannerController();
  bool _busy = false;
  Map<String, dynamic>? _result;
  String? _error;

  /// An event ticket was scanned here (events S5 §4.7): refused locally.
  bool _eventTicket = false;
  Timer? _eventTicketTimer;

  /// "Payment QR" is chosen on the switch above the camera.
  bool _payment = false;

  /// The scanned payment QR belongs to no gym we know.
  bool _unknown = false;

  @override
  void dispose() {
    _eventTicketTimer?.cancel();
    _camera.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy || _result != null || _error != null || _unknown) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.isEmpty) return;
    if (isEventTicketPayload(code)) {
      if (_eventTicket) return;
      setState(() => _eventTicket = true);
      _eventTicketTimer?.cancel();
      _eventTicketTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _eventTicket = false);
      });
      return;
    }
    setState(() => _busy = true);
    try {
      await _camera.stop();
    } catch (_) {
      // Already stopping while a frame is processed.
    }
    if (!mounted) return;
    final locale = FFLocaleScope.of(context);
    try {
      if (paymentQrCheckinEnabled && await _scannedPayment(code)) return;
      if (!mounted) return;
      if (widget.warnFirst && !await _agreed(code)) {
        if (mounted) await _scanAgain();
        return;
      }
      if (!mounted) return;
      final res = await AppScope.of(context).api.scanGymQr(code);
      if (mounted) setState(() => _result = res);
    } catch (e) {
      if (mounted) {
        setState(() => _error = _refusal(e) ?? errorMessage(locale, e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The payment side of a scan. True when it is dealt with; false for a
  /// FitFlex QR (or, under "FitFlex QR", anything else), which goes on as
  /// always. What was scanned decides, so a wrong choice on the switch never
  /// stops a good QR.
  Future<bool> _scannedPayment(String code) async {
    if (!isPaymentQrPayload(code)) {
      if (!_payment) return false;
      if (isFitFlexGymQrPayload(code)) {
        setState(() => _payment = false);
        return false;
      }
      setState(() => _unknown = true);
      return true;
    }
    setState(() => _payment = true);
    final api = AppScope.of(context).api;
    final here = widget.locate();
    try {
      final seen = await api.previewGymQr(code);
      final gym = seen['gym'];
      final id = gym is Map ? gym['id'] : null;
      final km = _kmAway(await here, gym is Map ? gym['coordinates'] : null);
      if (!mounted) return true;
      if (id is! String ||
          !await _atThisGym(
            gym as Map,
            km,
            PassLevelDrop.highestOf(seen['drops']),
          )) {
        if (mounted) await _scanAgain();
        return true;
      }
      if (!mounted) return true;
      final res = await api.scanGymQr(code, confirmGymId: id);
      if (mounted) setState(() => _result = res);
    } on ApiException catch (e) {
      // An older server, or one with this switched off, knows no payment QR.
      if (e.code != 'payment_qr_unknown' && e.code != 'invalid_gym_qr') {
        rethrow;
      }
      if (mounted) setState(() => _unknown = true);
    }
    return true;
  }

  double? _kmAway(({double lat, double lng})? here, Object? place) {
    if (here == null || place is! Map) return null;
    final lat = place['lat'];
    final lng = place['lng'];
    if (lat is! num || lng is! num) return null;
    return haversineKm(here.lat, here.lng, lat.toDouble(), lng.toDouble());
  }

  Future<bool> _atThisGym(Map gym, double? km, PassLevelDrop? drop) {
    final place = gym['location']?.toString().trim() ?? '';
    return showFFConfirmDialog(
      context,
      title: context
          .tr('payQr.confirm.title')
          .replaceAll('{gym}', '${gym['name'] ?? ''}'),
      message: [
        if (place.isNotEmpty) place,
        if (km != null && km > kFarFromGymKm)
          context
              .tr('payQr.confirm.far')
              .replaceAll(
                '{km}',
                km < 10 ? km.toStringAsFixed(1) : '${km.round()}',
              )
        else
          context.tr('payQr.confirm.body'),
        if (drop != null) passDropSentence(context, drop),
      ].join('\n\n'),
      confirmLabel: context.tr('payQr.confirm.yes'),
      cancelLabel: context.tr('payQr.confirm.no'),
      barrierDismissible: false,
      confirmKey: const Key('member-scan-gym-yes'),
      cancelKey: const Key('member-scan-gym-no'),
    );
  }

  /// True to check in: nothing higher changes, or the member said yes to it.
  Future<bool> _agreed(String code) async {
    final seen = await AppScope.of(context).api.previewGymQr(code);
    if (!mounted) return false;
    final drop = PassLevelDrop.highestOf(seen['drops']);
    if (drop == null) return true;
    return showFFConfirmDialog(
      context,
      title: (seen['gym'] as Map?)?['name']?.toString(),
      message: passDropSentence(context, drop),
      confirmLabel: context.tr('passLevels.checkIn'),
      cancelLabel: context.tr('passLevels.notNow'),
      barrierDismissible: false,
      confirmKey: const Key('member-scan-drop-yes'),
      cancelKey: const Key('member-scan-drop-no'),
    );
  }

  /// This gym's level is used up on an every-gym pass: say what is left at the
  /// others. Null for every other refusal.
  String? _refusal(Object e) {
    if (e is! ApiException || e.code != 'visits_exhausted') return null;
    final body = e.body;
    final visits = body is Map ? PassVisits.fromJson(body['passVisits']) : null;
    return visits == null
        ? null
        : passUsedUpSentence(context, visits, '${(body as Map)['passLevel']}');
  }

  /// Tries the camera again after it failed to start.
  Future<void> _retryCamera() async {
    try {
      await _camera.stop();
      await _camera.start();
    } catch (_) {
      // Still unavailable: the error view stays up.
    }
  }

  Future<void> _scanAgain() async {
    setState(() {
      _result = null;
      _error = null;
      _unknown = false;
    });
    await _camera.start();
  }

  Future<void> _scanFitFlexInstead() async {
    _payment = false;
    await _scanAgain();
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final gymName = (result?['gym'] as Map?)?['name']?.toString();
    final visit = result?['visitNumberInCycle'];
    final passVisits = PassVisits.fromJson(result?['passVisits']);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('member.scanGymQr'))),
      body: ListView(
        padding: const EdgeInsets.all(FFTokens.spacingLg),
        children: [
          if (result == null && _error == null && !_unknown) ...[
            if (paymentQrCheckinEnabled) ...[
              FFSegmented(
                key: const Key('member-scan-kind'),
                value: _payment ? 'payment' : 'fitflex',
                options: [
                  ('fitflex', context.tr('payQr.kind.fitflex')),
                  ('payment', context.tr('payQr.kind.payment')),
                ],
                onChanged: (v) {
                  if (!_busy) setState(() => _payment = v == 'payment');
                },
              ),
              const SizedBox(height: 16),
            ],
            Text(
              context.tr(_payment ? 'payQr.hint' : 'member.scanGymQrHint'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(FFTokens.radiusMd),
              child: AspectRatio(
                aspectRatio: 1,
                child: MobileScanner(
                  key: const Key('member-gym-scanner'),
                  controller: _camera,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) => MemberScanCameraError(
                    code: error.errorCode,
                    onRetry: _retryCamera,
                  ),
                ),
              ),
            ),
            if (_eventTicket) ...[
              const SizedBox(height: 16),
              FFAlert(
                key: const Key('member-gym-event-ticket'),
                message:
                    '${context.tr('memberScan.eventTicket.title')}. '
                    '${context.tr('memberScan.eventTicket.body')}',
                tone: FFAlertTone.warning,
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 16),
              const Center(child: FFSpinner(size: 32)),
            ],
          ],
          if (_unknown) ...[
            FFAlert(
              key: const Key('member-scan-unknown'),
              tone: FFAlertTone.warning,
              message:
                  '${context.tr('payQr.unknown.title')}. '
                  '${context.tr('payQr.unknown.body')}',
            ),
            const SizedBox(height: 16),
            FFButton(
              key: const Key('member-scan-fitflex-instead'),
              label: context.tr('payQr.unknown.scanFitflex'),
              icon: Icons.qr_code_scanner,
              onPressed: _scanFitFlexInstead,
            ),
            const SizedBox(height: 10),
            FFButton(
              label: context.tr('member.scanAgain'),
              variant: FFButtonVariant.secondary,
              onPressed: _scanAgain,
            ),
          ],
          if (result != null)
            FFAlert(
              key: const Key('member-gym-checkin-ok'),
              tone: FFAlertTone.success,
              message: [
                context
                    .tr('member.checkedInAt')
                    .replaceAll('{gym}', gymName ?? ''),
                if (visit != null)
                  context.tr('member.visitNumber').replaceAll('{n}', '$visit'),
              ].join(' · '),
            ),
          if (passVisits != null) ...[
            const SizedBox(height: 12),
            FFCard(
              child: Text(
                passLeftSentence(context, passVisits),
                key: const Key('member-gym-checkin-left'),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ],
          // Rewards (LOYALTY_REWARDS): a separate, later answer. The check-in
          // above stands whatever it says.
          if (((result?['checkin'] as Map?)?['id']) case final String id)
            CheckinRewardFeedback(
              key: ValueKey('reward-$id'),
              checkinId: id,
              repeated: result?['idempotent'] == true,
            ),
          if (_error != null)
            FFAlert(
              key: const Key('member-gym-checkin-error'),
              tone: FFAlertTone.error,
              message: _error!,
            ),
          if (result != null || _error != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FFButton(
                    label: context.tr('member.scanAgain'),
                    onPressed: _scanAgain,
                    variant: FFButtonVariant.secondary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FFButton(
                    label: context.tr('member.done'),
                    onPressed: () => Navigator.pop(context, result != null),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Where the phone is, only when the member already lets FitFlex know: this
/// never asks for permission, never leaves the phone, and never holds up a
/// check-in for more than a few seconds.
Future<({double lat, double lng})?> whereAmI() async {
  try {
    final may = await Geolocator.checkPermission();
    if (may != LocationPermission.always &&
        may != LocationPermission.whileInUse) {
      return null;
    }
    final at = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 4),
      ),
    );
    return (lat: at.latitude, lng: at.longitude);
  } catch (_) {
    return null;
  }
}

/// i18n key for why the camera could not start.
String memberScanCameraErrorKey(MobileScannerErrorCode code) => switch (code) {
  MobileScannerErrorCode.permissionDenied => 'memberScan.camera.denied',
  MobileScannerErrorCode.unsupported => 'memberScan.camera.unsupported',
  _ => 'memberScan.camera.error',
};

/// Shown in place of the camera when it cannot start: why, in the member's
/// language, with a way to try again (not offered when the device has no
/// camera to try).
class MemberScanCameraError extends StatelessWidget {
  const MemberScanCameraError({
    super.key,
    required this.code,
    required this.onRetry,
  });

  final MobileScannerErrorCode code;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      key: const Key('member-scan-camera-error'),
      color: theme.colorScheme.surface,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(FFTokens.spacingLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.no_photography_outlined,
                size: 40,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: FFTokens.spacingSm),
              Text(
                context.tr(memberScanCameraErrorKey(code)),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              if (code != MobileScannerErrorCode.unsupported) ...[
                const SizedBox(height: FFTokens.spacingMd),
                FFButton(
                  key: const Key('member-scan-retry'),
                  label: context.tr('common.retry'),
                  icon: Icons.refresh,
                  onPressed: onRetry,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
