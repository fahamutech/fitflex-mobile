import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_widgets.dart';

/// M7-5A / M7-5E: persistent campaign notices for one gym. A read mark belongs
/// to the reader alone (D-R100); "dealt with" closes the underlying action for
/// the gym and is a separate step. Nothing is pushed or sent outside the app.
class PartnerCampaignNoticesPage extends StatefulWidget {
  const PartnerCampaignNoticesPage({super.key, required this.gymId});
  final String gymId;

  @override
  State<PartnerCampaignNoticesPage> createState() => _State();
}

class _State extends State<PartnerCampaignNoticesPage>
    with WidgetsBindingObserver {
  Json? _notices;
  Object? _error;
  bool _loading = true;
  String? _busy;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Another person, or this person on another device, may have dealt with a
  /// notice meanwhile: coming back to the app reads the list again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _started && !_loading) _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    try {
      final n = await AppScope.of(context).api.campaignNotices(widget.gymId);
      if (!mounted) return;
      setState(() {
        _notices = n;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
        // A permission removed a moment ago closes the whole list.
        if (campaignAreaClosed(e)) _notices = null;
      });
    }
  }

  Future<void> _act(Json n, {required bool resolve}) async {
    final api = AppScope.of(context).api;
    setState(() => _busy = '${n['id']}');
    try {
      if (resolve) {
        await api.campaignNoticeResolve(widget.gymId, '${n['id']}');
      } else {
        await api.campaignNoticeRead(widget.gymId, '${n['id']}');
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      if (campaignAreaClosed(e)) {
        setState(() {
          _error = e;
          _notices = null;
        });
      } else {
        // e.g. someone else dealt with it first: say so, then show the truth
        setState(() => _error = e);
        await _reloadKeepingError();
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _reloadKeepingError() async {
    try {
      final n = await AppScope.of(context).api.campaignNotices(widget.gymId);
      if (mounted) setState(() => _notices = n);
    } catch (_) {
      // the banner already says what went wrong
    }
  }

  Future<void> _openCampaign(Json n) async {
    if (n['read'] != true) await _act(n, resolve: false);
    if (!mounted) return;
    await context.push(
      AppRoutes.partnerCampaign(widget.gymId, '${n['campaignId']}'),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('pcm.notices.title'))),
    body: SafeArea(child: _body(context)),
  );

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: FFSpinner(size: 32));
    final notices = _notices;
    if (notices == null) {
      return CampaignGate(error: _error ?? 'x', onRetry: _load);
    }
    final items = jlist(notices['items']);
    final theme = Theme.of(context);
    return CampaignBody(
      key: const Key('pc-notices-page'),
      onRefresh: _load,
      children: [
        if (_error != null) ...[
          FFAlert(
            message: campaignErrorMessage(FFLocaleScope.of(context), _error!),
            tone: FFAlertTone.error,
          ),
          const SizedBox(height: FFTokens.spacingMd),
        ],
        Semantics(
          container: true,
          child: Wrap(
            key: const Key('pc-notices-summary'),
            spacing: 6,
            runSpacing: 6,
            children: [
              FFBadge(
                key: const Key('pc-notices-unread'),
                label: fill(context.tr('pc.notices.unread'), {
                  'count': jint(notices['unread']),
                }),
                tone: jint(notices['unread']) > 0
                    ? FFBadgeTone.brand
                    : FFBadgeTone.defaultTone,
                wrap: true,
              ),
              FFBadge(
                key: const Key('pc-notices-actions'),
                label: fill(context.tr('pcm.notices.actions'), {
                  'count': jint(notices['openActions']),
                }),
                tone: jint(notices['openActions']) > 0
                    ? FFBadgeTone.warning
                    : FFBadgeTone.defaultTone,
                wrap: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: FFTokens.spacingSm),
        Text(
          context.tr('pcm.notices.onlyYou'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: FFTokens.spacingMd),
        if (items.isEmpty)
          FFEmptyState(
            key: const Key('pc-notices-empty'),
            icon: Icons.notifications_none,
            title: context.tr('pc.notices.empty'),
          ),
        for (final n in items)
          Padding(
            padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
            child: FFCard(
              key: Key('pc-notice-${n['id']}'),
              padding: const EdgeInsets.all(FFTokens.spacingMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    campaignNoticeText(context, n),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: n['read'] == true
                          ? FontWeight.w400
                          : FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    campaignStamp(n['createdAt'], context.lang),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: FFTokens.spacingXs),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (n['read'] != true)
                        FFBadge(
                          label: fill(context.tr('pc.notices.unread'), {
                            'count': 1,
                          }),
                          tone: FFBadgeTone.brand,
                        ),
                      if (n['resolved'] == true)
                        FFBadge(
                          label: context.tr('pc.notice.done'),
                          tone: FFBadgeTone.success,
                        )
                      else if (n['actionRequired'] == true)
                        FFBadge(
                          label: context.tr('pcm.notice.actionRequired'),
                          tone: FFBadgeTone.warning,
                        ),
                    ],
                  ),
                  const SizedBox(height: FFTokens.spacingSm),
                  Wrap(
                    spacing: FFTokens.spacingSm,
                    runSpacing: FFTokens.spacingXs,
                    children: [
                      FFButton(
                        key: Key('pc-notice-open-${n['id']}'),
                        size: FFButtonSize.sm,
                        variant: FFButtonVariant.secondary,
                        label: context.tr('pc.notice.open'),
                        onPressed: () => _openCampaign(n),
                      ),
                      if (n['read'] != true)
                        FFButton(
                          key: Key('pc-notice-read-${n['id']}'),
                          size: FFButtonSize.sm,
                          variant: FFButtonVariant.ghost,
                          loading: _busy == '${n['id']}',
                          label: context.tr('pc.notice.markRead'),
                          onPressed: () => _act(n, resolve: false),
                        ),
                      if (n['acknowledgeable'] == true && n['resolved'] != true)
                        FFButton(
                          key: Key('pc-notice-ack-${n['id']}'),
                          size: FFButtonSize.sm,
                          variant: FFButtonVariant.ghost,
                          loading: _busy == '${n['id']}',
                          label: context.tr('pc.notice.ack'),
                          onPressed: () => _act(n, resolve: true),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
