import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_redemption.dart';
import '../../../shared/rewards/rewards.dart';
import 'partner_rewards_widgets.dart';

/// Where the counter flow stands. Success is only ever the server's word.
enum PartnerRedeemStage {
  /// Waiting for a QR or a typed code.
  scan,

  /// Asking the server whether the code is good. Nothing is used.
  validating,

  /// The reward checked out; staff decide: confirm, unavailable or cancel.
  validated,

  /// Confirm sent; waiting for the answer.
  confirming,

  /// Confirm sent but no answer: maybe done, maybe not. Never "hand over".
  pending,

  /// The server confirmed: hand the reward over.
  success,

  /// D-R75: asked what happened and the confirmation was refused or never
  /// recorded in time. Do not hand over.
  noHandover,

  /// Choosing why the reward is not available (D-R62).
  unavailable,

  /// Recorded as not available; nothing was redeemed.
  unavailableDone,

  /// The validation ended without a redemption (cancelled, expired, gym
  /// changed). Scan again to continue.
  ended,
}

/// M6D.2–M6D.5: give a reward at the counter, at one gym (D-R64).
///
/// Codes and tokens live only in this page's memory: they are sent once and
/// never stored or logged, and are dropped when the page closes.
class PartnerRedeemPage extends StatefulWidget {
  const PartnerRedeemPage({
    super.key,
    required this.gymId,
    this.clock,
    this.cameraBuilder,
    this.authorise,
    this.onRefused,
  });

  final String gymId;

  /// D-R130: asked before the screen moves to another gym. False means the
  /// person may not give rewards there; the screen then stays as it is and
  /// the gate takes over.
  final Future<bool> Function(String gymId)? authorise;

  /// D-R130: the server refused an action for lack of permission.
  final VoidCallback? onRefused;

  /// Injectable clock for tests.
  final DateTime Function()? clock;

  /// Replaces the camera in tests (and anywhere without one). It receives
  /// the function to call with each decoded QR.
  final Widget Function(BuildContext context, void Function(String raw) onScan)?
  cameraBuilder;

  @override
  State<PartnerRedeemPage> createState() => _PartnerRedeemPageState();
}

class _PartnerRedeemPageState extends State<PartnerRedeemPage> {
  PartnerRedeemStage _stage = PartnerRedeemStage.scan;
  late String _gymId = widget.gymId;
  List<Map<String, dynamic>> _gyms = const [];
  bool _manual = false;
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  String? _codeError;

  /// A refusal or notice shown on the scan stage (message key).
  String? _notice;
  String? _noticeReference;

  /// Ignores repeated frames of the same QR.
  String? _lastRaw;
  DateTime? _lastRawAt;

  PartnerValidation? _validation;

  /// One key per validation, reused on every retry (M6D.4/M6D.5).
  String? _key;
  Map<String, dynamic>? _redemption;
  bool _showDetails = false;
  String? _endedKey;

  String? _reason;
  final _note = TextEditingController();
  String? _noteError;
  bool _alreadyReported = false;
  String? _actionError;

  Timer? _tick;
  MobileScannerController? _camera;

  /// Every answer is matched to the gym and screen it was asked for: a late
  /// answer after a gym change or after leaving the page is dropped (D-R73).
  int _epoch = 0;

  /// The validation an unanswered confirmation was for (also after the app
  /// was closed and opened again, when [_validation] is gone).
  String? _pendingId;
  bool _recovered = false;
  bool _asking = false;

  /// After "Check what happened": processing | unable | notRecorded.
  String? _pendingResult;
  String _refusal = '';
  bool _recoveryChecked = false;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    if (widget.cameraBuilder == null) _camera = MobileScannerController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_gyms.isEmpty) _loadGyms();
    if (!_recoveryChecked) {
      _recoveryChecked = true;
      _recover();
    }
  }

  String? get _userId => AppScope.of(context).auth.user?['id']?.toString();

  /// D-R74: this account's unanswered confirmation at this gym, kept across
  /// the app being closed, is shown first — never dropped, never repeated.
  Future<void> _recover() async {
    final e0 = _epoch;
    final uid = _userId;
    final gymId = _gymId;
    final p = await PartnerPendingStore.read(uid, gymId, now: _now);
    if (!mounted || e0 != _epoch) return;
    if (p != null) {
      setState(() {
        _pendingId = p.validationId;
        _key = p.idempotencyKey;
        _validation = null;
        _recovered = true;
        _pendingResult = null;
        _stage = PartnerRedeemStage.pending;
      });
      try {
        await _camera?.stop();
      } catch (_) {
        // Not started.
      }
      return;
    }
    if (await PartnerPendingStore.elsewhere(uid, gymId, now: _now) &&
        mounted &&
        e0 == _epoch &&
        _stage == PartnerRedeemStage.scan &&
        _notice == null) {
      // Never replaces a more specific notice (e.g. the gym just changed).
      setState(() => _setNotice('prewards.pending.elsewhere'));
    }
  }

  @override
  void dispose() {
    _epoch++;
    _tick?.cancel();
    _camera?.dispose();
    _code.dispose();
    _codeFocus.dispose();
    _note.dispose();
    _validation = null;
    _key = null;
    super.dispose();
  }

  Future<void> _loadGyms() async {
    try {
      final rows = await AppScope.of(context).api.ownerGyms();
      if (!mounted) return;
      setState(() {
        _gyms = [
          for (final g in rows)
            if (g is Map) Map<String, dynamic>.from(g),
        ];
      });
    } catch (_) {
      // The gym name is a label only; the flow works without it.
    }
  }

  String get _gymName {
    for (final g in _gyms) {
      if ('${g['id']}' == _gymId) return g['name']?.toString() ?? '';
    }
    return '';
  }

  // ── Scan and validate ──────────────────────────────────────────────────

  void _onScan(String raw) {
    if (_stage != PartnerRedeemStage.scan || !mounted) return;
    final now = _now;
    if (raw == _lastRaw &&
        _lastRawAt != null &&
        now.difference(_lastRawAt!) < const Duration(seconds: 3)) {
      return; // the same frame again
    }
    _lastRaw = raw;
    _lastRawAt = now;
    switch (classifyScan(raw)) {
      case PartnerScanKind.reward:
        _validate(token: raw.trim());
      case PartnerScanKind.membership:
        setState(() => _setNotice('prewards.error.membership_qr'));
      case PartnerScanKind.eventTicket:
        setState(() => _setNotice('prewards.error.event_ticket'));
      case PartnerScanKind.other:
        setState(() => _setNotice('prewards.error.not_a_reward_code'));
    }
  }

  void _setNotice(String key, {String? reference}) {
    _notice = key;
    _noticeReference = reference;
  }

  void _submitCode() {
    if (_stage != PartnerRedeemStage.scan) return;
    final digits = _code.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 6) {
      setState(() => _codeError = context.tr('prewards.redeem.codeShort'));
      return;
    }
    _code.clear();
    _validate(code: digits);
  }

  Future<void> _validate({String? token, String? code}) async {
    final gymId = _gymId;
    setState(() {
      _stage = PartnerRedeemStage.validating;
      _notice = null;
      _noticeReference = null;
      _codeError = null;
      _actionError = null;
    });
    try {
      await _camera?.stop();
    } catch (_) {
      // Already stopped.
    }
    if (!mounted) return;
    try {
      final api = AppScope.of(context).api;
      final e0 = _epoch;
      final out = await api.partnerValidateReward(
        gymId,
        token: token,
        code: code,
      );
      if (!mounted || gymId != _gymId || e0 != _epoch) {
        // A late answer about another gym: end that check there, show nothing.
        final late = PartnerValidation.fromJson(out, _now);
        if (late != null) {
          unawaited(
            api
                .partnerCancelValidation(gymId, late.id)
                .catchError((_) => <String, dynamic>{}),
          );
        }
        return;
      }
      final v = PartnerValidation.fromJson(out, _now);
      if (v == null) throw ApiException(502, const {'error': 'bad_answer'});
      setState(() {
        _validation = v;
        _key = newRedeemKey();
        _redemption = null;
        _stage = PartnerRedeemStage.validated;
      });
      _startTick();
    } catch (e) {
      if (!mounted || gymId != _gymId) return;
      // D-R130: refused for lack of permission → the gate checks again.
      if (e is ApiException && e.status == 403) widget.onRefused?.call();
      String? reference;
      if (e is ApiException && e.body is Map) {
        reference = (e.body as Map)['reference']?.toString();
      }
      setState(() {
        _setNotice(partnerErrorKey(e), reference: reference);
        _stage = PartnerRedeemStage.scan;
      });
      _restartCamera();
    }
  }

  void _restartCamera() {
    if (_manual) return;
    unawaited(() async {
      try {
        await _camera?.start();
      } catch (_) {
        // The camera error view explains it.
      }
    }());
  }

  void _startTick() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final v = _validation;
      if (_stage == PartnerRedeemStage.validated &&
          v != null &&
          v.expired(_now)) {
        _end('prewards.valid.expired.body');
        return;
      }
      if (_stage == PartnerRedeemStage.validated) setState(() {});
    });
  }

  /// The validation is over without a redemption.
  void _end(String messageKey) {
    _tick?.cancel();
    setState(() {
      _validation = null;
      _key = null;
      _reason = null;
      _note.clear();
      _endedKey = messageKey;
      _stage = PartnerRedeemStage.ended;
    });
  }

  void _again() {
    setState(() {
      _validation = null;
      _key = null;
      _redemption = null;
      _endedKey = null;
      _notice = null;
      _noticeReference = null;
      _actionError = null;
      _alreadyReported = false;
      _showDetails = false;
      _lastRaw = null;
      _stage = PartnerRedeemStage.scan;
    });
    _restartCamera();
  }

  // ── Decide ─────────────────────────────────────────────────────────────

  /// Gives the reward. Only from "Confirm redemption", or — after "Check what
  /// happened" found no confirmation — from "Confirm redemption now". Never
  /// from an enquiry.
  Future<void> _confirm() async {
    final v = _validation;
    final id = v?.id ?? _pendingId;
    final key = _key;
    if (id == null || key == null) return;
    final retry =
        _stage == PartnerRedeemStage.pending && _pendingResult == 'notRecorded';
    if (_stage != PartnerRedeemStage.validated && !retry) return;
    if (_stage == PartnerRedeemStage.validated &&
        v != null &&
        v.expired(_now)) {
      _end('prewards.valid.expired.body');
      return;
    }
    final gymId = _gymId;
    final uid = _userId;
    final e0 = _epoch;
    final api = AppScope.of(context).api;
    // Written before the request leaves, so closing the app cannot lose it.
    if (uid != null && uid.isNotEmpty) {
      await PartnerPendingStore.write(
        PartnerPendingConfirm(
          userId: uid,
          gymId: gymId,
          validationId: id,
          idempotencyKey: key,
          at: _now.toUtc(),
        ),
      );
    }
    if (!mounted || e0 != _epoch) return;
    setState(() {
      _pendingId = id;
      _stage = PartnerRedeemStage.confirming;
      _actionError = null;
    });
    try {
      final out = await api.partnerConfirmReward(
        gymId,
        validationId: id,
        idempotencyKey: key,
      );
      // Answered after a gym change or leaving: the record stays, bound to its
      // gym and account, and is offered there; nothing is shown here.
      if (!mounted || e0 != _epoch) return;
      final r = out['redemption'];
      if (r is! Map || r['reference'] == null) {
        throw ApiException(502, const {'error': 'bad_answer'});
      }
      _tick?.cancel();
      await PartnerPendingStore.clear();
      if (!mounted || e0 != _epoch) return;
      setState(() {
        _redemption = Map<String, dynamic>.from(r);
        _pendingId = null;
        _stage = PartnerRedeemStage.success;
      });
    } catch (e) {
      if (!mounted || e0 != _epoch) return;
      if (confirmOutcomeUnknown(e)) {
        // Maybe confirmed, maybe not: never say "hand over" until we know.
        setState(() {
          _recovered = false;
          _pendingResult = null;
          _stage = PartnerRedeemStage.pending;
        });
        return;
      }
      await PartnerPendingStore.clear();
      if (!mounted || e0 != _epoch) return;
      final k = partnerErrorKey(e);
      if (k == 'prewards.error.validation_expired' ||
          k == 'prewards.error.validation_ended' ||
          k == 'prewards.error.validation_not_found') {
        _pendingId = null;
        _end(k);
        return;
      }
      String? reference;
      if (e is ApiException && e.body is Map) {
        reference = (e.body as Map)['reference']?.toString();
      }
      _tick?.cancel();
      setState(() {
        _validation = null;
        _pendingId = null;
        _key = null;
        _setNotice(k, reference: reference);
        _stage = PartnerRedeemStage.scan;
      });
      _restartCamera();
    }
  }

  /// D-R75: asks the server what happened. Read-only; never confirms.
  Future<void> _enquire() async {
    final id = _pendingId;
    if (id == null || _asking) return;
    final gymId = _gymId;
    final e0 = _epoch;
    setState(() => _asking = true);
    try {
      final out = await AppScope.of(
        context,
      ).api.partnerConfirmationStatus(gymId, id);
      if (!mounted || e0 != _epoch) return;
      final st = PartnerConfirmStatus.fromJson(out);
      if (st == null) throw ApiException(502, const {'error': 'bad_answer'});
      switch (st.outcome) {
        case PartnerConfirmOutcome.confirmed:
          _tick?.cancel();
          await PartnerPendingStore.clear();
          if (!mounted || e0 != _epoch) return;
          setState(() {
            _redemption = st.redemption;
            _pendingId = null;
            _asking = false;
            _stage = PartnerRedeemStage.success;
          });
        case PartnerConfirmOutcome.processing:
          setState(() {
            _asking = false;
            _pendingResult = 'processing';
          });
        case PartnerConfirmOutcome.notRecorded:
          setState(() {
            _asking = false;
            _pendingResult = 'notRecorded';
          });
        case PartnerConfirmOutcome.validationExpired:
          await PartnerPendingStore.clear();
          if (!mounted || e0 != _epoch) return;
          _asking = false;
          _pendingId = null;
          _end('prewards.status.expired');
        case PartnerConfirmOutcome.refused:
          await PartnerPendingStore.clear();
          if (!mounted || e0 != _epoch) return;
          _noHandover(st.reason ?? '');
      }
    } catch (e) {
      if (!mounted || e0 != _epoch) return;
      final code = e is ApiException ? e.code : null;
      if (code == 'not_allowed' || (e is ApiException && e.status == 403)) {
        await PartnerPendingStore.clear();
        if (!mounted) return;
        _noHandover('not_allowed');
        widget.onRefused?.call();
        return;
      }
      if (code == 'validation_not_found') {
        await PartnerPendingStore.clear();
        if (!mounted) return;
        _noHandover('unknown');
        return;
      }
      setState(() {
        _asking = false;
        _pendingResult = 'unable';
      });
    }
  }

  void _noHandover(String reason) {
    _tick?.cancel();
    setState(() {
      _asking = false;
      _validation = null;
      _pendingId = null;
      _key = null;
      _refusal = reason;
      _stage = PartnerRedeemStage.noHandover;
    });
  }

  /// After "No confirmation recorded" (or when the status cannot be found):
  /// leave without giving anything.
  Future<void> _dropPending() async {
    final id = _pendingId;
    final gymId = _gymId;
    final cancel = _pendingResult == 'notRecorded';
    await PartnerPendingStore.clear();
    if (!mounted) return;
    _pendingId = null;
    _end('prewards.cancelled');
    if (cancel && id != null) {
      try {
        await AppScope.of(context).api.partnerCancelValidation(gymId, id);
      } catch (_) {
        // It runs out on its own.
      }
    }
  }

  Future<void> _cancel() async {
    final v = _validation;
    if (v == null) return _again();
    final gymId = _gymId;
    _end('prewards.cancelled');
    try {
      await AppScope.of(context).api.partnerCancelValidation(gymId, v.id);
    } catch (_) {
      // Ending is best effort: an unconfirmed validation runs out on its own
      // in two minutes and can never be confirmed after that.
    }
  }

  void _openUnavailable() {
    if (_validation == null) return;
    setState(() {
      _reason = null;
      _noteError = null;
      _actionError = null;
      _stage = PartnerRedeemStage.unavailable;
    });
  }

  Future<void> _sendUnavailable() async {
    final v = _validation;
    if (v == null) return;
    final reason = _reason;
    final note = _note.text.trim();
    if (reason == null) {
      setState(() => _noteError = context.tr('prewards.unav.reason'));
      return;
    }
    if (reason == 'other' && note.length < 3) {
      setState(() => _noteError = context.tr('prewards.unav.noteRequired'));
      return;
    }
    final gymId = _gymId;
    setState(() {
      _noteError = null;
      _actionError = null;
      _stage = PartnerRedeemStage.confirming;
    });
    try {
      final out = await AppScope.of(context).api.partnerRewardUnavailable(
        gymId,
        v.id,
        reason: reason,
        note: note.isEmpty ? null : note,
      );
      if (!mounted) return;
      _tick?.cancel();
      setState(() {
        _alreadyReported = out['alreadyReported'] == true;
        _validation = null;
        _key = null;
        _note.clear();
        _stage = PartnerRedeemStage.unavailableDone;
      });
    } catch (e) {
      if (!mounted) return;
      final k = partnerErrorKey(e);
      if (k == 'prewards.error.validation_expired' ||
          k == 'prewards.error.validation_ended' ||
          k == 'prewards.error.validation_not_found') {
        _end(k);
        return;
      }
      setState(() {
        _actionError = context.tr(k);
        _stage = PartnerRedeemStage.unavailable;
      });
    }
  }

  /// D-R64: the reward is always handled under the gym on screen. Changing
  /// gym ends any open validation first.
  Future<void> _changeGym() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => PartnerGymSheet(gyms: _gyms, selected: _gymId),
    );
    if (picked == null || picked == _gymId || !mounted) return;
    // D-R130: the right to give rewards is per gym; ask before moving there.
    final authorise = widget.authorise;
    if (authorise != null && !await authorise(picked)) return;
    if (!mounted) return;
    // An unanswered confirmation may have gone through: it is not cancelled,
    // never shown under the new gym, and offered again at its own gym.
    final unanswered =
        _stage == PartnerRedeemStage.pending ||
        _stage == PartnerRedeemStage.confirming;
    final open = unanswered ? null : _validation;
    final oldGym = _gymId;
    _epoch++;
    _tick?.cancel();
    setState(() {
      _gymId = picked;
      _validation = null;
      _pendingId = null;
      _pendingResult = null;
      _recovered = false;
      _asking = false;
      _key = null;
      _redemption = null;
      _notice = unanswered
          ? 'prewards.pending.movedAway'
          : open != null
          ? 'prewards.gym.changed'
          : null;
      _noticeReference = null;
      _stage = PartnerRedeemStage.scan;
    });
    _restartCamera();
    unawaited(_recover());
    if (open != null) {
      try {
        await AppScope.of(context).api.partnerCancelValidation(oldGym, open.id);
      } catch (_) {
        // It runs out on its own.
      }
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('prewards.hub.redeem'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(FFTokens.spacingLg),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PartnerGymBar(
                    name: _gymName,
                    canChange: _gyms.length > 1,
                    onChange: _stage == PartnerRedeemStage.confirming
                        ? null
                        : _changeGym,
                  ),
                  const SizedBox(height: FFTokens.spacingMd),
                  ..._content(context),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _content(BuildContext context) {
    switch (_stage) {
      case PartnerRedeemStage.scan:
        return _scan(context);
      case PartnerRedeemStage.validating:
        return _busy(context, 'prewards.redeem.checking');
      case PartnerRedeemStage.validated:
        return _validated(context);
      case PartnerRedeemStage.confirming:
        return _busy(context, 'prewards.confirming');
      case PartnerRedeemStage.pending:
        return _pending(context);
      case PartnerRedeemStage.noHandover:
        return _noHandoverView(context);
      case PartnerRedeemStage.success:
        return _success(context);
      case PartnerRedeemStage.unavailable:
        return _unavailable(context);
      case PartnerRedeemStage.unavailableDone:
        return _unavailableDone(context);
      case PartnerRedeemStage.ended:
        return _ended(context);
    }
  }

  List<Widget> _busy(BuildContext context, String key) => [
    const SizedBox(height: FFTokens.spacingXl),
    Center(
      child: Semantics(
        label: context.tr(key),
        liveRegion: true,
        child: const FFSpinner(size: 32),
      ),
    ),
    const SizedBox(height: FFTokens.spacingMd),
    Text(context.tr(key), textAlign: TextAlign.center),
  ];

  List<Widget> _scan(BuildContext context) {
    final theme = Theme.of(context);
    final notice = _notice;
    return [
      Text(
        context.tr('prewards.redeem.instructions'),
        style: theme.textTheme.bodyLarge,
      ),
      const SizedBox(height: FFTokens.spacingMd),
      if (notice != null) ...[
        Semantics(
          liveRegion: true,
          container: true,
          child: FFAlert(
            key: const Key('prewards-notice'),
            tone: notice == 'prewards.gym.changed'
                ? FFAlertTone.info
                : FFAlertTone.warning,
            message: [
              context.tr(notice),
              if (_noticeReference != null)
                '${context.tr('prewards.success.reference')}: $_noticeReference',
            ].join('\n'),
          ),
        ),
        const SizedBox(height: FFTokens.spacingMd),
      ],
      SegmentedButton<bool>(
        key: const Key('prewards-mode'),
        segments: [
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(context.tr('prewards.redeem.scan')),
          ),
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.dialpad),
            label: Text(context.tr('prewards.redeem.manual')),
          ),
        ],
        selected: {_manual},
        onSelectionChanged: (s) {
          setState(() => _manual = s.first);
          if (_manual) {
            unawaited(_camera?.stop());
            _codeFocus.requestFocus();
          } else {
            _restartCamera();
          }
        },
      ),
      const SizedBox(height: FFTokens.spacingMd),
      if (_manual) ..._manualEntry(context) else _cameraView(context),
    ];
  }

  Widget _cameraView(BuildContext context) => Semantics(
    label: context.tr('prewards.redeem.cameraLabel'),
    container: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(FFTokens.radiusLg),
      child: AspectRatio(
        aspectRatio: 1,
        child:
            widget.cameraBuilder?.call(context, _onScan) ??
            MobileScanner(
              key: const Key('prewards-camera'),
              controller: _camera,
              onDetect: (capture) {
                for (final b in capture.barcodes) {
                  final raw = b.rawValue;
                  if (raw != null && raw.isNotEmpty) {
                    _onScan(raw);
                    return;
                  }
                }
              },
              errorBuilder: (context, error) => PartnerCameraError(
                denied:
                    error.errorCode == MobileScannerErrorCode.permissionDenied,
                onUseCode: () => setState(() => _manual = true),
              ),
            ),
      ),
    ),
  );

  List<Widget> _manualEntry(BuildContext context) => [
    Semantics(
      container: true,
      child: FFTextField(
        key: const Key('prewards-code'),
        controller: _code,
        focusNode: _codeFocus,
        label: context.tr('prewards.redeem.codeLabel'),
        hint: context.tr('prewards.redeem.codeHint'),
        errorText: _codeError,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        maxLength: 7,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]'))],
        autofillHints: const [],
        onFieldSubmitted: (_) => _submitCode(),
      ),
    ),
    const SizedBox(height: FFTokens.spacingMd),
    FFButton(
      key: const Key('prewards-check'),
      label: context.tr('prewards.redeem.check'),
      fullWidth: true,
      onPressed: _submitCode,
    ),
  ];

  List<Widget> _validated(BuildContext context) {
    final v = _validation!;
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final theme = Theme.of(context);
    final left = v.left(_now);
    final mm = left.inMinutes;
    final ss = (left.inSeconds % 60).toString().padLeft(2, '0');
    return [
      PartnerRewardSummary(
        title: context.tr('prewards.valid.title'),
        subtitle: context.tr('prewards.valid.notYet'),
        validation: v,
        language: lang,
      ),
      const SizedBox(height: FFTokens.spacingMd),
      Semantics(
        liveRegion: true,
        container: true,
        label: context
            .tr('prewards.valid.leftSpoken')
            .replaceFirst('{m}', '$mm')
            .replaceFirst('{s}', '${left.inSeconds % 60}'),
        child: ExcludeSemantics(
          child: Text(
            context.tr('prewards.valid.left').replaceFirst('{t}', '$mm:$ss'),
            key: const Key('prewards-countdown'),
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFAlert(
        key: const Key('prewards-ready'),
        tone: FFAlertTone.warning,
        message: context.tr('prewards.valid.ready'),
      ),
      if (_actionError != null) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFAlert(tone: FFAlertTone.error, message: _actionError!),
      ],
      const SizedBox(height: FFTokens.spacingMd),
      FFButton(
        key: const Key('prewards-confirm'),
        label: context.tr('prewards.valid.confirm'),
        icon: Icons.check,
        size: FFButtonSize.lg,
        fullWidth: true,
        onPressed: _confirm,
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('prewards-unavailable'),
        label: context.tr('prewards.valid.unavailable'),
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        onPressed: _openUnavailable,
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('prewards-cancel'),
        label: context.tr('prewards.valid.cancel'),
        variant: FFButtonVariant.ghost,
        fullWidth: true,
        onPressed: _cancel,
      ),
    ];
  }

  String get _pendingBodyKey => switch (_pendingResult) {
    'processing' => 'prewards.status.processing',
    'notRecorded' => 'prewards.status.notRecorded',
    'unable' => 'prewards.status.unable',
    _ => _recovered ? 'prewards.pending.recovered' : 'prewards.pending.body',
  };

  List<Widget> _pending(BuildContext context) => [
    Semantics(
      liveRegion: true,
      container: true,
      child: FFEmptyState(
        key: const Key('prewards-pending'),
        icon: Icons.hourglass_top,
        title: context.tr('prewards.pending.title'),
        body: context.tr(_pendingBodyKey),
      ),
    ),
    const SizedBox(height: FFTokens.spacingMd),
    if (_pendingResult == 'notRecorded') ...[
      FFButton(
        key: const Key('prewards-pending-confirm'),
        label: context.tr('prewards.pending.confirmNow'),
        icon: Icons.check,
        fullWidth: true,
        onPressed: _confirm,
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('prewards-pending-cancel'),
        label: context.tr('prewards.pending.cancel'),
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        onPressed: _dropPending,
      ),
      const SizedBox(height: FFTokens.spacingSm),
    ],
    FFButton(
      key: const Key('prewards-pending-check'),
      label: context.tr(
        _pendingResult == null
            ? 'prewards.pending.check'
            : 'prewards.pending.checkAgain',
      ),
      variant: _pendingResult == 'notRecorded'
          ? FFButtonVariant.ghost
          : FFButtonVariant.primary,
      fullWidth: true,
      loading: _asking,
      onPressed: _asking ? null : _enquire,
    ),
    if (_pendingResult == 'unable') ...[
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('prewards-pending-history'),
        label: context.tr('prewards.pending.lookInHistory'),
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        onPressed: () async {
          await PartnerPendingStore.clear();
          if (!context.mounted) return;
          context.push(AppRoutes.partnerRewardHistory(_gymId));
        },
      ),
    ],
  ];

  List<Widget> _noHandoverView(BuildContext context) => [
    Semantics(
      liveRegion: true,
      container: true,
      child: FFEmptyState(
        key: const Key('prewards-no-handover'),
        icon: Icons.block,
        title: context.tr('prewards.status.refused.title'),
        body: context.tr(
          _refusal == 'not_allowed'
              ? 'prewards.permChanged'
              : partnerRefusalReasons.contains(_refusal)
              ? 'prewards.error.$_refusal'
              : 'prewards.status.refused.generic',
        ),
      ),
    ),
    const SizedBox(height: FFTokens.spacingMd),
    FFButton(
      key: const Key('prewards-again'),
      label: context.tr('prewards.valid.again'),
      fullWidth: true,
      onPressed: _again,
    ),
  ];

  List<Widget> _success(BuildContext context) {
    final r = _redemption!;
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final at = DateTime.tryParse('${r['confirmedAt']}')?.toUtc();
    final name = RewardText.from(
      r['rewardName'] ?? (r['reward'] as Map?)?['name'],
    ).of(lang);
    final ref = '${r['reference']}';
    final window = DateTime.tryParse('${r['correctionWindowEndsAt']}')?.toUtc();
    final canCorrect = window != null && _now.isBefore(window);
    return [
      // D-R71: one success message, no duplicate heading. The live region
      // announces the handover instruction once the server has confirmed.
      Semantics(
        liveRegion: true,
        container: true,
        child: Column(
          key: const Key('prewards-success'),
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
              semanticLabel: context.tr('prewards.success.icon'),
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Text(
              context.tr('prewards.success.handover'),
              key: const Key('prewards-handover'),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (name.isNotEmpty)
              Text(name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: FFTokens.spacingSm),
            PartnerFact(
              label: context.tr('prewards.success.reference'),
              value: ref,
              valueKey: const Key('prewards-reference'),
            ),
            if (at != null)
              PartnerFact(
                label: context.tr('prewards.success.when'),
                value: rewardStamp(at, lang),
              ),
            PartnerFact(
              label: context.tr('prewards.gym.label'),
              value: _gymName,
            ),
            if (_showDetails) ...[
              if ((r['member'] as Map?)?['displayName'] != null)
                PartnerFact(
                  label: context.tr('prewards.valid.member'),
                  value: '${(r['member'] as Map)['displayName']}',
                ),
              if (canCorrect)
                PartnerFact(
                  label: '',
                  value: context
                      .tr('prewards.history.canCorrect')
                      .replaceFirst('{time}', rewardClock(window)),
                ),
            ],
          ],
        ),
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFButton(
        key: const Key('prewards-done'),
        label: context.tr('prewards.success.done'),
        fullWidth: true,
        onPressed: () => context.canPop()
            ? context.pop()
            : context.go(AppRoutes.partnerRewards),
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('prewards-another'),
        label: context.tr('prewards.success.another'),
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        onPressed: _again,
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('prewards-details'),
        label: context.tr(
          _showDetails
              ? 'prewards.success.hideDetails'
              : 'prewards.success.details',
        ),
        variant: FFButtonVariant.ghost,
        fullWidth: true,
        onPressed: () => setState(() => _showDetails = !_showDetails),
      ),
      if (canCorrect)
        FFButton(
          key: const Key('prewards-mistake'),
          label: context.tr('prewards.hub.mistake'),
          variant: FFButtonVariant.ghost,
          fullWidth: true,
          onPressed: () =>
              context.push(AppRoutes.partnerRewardCorrection(_gymId, ref)),
        ),
    ];
  }

  List<Widget> _unavailable(BuildContext context) => [
    Text(
      context.tr('prewards.unav.title'),
      style: Theme.of(context).textTheme.titleLarge,
    ),
    const SizedBox(height: FFTokens.spacingSm),
    Text(context.tr('prewards.unav.body')),
    const SizedBox(height: FFTokens.spacingMd),
    Text(
      context.tr('prewards.unav.reason'),
      style: Theme.of(context).textTheme.titleSmall,
    ),
    const SizedBox(height: FFTokens.spacingSm),
    for (final r in partnerUnavailableReasons) ...[
      FFChoiceTile(
        key: Key('prewards-reason-$r'),
        title: context.tr('prewards.unav.reason.$r'),
        selected: _reason == r,
        minHeight: 52,
        onSelected: () => setState(() {
          _reason = r;
          _noteError = null;
        }),
      ),
      const SizedBox(height: FFTokens.spacingXs),
    ],
    const SizedBox(height: FFTokens.spacingSm),
    Semantics(
      container: true,
      child: FFTextField(
        key: const Key('prewards-note'),
        controller: _note,
        label: context.tr('prewards.unav.note'),
        maxLines: 3,
        maxLength: 500,
        errorText: _noteError,
      ),
    ),
    if (_actionError != null) ...[
      const SizedBox(height: FFTokens.spacingSm),
      FFAlert(tone: FFAlertTone.error, message: _actionError!),
    ],
    const SizedBox(height: FFTokens.spacingMd),
    FFButton(
      key: const Key('prewards-unav-send'),
      label: context.tr('prewards.unav.send'),
      fullWidth: true,
      onPressed: _sendUnavailable,
    ),
    const SizedBox(height: FFTokens.spacingSm),
    FFButton(
      key: const Key('prewards-unav-back'),
      label: context.tr('prewards.back'),
      variant: FFButtonVariant.ghost,
      fullWidth: true,
      onPressed: () => setState(() {
        final v = _validation;
        _stage = v != null && !v.expired(_now)
            ? PartnerRedeemStage.validated
            : PartnerRedeemStage.ended;
        _endedKey ??= 'prewards.valid.expired.body';
      }),
    ),
  ];

  List<Widget> _unavailableDone(BuildContext context) => [
    Semantics(
      liveRegion: true,
      container: true,
      child: FFEmptyState(
        key: const Key('prewards-unav-done'),
        icon: Icons.info_outline,
        title: context.tr('prewards.unav.done.title'),
        body: [
          context.tr('prewards.unav.done.body'),
          if (_alreadyReported) context.tr('prewards.unav.already'),
        ].join('\n\n'),
      ),
    ),
    const SizedBox(height: FFTokens.spacingMd),
    FFButton(
      key: const Key('prewards-another'),
      label: context.tr('prewards.success.another'),
      fullWidth: true,
      onPressed: _again,
    ),
  ];

  List<Widget> _ended(BuildContext context) => [
    Semantics(
      liveRegion: true,
      container: true,
      child: FFEmptyState(
        key: const Key('prewards-ended'),
        icon: Icons.timer_off_outlined,
        title: context.tr(
          _endedKey == 'prewards.cancelled'
              ? 'prewards.valid.cancel'
              : 'prewards.valid.expired.title',
        ),
        body: context.tr(_endedKey ?? 'prewards.valid.expired.body'),
      ),
    ),
    const SizedBox(height: FFTokens.spacingMd),
    FFButton(
      key: const Key('prewards-again'),
      label: context.tr('prewards.valid.again'),
      fullWidth: true,
      onPressed: _again,
    ),
  ];
}
