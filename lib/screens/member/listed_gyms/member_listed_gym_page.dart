import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/gym_directory/gym_directory_flag.dart';
import '../../../shared/gym_directory/listed_gym.dart';
import '../../../shared/i18n.dart';
import '../../../shared/media/media_src.dart';
import '../../../shared/widgets/photo_gallery.dart';
import 'listed_gym_card.dart';
import 'listed_gym_voice.dart';

/// The page of a gym that is listed for information only
/// (docs/design/listed-gyms.md). It is not the partner gym page with parts
/// hidden: there is nothing here to buy, book or check in with.
class MemberListedGymPage extends StatefulWidget {
  const MemberListedGymPage({super.key, required this.gymId});

  final String gymId;

  @override
  State<MemberListedGymPage> createState() => _MemberListedGymPageState();
}

class _MemberListedGymPageState extends State<MemberListedGymPage> {
  ListedGym? _gym;
  bool _gone = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(MemberListedGymPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gymId != widget.gymId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  /// Always asked again, never taken from the list: an owner may have taken
  /// the listing down since.
  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _gym = null;
      _gone = false;
      _failed = false;
    });
    final id = widget.gymId;
    try {
      final answer = await AppScope.of(context).api.listedGym(id);
      if (!mounted || id != widget.gymId) return;
      final moved = answer['movedTo'];
      if (moved is Map && moved['id'] is String) {
        final to = moved['id'] as String;
        context.go(
          moved['kind'] == 'partner'
              ? '${AppRoutes.memberGyms}/$to'
              : AppRoutes.memberListedGym(to),
        );
        return;
      }
      final gym = ListedGym.tryParse(answer['gym']);
      setState(() {
        _gym = gym;
        _gone = gym == null;
      });
    } catch (e) {
      if (!mounted || id != widget.gymId) return;
      setState(() {
        _gone = e is ApiException && e.status == 404;
        _failed = !_gone;
      });
    }
  }

  Future<void> _open(Uri uri) async {
    final messenger = FFSnack.of(context);
    final failed = context.tr('listedGym.openFailed');
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok) messenger.error(failed);
  }

  Future<void> _share(ListedGym gym) => SharePlus.instance.share(
    ShareParams(
      text: [
        gym.name,
        if (gym.area.isNotEmpty) gym.area,
        '${gym.directionsUri}',
      ].join('\n'),
      subject: gym.name,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final gym = _gym;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: context.tr('a11y.back'),
          onPressed: () => context.go(AppRoutes.memberGyms),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(context.tr('member.gymDetail')),
        actions: [
          if (gym != null)
            IconButton(
              key: const Key('listed-gym-share'),
              tooltip: context.tr('common.share'),
              onPressed: () => _share(gym),
              icon: const Icon(Icons.share_outlined),
            ),
        ],
      ),
      body: gym != null
          ? _details(context, gym)
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(FFTokens.spacingLg),
                child: _gone
                    ? FFEmptyState(
                        key: const Key('listed-gym-gone'),
                        title: context.tr('listedGym.gone'),
                        action: FFButton(
                          label: context.tr('listedGym.seeGyms'),
                          variant: FFButtonVariant.ghost,
                          onPressed: () => context.go(AppRoutes.memberGyms),
                        ),
                      )
                    : _failed
                    ? FFErrorState(
                        key: const Key('listed-gym-error'),
                        title: context.tr('listedGym.loadError'),
                        retryLabel: context.tr('common.retry'),
                        onRetry: _load,
                      )
                    : const FFSpinner(),
              ),
            ),
    );
  }

  Widget _details(BuildContext context, ListedGym gym) {
    final tt = Theme.of(context).textTheme;
    final base = mediaApiBaseOf(context);
    final hours = gym.hours;
    return ListView(
      key: const Key('listed-gym-scroll'),
      padding: const EdgeInsets.all(FFTokens.spacingLg),
      children: [
        PhotoGallery(
          keyPrefix: 'listed-gym',
          images: [for (final p in gym.photos) ListedGymPhoto.url(base, p.large)],
        ),
        const SizedBox(height: FFTokens.spacingMd),
        Text(
          gym.name,
          style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        if (gym.area.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(gym.area, style: tt.bodySmall?.copyWith(fontSize: 14)),
        ],
        if (gym.address != null) ...[
          const SizedBox(height: 2),
          Text(gym.address!, style: tt.bodySmall?.copyWith(fontSize: 14)),
        ],
        const SizedBox(height: 10),
        ListedGymBadges(gym: gym),
        const SizedBox(height: FFTokens.spacingMd),
        FFAlert(
          key: const Key('listed-gym-notice'),
          message: context.tr('listedGym.notice'),
        ),
        const SizedBox(height: FFTokens.spacingMd),
        Row(
          children: [
            Expanded(
              child: FFButton(
                key: const Key('listed-gym-directions'),
                label: context.tr('gym.getDirections'),
                icon: Icons.map_outlined,
                variant: FFButtonVariant.secondary,
                maxLines: 2,
                onPressed: () => _open(gym.directionsUri),
              ),
            ),
            if (gym.phone != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: FFButton(
                  key: const Key('listed-gym-call'),
                  label: context.tr('listedGym.call'),
                  icon: Icons.call_outlined,
                  variant: FFButtonVariant.secondary,
                  maxLines: 2,
                  onPressed: () => _open(Uri(scheme: 'tel', path: gym.phone)),
                ),
              ),
            ],
          ],
        ),
        if (gymDemandMemberEnabled) ListedGymVoice(gymId: gym.id),
        if (gym.description != null) ...[
          FFSectionTitle(context.tr('member.about')),
          FFCard(
            child: Text(
              gym.description!,
              style: tt.bodyMedium?.copyWith(height: 1.4),
            ),
          ),
        ],
        if (hours != null) ...[
          FFSectionTitle(
            context.tr('listedGym.hours'),
            key: const Key('listed-gym-hours'),
          ),
          FFCard(
            child: Column(
              children: [
                for (final (i, day) in listedGymDays.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('training.weekday.${i + 1}'),
                            style: tt.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          hours[day] == null
                              ? context.tr('listedGym.closedDay')
                              : '${hours[day]!.open} - ${hours[day]!.close}',
                          style: tt.labelMedium,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (gym.amenities.isNotEmpty) ...[
          FFSectionTitle(context.tr('gym.amenities')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final a in gym.amenities)
                FFBadge(label: a, tone: FFBadgeTone.gray, wrap: true),
            ],
          ),
        ],
        if (gym.phone != null ||
            gym.email != null ||
            gym.website != null ||
            gym.socialLinks.isNotEmpty) ...[
          FFSectionTitle(context.tr('listedGym.contact')),
          FFCard(
            child: Column(
              children: [
                if (gym.phone != null)
                  _Contact(
                    icon: Icons.call_outlined,
                    text: gym.phone!,
                    onTap: () => _open(Uri(scheme: 'tel', path: gym.phone)),
                  ),
                if (gym.email != null)
                  _Contact(
                    icon: Icons.mail_outline,
                    text: gym.email!,
                    onTap: () => _open(Uri(scheme: 'mailto', path: gym.email)),
                  ),
                if (gym.website != null)
                  _Contact(
                    icon: Icons.language,
                    text: gym.website!.host,
                    onTap: () => _open(gym.website!),
                  ),
                for (final e in gym.socialLinks.entries)
                  _Contact(
                    key: Key('listed-gym-social-${e.key}'),
                    icon: Icons.link,
                    text: listedGymSocials[e.key]!,
                    onTap: () => _open(e.value),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Contact extends StatelessWidget {
  const _Contact({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    ),
  );
}
