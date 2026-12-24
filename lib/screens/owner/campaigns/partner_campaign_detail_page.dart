import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_approval_section.dart';
import 'campaign_member_preview.dart';
import 'campaign_operations.dart';
import 'campaign_status_section.dart';
import 'campaign_widgets.dart';

/// M7-5: one campaign. Where it is in the approval path, what is happening
/// now, its terms, its reward stock and its history. Buttons follow the
/// server's capabilities; the server checks again on every call.
class PartnerCampaignDetailPage extends StatefulWidget {
  const PartnerCampaignDetailPage({
    super.key,
    required this.gymId,
    required this.campaignId,
  });
  final String gymId;
  final String campaignId;

  @override
  State<PartnerCampaignDetailPage> createState() =>
      PartnerCampaignDetailState();
}

class PartnerCampaignDetailState extends State<PartnerCampaignDetailPage>
    with WidgetsBindingObserver {
  Json? settings;
  Json? campaign;
  Json? handover;
  List<Json>? history;
  Object? error;
  bool loading = true;
  String view = 'overview';
  ({String text, FFAlertTone tone})? message;
  bool _started = false;
  final _scroll = ScrollController();

  /// The result of an action is shown at the top; bring it into view.
  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  CampaignCaps get caps => CampaignCaps(settings ?? const {});

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  /// Back from the background: someone else may have acted on another device.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !loading) load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    load();
  }

  Future<void> load() async {
    final api = AppScope.of(context).api;
    try {
      final got = await Future.wait([
        api.campaignSettings(widget.gymId),
        api.campaignDetail(widget.gymId, widget.campaignId),
        api.campaignHandover(widget.gymId, widget.campaignId),
      ]);
      if (!mounted) return;
      setState(() {
        settings = got[0];
        campaign = got[1];
        handover = got[2];
        error = null;
        loading = false;
      });
      if (view == 'history') await loadHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e;
        loading = false;
        // A permission removed, or the area switched off, since the screen
        // opened: nothing stale stays on screen.
        if (campaignAreaClosed(e)) campaign = null;
      });
    }
  }

  Future<void> loadHistory() async {
    try {
      final h = await AppScope.of(
        context,
      ).api.campaignHistory(widget.gymId, widget.campaignId);
      if (mounted) setState(() => history = h);
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  /// Runs one action, says what happened in words, then reloads. A refusal
  /// (a stale version, a permission removed a moment ago) also reloads, so the
  /// screen never keeps offering what the server just refused.
  Future<bool> run(
    Future<void> Function() work,
    String doneKey, {
    Map<String, Object?> vars = const {},
  }) async {
    final locale = FFLocaleScope.of(context);
    setState(() => message = null);
    try {
      await work();
      if (!mounted) return true;
      setState(
        () => message = (
          text: fill(locale.t(doneKey), vars),
          tone: FFAlertTone.success,
        ),
      );
      await load();
      _toTop();
      return true;
    } catch (e) {
      if (!mounted) return false;
      if (campaignAreaClosed(e)) {
        setState(() {
          error = e;
          campaign = null;
        });
        return false;
      }
      setState(
        () => message = (
          text: campaignErrorMessage(locale, e),
          tone: FFAlertTone.error,
        ),
      );
      await load();
      _toTop();
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = campaign;
    final lang = context.lang;
    final shown = c == null
        ? const <String, dynamic>{}
        : jmap(c['openTerms'] ?? c['currentTerms']);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          c == null ? context.tr('pc.title') : biText(shown['name'], lang),
        ),
      ),
      body: SafeArea(child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    if (loading) return const Center(child: FFSpinner(size: 32));
    final c = campaign;
    if (c == null) return CampaignGate(error: error ?? 'x', onRetry: load);
    final lang = context.lang;
    final theme = Theme.of(context);
    final current = c['currentTerms'] is Map ? jmap(c['currentTerms']) : null;
    final shown = jmap(c['openTerms'] ?? c['currentTerms']);
    final ho = jmap(jmap(handover)['current']);
    final ready = '${ho['status']}' == 'ready' && ho['changedSince'] != true;
    final stage = campaignStage(c, handoverReady: ready);
    final stages = stage == 'changes_requested'
        ? const [
            'draft',
            'changes_requested',
            'with_fitflex',
            'approved',
            'running',
          ]
        : stage == 'ended'
        ? const ['ended']
        : kCampaignStages;
    final views = [
      'overview',
      if (current != null) 'manage',
      ...extraViews(c),
      'history',
    ];
    if (!views.contains(view)) view = 'overview';

    return CampaignBody(
      key: Key('pc-detail-$stage'),
      onRefresh: load,
      controller: _scroll,
      children: [
        Text(
          biText(shown['name'], lang).isEmpty
              ? '—'
              : biText(shown['name'], lang),
          key: const Key('pc-d-name'),
          style: theme.textTheme.headlineSmall,
        ),
        if (biText(shown['rewardName'], lang).isNotEmpty)
          Text(
            biText(shown['rewardName'], lang),
            style: theme.textTheme.bodyMedium,
          ),
        const SizedBox(height: FFTokens.spacingSm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CampaignPrimaryBadge(c),
        ),
        const SizedBox(height: FFTokens.spacingSm),
        // D-R133: a campaign FitFlex ended shows its one primary status; the
        // "Ended" stage chip (and its positive highlight) is not put beside it.
        if (c['terminated'] != true)
          Semantics(
            container: true,
            label:
                '${context.tr('pc.d.stage')}: ${context.tr('pc.stage.$stage')}',
            child: ExcludeSemantics(
              child: Wrap(
                key: const Key('pc-stages'),
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in stages)
                    FFBadge(
                      label: context.tr('pc.stage.$s'),
                      tone: s == stage ? FFBadgeTone.brand : FFBadgeTone.gray,
                      dot: s == stage,
                      wrap: true,
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: FFTokens.spacingMd),
        if (message != null) ...[
          Semantics(
            liveRegion: true,
            child: FFAlert(
              key: const Key('pc-d-msg'),
              message: message!.text,
              tone: message!.tone,
            ),
          ),
          const SizedBox(height: FFTokens.spacingMd),
        ],
        if (error != null) ...[
          FFAlert(
            message: campaignErrorMessage(FFLocaleScope.of(context), error!),
            tone: FFAlertTone.error,
          ),
          const SizedBox(height: FFTokens.spacingMd),
        ],
        if (views.length > 2) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final v in views)
                FFFilterChip(
                  key: Key('pc-view-$v'),
                  label: context.tr(switch (v) {
                    'overview' => 'pc.d.stage',
                    'manage' => 'pc.d.manage',
                    'preview' => 'pc.d.preview',
                    _ => 'pc.d.history',
                  }),
                  selected: view == v,
                  onSelected: () {
                    setState(() => view = v);
                    if (v == 'history') loadHistory();
                  },
                ),
            ],
          ),
          const SizedBox(height: FFTokens.spacingMd),
        ],
        if (view == 'overview') ...overview(context, c, current, shown, ready),
        if (view == 'manage') ...manage(context, c),
        if (view == 'preview') ...preview(context, c),
        if (view == 'history') ..._history(context),
      ],
    );
  }

  /// The member preview (what members will read, and who can join).
  List<String> extraViews(Json c) => const ['preview'];
  List<Widget> preview(BuildContext context, Json c) => [
    CampaignMemberPreview(
      gymId: widget.gymId,
      campaignId: widget.campaignId,
      version: jint(c['version']),
    ),
  ];

  Future<void> _edit() => _editAt(null, general: false);

  /// D-R129: [field] is the field a required change names (null with
  /// [general]: a change about the whole campaign).
  Future<void> _editAt(String? field, {bool general = true}) async {
    await context.push(
      AppRoutes.partnerCampaignEdit(
        widget.gymId,
        widget.campaignId,
        field: field ?? (general ? 'campaign' : null),
      ),
    );
    if (mounted) await load();
  }

  List<Widget> overview(
    BuildContext context,
    Json c,
    Json? current,
    Json shown,
    bool ready,
  ) => [
    if (current != null) CampaignStatusSection(c),
    // M7-5C: handover, submission, corrections (a draft or a first review).
    CampaignApprovalSection(
      gymId: widget.gymId,
      campaign: c,
      handover: handover ?? const {},
      caps: caps,
      run: run,
      onEdit: _edit,
      onFix: _editAt,
    ),
    if (current == null && shown.isNotEmpty)
      CampaignTermsFacts(c, shown, title: context.tr('pc.d.preview')),
    // M7-5C: approved terms beside any proposed change.
    if (current != null)
      CampaignTermsCompare(
        gymId: widget.gymId,
        campaign: c,
        caps: caps,
        run: run,
        onRevise: _edit,
        onFix: _editAt,
      ),
    Text(
      context.tr('pc.d.cancelHint'),
      style: Theme.of(context).textTheme.bodySmall,
    ),
  ];

  /// M7-5D: stock, pause and resume, closing enrolment, cancelling.
  List<Widget> manage(BuildContext context, Json c) => [
    CampaignOperations(
      gymId: widget.gymId,
      campaign: c,
      caps: caps,
      settings: settings ?? const {},
      run: run,
      reload: load,
    ),
  ];

  List<Widget> _history(BuildContext context) {
    final h = history;
    if (h == null) {
      return const [
        Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: FFSpinner(size: 28),
          ),
        ),
      ];
    }
    if (h.isEmpty) return [Text(context.tr('pc.d.history.empty'))];
    const known = {
      'draft',
      'pending_approval',
      'scheduled',
      'active',
      'paused',
      'closing',
      'completed',
      'cancelled',
      'approved',
      'rejected',
      'withdrawn',
      'superseded',
    };
    String st(Object? s) =>
        s != null && known.contains('$s') ? context.tr('pc.status.$s') : '—';
    return [
      for (final (i, e) in h.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
          child: FFCard(
            key: Key('pc-history-$i'),
            padding: const EdgeInsets.all(FFTokens.spacingMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e['from'] != null || e['to'] != null
                      ? fill(context.tr('pc.h.change'), {
                          'from': st(e['from']),
                          'to': st(e['to']),
                        })
                      : context.tr('pc.h.created'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  '${campaignStamp(e['at'], context.lang)} · ${_actor(context, jmap(e['actor']))}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (e['reason'] != null && '${e['reason']}'.isNotEmpty)
                  Text('${e['reason']}'),
              ],
            ),
          ),
        ),
    ];
  }

  String _actor(BuildContext context, Json a) => switch ('${a['kind']}') {
    'gym_user' =>
      a['name'] == null || '${a['name']}'.isEmpty
          ? context.tr('pc.notice.someone')
          : '${a['name']}',
    'fitflex_team' => context.tr('pc.actor.fitflex_team'),
    _ => context.tr('pc.actor.fitflex_system'),
  };
}
