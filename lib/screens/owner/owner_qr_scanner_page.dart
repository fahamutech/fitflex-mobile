import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app_scope.dart';
import '../../router.dart';
import '../../shared/api_error_message.dart';
import '../../shared/components/components.dart';
import '../../shared/design_tokens.dart';
import '../../shared/events/event_ticket.dart';
import '../../shared/formatters.dart';
import '../../shared/gym_passes/gym_passes_flag.dart';
import '../../shared/i18n.dart';
import '../../shared/pass_visits.dart';
import '../../shared/payment_labels.dart';
import '../member/widgets/pass_level_visits.dart';

class OwnerQrScannerPage extends StatefulWidget {
  const OwnerQrScannerPage({super.key});

  @override
  State<OwnerQrScannerPage> createState() => _OwnerQrScannerPageState();
}

class _OwnerQrScannerPageState extends State<OwnerQrScannerPage> {
  final MobileScannerController _cameraCtrl = MobileScannerController();
  bool _busy = false;
  List<Map<String, dynamic>> _gyms = [];
  String? _selectedGymId;
  Map<String, dynamic>? _verifyResult;
  String? _scannedToken;
  String? _error;
  int _scanCount = 0;

  /// An event ticket was scanned here (events S5 §4.7): shown for 2 s, the
  /// camera keeps running, and nothing is sent.
  bool _eventTicket = false;
  Timer? _eventTicketTimer;

  @override
  void initState() {
    super.initState();
    _loadGyms();
  }

  @override
  void dispose() {
    _eventTicketTimer?.cancel();
    _cameraCtrl.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadGyms() async {
    try {
      final result = await AppScope.of(context).api.ownerGyms();
      final gyms = result.cast<Map<String, dynamic>>();
      if (!mounted) return gyms;
      setState(() {
        _gyms = gyms;
        if (_selectedGymId == null && gyms.length == 1) {
          _selectedGymId = gyms.first['id']?.toString();
        }
      });
      return gyms;
    } catch (_) {
      // Existing single-gym operators can still scan with their server-side default.
      return _gyms;
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy || _verifyResult != null) return;
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final code = barcodes.first.rawValue;
    if (code == null || code.isEmpty) return;
    if (isEventTicketPayload(code)) {
      _refuseEventTicket();
      return;
    }
    _scannedToken = code;
    try {
      await _cameraCtrl.stop();
    } catch (_) {
      // The scanner may already be stopped while a frame is being processed.
    }
    await _verify(code);
  }

  void _refuseEventTicket() {
    if (_eventTicket) return;
    setState(() => _eventTicket = true);
    _eventTicketTimer?.cancel();
    _eventTicketTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _eventTicket = false);
    });
  }

  Future<void> _verify(String qrToken) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = AppScope.of(context).api;
      var selectedGymId = _selectedGymId;
      var result = await api.operatorVerifyQr(qrToken, gymId: selectedGymId);
      if (!mounted) return;
      var gyms = _gyms;

      if (result['requiresGymSelection'] == true) {
        if (gyms.isEmpty) {
          gyms = await _loadGyms();
        }
        selectedGymId ??= gyms.length == 1
            ? gyms.first['id']?.toString()
            : null;
        if (selectedGymId != null && selectedGymId.isNotEmpty) {
          result = await api.operatorVerifyQr(qrToken, gymId: selectedGymId);
        }
      }

      if (!mounted) return;
      final resultGym = result['gym'] as Map<String, dynamic>?;
      final resultGymId = resultGym?['id']?.toString();
      setState(() {
        _gyms = gyms;
        _verifyResult = result;
        _selectedGymId = selectedGymId ?? resultGymId;
      });
    } catch (e) {
      // Offline gets the network message, not silence.
      if (!mounted) return;
      setState(() => _error = errorMessage(FFLocaleScope.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approveCheckIn() async {
    final gymId = _effectiveGymId();
    if (_scannedToken == null || gymId == null) return;
    setState(() => _busy = true);
    try {
      final api = AppScope.of(context).api;
      await api.operatorCheckIn(_scannedToken!, gymId: gymId);
      if (!mounted) return;
      setState(() => _scanCount++);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${context.tr('ownerScan.approved')} ($_scanCount)'),
          duration: const Duration(seconds: 2),
        ),
      );
      // Auto-reset to allow scanning next member immediately
      await _reset();
    } catch (e) {
      // Offline gets the network message, not silence.
      if (!mounted) return;
      setState(() => _error = errorMessage(FFLocaleScope.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    setState(() {
      _verifyResult = null;
      _scannedToken = null;
      _error = null;
      if (_gyms.length != 1) _selectedGymId = null;
    });
    try {
      await _cameraCtrl.start();
    } catch (_) {
      // Scanner may already be running or unavailable during route changes.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Opened by a typed or reloaded address there is nothing to pop:
        // Back still leads home rather than leaving the owner stuck.
        leading: IconButton(
          key: const Key('owner-scan-back'),
          tooltip: context.tr('a11y.back'),
          icon: const Icon(Icons.arrow_back),
          onPressed: _leave,
        ),
        title: Text(context.tr('ownerScan.title')),
      ),
      body: _verifyResult != null ? _resultView() : _scannerView(),
    );
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.ownerHome);
    }
  }

  Widget _scannerView() {
    return Column(
      children: [
        Expanded(
          child: MobileScanner(
            controller: _cameraCtrl,
            onDetect: _onDetect,
            errorBuilder: (context, error) =>
                OwnerScanCameraError(code: error.errorCode, onRetry: _reset),
          ),
        ),
        if (_busy)
          const Padding(padding: EdgeInsets.all(16), child: FFSpinner()),
        if (_eventTicket)
          Padding(
            padding: const EdgeInsets.all(16),
            child: FFAlert(
              key: const Key('owner-scan-event-ticket'),
              message:
                  '${context.tr('ownerScan.eventTicket.title')}. '
                  '${context.tr('ownerScan.eventTicket.body')}',
              tone: FFAlertTone.warning,
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                FFAlert(message: _error!, tone: FFAlertTone.error),
                const SizedBox(height: 12),
                FFButton(
                  label: context.tr('ownerScan.scanAgain'),
                  onPressed: _reset,
                  variant: FFButtonVariant.secondary,
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            context.tr('ownerScan.hint'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  Widget _resultView() {
    final r = _verifyResult!;
    final member = r['member'] as Map<String, dynamic>? ?? {};
    final sub = r['subscription'] as Map<String, dynamic>?;
    final pass = ownerScanPass(r);
    final gym = r['gym'] as Map<String, dynamic>?;
    final eligible = r['eligible'] == true;
    final reason = r['reason']?.toString() ?? '';
    final visitsUsed = r['visitsUsed'] as num? ?? 0;
    final visitCap = r['visitCap'] as num?;
    // An every-gym pass: the visits left at THIS gym, and the higher level a
    // visit here takes one from.
    final passVisits = PassVisits.fromJson(r['passVisits']);
    final passLevel = r['passLevel']?.toString();
    final drop = eligible ? PassLevelDrop.highestOf(r['drops']) : null;
    final needsGymSelection = ownerScanNeedsGymSelection(
      verifyResult: r,
      gyms: _gyms,
      selectedGymId: _selectedGymId,
    );
    final effectiveGymId = _effectiveGymId();

    final choosesGym = needsGymSelection || _gyms.length > 1;

    final view = ListView(
      padding: const EdgeInsets.all(FFTokens.spacingLg),
      children: [
        if (choosesGym) ...[
          FFCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _selectedGymId,
                  decoration: InputDecoration(
                    labelText: context.tr('ownerScan.chooseGym'),
                  ),
                  items: _gyms
                      .map(
                        (g) => DropdownMenuItem(
                          value: g['id']?.toString(),
                          child: Text(g['name']?.toString() ?? ''),
                        ),
                      )
                      .toList(),
                  onChanged: _busy || _scannedToken == null
                      ? null
                      : (value) {
                          setState(() => _selectedGymId = value);
                          if (value != null) _verify(_scannedToken!);
                        },
                ),
                if (_gyms.isEmpty) ...[
                  const SizedBox(height: 8),
                  const FFSpinner(size: 18),
                ],
                if (needsGymSelection) ...[
                  const SizedBox(height: 12),
                  Text(
                    context.tr('ownerScan.selectGymToVerify'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // The answer first, readable without reading; then what to do next.
        if (!needsGymSelection) ...[
          OwnerScanVerdict(
            eligible: eligible,
            // Why not, and for an every-gym pass what it still opens.
            reason: eligible
                ? null
                : reason == 'visits_exhausted' && passVisits != null
                ? passUsedUpSentence(
                    context,
                    passVisits,
                    passLevel,
                    prefix: 'ownerScan',
                  )
                : ownerScanReasonLabel(context, reason),
          ),
          const SizedBox(height: 12),
          if (drop != null) ...[
            FFAlert(
              key: const Key('owner-scan-drop'),
              message: passDropSentence(context, drop, key: 'ownerScan.drop'),
              tone: FFAlertTone.warning,
            ),
            const SizedBox(height: 12),
          ],
          if (eligible) ...[
            FilledButton.icon(
              onPressed: _busy || effectiveGymId == null
                  ? null
                  : _approveCheckIn,
              icon: _busy
                  ? SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.check),
              label: Text(context.tr('ownerScan.approve')),
            ),
            const SizedBox(height: 12),
          ],
        ],
        FFButton(
          label: context.tr('ownerScan.scanAgain'),
          onPressed: _reset,
          // Turned away: the next member is what comes next.
          variant: eligible || needsGymSelection
              ? FFButtonVariant.secondary
              : FFButtonVariant.primary,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          FFAlert(message: _error!, tone: FFAlertTone.error),
        ],
        const SizedBox(height: 20),

        // Member info
        FFCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FFAvatar(
                    name:
                        member['publicId']?.toString() ??
                        member['userCode']?.toString() ??
                        context.tr('member.nameFallback'),
                    src: member['photoUrl']?.toString(),
                    size: FFAvatarSize.lg,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          member['publicId']?.toString() ??
                              member['userCode']?.toString() ??
                              member['id']?.toString() ??
                              context.tr('member.nameFallback'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Subscription info
        FFCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('ownerScan.passInfo'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              if (sub != null) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(context.tr('ownerScan.tier')),
                    FFBadge(
                      label: pass != null
                          ? ownerScanPassName(
                              pass,
                              context.tr('gymPass.genericLabel'),
                            )
                          : passTierLabel(context, sub['tier']),
                      tone: FFBadgeTone.brand,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (pass != null)
                  // A custom pass has no visit allowance to count: its name and end date are what the door needs.
                  Text(
                    context
                        .tr('ownerScan.passUntil')
                        .replaceFirst(
                          '{date}',
                          context.localDate(pass['expiresAt']),
                        ),
                    key: const Key('owner-scan-pass-until'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          context.tr(
                            passVisits != null
                                ? 'ownerScan.visitsHere'
                                : 'ownerScan.visits',
                          ),
                        ),
                      ),
                      Text(
                        passVisits != null
                            ? '${passVisits.at(passLevel)?.left ?? 0}'
                            : visitCap != null
                            ? '$visitsUsed / $visitCap'
                            : '$visitsUsed / ${context.tr("pass.unlimited")}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
              ] else
                Text(
                  context.tr('ownerScan.noPass'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              if (!choosesGym && gym != null) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(context.tr('ownerScan.gym')),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        gym['name']?.toString() ?? '',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
    return needsGymSelection
        ? view
        : ColoredBox(
            color: Color.alphaBlend(
              ownerScanTone(eligible).withValues(alpha: 0.12),
              Theme.of(context).scaffoldBackgroundColor,
            ),
            child: view,
          );
  }

  String? _effectiveGymId() {
    if (_selectedGymId != null && _selectedGymId!.isNotEmpty) {
      return _selectedGymId;
    }
    final gym = _verifyResult?['gym'] as Map<String, dynamic>?;
    return gym?['id']?.toString();
  }
}

Color ownerScanTone(bool eligible) =>
    eligible ? FFTokens.success : FFTokens.danger;

/// The door's answer, made to be seen and not read: one word over a big tick, or over a light red X.
class OwnerScanVerdict extends StatelessWidget {
  const OwnerScanVerdict({super.key, required this.eligible, this.reason});

  final bool eligible;

  /// Why the member is turned away.
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = eligible
        ? (dark ? FFTokens.success200 : FFTokens.success700)
        : (dark ? FFTokens.errorOnDark : FFTokens.error700);
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 280),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Center(
                child: Icon(
                  eligible ? Icons.check_rounded : Icons.close_rounded,
                  key: Key('owner-scan-${eligible ? 'tick' : 'cross'}'),
                  size: eligible ? 300 : 260,
                  color: ownerScanTone(
                    eligible,
                  ).withValues(alpha: eligible ? 0.3 : 0.2),
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    context.tr(
                      eligible
                          ? 'ownerScan.eligible'
                          : 'ownerScan.cannotApprove',
                    ),
                    style: text.displaySmall?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (reason != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    reason!,
                    key: const Key('owner-scan-reason'),
                    textAlign: TextAlign.center,
                    style: text.titleMedium?.copyWith(color: ink),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// GYM_CUSTOM_PASSES: the custom pass the scanned person is on, from the verify answer (name, category and dates only).
/// Null for anyone else, or while the server flag is off (the key is absent).
Map<String, dynamic>? ownerScanPass(Map<String, dynamic>? verifyResult) {
  if (!gymCustomPassesEnabled) return null;
  final pass = verifyResult?['pass'];
  return pass is Map<String, dynamic> ? pass : null;
}

/// The pass name, or the generic label when the owner left it unnamed.
String ownerScanPassName(Map<String, dynamic> pass, String genericLabel) {
  final name = pass['name']?.toString().trim() ?? '';
  return name.isEmpty ? genericLabel : name;
}

bool ownerScanNeedsGymSelection({
  required Map<String, dynamic> verifyResult,
  required List<Map<String, dynamic>> gyms,
  required String? selectedGymId,
}) {
  if (selectedGymId != null && selectedGymId.isNotEmpty) return false;
  return verifyResult['requiresGymSelection'] == true || gyms.length > 1;
}

/// Why the scanned member can't check in, in the owner's language. A reason
/// the app does not know yet reads as a plain refusal, never as a key.
String ownerScanReasonLabel(BuildContext context, Object? reason) {
  final key = 'ownerScan.reason_${reason ?? 'unknown'}';
  final label = context.tr(key);
  return label == key ? context.tr('ownerScan.reason_unknown') : label;
}

/// i18n key for why the camera could not start.
String ownerScanCameraErrorKey(MobileScannerErrorCode code) => switch (code) {
  MobileScannerErrorCode.permissionDenied => 'ownerScan.camera.denied',
  MobileScannerErrorCode.unsupported => 'ownerScan.camera.unsupported',
  _ => 'ownerScan.camera.error',
};

/// Shown in place of the camera when it cannot start: why, in the owner's
/// language, with a way to try again and a way to check members in by hand
/// (the Members list) instead of a dead end.
class OwnerScanCameraError extends StatelessWidget {
  const OwnerScanCameraError({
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
      key: const Key('owner-scan-camera-error'),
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
                context.tr(ownerScanCameraErrorKey(code)),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: FFTokens.spacingMd),
              if (code != MobileScannerErrorCode.unsupported) ...[
                FFButton(
                  key: const Key('owner-scan-retry'),
                  label: context.tr('common.retry'),
                  icon: Icons.refresh,
                  onPressed: onRetry,
                ),
                const SizedBox(height: FFTokens.spacingSm),
              ],
              FFButton(
                key: const Key('owner-scan-members'),
                label: context.tr('ownerScan.openMembers'),
                icon: Icons.people_outline,
                variant: FFButtonVariant.secondary,
                onPressed: () => context.go(AppRoutes.ownerMembers),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
