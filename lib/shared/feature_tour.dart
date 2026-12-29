import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_scope.dart';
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
/// and icons as the page itself.
class TourTip {
  const TourTip({
    required this.icon,
    required this.title,
    required this.body,
    this.points = const [],
  });

  final IconData icon;
  final String title;
  final String body;
  final List<({IconData icon, String label})> points;
}

/// The tips for one role. Staff see only what their permissions open; the
/// messages tip is shared by everyone.
List<TourTip> tourTips(String role, Map<String, dynamic> user) {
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
      ),
      const TourTip(
        icon: Icons.sports_gymnastics_outlined,
        title: 'member.trainers',
        body: 'tour.trainers',
      ),
      // The light system has Check in in the bottom bar; before it, the code
      // opens from the pass card on Home.
      const TourTip(
        icon: Icons.qr_code_2,
        title: kLightSystemUi ? 'member.checkInNav' : 'member.showQr',
        body: kLightSystemUi ? 'tour.checkInTab' : 'tour.checkInHome',
      ),
      const TourTip(
        icon: Icons.directions_run,
        title: 'activity.title',
        body: 'tour.activity',
      ),
      const TourTip(
        icon: Icons.shopping_bag_outlined,
        title: 'member.shop',
        body: 'tour.shop',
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
    const TourTip(
      icon: Icons.notifications_none,
      title: 'inbox.title',
      body: 'tour.messages',
    ),
    if (role == 'member')
      TourTip(
        icon: Icons.person_outline,
        title: 'member.profile',
        body: kLightSystemUi ? 'tour.profileTop' : 'tour.profileTab',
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

String _roleOf(AuthState auth, Map<String, dynamic> user) =>
    user['userType']?.toString() ?? auth.role;

/// Opens the tour for the signed-in user from Settings. Nothing is stored:
/// a replay does not change when the tour next opens by itself.
Future<void> showFeatureTour(BuildContext context, {String? reason}) async {
  final auth = AppScope.of(context).auth;
  final user = auth.user;
  if (user == null) return;
  await showDialog<void>(
    context: context,
    builder: (_) => FeatureTour(
      reason: reason ?? 'tour.take',
      tips: tourTips(_roleOf(auth, user), user),
    ),
  );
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
          auth.user?['id'] != id ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      final now = DateTime.now();
      final reason = tourReason(prefs, key, build, now);
      if (reason != null) {
        await showDialog<void>(
          context: context,
          builder: (_) =>
              FeatureTour(reason: reason, tips: tourTips(role, user)),
        );
        await prefs.setString('$key.build', build);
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
  const FeatureTour({super.key, required this.reason, required this.tips});

  /// The header key: tour.welcome, tour.update, tour.return or tour.take.
  final String reason;
  final List<TourTip> tips;

  @override
  State<FeatureTour> createState() => _FeatureTourState();
}

class _FeatureTourState extends State<FeatureTour> {
  int index = 0;
  bool forward = true;
  final _scroll = ScrollController();

  @override
  void dispose() {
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
    return Dialog(
      key: const Key('feature-tour'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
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
                const SizedBox(height: 28),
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
                        CircleAvatar(
                          radius: 42,
                          backgroundColor: colors.primaryContainer,
                          child: Icon(
                            tip.icon,
                            size: 42,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          context.tr(tip.title),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.tr(tip.body),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge,
                        ),
                        if (tip.points.isNotEmpty) const SizedBox(height: 6),
                        for (final point in tip.points)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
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
                const SizedBox(height: 22),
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
                const SizedBox(height: 22),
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
                    if (index > 0)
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
