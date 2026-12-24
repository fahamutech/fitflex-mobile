import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_widgets.dart';

/// M7-5A / M7-5D: what is happening to the campaign now, in plain words. A
/// gym's own pause shows its category and words; FitFlex's hold reason is
/// internal and is never sent to the gym.
///
/// D-R131: a campaign under any restriction shows ONE primary status, by a
/// fixed precedence, with everything else that is also in effect listed under
/// it and what members can do now. D-R132: while FitFlex reviews a campaign
/// the gym sees a neutral sentence and nothing about the review itself.
/// D-R133: an ending by FitFlex is never styled as good news, keeps what is
/// still owed to members in view, and does not present the gym's own earlier
/// enrolment closure as FitFlex's reason.
class CampaignStatusSection extends StatelessWidget {
  const CampaignStatusSection(this.c, {super.key});
  final Json c;

  /// The key suffix the plain status used before D-R131 (tests, tooling).
  static String legacyKey(String primary, {required bool closed}) =>
      switch (primary) {
        'terminated' => 'terminated',
        'fitflex_restricted' => 'pausedFitflex',
        'gym_paused' => 'pausedGym',
        'termination_review' => 'review',
        _ => closed ? 'activeClosed' : 'active',
      };

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final status = '${c['status']}';
    final end = jdate(c['endsAt']);
    final vars = <String, Object?>{
      'start': campaignDay(c['startsAt'], lang),
      'end': end == null ? '' : campaignDay(lastDayOf(end), lang),
    };
    final standing = campaignStanding(c);
    final primary = standing.primary;
    if (primary != null && primary != 'active') {
      return _Standing(c, standing);
    }
    String? key;
    if (status == 'scheduled') {
      key = 'pc.l.st.scheduled';
    } else if (status == 'active') {
      key = 'pc.l.st.active';
    } else if (status == 'closing') {
      key = 'pc.l.st.closing';
      vars['cutoff'] = campaignStamp(
        c['attendanceCutoffAt'] ?? c['endsAt'],
        lang,
      );
    } else if (status == 'completed') {
      key = 'pc.l.st.completed';
    } else if (status == 'cancelled') {
      key = 'pc.l.st.cancelled';
    } else if (status == 'pending_approval') {
      key = 'pc.l.st.pending';
    }
    if (key == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.tr('pc.l.status'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: FFTokens.spacingSm),
          FFAlert(
            key: Key('pc-l-status-${key.split('.').last}'),
            message: fill(context.tr(key), vars),
          ),
        ],
      ),
    );
  }
}

class _Standing extends StatelessWidget {
  const _Standing(this.c, this.standing);
  final Json c;
  final ({
    String? primary,
    List<String> restrictions,
    CampaignOperationsNow operations,
    bool underReview,
  })
  standing;

  String _consequence(BuildContext context, String r) {
    final lang = context.lang;
    return switch (r) {
      'termination_review' => context.tr('pc.ps.review.body'),
      'terminated' => fill(context.tr('pc.ps.c.terminated'), {
        'date': campaignDay(c['terminatedAt'], lang),
      }),
      'enrolment_closed' => fill(context.tr('pc.ps.c.enrolment_closed'), {
        'date': campaignDay(c['enrolmentClosedAt'], lang),
      }),
      _ => context.tr('pc.ps.c.$r'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final theme = Theme.of(context);
    final primary = standing.primary!;
    final others = [
      for (final r in standing.restrictions)
        if (r != primary) r,
    ];
    final terminated = standing.restrictions.contains('terminated');
    final closed = c['enrolmentClosed'] == true;
    final ops = standing.operations;
    final owed = terminated ? campaignOwed(c) : 0;
    final over = kCampaignEnded.contains('${c['status']}');
    final gymReason =
        standing.restrictions.contains('gym_paused') &&
            c['holdReasonCategory'] != null
        ? fill(context.tr('pc.l.reason'), {
            'reason':
                '${campaignWord(context, 'pc.l.pc', c['holdReasonCategory'])}${c['holdReason'] == null ? '' : ' — ${c['holdReason']}'}',
          })
        : null;
    final closeCategory = closed && c['enrolmentCloseCategory'] != null
        ? campaignWord(context, 'pc.l.cc', c['enrolmentCloseCategory'])
        : null;
    Widget gap([double h = FFTokens.spacingSm]) => SizedBox(height: h);
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingMd),
      child: Column(
        key: Key(
          'pc-l-status-${CampaignStatusSection.legacyKey(primary, closed: closed)}',
        ),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.tr('pc.l.status'),
              style: theme.textTheme.titleMedium,
            ),
          ),
          gap(),
          FFAlert(
            key: Key('pc-standing-$primary'),
            tone: primary == 'terminated'
                ? FFAlertTone.error
                : primary == 'enrolment_closed'
                ? FFAlertTone.info
                : FFAlertTone.warning,
            message: [
              context.tr('pc.ps.$primary'),
              _consequence(context, primary),
              if (primary == 'gym_paused') ?gymReason,
              if (primary == 'enrolment_closed' && closeCategory != null)
                fill(context.tr('pc.l.closeCat'), {'category': closeCategory}),
            ].join('\n'),
          ),
          if (others.isNotEmpty) ...[
            gap(),
            Text(context.tr('pc.ps.also'), style: theme.textTheme.labelLarge),
            for (final r in others)
              Padding(
                key: Key('pc-standing-also-$r'),
                padding: const EdgeInsets.only(top: FFTokens.spacingXs),
                child: Text(
                  [
                    '• ${context.tr('pc.ps.$r')}. ',
                    // An ended campaign's earlier closure is told once, below,
                    // as the gym's own separate step (D-R133).
                    if (!(terminated && r == 'enrolment_closed'))
                      _consequence(context, r),
                    if (r == 'gym_paused' && gymReason != null) ' $gymReason',
                  ].join(),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
          ],
          if (terminated) ...[
            if (owed > 0) ...[
              gap(),
              FFAlert(
                key: const Key('pc-terminated-owed'),
                tone: FFAlertTone.warning,
                message:
                    '${fill(context.tr('pc.tm.owed'), {'count': owed})}\n${context.tr('pc.tm.owed.body')}',
              ),
            ],
            if (!over && c['finalisedAt'] == null) ...[
              gap(),
              Text(
                context.tr('pc.tm.reconciling'),
                key: const Key('pc-terminated-reconciling'),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (closeCategory != null && c['enrolmentClosedAt'] != null) ...[
              gap(FFTokens.spacingXs),
              Text(
                fill(context.tr('pc.tm.earlierClose'), {
                  'date': campaignDay(c['enrolmentClosedAt'], lang),
                  'category': closeCategory,
                }),
                key: const Key('pc-terminated-earlier'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
          if (ops.enrolment != null ||
              ops.earning != null ||
              ops.redemption != null) ...[
            gap(),
            Semantics(
              container: true,
              child: Column(
                key: const Key('pc-standing-ops'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('pc.ps.ops.title'),
                    style: theme.textTheme.labelLarge,
                  ),
                  for (final (name, on) in [
                    ('enrolment', ops.enrolment),
                    ('earning', ops.earning),
                    ('redemption', ops.redemption),
                  ])
                    if (on != null)
                      Text(
                        '• ${context.tr('pc.ps.ops.$name.${on ? 'yes' : 'no'}')}',
                        key: Key('pc-standing-op-$name-${on ? 'yes' : 'no'}'),
                        style: theme.textTheme.bodyMedium,
                      ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// M7-5A / M7-5D (D-R117): the server's stock breakdown, each reward counted
/// once, with the 80 %, 95 % and 100 % warnings in words.
class CampaignStockSection extends StatelessWidget {
  const CampaignStockSection(
    this.c, {
    super.key,
    this.footer = const [],
    this.level,
  });

  /// The server's warning level once the overview has answered (D-R95).
  /// Without it, the level is read from the stock figures themselves.
  final ({bool known, String? level})? level;
  final Json c;
  final List<Widget> footer;

  static String? warning(Json inv) {
    final total = jint(inv['total']);
    if (total <= 0) return null;
    final used = jint(inv['committed']) / total;
    if (used >= 1) return 'full';
    if (used >= 0.95) return 'critical';
    if (used >= 0.8) return 'low';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final inv = jmap(c['inventory']);
    if (inv.isEmpty) return const SizedBox.shrink();
    final level = this.level == null
        ? warning(inv)
        : (this.level!.known ? this.level!.level : null);
    final owed =
        jint(inv['reservedProgressing']) +
        jint(inv['issuedOutstanding']) +
        jint(inv['underReview']);
    final ended =
        jint(inv['released']) + jint(inv['expired']) + jint(inv['voided']);
    return CampaignSection(
      key: const Key('pc-o-stock'),
      title: context.tr('pc.o.inv.title'),
      children: [
        if (level != null) ...[
          FFAlert(
            key: Key('pc-o-warn-$level'),
            message: context.tr('pc.o.inv.warn.$level'),
            tone: level == 'low' ? FFAlertTone.info : FFAlertTone.warning,
          ),
          const SizedBox(height: FFTokens.spacingSm),
        ],
        for (final (field, label) in const [
          ('total', 'pc.o.inv.total'),
          ('available', 'pc.o.inv.available'),
          ('reservedProgressing', 'pc.o.inv.reserved'),
          ('issuedOutstanding', 'pc.o.inv.issued'),
          ('underReview', 'pc.o.inv.review'),
          ('redeemed', 'pc.o.inv.redeemed'),
          ('committed', 'pc.o.inv.committed'),
        ])
          CampaignFact(
            context.tr(label),
            '${jint(inv[field])}',
            valueKey: Key('pc-o-inv-$field'),
          ),
        const SizedBox(height: FFTokens.spacingXs),
        Text(
          context.tr('pc.o.inv.explain'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (ended > 0) ...[
          const SizedBox(height: FFTokens.spacingXs),
          Text(
            fill(context.tr('pc.o.inv.ended'), {
              'released': jint(inv['released']),
              'expired': jint(inv['expired']),
              'voided': jint(inv['voided']),
            }),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (owed > 0) ...[
          const SizedBox(height: FFTokens.spacingSm),
          FFAlert(
            key: const Key('pc-o-outstanding'),
            message:
                '${context.tr('pc.o.inv.outstanding')}: ${fill(context.tr('pc.o.inv.outstanding.body'), {'n': owed})}',
          ),
        ],
        ...footer,
      ],
    );
  }
}

/// The approved (or, before the first approval, the proposed) terms as facts.
class CampaignTermsFacts extends StatelessWidget {
  const CampaignTermsFacts(
    this.c,
    this.terms, {
    super.key,
    required this.title,
  });
  final Json c;
  final Json terms;
  final String title;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final cats = jstrings(terms['eligibleCategories']);
    final end = jdate(terms['proposedEndsAt'] ?? c['endsAt']);
    final cost = terms['estimatedCostTzs'];
    return CampaignSection(
      key: const Key('pc-terms-facts'),
      title: title,
      children: [
        CampaignFact(
          context.tr('pc.l.f.reward'),
          biText(terms['rewardName'], lang),
        ),
        CampaignFact(
          context.tr('pc.l.f.audience'),
          cats.map((x) => campaignWord(context, 'pc.l.aud', x)).join(' + '),
        ),
        CampaignFact(
          context.tr('pc.l.f.stamps'),
          '${jint(terms['stampsRequired'])}',
        ),
        CampaignFact(
          context.tr('pc.l.f.welcome'),
          '${jint(terms['welcomeCredits'])}',
        ),
        if (cats.contains('platform_pass'))
          CampaignFact(
            context.tr('pc.l.f.passVisits'),
            '${jint(terms['passVisitsRequired'], 1)}',
          ),
        CampaignFact(
          context.tr('pc.l.f.validity'),
          '${jint(terms['rewardValidityDays'])}',
        ),
        CampaignFact(
          context.tr('pc.f.startsAt'),
          campaignDay(c['startsAt'], lang),
        ),
        CampaignFact(
          context.tr('pc.l.f.end'),
          end == null ? '' : campaignDay(lastDayOf(end), lang),
        ),
        CampaignFact(
          context.tr('pc.l.f.inventory'),
          '${jint(c['inventoryTotal'])}',
        ),
        if (cost is num)
          CampaignFact(context.tr('pc.l.f.cost'), formatTzs(cost)),
        if (biText(terms['terms'], lang).isNotEmpty) ...[
          const SizedBox(height: FFTokens.spacingXs),
          Text(
            context.tr('pc.l.f.rules'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Text(biText(terms['terms'], lang)),
        ],
        if (cost is num) ...[
          const SizedBox(height: FFTokens.spacingXs),
          Text(
            context.tr('pc.l.costNote'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
