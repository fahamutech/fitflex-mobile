import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_widgets.dart';

/// M7-5A / M7-5D: what is happening to the campaign now, in plain words. A
/// gym's own pause shows its category and words; FitFlex's hold reason is
/// internal and is never sent to the gym.
class CampaignStatusSection extends StatelessWidget {
  const CampaignStatusSection(this.c, {super.key});
  final Json c;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final status = '${c['status']}';
    final end = jdate(c['endsAt']);
    final vars = <String, Object?>{
      'start': campaignDay(c['startsAt'], lang),
      'end': end == null ? '' : campaignDay(lastDayOf(end), lang),
    };
    String? key;
    if (c['terminated'] == true) {
      key = 'pc.l.st.terminated';
      vars['date'] = campaignDay(c['terminatedAt'], lang);
    } else if (status == 'scheduled') {
      key = 'pc.l.st.scheduled';
    } else if (status == 'active') {
      key = c['enrolmentClosed'] == true
          ? 'pc.l.st.activeClosed'
          : 'pc.l.st.active';
      vars['date'] = campaignDay(c['enrolmentClosedAt'], lang);
    } else if (status == 'paused') {
      key = '${c['holdBy']}' == 'admin'
          ? 'pc.l.st.pausedFitflex'
          : 'pc.l.st.pausedGym';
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
    final warn = status == 'paused' || c['terminated'] == true;
    final lines = [
      fill(context.tr(key), vars),
      if (status == 'paused' &&
          '${c['holdBy']}' != 'admin' &&
          c['holdReasonCategory'] != null)
        fill(context.tr('pc.l.reason'), {
          'reason':
              '${context.tr('pc.l.pc.${c['holdReasonCategory']}')}${c['holdReason'] == null ? '' : ' — ${c['holdReason']}'}',
        }),
      if (c['enrolmentClosed'] == true && c['enrolmentCloseCategory'] != null)
        fill(context.tr('pc.l.closeCat'), {
          'category': context.tr('pc.l.cc.${c['enrolmentCloseCategory']}'),
        }),
    ];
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
            message: lines.join('\n'),
            tone: warn ? FFAlertTone.warning : FFAlertTone.info,
          ),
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
          cats.map((x) => context.tr('pc.l.aud.$x')).join(' + '),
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
