import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../components/components.dart';
import '../design_tokens.dart';
import '../formatters.dart';
import '../i18n.dart';
import 'gym_pass.dart';
import 'own_pass_form_sheet.dart';
import 'own_passes_controller.dart';

/// A gym's rate card, for its owner: the day, week and month prices and the
/// gym's own passes, or the own passes alone. Used wherever a gym is added or
/// edited, so every gym is priced the same way.
///
/// With custom passes off ([OwnPassesController.unavailable]) this is the
/// three price fields and nothing else.
class GymRateCardSection extends StatefulWidget {
  const GymRateCardSection({
    super.key,
    required this.day,
    required this.week,
    required this.month,
    required this.passes,
    required this.ownPassesOnly,
    required this.onOwnPassesOnly,
    required this.dayValidator,
    required this.weekMonthValidator,
  });

  final TextEditingController day;
  final TextEditingController week;
  final TextEditingController month;
  final OwnPassesController passes;

  /// Null when the server does not know the choice: it is then not offered.
  final bool? ownPassesOnly;
  final ValueChanged<bool> onOwnPassesOnly;
  final FormFieldValidator<String> dayValidator;
  final FormFieldValidator<String> weekMonthValidator;

  @override
  State<GymRateCardSection> createState() => _GymRateCardSectionState();
}

class _GymRateCardSectionState extends State<GymRateCardSection> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final api = AppScope.of(context).api;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.passes.load(api);
    });
  }

  Widget _price(
    TextEditingController controller,
    String key,
    FormFieldValidator<String> validator, {
    String? help,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
    child: FFTextField(
      controller: controller,
      keyboardType: TextInputType.number,
      label: context.tr(key),
      helperText: help,
      validator: validator,
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.passes,
    builder: (context, _) {
      final passes = widget.passes;
      final ownOnly = !passes.unavailable && widget.ownPassesOnly == true;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!passes.unavailable) ...[
            FFFieldLabel(context.tr('ownPass.rateCard')),
            if (widget.ownPassesOnly != null) ...[
              for (final own in [false, true])
                Padding(
                  padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
                  child: FFChoiceTile(
                    key: Key(own ? 'rate-card-own' : 'rate-card-standard'),
                    title: context.tr(
                      own ? 'ownPass.mode.own' : 'ownPass.mode.standard',
                    ),
                    subtitle: context.tr(
                      own
                          ? 'ownPass.mode.ownHint'
                          : 'ownPass.mode.standardHint',
                    ),
                    selected: ownOnly == own,
                    onSelected: () => widget.onOwnPassesOnly(own),
                  ),
                ),
              const SizedBox(height: FFTokens.spacingXs),
            ],
          ],
          if (ownOnly)
            _price(
              widget.day,
              'ownPass.dayForPass',
              widget.dayValidator,
              help: context.tr('ownPass.dayForPassHint'),
            )
          else ...[
            _price(widget.day, 'ownerReg.ratePerDay', widget.dayValidator),
            _price(
              widget.week,
              'ownerReg.ratePerWeek',
              widget.weekMonthValidator,
            ),
            _price(
              widget.month,
              'ownerReg.ratePerMonth',
              widget.weekMonthValidator,
            ),
          ],
          if (!passes.unavailable) ..._ownPasses(context, ownOnly),
        ],
      );
    },
  );

  List<Widget> _ownPasses(BuildContext context, bool ownOnly) {
    final passes = widget.passes;
    return [
      const SizedBox(height: FFTokens.spacingXs),
      FFFieldLabel(context.tr('ownPass.listTitle')),
      if (passes.loading)
        const Padding(
          padding: EdgeInsets.all(FFTokens.spacingSm),
          child: LinearProgressIndicator(),
        )
      else if (passes.failed)
        FFAlert(
          message: context.tr('ownPass.loadFailed'),
          tone: FFAlertTone.error,
        )
      else if (passes.plans.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
          child: Text(
            context.tr('ownPass.empty'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        )
      else
        for (final plan in passes.plans)
          _OwnPassTile(
            key: Key('own-pass-${plan.id.isEmpty ? plan.name : plan.id}'),
            plan: plan,
            onTap: () => showOwnPassForm(context, passes: passes, prior: plan),
          ),
      FFButton(
        key: const Key('own-pass-add'),
        label: context.tr('ownPass.add'),
        icon: Icons.add,
        variant: FFButtonVariant.secondary,
        onPressed: passes.loading
            ? null
            : () => showOwnPassForm(context, passes: passes),
      ),
      // A gym that sells only its own passes needs one on sale.
      FormField<void>(
        validator: (_) => ownOnly && passes.known && !passes.anyOnSale
            ? context.tr('ownPass.error.needOne')
            : null,
        builder: (field) => field.hasError
            ? Padding(
                padding: const EdgeInsets.only(top: FFTokens.spacingSm),
                child: FFAlert(
                  key: const Key('own-pass-need-one'),
                  message: field.errorText!,
                  tone: FFAlertTone.error,
                ),
              )
            : const SizedBox.shrink(),
      ),
    ];
  }
}

class _OwnPassTile extends StatelessWidget {
  const _OwnPassTile({super.key, required this.plan, required this.onTap});

  final GymPassPlan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final locale = FFLocaleScope.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(FFTokens.radiusXl),
      child: FFCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(plan.name, style: text.titleSmall),
                  const SizedBox(height: FFTokens.spacing2xs),
                  Text(
                    '${gymPassDurationLabel(locale, plan)} · '
                    '${gymPassCategoryLabel(locale, plan)}',
                    style: text.bodySmall,
                  ),
                  if (!plan.onSale) ...[
                    const SizedBox(height: FFTokens.spacingXs),
                    FFBadge(
                      label: context.tr('ownPass.offSale'),
                      tone: FFBadgeTone.gray,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: FFTokens.spacingSm),
            Text(formatCurrency(plan.priceTzs), style: text.titleSmall),
            const SizedBox(width: FFTokens.spacingXs),
            const Icon(Icons.edit_outlined, size: FFTokens.iconMd),
          ],
        ),
      ),
    );
  }
}
