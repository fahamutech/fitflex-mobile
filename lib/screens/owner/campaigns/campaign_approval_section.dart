import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_rejection_feedback.dart';
import 'campaign_widgets.dart';

/// M7-5C: the approval path for a campaign that still has a draft. A manager
/// sends prepared terms to the owner (a persistent handover, D-R99); the owner
/// reviews, returns them with a reason, or sends them to FitFlex (D-R81).
/// What FitFlex asked to change is shown until it is dealt with.
class CampaignApprovalSection extends StatefulWidget {
  const CampaignApprovalSection({
    super.key,
    required this.gymId,
    required this.campaign,
    required this.handover,
    required this.caps,
    required this.run,
    required this.onEdit,
    this.onFix,
  });
  final String gymId;
  final Json campaign;
  final Json handover;
  final CampaignCaps caps;
  final Future<bool> Function(Future<void> Function() work, String doneKey) run;
  final VoidCallback onEdit;

  /// D-R129: opens the builder at the field a required change names.
  final ValueChanged<String?>? onFix;

  @override
  State<CampaignApprovalSection> createState() => _ApprovalState();
}

class _ApprovalState extends State<CampaignApprovalSection> {
  final _note = TextEditingController();
  final _reason = TextEditingController();
  bool _confirming = false;
  String? _busy;

  @override
  void dispose() {
    _note.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _do(
    String key,
    Future<void> Function() work,
    String done,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _busy = key);
    final ok = await widget.run(work, done);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (ok) {
        _note.clear();
        _reason.clear();
        _confirming = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.campaign;
    final api = AppScope.of(context).api;
    final lang = context.lang;
    final id = '${c['id']}';
    final version = jint(c['version']);
    final draft = editableTerms(c);
    final current = widget.handover['current'] is Map
        ? jmap(widget.handover['current'])
        : null;
    final ready =
        current != null &&
        '${current['status']}' == 'ready' &&
        current['changedSince'] != true;
    final history = jlist(widget.handover['history']);
    final lastReturn = history
        .where((x) => '${x['status']}' == 'returned')
        .firstOrNull;
    final versions = jlist(c['termsVersions']);
    final rejected = versions.reversed
        .where(
          (t) =>
              '${t['status']}' == 'rejected' &&
              (t['rejection'] is Map || jlist(t['requiredChanges']).isNotEmpty),
        )
        .firstOrNull;
    final rejection = campaignRejectionOf(rejected);
    final showChanges =
        rejection != null &&
        rejected != null &&
        draft != null &&
        ('${c['displayStatus']}' == 'rejected' ||
            jint(draft['version']) > jint(rejected['version']));
    final caps = widget.caps;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showChanges) ...[
          CampaignRejectionFeedback(
            rejection: rejection,
            title: context.tr('pc.d.changes.title'),
            next: context.tr('pc.d.changes.hint'),
            onFix: caps.can('campaign.manage') ? widget.onFix : null,
          ),
          const SizedBox(height: FFTokens.spacingMd),
        ],
        if ('${c['status']}' == 'pending_approval' &&
            c['currentTerms'] == null) ...[
          FFAlert(
            key: const Key('pc-pending'),
            message: context.tr('pc.d.pending'),
          ),
          const SizedBox(height: FFTokens.spacingMd),
        ],
        if (draft != null)
          CampaignSection(
            key: const Key('pc-actions'),
            title: context.tr('pcm.d.handover.title'),
            children: [
              if (caps.can('campaign.handover')) ...[
                if (ready)
                  Text(
                    fill(context.tr('pc.d.handover.waiting'), {
                      'time': campaignStamp(current['preparedAt'], lang),
                    }),
                    key: const Key('pc-ho-waiting'),
                  ),
                if (current?['changedSince'] == true)
                  FFAlert(
                    key: const Key('pc-ho-changed'),
                    message: context.tr('pc.d.handover.changed'),
                    tone: FFAlertTone.warning,
                  ),
                if (lastReturn != null && !ready)
                  FFAlert(
                    key: const Key('pc-ho-returned'),
                    tone: FFAlertTone.warning,
                    message: fill(context.tr('pc.d.handover.returnedToYou'), {
                      'reason': lastReturn['closeReason'] ?? '',
                    }),
                  ),
                if (!ready) ...[
                  const SizedBox(height: FFTokens.spacingSm),
                  FFTextField(
                    key: const Key('pc-ho-note'),
                    controller: _note,
                    label: context.tr('pc.d.handover.note'),
                    maxLength: 500,
                    maxLines: 3,
                    minLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: FFTokens.spacingSm),
                  FFButton(
                    key: const Key('pc-ho-send'),
                    label: context.tr('pc.d.handover.send'),
                    loading: _busy == 'handover',
                    fullWidth: true,
                    onPressed: _busy != null
                        ? null
                        : () => _do(
                            'handover',
                            () => api.campaignHandoverPrepare(
                              widget.gymId,
                              id,
                              version: version,
                              note: _note.text,
                            ),
                            'pc.d.handover.sent',
                          ),
                  ),
                ],
                const SizedBox(height: FFTokens.spacingXs),
                Text(
                  context.tr('pc.d.ownerOnly'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (caps.can('campaign.submit')) ...[
                if (ready)
                  Padding(
                    padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
                    child: Text(
                      '${fill(context.tr('pc.d.handover.fromManager'), {'name': jmap(current['preparedBy'])['name'] ?? context.tr('pc.notice.someone')})}'
                      '${current['note'] == null || '${current['note']}'.isEmpty ? '' : ' “${current['note']}”'}',
                      key: const Key('pc-ho-from'),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                if (!_confirming)
                  FFButton(
                    key: const Key('pc-submit'),
                    label: context.tr('pc.d.submit'),
                    fullWidth: true,
                    onPressed: _busy != null
                        ? null
                        : () => setState(() => _confirming = true),
                  )
                else
                  Semantics(
                    container: true,
                    label: context.tr('pc.d.submit'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(context.tr('pc.d.submit.confirm')),
                        const SizedBox(height: FFTokens.spacingSm),
                        FFButton(
                          key: const Key('pc-submit-confirm'),
                          label: context.tr('pc.d.submit'),
                          loading: _busy == 'submit',
                          fullWidth: true,
                          onPressed: _busy != null
                              ? null
                              : () => _do(
                                  'submit',
                                  () => api.campaignAct(
                                    widget.gymId,
                                    id,
                                    'submit',
                                    {'version': version},
                                  ),
                                  'pc.d.submitted',
                                ),
                        ),
                        const SizedBox(height: FFTokens.spacingXs),
                        FFButton(
                          label: context.tr('pc.b.prev'),
                          variant: FFButtonVariant.secondary,
                          fullWidth: true,
                          onPressed: _busy != null
                              ? null
                              : () => setState(() => _confirming = false),
                        ),
                      ],
                    ),
                  ),
                if (ready && caps.can('campaign.handover.return')) ...[
                  const Divider(height: FFTokens.spacingLg * 2),
                  FFTextField(
                    key: const Key('pc-return-reason'),
                    controller: _reason,
                    label: '${context.tr('pc.d.return.reason')} *',
                    maxLength: 500,
                    maxLines: 3,
                    minLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: FFTokens.spacingSm),
                  FFButton(
                    key: const Key('pc-return'),
                    label: context.tr('pc.d.return'),
                    variant: FFButtonVariant.secondary,
                    loading: _busy == 'return',
                    fullWidth: true,
                    onPressed: _busy != null || _reason.text.trim().length < 3
                        ? null
                        : () => _do(
                            'return',
                            () => api.campaignHandoverReturn(
                              widget.gymId,
                              id,
                              handoverId: '${current['id']}',
                              reason: _reason.text.trim(),
                            ),
                            'pc.d.return.done',
                          ),
                  ),
                ],
              ],
              if (caps.can('campaign.manage')) ...[
                const SizedBox(height: FFTokens.spacingSm),
                FFButton(
                  key: const Key('pc-edit'),
                  label: context.tr('pc.d.edit'),
                  variant: FFButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: _busy != null ? null : widget.onEdit,
                ),
              ],
            ],
          ),
      ],
    );
  }
}

/// M7-5C (D-R116): the approved terms beside a proposed change, field by
/// field, with what members keep and the change's place in review. "Changed"
/// is written out, never colour alone. The owner may take a change back from
/// FitFlex; owners and managers may prepare one while the campaign can change.
class CampaignTermsCompare extends StatefulWidget {
  const CampaignTermsCompare({
    super.key,
    required this.gymId,
    required this.campaign,
    required this.caps,
    required this.run,
    required this.onRevise,
    this.onFix,
  });
  final String gymId;
  final Json campaign;
  final CampaignCaps caps;
  final Future<bool> Function(Future<void> Function() work, String doneKey) run;
  final VoidCallback onRevise;

  /// D-R129: opens the change builder at the field a required change names.
  final ValueChanged<String?>? onFix;

  @override
  State<CampaignTermsCompare> createState() => _CompareState();
}

class _CompareState extends State<CampaignTermsCompare> {
  bool _confirming = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.campaign;
    final approved = jmap(c['currentTerms']);
    if (approved.isEmpty) return const SizedBox.shrink();
    final lang = context.lang;
    final theme = Theme.of(context);
    final open = c['openTerms'] is Map ? jmap(c['openTerms']) : null;
    final versions = jlist(c['termsVersions']);
    final lastRejected = versions.reversed
        .where(
          (t) =>
              '${t['status']}' == 'rejected' &&
              jint(t['version']) > jint(approved['version']),
        )
        .firstOrNull;
    final rejectedShown = open == null ? lastRejected : null;
    final caps = widget.caps;
    final committed = jint(c['committedCount']);
    final total = jint(c['inventoryTotal']);

    String aud(Json t) => jstrings(
      t['eligibleCategories'],
    ).map((x) => campaignWord(context, 'pc.l.aud', x)).join(' + ');
    String money(Object? n) => n is num ? formatTzs(n) : '—';
    String endOf(Json? t) {
      final end = jdate(t?['proposedEndsAt'] ?? c['endsAt']);
      return end == null ? '' : campaignDay(lastDayOf(end), lang);
    }

    bool pass(Json? t) =>
        jstrings(t?['eligibleCategories']).contains('platform_pass');
    num? maxCost(Json t) => t['estimatedCostTzs'] is num
        ? (t['estimatedCostTzs'] as num) * total
        : null;

    final rows = <(String key, String label, String before, String? after)>[
      (
        'reward',
        'pc.l.f.reward',
        biText(approved['rewardName'], lang),
        open == null ? null : biText(open['rewardName'], lang),
      ),
      (
        'audience',
        'pc.l.f.audience',
        aud(approved),
        open == null ? null : aud(open),
      ),
      (
        'stamps',
        'pc.l.f.stamps',
        '${jint(approved['stampsRequired'])}',
        open == null ? null : '${jint(open['stampsRequired'])}',
      ),
      (
        'welcome',
        'pc.l.f.welcome',
        '${jint(approved['welcomeCredits'])}',
        open == null ? null : '${jint(open['welcomeCredits'])}',
      ),
      if (pass(approved) || pass(open))
        (
          'passVisits',
          'pc.l.f.passVisits',
          '${approved['passVisitsRequired'] ?? '—'}',
          open == null ? null : '${open['passVisitsRequired'] ?? '—'}',
        ),
      (
        'validity',
        'pc.l.f.validity',
        '${jint(approved['rewardValidityDays'])}',
        open == null ? null : '${jint(open['rewardValidityDays'])}',
      ),
      ('end', 'pc.l.f.end', endOf(null), open == null ? null : endOf(open)),
      (
        'rules',
        'pc.l.f.rules',
        biText(approved['terms'], lang),
        open == null ? null : biText(open['terms'], lang),
      ),
      (
        'inventory',
        'pc.l.f.inventory',
        '$total',
        open == null ? null : context.tr('pc.l.inv.separate'),
      ),
      (
        'committed',
        'pc.l.f.committed',
        '$committed',
        open == null ? null : '$committed',
      ),
      (
        'cost',
        'pc.l.f.cost',
        money(approved['estimatedCostTzs']),
        open == null ? null : money(open['estimatedCostTzs']),
      ),
      (
        'maxCost',
        'pc.l.f.maxCost',
        money(maxCost(approved)),
        open == null ? null : money(maxCost(open)),
      ),
    ];
    bool changed((String, String, String, String?) r) =>
        r.$4 != null &&
        r.$1 != 'inventory' &&
        r.$1 != 'committed' &&
        r.$4 != r.$3;

    final proposedEnd = jdate(open?['proposedEndsAt']);
    final currentEnd = jdate(c['endsAt']);
    final endMovesLater =
        proposedEnd != null &&
        currentEnd != null &&
        proposedEnd.isAfter(currentEnd);
    final revisable =
        kCampaignRevisable.contains('${c['status']}') &&
        c['enrolmentClosed'] != true &&
        c['terminated'] != true;
    final canRevise = caps.can('campaign.manage') && revisable && open == null;
    final isOwner =
        caps.can('campaign.withdraw') || caps.can('campaign.submit');
    final pending = open != null && '${open['status']}' == 'pending_approval';

    return CampaignSection(
      key: const Key('pc-l-terms'),
      title: context.tr(
        open == null ? 'pc.l.terms.titleOnly' : 'pc.l.terms.title',
      ),
      children: [
        if (open != null && '${open['status']}' == 'draft')
          FFAlert(
            key: const Key('pc-l-rev-draft'),
            message: context.tr('pc.l.rev.draft'),
          ),
        if (pending)
          FFAlert(
            key: const Key('pc-l-rev-pending'),
            message: fill(context.tr('pc.l.rev.pending'), {
              'date': campaignDay(open['submittedAt'], lang),
            }),
          ),
        if (rejectedShown != null)
          CampaignRejectionFeedback(
            keyPrefix: 'pc-l-rev-rejected',
            rejection: campaignRejectionOf(rejectedShown)!,
            title: fill(context.tr('pc.l.rev.rejected'), {
              'date': campaignDay(rejectedShown['decidedAt'], lang),
            }),
            next: context.tr('pc.l.rev.rejected.next'),
            onFix: canRevise ? widget.onFix : null,
          ),
        const SizedBox(height: FFTokens.spacingSm),
        for (final r in rows)
          Semantics(
            container: true,
            label: open == null
                ? '${context.tr(r.$2)}: ${r.$3}'
                : '${context.tr(r.$2)}. ${context.tr('pc.l.terms.approved')}: ${r.$3}. ${context.tr('pc.l.terms.proposed')}: ${r.$4}. ${context.tr(changed(r) ? 'pc.l.terms.changed' : 'pc.l.terms.same')}',
            child: ExcludeSemantics(
              child: Container(
                key: Key('pc-l-row-${r.$1}${changed(r) ? '-changed' : ''}'),
                padding: const EdgeInsets.symmetric(
                  vertical: FFTokens.spacingSm,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: theme.dividerColor)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: FFTokens.spacingSm,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          context.tr(r.$2),
                          style: theme.textTheme.titleSmall,
                        ),
                        if (open != null && changed(r))
                          FFBadge(
                            label: context.tr('pc.l.terms.changed'),
                            tone: FFBadgeTone.warning,
                            wrap: true,
                          )
                        else if (open != null)
                          Text(
                            context.tr('pc.l.terms.same'),
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                    if (open == null)
                      Text(r.$3.isEmpty ? '—' : r.$3)
                    else ...[
                      Text(
                        '${context.tr('pc.l.terms.approved')}: ${r.$3.isEmpty ? '—' : r.$3}',
                      ),
                      Text(
                        '${context.tr('pc.l.terms.proposed')}: ${r.$4 == null || r.$4!.isEmpty ? '—' : r.$4}',
                        style: changed(r)
                            ? const TextStyle(fontWeight: FontWeight.w700)
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: FFTokens.spacingSm),
        Text(context.tr('pc.l.costNote'), style: theme.textTheme.bodySmall),
        if (open != null) ...[
          const SizedBox(height: FFTokens.spacingSm),
          FFAlert(
            key: const Key('pc-l-protect'),
            message: [
              context.tr('pc.l.protect.title'),
              '• ${committed > 0 ? fill(context.tr('pc.l.protect.existing'), {'n': committed}) : context.tr('pc.l.protect.none')}',
              if (endMovesLater) '• ${context.tr('pc.l.protect.end')}',
              '• ${context.tr('pc.l.protect.future')}',
            ].join('\n'),
          ),
        ],
        const SizedBox(height: FFTokens.spacingSm),
        if (pending && isOwner)
          if (!_confirming)
            FFButton(
              key: const Key('pc-l-withdraw'),
              label: context.tr('pc.l.withdraw'),
              variant: FFButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => setState(() => _confirming = true),
            )
          else ...[
            Text(context.tr('pc.l.withdraw.confirm')),
            const SizedBox(height: FFTokens.spacingSm),
            FFButton(
              key: const Key('pc-l-withdraw-confirm'),
              label: context.tr('pc.l.withdraw'),
              loading: _busy,
              fullWidth: true,
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final api = AppScope.of(context).api;
                      await widget.run(
                        () => api.campaignAct(
                          widget.gymId,
                          '${c['id']}',
                          'withdraw',
                          {'version': jint(c['version'])},
                        ),
                        'pc.l.withdraw.done',
                      );
                      if (mounted) {
                        setState(() {
                          _busy = false;
                          _confirming = false;
                        });
                      }
                    },
            ),
            const SizedBox(height: FFTokens.spacingXs),
            FFButton(
              label: context.tr('pc.l.keep'),
              variant: FFButtonVariant.secondary,
              fullWidth: true,
              onPressed: _busy
                  ? null
                  : () => setState(() => _confirming = false),
            ),
          ],
        if (pending && !isOwner)
          Text(
            context.tr('pc.l.withdraw.ownerOnly'),
            style: theme.textTheme.bodySmall,
          ),
        if (open != null &&
            '${open['status']}' == 'draft' &&
            caps.can('campaign.manage'))
          FFButton(
            key: const Key('pc-l-revise-edit'),
            label: context.tr('pc.l.revise.edit'),
            variant: FFButtonVariant.secondary,
            fullWidth: true,
            onPressed: widget.onRevise,
          ),
        if (canRevise) ...[
          FFButton(
            key: const Key('pc-l-revise'),
            label: context.tr('pc.l.revise'),
            variant: FFButtonVariant.secondary,
            fullWidth: true,
            onPressed: widget.onRevise,
          ),
          const SizedBox(height: FFTokens.spacingXs),
          Text(
            context.tr('pc.l.revise.hint'),
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (caps.can('campaign.manage') &&
            open == null &&
            kCampaignRevisable.contains('${c['status']}') &&
            c['enrolmentClosed'] == true)
          Text(
            context.tr('pc.l.revise.closed'),
            key: const Key('pc-l-revise-closed'),
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
