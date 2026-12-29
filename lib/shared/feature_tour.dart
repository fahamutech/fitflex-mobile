import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_scope.dart';
import '../router.dart';
import '../screens/member/member_shell.dart';
import 'auth_state.dart';
import 'components/ff_action_tile.dart';
import 'components/ff_button.dart';
import 'design_tokens.dart';
import 'i18n.dart';
import 'light_system_flag.dart';
import 'rewards/rewards_flag.dart';

/// Build-time switch for the feature tour. Off by default:
/// `--dart-define=FEATURE_TOUR=true` turns on both the automatic tour on a
/// home arrival and the "Take a tour" entries in Settings.
const bool kFeatureTour = bool.fromEnvironment('FEATURE_TOUR');

bool? _debugOverride;

/// Whether the feature tour is on in this build.
bool get featureTourEnabled => _debugOverride ?? kFeatureTour;

/// Lets widget tests render both sides of the flag. Null: the build value.
@visibleForTesting
set debugFeatureTourOverride(bool? value) => _debugOverride = value;

/// One step of the tour: where something is ([title] names it as the screen
/// does) and what it is for. [points] lists what is inside, in the same words
/// and icons as the page itself. [route] is the page to show behind the card,
/// and [target] the [TourTarget] that opens it, lit up while the tip shows.
class TourTip {
  const TourTip({
    required this.icon,
    required this.title,
    required this.body,
    this.points = const [],
    this.route,
    this.target,
    this.instead,
  });

  final String? route;
  final String? target;
  final IconData icon;
  final String title;
  final String body;

  /// Another [body] for when its condition holds as the tip shows: what the
  /// server has switched on is often not known yet when the tour opens.
  final ({bool Function() when, String body})? instead;

  String get bodyNow => (instead?.when() ?? false) ? instead!.body : body;
  final List<({IconData icon, String label})> points;
}

/// The tips for one role. Staff see only what their permissions open; the
/// messages tip is shared by everyone.
List<TourTip> tourTips(
  String role,
  Map<String, dynamic> user, {
  bool Function()? eventsOn,
}) {
  bool allowed(String key, String permission) =>
      (user[key] as List?)?.contains(permission) ?? false;
  final owner = role == 'gym_operator';
  final vendor = role == 'vendor';
  return [
    if (role == 'member') ...[
      const TourTip(
        icon: Icons.location_on_outlined,
        title: 'member.gyms',
        body: 'tour.gyms',
        route: AppRoutes.memberGyms,
        target: 'gyms',
      ),
      const TourTip(
        icon: Icons.card_membership_outlined,
        title: 'pay.product.fitflexPass',
        body: 'tour.pass',
        route: AppRoutes.memberPasses,
        target: 'home',
      ),
      const TourTip(
        icon: Icons.sports_gymnastics_outlined,
        title: 'member.trainers',
        body: 'tour.trainers',
        route: AppRoutes.memberTrainers,
        target: 'gyms',
      ),
      // The light system has Check in in the bottom bar; before it, the code
      // opens from the pass card on Home.
      const TourTip(
        icon: Icons.qr_code_2,
        title: kLightSystemUi ? 'member.checkInNav' : 'member.showQr',
        body: kLightSystemUi ? 'tour.checkInTab' : 'tour.checkInHome',
        route: kLightSystemUi ? AppRoutes.memberQr : AppRoutes.memberHome,
        target: kLightSystemUi ? 'checkin' : null,
      ),
      TourTip(
        icon: Icons.directions_run,
        title: 'activity.title',
        body: 'tour.activity',
        instead: eventsOn == null
            ? null
            : (when: eventsOn, body: 'tour.activityEvents'),
        route: AppRoutes.memberActivity,
        target: 'activity',
      ),
      const TourTip(
        icon: Icons.shopping_bag_outlined,
        title: 'member.shop',
        body: 'tour.shop',
        route: AppRoutes.memberShop,
        target: 'shop',
      ),
    ],
    if (role == 'trainer') ...[
      const TourTip(
        icon: Icons.people_outline,
        title: 'clients.title',
        body: 'tour.clients',
      ),
      const TourTip(
        icon: Icons.qr_code,
        title: 'checkin.showQr',
        body: 'tour.qr',
      ),
    ],
    if (owner || role == 'gym_staff') ...[
      if (owner || allowed('aclPermissions', 'gyms'))
        const TourTip(
          icon: Icons.business_outlined,
          title: 'owner.manageGyms',
          body: 'tour.manage',
        ),
      if (owner || allowed('aclPermissions', 'members'))
        const TourTip(
          icon: Icons.people_outline,
          title: 'owner.members',
          body: 'tour.members',
        ),
      if (owner || allowed('aclPermissions', 'checkins'))
        const TourTip(
          icon: Icons.qr_code_scanner,
          title: 'owner.checkin',
          body: 'tour.checkin',
        ),
    ],
    if (vendor || role == 'vendor_staff') ...[
      if (vendor || allowed('vendorPermissions', 'products'))
        const TourTip(
          icon: Icons.inventory_2_outlined,
          title: 'vendor.products',
          body: 'tour.products',
        ),
      if (user['approvalStatus'] != 'pending_approval' &&
          (vendor || allowed('vendorPermissions', 'orders')))
        const TourTip(
          icon: Icons.receipt_long_outlined,
          title: 'vendor.orders',
          body: 'tour.orders',
        ),
    ],
    TourTip(
      icon: Icons.notifications_none,
      title: 'inbox.title',
      body: 'tour.messages',
      route: role == 'member' ? AppRoutes.memberHome : null,
      target: role == 'member' ? 'bell' : null,
    ),
    if (role == 'member')
      TourTip(
        icon: Icons.person_outline,
        title: 'member.profile',
        body: kLightSystemUi ? 'tour.profileTop' : 'tour.profileTab',
        route: AppRoutes.memberProfile,
        target: 'profile',
        points: [
          (icon: Icons.edit, label: 'member.editProfile'),
          (icon: Icons.people_outline, label: 'community.title'),
          if (loyaltyRewardsEnabled)
            (icon: Icons.card_giftcard, label: 'rewards.title'),
          (icon: Icons.event_repeat_outlined, label: 'sessions.title'),
          (icon: Icons.lock_outline, label: 'member.changePin'),
          (icon: Icons.help_outline, label: 'member.help'),
        ],
      ),
  ];
}

/// Why the tour should open on this arrival, as its header key, or null.
/// First visit for this account and role, a new app build, or back after
/// 30 days away.
String? tourReason(
  SharedPreferences prefs,
  String key,
  String build,
  DateTime now,
) {
  final previous = prefs.getString('$key.build');
  if (previous == null) return 'tour.welcome';
  if (previous != build) return 'tour.update';
  final last = prefs.getInt('$key.last');
  if (last != null &&
      now.millisecondsSinceEpoch - last >=
          const Duration(days: 30).inMilliseconds) {
    return 'tour.return';
  }
  return null;
}

/// The tips for the signed-in user, for a screen inside their shell.
List<TourTip> _tipsHere(
  BuildContext context,
  String role,
  Map<String, dynamic> user,
) {
  final data = context
      .getInheritedWidgetOfExactType<MemberDataScope>()
      ?.notifier;
  return tourTips(
    role,
    user,
    eventsOn: data == null ? null : () => data.eventsDiscovery,
  );
}

String _roleOf(AuthState auth, Map<String, dynamic> user) =>
    user['userType']?.toString() ?? auth.role;

/// Opens the tour for the signed-in user from Settings. Nothing is stored:
/// a replay does not change when the tour next opens by itself.
Future<void> showFeatureTour(BuildContext context, {String? reason}) async {
  final auth = AppScope.of(context).auth;
  final user = auth.user;
  if (user == null) return;
  final back = await _openTour(
    context,
    reason: reason ?? 'tour.take',
    tips: _tipsHere(context, _roleOf(auth, user), user),
  );
  back();
}

/// How far the round Check in button rises above the bottom bar.
const double tourCheckInLift = 24;

/// The [TourTarget] that is lit up now, by id.
final _lit = ValueNotifier<String?>(null);

@visibleForTesting
String? get litTourTarget => _lit.value;

/// Whether the tour is open. A page shown behind it holds back its own
/// questions (the phone's location prompt) until the person opens it.
bool get featureTourShowing => _FeatureTourState._showing != null;

/// Shows the tour, each tip over its own page with the button that opens it
/// lit up. Answers with what brings back the page the tour started from.
Future<VoidCallback> _openTour(
  BuildContext context, {
  required String reason,
  required List<TourTip> tips,
}) async {
  final router = GoRouter.maybeOf(context);
  Uri here() => router!.routerDelegate.currentConfiguration.uri;
  final paged = router != null && tips.any((t) => t.route != null);
  final start = paged ? here() : null;
  _lit.value = null;
  String? shown;
  void show(TourTip tip) {
    _lit.value = tip.target;
    final route = tip.route;
    if (route == null || route == (shown ?? start!.path)) return;
    shown = route;
    router!.go(route);
  }

  await showDialog<void>(
    context: context,
    // Over a page the tour draws its own shade, with a gap for the lit
    // button. A tap on that button must not close the tour.
    barrierColor: paged ? Colors.transparent : null,
    barrierDismissible: !paged,
    useSafeArea: !paged,
    builder: (_) =>
        FeatureTour(reason: reason, tips: tips, onTip: paged ? show : null),
  );
  _lit.value = null;
  return () {
    // Not when something else moved on meanwhile (signed out, a deep link).
    if (shown == null || here().path != shown || shown == start!.path) return;
    router!.go(start.toString());
  };
}

/// A button that the tour can point at: a bottom tab ([tab], filled with volt
/// while lit) or an app bar button (ringed). [lift] is how far the button
/// rises above its tab. Just [child] with the flag off.
class TourTarget extends StatefulWidget {
  const TourTarget({
    super.key,
    required this.id,
    this.tab = false,
    this.lift = 0,
    required this.child,
  });

  final String id;
  final bool tab;
  final double lift;
  final Widget child;

  @override
  State<TourTarget> createState() => _TourTargetState();
}

class _TourTargetState extends State<TourTarget> {
  static final _byId = <String, _TourTargetState>{};

  @override
  void initState() {
    super.initState();
    _byId[widget.id] = this;
  }

  @override
  void dispose() {
    if (_byId[widget.id] == this) _byId.remove(widget.id);
    super.dispose();
  }

  RRect _shape(Offset origin, Size size) => widget.tab
      ? RRect.fromRectAndRadius(
          Rect.fromLTRB(
            origin.dx + 4,
            origin.dy + 4 - widget.lift,
            origin.dx + size.width - 4,
            origin.dy + size.height - 4,
          ),
          const Radius.circular(20),
        )
      : RRect.fromRectAndRadius(
          origin & size,
          Radius.circular(size.shortestSide / 2),
        );

  /// Where it is on the screen, or null while it is not laid out.
  RRect? get place {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return _shape(box.localToGlobal(Offset.zero), box.size);
  }

  @override
  Widget build(BuildContext context) {
    if (!featureTourEnabled || !widget.tab) return widget.child;
    return ValueListenableBuilder<String?>(
      valueListenable: _lit,
      child: widget.child,
      builder: (context, lit, child) {
        final on = lit == widget.id;
        final theme = NavigationBarTheme.of(context);
        return CustomPaint(
          painter: on ? _TabFill(_shape) : null,
          child: NavigationBarTheme(
            data: on
                ? theme.copyWith(
                    indicatorColor: Colors.transparent,
                    iconTheme: const WidgetStatePropertyAll(
                      IconThemeData(color: FFTokens.onVolt),
                    ),
                    labelTextStyle: const WidgetStatePropertyAll(
                      TextStyle(
                        fontFamily: FFTokens.fontSans,
                        color: FFTokens.onVolt,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : theme,
            child: child!,
          ),
        );
      },
    );
  }
}

/// Where the target [id] is on the screen now.
@visibleForTesting
Rect? tourTargetRect(String id) =>
    _TourTargetState._byId[id]?.place?.outerRect;

class _TabFill extends CustomPainter {
  const _TabFill(this.shape);
  final RRect Function(Offset origin, Size size) shape;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    shape(Offset.zero, size),
    Paint()..color = FFTokens.volt,
  );

  @override
  bool shouldRepaint(_TabFill old) => false;
}

/// The shade over the page, with a gap where the lit target is. Its place is
/// read at every paint: the page behind changes with the tip.
class _TourShade extends CustomPainter {
  _TourShade(this.target, this.progress, {required this.still})
    : super(repaint: progress);
  final String? target;
  final bool still;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = Offset.zero & size;
    final shade = Paint()..color = const Color(0x80000000);
    final state = _TourTargetState._byId[target];
    final gap = state?.place;
    if (gap == null) {
      canvas.drawRect(screen, shade);
      return;
    }
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(screen)
        ..addRRect(gap),
      shade,
    );
    if (!state!.widget.tab) {
      // Settles onto the button from a little outside it.
      canvas.drawRRect(
        gap.inflate(still ? 2 : 2 + 10 * (1 - progress.value)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = FFTokens.volt,
      );
    }
  }

  @override
  bool shouldRepaint(_TourShade old) => true;
}

/// Mounted only on a normal home arrival, after the router's account gates.
class TourArrival extends StatefulWidget {
  const TourArrival({super.key, required this.auth, required this.child});
  final AuthState auth;
  final Widget child;

  @override
  State<TourArrival> createState() => _TourArrivalState();
}

class _TourArrivalState extends State<TourArrival> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    if (!mounted) return;
    final auth = widget.auth;
    final user = auth.user;
    final id = user?['id'];
    if (user == null || id == null || !auth.isSignedIn) {
      return;
    }
    final role = _roleOf(auth, user);
    final key = 'ff.tour.$id.$role';
    try {
      final info = await PackageInfo.fromPlatform();
      final build = '${info.version}+${info.buildNumber}';
      final prefs = await SharedPreferences.getInstance();
      if (!mounted ||
          featureTourShowing ||
          auth.user?['id'] != id ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      final now = DateTime.now();
      final reason = tourReason(prefs, key, build, now);
      if (reason != null) {
        final back = await _openTour(
          context,
          reason: reason,
          tips: _tipsHere(context, role, user),
        );
        // Stored first: going back Home is a new arrival.
        await prefs.setString('$key.build', build);
        back();
      }
      await prefs.setInt('$key.last', now.millisecondsSinceEpoch);
    } catch (error) {
      debugPrint('Feature tour unavailable: $error');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class FeatureTour extends StatefulWidget {
  const FeatureTour({
    super.key,
    required this.reason,
    required this.tips,
    this.onTip,
  });

  /// The header key: tour.welcome, tour.update, tour.return or tour.take.
  final String reason;
  final List<TourTip> tips;

  /// Called with each tip as it shows, to bring up its page. Null: the tour
  /// is a card over the home, as for the partner roles.
  final ValueChanged<TourTip>? onTip;

  @override
  State<FeatureTour> createState() => _FeatureTourState();
}

class _FeatureTourState extends State<FeatureTour>
    with SingleTickerProviderStateMixin {
  static _FeatureTourState? _showing;

  int index = 0;
  bool forward = true;
  final _scroll = ScrollController();
  late final AnimationController _light;

  @override
  void initState() {
    super.initState();
    _showing = this;
    _light = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  void _show() {
    if (!mounted || widget.onTip == null) return;
    widget.onTip!(widget.tips[index]);
    _light.forward(from: 0);
  }

  @override
  void dispose() {
    if (_showing == this) _showing = null;
    _light.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _go(int to) {
    if (to < 0 || to >= widget.tips.length || to == index) return;
    // On a small phone the buttons are below the fold: start each tip at its
    // top.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      forward = to > index;
      index = to;
    });
    _show();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tip = widget.tips[index];
    final count = widget.tips.length;
    final last = index == count - 1;
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : const Duration(milliseconds: 260);
    void close() => Navigator.of(context).pop();
    // Over its page the card is short and sits just above the bottom bar, so
    // the page and the lit button both show.
    final paged = widget.onTip != null && tip.route != null;
    Widget icon(double radius) => CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      child: Icon(tip.icon, size: radius, color: colors.onPrimaryContainer),
    );
    final title = Text(
      context.tr(tip.title),
      textAlign: TextAlign.center,
      style: theme.textTheme.headlineSmall,
    );
    final safe = MediaQuery.viewPaddingOf(context);
    final bar = NavigationBarTheme.of(context).height ?? 80;
    final card = Dialog(
      key: const Key('feature-tour'),
      alignment: paged ? Alignment.bottomCenter : null,
      insetPadding: paged
          ? EdgeInsets.fromLTRB(
              12,
              safe.top + kToolbarHeight + 8,
              12,
              safe.bottom + bar + tourCheckInLift + 8,
            )
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: GestureDetector(
          key: const Key('feature-tour-swipe'),
          behavior: HitTestBehavior.opaque,
          // Swipe left for the next tip, right for the one before.
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -150) _go(index + 1);
            if (v > 150) _go(index - 1);
          },
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.all(FFTokens.spacingLg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr(widget.reason),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                    Text(
                      '${index + 1} / $count',
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
                SizedBox(height: paged ? 14 : 28),
                Semantics(
                  liveRegion: true,
                  child: AnimatedSwitcher(
                    duration: duration,
                    transitionBuilder: (child, animation) {
                      final incoming = child.key == ValueKey(index);
                      final dx = (incoming == forward) ? 0.25 : -0.25;
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: Offset(dx, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: Column(
                      key: ValueKey(index),
                      children: [
                        if (paged)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              icon(18),
                              const SizedBox(width: FFTokens.spacingSm),
                              Flexible(child: title),
                            ],
                          )
                        else ...[
                          icon(42),
                          const SizedBox(height: 20),
                          title,
                        ],
                        const SizedBox(height: 10),
                        Text(
                          context.tr(tip.bodyNow),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge,
                        ),
                        if (tip.points.isNotEmpty) const SizedBox(height: 6),
                        for (final point in tip.points)
                          Padding(
                            padding: EdgeInsets.only(top: paged ? 4 : 8),
                            child: Row(
                              children: [
                                Icon(
                                  point.icon,
                                  size: FFTokens.iconMd,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: FFTokens.spacingSm),
                                Expanded(
                                  child: Text(
                                    context.tr(point.label),
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: paged ? 14 : 22),
                // Progress dots; the "n / N" above is what screen readers say.
                ExcludeSemantics(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < count; i++)
                        AnimatedContainer(
                          duration: duration,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == index ? 20 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == index
                                ? colors.primary
                                : colors.outlineVariant,
                            borderRadius: BorderRadius.circular(
                              FFTokens.radiusFull,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: paged ? 14 : 22),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: FFTokens.spacingSm,
                  runSpacing: FFTokens.spacingSm,
                  children: [
                    if (!last)
                      FFButton(
                        key: const Key('feature-tour-skip'),
                        label: context.tr('tour.skip'),
                        variant: FFButtonVariant.ghost,
                        onPressed: close,
                      ),
                    // One row of buttons on an ordinary phone.
                    if (index > 0 && paged)
                      IconButton.outlined(
                        key: const Key('feature-tour-back'),
                        tooltip: context.tr('onboarding.back'),
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => _go(index - 1),
                      )
                    else if (index > 0)
                      FFButton(
                        key: const Key('feature-tour-back'),
                        label: context.tr('onboarding.back'),
                        variant: FFButtonVariant.secondary,
                        icon: Icons.arrow_back,
                        onPressed: () => _go(index - 1),
                      ),
                    FFButton(
                      key: const Key('feature-tour-next'),
                      label: context.tr(last ? 'tour.getStarted' : 'tour.next'),
                      onPressed: last ? close : () => _go(index + 1),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!paged) return card;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: CustomPaint(
            painter: _TourShade(tip.target, _light, still: still),
          ),
        ),
        card,
      ],
    );
  }
}

/// "Take a tour" in a role's Settings list. Hidden with the flag off.
class TakeTourTile extends StatelessWidget {
  const TakeTourTile({super.key});

  @override
  Widget build(BuildContext context) {
    if (!featureTourEnabled) return const SizedBox.shrink();
    return FFActionTile(
      key: const Key('take-tour'),
      icon: Icons.tips_and_updates_outlined,
      title: context.tr('tour.take'),
      onTap: () => showFeatureTour(context),
    );
  }
}

/// The same entry as an app-bar button, for the vendor home, whose settings
/// live in its app bar. Hidden with the flag off.
class TakeTourButton extends StatelessWidget {
  const TakeTourButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (!featureTourEnabled) return const SizedBox.shrink();
    return IconButton(
      key: const Key('take-tour'),
      tooltip: context.tr('tour.take'),
      icon: const Icon(Icons.tips_and_updates_outlined),
      onPressed: () => showFeatureTour(context),
    );
  }
}
