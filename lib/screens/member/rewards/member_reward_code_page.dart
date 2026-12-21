import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_client.dart';
import '../../../shared/auth_state.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/redemption.dart';
import '../../../shared/rewards/rewards.dart';
import 'reward_widgets.dart';

/// Where the code screen stands. Success is only ever the server's word.
enum RewardCodeStage {
  /// Asking the server for a code.
  making,

  /// A live code is on screen; waiting for the gym to confirm.
  showing,

  /// The code's five minutes ran out. The reward itself is still valid.
  codeExpired,

  /// The gym confirmed: the server says the reward was redeemed.
  confirmed,

  /// The server refused a code, or the reward stopped being usable.
  refused,
}

/// M6C.2/M6C.3: a one-time QR and six-digit code for one reward, made by the
/// server (M6a), with a countdown from the server's lifetime, and the
/// server-confirmed result.
///
/// The code is held in this page's memory only: it is never stored, logged
/// or sent anywhere but the screen. It is dropped when the page closes, the
/// app goes to the background, or the signed-in account changes.
class MemberRewardCodePage extends StatefulWidget {
  const MemberRewardCodePage({
    super.key,
    required this.rewardId,
    this.clock,
    this.pollEvery = const Duration(seconds: 3),
  });

  final String rewardId;

  /// Injectable clock for tests.
  final DateTime Function()? clock;
  final Duration pollEvery;

  @override
  State<MemberRewardCodePage> createState() => _MemberRewardCodePageState();
}

class _MemberRewardCodePageState extends State<MemberRewardCodePage>
    with WidgetsBindingObserver {
  RewardCodeStage _stage = RewardCodeStage.making;
  RewardCredential? _credential;
  MemberReward? _reward;
  Object? _error;

  /// Why the code stopped: a server code (e.g. reward_expired) or a state.
  String? _refusal;
  bool _making = false;
  bool _offline = false;

  /// Which code the screen is on. Every new code (and leaving the page or
  /// the account) starts a new generation; answers and timers from an
  /// earlier generation are ignored, so a late reply about an old code can
  /// never stop or overwrite the current one.
  int _gen = 0;

  /// The generation of the one status request in flight, if any.
  int? _inFlight;

  /// Current wait between status checks: the base while answers arrive,
  /// doubling (to [_maxPoll]) while the connection is down.
  late Duration _pollDelay = widget.pollEvery;
  static const _maxPoll = Duration(seconds: 15);
  bool _hidden = false;
  bool _started = false;
  Timer? _tick;
  Timer? _poll;
  String? _userId;
  AuthStateListener? _auth;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final auth = AppScope.of(context).auth;
    _userId = auth.user?['id']?.toString();
    _auth = AuthStateListener(auth, _onAuthChanged);
    _make();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth?.cancel();
    _gen++;
    _stopTimers();
    _credential = null;
    super.dispose();
  }

  void _stopTimers() {
    _tick?.cancel();
    _poll?.cancel();
    _tick = null;
    _poll = null;
  }

  /// Signed out, or another account: the code is not theirs to see.
  void _onAuthChanged(String? userId, bool signedIn) {
    if (!mounted) return;
    if (!signedIn || userId != _userId) {
      _gen++;
      _stopTimers();
      setState(() {
        _credential = null;
        _stage = RewardCodeStage.codeExpired;
      });
      if (context.canPop()) context.pop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      setState(() => _hidden = false);
      // The gym may have confirmed while the app was away.
      if (_stage == RewardCodeStage.showing) {
        final c = _credential;
        if (c != null && c.expired(_now)) {
          _expire();
        } else {
          _check();
          _startTimers();
        }
      } else if (_stage == RewardCodeStage.codeExpired) {
        _check();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive) {
      // Not on screen: hide the code from the app switcher and stop asking.
      setState(() => _hidden = true);
      _poll?.cancel();
      _poll = null;
    }
  }

  /// Asks the server for a new code. The previous one stops working at once
  /// on the server; a second tap while asking does nothing.
  Future<void> _make() async {
    if (_making) return;
    final gen = ++_gen;
    setState(() {
      _making = true;
      _stage = RewardCodeStage.making;
      _credential = null;
      _error = null;
      _refusal = null;
      _offline = false;
    });
    _stopTimers();
    final api = AppScope.of(context).api;
    try {
      final out = await api.makeRewardCode(widget.rewardId);
      if (!mounted || gen != _gen) return;
      final c = RewardCredential.fromJson(out, _now);
      if (c == null) throw ApiException(502, const {'error': 'bad_answer'});
      setState(() {
        _credential = c;
        _stage = RewardCodeStage.showing;
      });
      _pollDelay = widget.pollEvery;
      _startTimers();
    } catch (e) {
      if (!mounted || gen != _gen) return;
      final code = e is ApiException ? e.code : null;
      if (code == 'already_redeemed') {
        // An earlier code was confirmed: show what the server recorded.
        await _check();
        if (_stage == RewardCodeStage.confirmed) return;
      }
      setState(() {
        _error = e;
        _refusal = code;
        _offline = e is! ApiException;
        _stage = RewardCodeStage.refused;
      });
    } finally {
      if (mounted) setState(() => _making = false);
    }
  }

  void _startTimers() {
    final gen = _gen;
    _tick ??= Timer.periodic(const Duration(seconds: 1), (_) => _onTick(gen));
    _schedulePoll();
  }

  /// One timer at a time; each check schedules the next, so requests never
  /// overlap and the wait can grow while offline.
  void _schedulePoll() {
    _poll?.cancel();
    if (_hidden || _stage != RewardCodeStage.showing) {
      _poll = null;
      return;
    }
    final gen = _gen;
    _poll = Timer(_pollDelay, () async {
      if (!mounted || gen != _gen) return;
      await _check();
      if (mounted && gen == _gen) _schedulePoll();
    });
  }

  void _onTick(int gen) {
    if (!mounted || gen != _gen) return;
    final c = _credential;
    if (_stage == RewardCodeStage.showing && c != null && c.expired(_now)) {
      _expire();
      return;
    }
    setState(() {});
  }

  /// The countdown ending is not a result. Stop now; ask once more unless
  /// the app is in the background (then it asks when it comes back).
  void _expire() {
    _stopTimers();
    setState(() {
      _stage = RewardCodeStage.codeExpired;
      _credential = null;
    });
    if (!_hidden) _check();
  }

  /// Bounded polling: only while a code is live (plus one last check after
  /// it runs out). Success is the server saying the reward was redeemed.
  Future<void> _check() async {
    final gen = _gen;
    if (!mounted || _inFlight == gen) return;
    _inFlight = gen;
    try {
      final out = await AppScope.of(context).api.memberReward(widget.rewardId);
      if (!mounted || gen != _gen) return;
      _pollDelay = widget.pollEvery;
      final r = MemberReward.fromJson(out['reward']);
      if (r == null) return;
      final s = r.state(_now);
      setState(() {
        _reward = r;
        _offline = false;
        if (r.status == 'redeemed' && r.reference != null) {
          _stage = RewardCodeStage.confirmed;
          _credential = null;
        } else if (s == RewardItemState.expired ||
            s == RewardItemState.underReview ||
            s == RewardItemState.cancelled ||
            s == RewardItemState.temporarilyUnavailable) {
          _stage = RewardCodeStage.refused;
          _credential = null;
          _refusal = 'state_${s.name}';
        }
      });
      if (_stage == RewardCodeStage.confirmed ||
          _stage == RewardCodeStage.refused) {
        _stopTimers();
      }
    } catch (e) {
      // No answer is not a result: keep the code, say we cannot check, and
      // wait longer before the next try (bounded).
      if (!mounted || gen != _gen) return;
      final next = _pollDelay * 2;
      _pollDelay = next > _maxPoll ? _maxPoll : next;
      setState(() => _offline = true);
    } finally {
      if (_inFlight == gen) _inFlight = null;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('rewards.code.title'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(FFTokens.spacingLg),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _content(context),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _content(BuildContext context) {
    switch (_stage) {
      case RewardCodeStage.making:
        return [
          const SizedBox(height: FFTokens.spacingXl),
          Center(
            child: Semantics(
              label: context.tr('rewards.code.making'),
              child: const FFSpinner(size: 32),
            ),
          ),
          const SizedBox(height: FFTokens.spacingMd),
          Text(context.tr('rewards.code.making'), textAlign: TextAlign.center),
        ];
      case RewardCodeStage.showing:
        return _showing(context);
      case RewardCodeStage.codeExpired:
        return _codeExpired(context);
      case RewardCodeStage.confirmed:
        return _confirmed(context);
      case RewardCodeStage.refused:
        return _refused(context);
    }
  }

  List<Widget> _showing(BuildContext context) {
    final c = _credential!;
    final theme = Theme.of(context);
    final left = c.left(_now);
    final m = left.inMinutes;
    final s = (left.inSeconds % 60).toString().padLeft(2, '0');
    final spoken = context
        .tr('rewards.code.leftSpoken')
        .replaceFirst('{m}', '$m')
        .replaceFirst('{s}', '${left.inSeconds % 60}');
    return [
      Text(
        context.tr('rewards.code.instructions'),
        style: theme.textTheme.bodyLarge,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: FFTokens.spacingMd),
      Center(
        child: _hidden
            ? SizedBox.square(
                key: const Key('reward-code-hidden'),
                dimension: 240,
                child: Center(
                  child: Text(
                    context.tr('rewards.code.hidden'),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : Semantics(
                label: context.tr('rewards.code.qrLabel'),
                image: true,
                child: ExcludeSemantics(
                  child: Container(
                    key: const Key('reward-code-qr'),
                    padding: const EdgeInsets.all(FFTokens.spacingSm),
                    color: FFTokens.qrBackground,
                    child: FFQrCode(data: c.token, size: 240),
                  ),
                ),
              ),
      ),
      const SizedBox(height: FFTokens.spacingMd),
      Text(
        context.tr('rewards.code.orType'),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      ),
      if (!_hidden)
        Semantics(
          container: true,
          label: context
              .tr('rewards.code.digitsLabel')
              .replaceFirst('{code}', c.code.split('').join(' ')),
          child: ExcludeSemantics(
            child: Text(
              '${c.code.substring(0, 3)} ${c.code.substring(3)}',
              key: const Key('reward-code-digits'),
              textAlign: TextAlign.center,
              style: theme.textTheme.displaySmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                letterSpacing: 4,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      const SizedBox(height: FFTokens.spacingSm),
      Semantics(
        container: true,
        liveRegion: left.inSeconds % 30 == 0,
        label: spoken,
        child: ExcludeSemantics(
          child: Text(
            context.tr('rewards.code.left').replaceFirst('{time}', '$m:$s'),
            key: const Key('reward-code-countdown'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFAlert(
        key: const Key('reward-code-waiting'),
        message: context.tr('rewards.code.waiting'),
      ),
      if (_offline) ...[
        const SizedBox(height: FFTokens.spacingSm),
        FFAlert(
          key: const Key('reward-code-offline'),
          tone: FFAlertTone.warning,
          message: context.tr('rewards.code.offline'),
        ),
      ],
      const SizedBox(height: FFTokens.spacingMd),
      Text(
        context.tr('rewards.code.separate'),
        style: theme.textTheme.bodySmall,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFButton(
        key: const Key('reward-code-new'),
        label: context.tr('rewards.code.new'),
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        loading: _making,
        onPressed: _making ? null : _make,
      ),
    ];
  }

  List<Widget> _codeExpired(BuildContext context) => [
    FFEmptyState(
      key: const Key('reward-code-expired'),
      icon: Icons.timer_off_outlined,
      title: context.tr('rewards.code.expired.title'),
      body: context.tr('rewards.code.expired.body'),
    ),
    if (_offline)
      FFAlert(
        tone: FFAlertTone.warning,
        message: context.tr('rewards.code.offline'),
      ),
    const SizedBox(height: FFTokens.spacingMd),
    FFButton(
      key: const Key('reward-code-again'),
      label: context.tr('rewards.code.new'),
      fullWidth: true,
      loading: _making,
      onPressed: _making ? null : _make,
    ),
    const SizedBox(height: FFTokens.spacingSm),
    FFButton(
      key: const Key('reward-code-check'),
      label: context.tr('rewards.code.check'),
      variant: FFButtonVariant.ghost,
      fullWidth: true,
      onPressed: _inFlight == _gen ? null : _check,
    ),
  ];

  List<Widget> _confirmed(BuildContext context) {
    final r = _reward!;
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final at = r.effective?.confirmedAt ?? r.redeemedAt;
    final theme = Theme.of(context);
    return [
      Semantics(
        liveRegion: true,
        child: FFEmptyState(
          key: const Key('reward-code-confirmed'),
          icon: Icons.check_circle_outline,
          title: context.tr('rewards.code.confirmed.title'),
          body: context.tr('rewards.code.confirmed.body'),
        ),
      ),
      FFCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RewardFact(
              label: context.tr('rewards.item.reference'),
              value: r.reference ?? '',
              valueKey: const Key('reward-code-reference'),
            ),
            RewardFact(
              label: context.tr('rewards.item.reward'),
              value: r.rewardName.of(lang),
            ),
            RewardFact(label: context.tr('rewards.item.gym'), value: r.gymName),
            if (at != null)
              RewardFact(
                label: context.tr('rewards.item.redeemedAt'),
                value: '${rewardDate(at, lang)} · ${rewardTime(at, lang)} EAT',
              ),
          ],
        ),
      ),
      const SizedBox(height: FFTokens.spacingSm),
      Text(
        context.tr('rewards.code.confirmed.collect'),
        style: theme.textTheme.bodyMedium,
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFButton(
        key: const Key('reward-code-history'),
        label: context.tr('rewards.item.viewHistory'),
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        onPressed: () => context.pushReplacement(
          AppRoutes.memberRewardItem(widget.rewardId),
        ),
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('reward-code-problem'),
        label: context.tr('rewards.problem.open'),
        variant: FFButtonVariant.ghost,
        fullWidth: true,
        onPressed: r.reference == null
            ? null
            : () => context.pushReplacement(
                AppRoutes.memberRewardProblem(widget.rewardId, r.reference!),
              ),
      ),
    ];
  }

  List<Widget> _refused(BuildContext context) {
    final key = rewardCodeRefusalKey(_refusal, offline: _offline);
    final retry =
        _offline ||
        _refusal == 'rate_limited' ||
        (_error is ApiException && (_error as ApiException).status >= 500);
    return [
      FFEmptyState(
        key: const Key('reward-code-refused'),
        icon: Icons.info_outline,
        title: context.tr('$key.title'),
        body: context.tr('$key.body'),
      ),
      const SizedBox(height: FFTokens.spacingMd),
      if (retry)
        FFButton(
          key: const Key('reward-code-retry'),
          label: context.tr('common.retry'),
          fullWidth: true,
          loading: _making,
          onPressed: _making ? null : _make,
        ),
      const SizedBox(height: FFTokens.spacingSm),
      FFButton(
        key: const Key('reward-code-back'),
        label: context.tr('rewards.code.backToReward'),
        variant: FFButtonVariant.ghost,
        fullWidth: true,
        onPressed: () => context.pushReplacement(
          AppRoutes.memberRewardItem(widget.rewardId),
        ),
      ),
    ];
  }
}

/// The member's words for why no code could be made or kept.
String rewardCodeRefusalKey(String? code, {bool offline = false}) {
  if (offline) return 'rewards.code.no.offline';
  return switch (code) {
    'reward_expired' || 'state_expired' => 'rewards.code.no.expired',
    'reward_held' || 'state_underReview' => 'rewards.code.no.review',
    'redemption_paused' ||
    'redemption_not_configured' ||
    'feature_disabled' ||
    'state_temporarilyUnavailable' => 'rewards.code.no.unavailable',
    'rate_limited' => 'rewards.code.no.rateLimited',
    'already_redeemed' => 'rewards.code.no.redeemed',
    'reward_not_available' ||
    'reward_not_found' ||
    'state_cancelled' => 'rewards.code.no.notAvailable',
    _ => 'rewards.code.no.generic',
  };
}

/// Calls [onChange] with the signed-in user's id whenever auth changes.
class AuthStateListener {
  AuthStateListener(this._auth, this._onChange) {
    _auth.addListener(_fire);
  }
  final AuthState _auth;
  final void Function(String? userId, bool signedIn) _onChange;
  void _fire() => _onChange(_auth.user?['id']?.toString(), _auth.isSignedIn);
  void cancel() => _auth.removeListener(_fire);
}
