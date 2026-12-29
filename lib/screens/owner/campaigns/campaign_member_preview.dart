import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_campaigns.dart';
import 'campaign_widgets.dart';

const _scenarios = {
  'E1_pass_visits_in_window',
  'E2_pass_ended_visits_in_window',
  'E3_direct_member',
  'E4_direct_and_pass',
  'E5_old_visits_only',
  'E5b_old_visits_plus_one_new',
  'E6_rejoin',
};
const _reasons = {
  'visits_required',
  'programme_unavailable',
  'gym_unavailable',
  'campaign_unavailable',
  'campaign_expired',
  'enrolment_closed',
  'campaign_paused',
  'administrative_restriction',
  'membership_required',
  'membership_expired',
  'category_excluded',
  'already_enrolled',
  'already_rewarded',
  'campaign_full',
};

/// M7-5B (D-R89, D-R102): what members will read, in English and Swahili, and
/// how the join rules treat example members. Computed by the server with the
/// rules members get. Also the "ready to send?" check (a dry run). Never shows
/// the partner's cost or stock figures.
class CampaignMemberPreview extends StatefulWidget {
  const CampaignMemberPreview({
    super.key,
    required this.gymId,
    required this.campaignId,
    this.version,
  });
  final String gymId;
  final String campaignId;
  final int? version;

  @override
  State<CampaignMemberPreview> createState() => _State();
}

class _State extends State<CampaignMemberPreview> {
  Json? _preview;
  Json? _check;
  Object? _error;
  String? _lang;
  int _ask = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ask == 0) _load();
  }

  @override
  void didUpdateWidget(CampaignMemberPreview old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version || old.campaignId != widget.campaignId) {
      _load();
    }
  }

  Future<void> _load() async {
    final ask = ++_ask;
    final api = AppScope.of(context).api;
    setState(() => _error = null);
    try {
      final got = await Future.wait([
        api.campaignMemberPreview(widget.gymId, widget.campaignId),
        api.campaignValidate(widget.gymId, widget.campaignId),
      ]);
      if (!mounted || ask != _ask) return;
      setState(() {
        _preview = got[0];
        _check = got[1];
      });
    } catch (e) {
      if (!mounted || ask != _ask) return;
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FFAlert(
            message: campaignErrorMessage(FFLocaleScope.of(context), _error!),
            tone: FFAlertTone.error,
          ),
          const SizedBox(height: FFTokens.spacingSm),
          FFButton(
            label: context.tr('pc.retry'),
            variant: FFButtonVariant.secondary,
            onPressed: _load,
          ),
        ],
      );
    }
    final p = _preview;
    final check = _check;
    if (p == null || check == null) {
      return Padding(
        padding: const EdgeInsets.all(FFTokens.spacingMd),
        child: Row(
          children: [
            const FFSpinner(size: 20),
            const SizedBox(width: FFTokens.spacingSm),
            Expanded(child: Text(context.tr('pc.p.loading'))),
          ],
        ),
      );
    }
    final lang = _lang ?? context.lang;
    final m = jmap(p['member']);
    String text(Object? v) => biText(v, lang);
    final valid = check['valid'] == true;
    final problems = jlist(check['fields']);
    final cats = jstrings(m['eligibleCategories']);
    final welcome = jint(m['welcomeCredits']);
    final stamps = jint(m['stampsRequired']);
    final swMissing = [
      'name',
      'description',
      'rewardName',
      'rewardDescription',
      'terms',
    ].any((f) => '${jmap(m[f])['sw'] ?? ''}'.trim().isEmpty);
    final errors = campaignFieldErrors(problems);

    return Column(
      key: const Key('pc-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FFAlert(
          key: Key(valid ? 'pc-check-ok' : 'pc-check-bad'),
          tone: valid ? FFAlertTone.success : FFAlertTone.warning,
          message: [
            context.tr('pc.check.title'),
            context.tr(valid ? 'pc.check.ok' : 'pc.check.bad'),
            if (!valid)
              for (final f in problems)
                '• ${context.tr(campaignFieldLabelKey('${f['path']}'))}: ${context.tr(errors['${f['path']}'.split('.').first] ?? 'pc.fe.other')}',
          ].join('\n'),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FFButton(
            key: const Key('pc-check-run'),
            label: context.tr('pc.check.run'),
            variant: FFButtonVariant.ghost,
            size: FFButtonSize.sm,
            onPressed: _load,
          ),
        ),
        const SizedBox(height: FFTokens.spacingSm),
        Text(context.tr('pc.p.lang'), style: theme.textTheme.labelLarge),
        const SizedBox(height: FFTokens.spacingXs),
        FFSegmented(
          key: const Key('pc-pv-lang'),
          value: lang,
          options: [
            ('en', context.tr('pc.f.en')),
            ('sw', context.tr('pc.f.sw')),
          ],
          onChanged: (v) => setState(() => _lang = v),
        ),
        if (lang == 'sw' && swMissing) ...[
          const SizedBox(height: FFTokens.spacingSm),
          FFAlert(
            message: context.tr('pc.p.missingSw'),
            tone: FFAlertTone.warning,
          ),
        ],
        const SizedBox(height: FFTokens.spacingMd),
        Semantics(
          container: true,
          label: context.tr('pc.p.title'),
          child: FFCard(
            key: const Key('pc-member-card'),
            padding: const EdgeInsets.all(FFTokens.spacingLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('pc.p.title'),
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(height: FFTokens.spacingXs),
                Text(
                  text(m['name']),
                  key: const Key('pc-pv-name'),
                  style: theme.textTheme.titleLarge,
                ),
                Text(text(m['description'])),
                const SizedBox(height: FFTokens.spacingSm),
                ExcludeSemantics(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < (stamps > 20 ? 20 : stamps); i++)
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < welcome
                                ? theme.colorScheme.primaryContainer
                                : null,
                            border: Border.all(
                              width: 2,
                              color: i < welcome
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outline,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: FFTokens.spacingSm),
                Text(
                  '${fill(context.tr('pc.p.stamps'), {'n': stamps})}: ${text(m['rewardName'])}',
                  style: theme.textTheme.titleSmall,
                ),
                Text(text(m['rewardDescription'])),
                const SizedBox(height: FFTokens.spacingXs),
                Text(
                  '${fill(context.tr('pc.p.validity'), {'n': jint(m['rewardValidityDays'])})} ${context.tr('pc.p.oneADay')}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(text(m['terms']), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
        const SizedBox(height: FFTokens.spacingMd),
        FFSectionTitle(context.tr('pc.p.who')),
        const SizedBox(height: FFTokens.spacingXs),
        if (cats.contains('direct')) Text(context.tr('pc.who.direct.rule')),
        if (cats.contains('platform_pass'))
          Text(
            fill(context.tr('pc.who.pass.rule'), {
              'visits': jint(m['passVisitsRequired']),
              'days': jint(m['passWindowDays']),
            }),
          ),
        if (welcome > 0)
          Text(fill(context.tr('pc.p.welcomeUpTo'), {'n': welcome})),
        const SizedBox(height: FFTokens.spacingMd),
        FFSectionTitle(context.tr('pc.p.examples')),
        Text(
          context.tr('pc.p.examples.hint'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: FFTokens.spacingSm),
        for (final s in jlist(p['scenarios']))
          Padding(
            padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
            child: FFCard(
              key: Key('pc-scenario-${s['id']}'),
              padding: const EdgeInsets.all(FFTokens.spacingMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'pc.p.scn.${_scenarios.contains('${s['id']}') ? s['id'] : 'other'}',
                    ),
                  ),
                  const SizedBox(height: FFTokens.spacingXs),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      FFBadge(
                        label: context.tr(
                          s['eligible'] == true ? 'pc.p.can' : 'pc.p.cannot',
                        ),
                        tone: s['eligible'] == true
                            ? FFBadgeTone.success
                            : FFBadgeTone.gray,
                        wrap: true,
                      ),
                      if (s['eligible'] == true &&
                          jint(s['welcomeCreditsUpTo']) > 0)
                        FFBadge(
                          label: fill(context.tr('pc.p.welcomeUpTo'), {
                            'n': jint(s['welcomeCreditsUpTo']),
                          }),
                          tone: FFBadgeTone.brand,
                          wrap: true,
                        ),
                    ],
                  ),
                  if (s['eligible'] != true &&
                      _reasons.contains('${s['reason']}'))
                    Text(
                      fill(context.tr('pc.p.reason'), {
                        'reason': campaignWord(context, 'pc.r', s['reason']),
                      }),
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
