import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/feature_tour.dart';
import '../../../shared/i18n.dart';
import '../../../shared/tone_theme.dart';
import '../member_shell.dart';

/// Profile, from the app bar: the member's own photo, the same one Profile
/// shows. Their initial stands in when there is no photo, while it loads and
/// when it can't be drawn.
class ProfileAvatarButton extends StatelessWidget {
  const ProfileAvatarButton({super.key});

  static const double _radius = 20;

  @override
  Widget build(BuildContext context) {
    // The profile as last loaded or saved, so an edit shows here at once;
    // the stored session until the first load answers.
    final me = MemberDataScope.of(context).me?.user;
    final stored = AppScope.of(context).auth.user;
    final name = me != null
        ? me.displayName
        : stored?['displayName']?.toString();
    final photo = me != null ? me.photoUrl : stored?['photoUrl']?.toString();
    final initial = _InitialAvatar(name: name ?? '', radius: _radius);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: TourTarget(
        id: 'profile',
        child: IconButton(
          key: const Key('member-nav-profile'),
          tooltip: context.tr('member.profile'),
          onPressed: () => context.go(AppRoutes.memberProfile),
          icon: photo == null || photo.trim().isEmpty
              ? initial
              : CircleAvatar(
                  radius: _radius,
                  backgroundColor: FFToneTheme.of(context).neutral.bg,
                  child: ClipOval(
                    child: FFRemoteImage(
                      src: photo,
                      profilePhoto: true,
                      width: _radius * 2,
                      height: _radius * 2,
                      fit: BoxFit.cover,
                      placeholder: initial,
                      fallback: initial,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  const _InitialAvatar({required this.name, required this.radius});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final trimmed = name.trim();
    return CircleAvatar(
      radius: radius,
      backgroundColor: dark ? FFTokens.volt : FFTokens.ink,
      foregroundColor: dark ? FFTokens.onVolt : FFTokens.volt,
      child: trimmed.isEmpty
          ? const Icon(Icons.person, size: 18)
          : Text(
              trimmed[0].toUpperCase(),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
    );
  }
}
