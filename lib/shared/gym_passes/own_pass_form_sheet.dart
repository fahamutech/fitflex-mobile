import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../api_error_message.dart';
import '../components/components.dart';
import '../design_tokens.dart';
import '../i18n.dart';
import 'gym_pass.dart';
import 'own_passes_controller.dart';

/// The server's own limits (gym-pass-rules.mjs, PASS_LIMITS), so a slip is
/// said in the field instead of coming back as a refusal.
const _maxDuration = {'days': 730, 'weeks': 104, 'months': 24};
const _groupMin = 3;
const _groupMax = 50;
const _maxPriceTzs = 100000000;

/// The lengths most gyms sell, one tap each; anything else is typed.
const List<(int, String)> _commonLengths = [
  (1, 'weeks'),
  (1, 'months'),
  (3, 'months'),
  (6, 'months'),
  (12, 'months'),
];

/// Owner: add a pass, or change [prior]. Resolves when it is saved or closed.
Future<void> showOwnPassForm(
  BuildContext context, {
  required OwnPassesController passes,
  GymPassPlan? prior,
}) => showFFSheet<void>(
  context,
  title: context.tr(prior == null ? 'ownPass.addTitle' : 'ownPass.editTitle'),
  isDismissible: false,
  child: _OwnPassForm(passes: passes, prior: prior),
);

class _OwnPassForm extends StatefulWidget {
  const _OwnPassForm({required this.passes, this.prior});

  final OwnPassesController passes;
  final GymPassPlan? prior;

  @override
  State<_OwnPassForm> createState() => _OwnPassFormState();
}

class _OwnPassFormState extends State<_OwnPassForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _length = TextEditingController(text: '1');
  final _group = TextEditingController(text: '$_groupMin');
  final _description = TextEditingController();
  final _terms = TextEditingController();
  String _unit = 'months';
  bool _otherLength = false;
  GymPassCategory _who = GymPassCategory.individual;
  bool _onSale = true;
  bool _busy = false;
  String? _error;

  /// The name follows the length and the people until the owner writes one.
  bool _ownName = false;

  @override
  void initState() {
    super.initState();
    final p = widget.prior;
    if (p == null) return;
    _ownName = true;
    _name.text = p.name;
    _price.text = '${p.priceTzs.toInt()}';
    _length.text = '${p.durationValue}';
    _unit = p.durationUnit;
    _otherLength = !_commonLengths.contains((p.durationValue, p.durationUnit));
    _who = p.category;
    if (p.category == GymPassCategory.group) {
      _group.text = '${p.beneficiaryLimit}';
    }
    _description.text = p.description ?? '';
    _terms.text = p.terms ?? '';
    _onSale = p.onSale;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _suggestName();
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _length, _group, _description, _terms]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  void _suggestName() {
    final length = _int(_length);
    if (_ownName || length == null || length < 1) return;
    final locale = FFLocaleScope.of(context);
    final base = length == 12 && _unit == 'months'
        ? locale.t('ownPass.year')
        : gymPassDurationText(locale, length, _unit);
    final who = switch (_who) {
      GymPassCategory.individual => '',
      GymPassCategory.couples => ' ${locale.t('ownPass.nameCouple')}',
      GymPassCategory.group => ' ${locale.t('ownPass.nameGroup')}',
    };
    _name.text = '$base$who';
  }

  void _setLength(int value, String unit) => setState(() {
    _otherLength = false;
    _length.text = '$value';
    _unit = unit;
    _suggestName();
  });

  String? _inRange(String? v, int min, int max, String key) {
    final n = int.tryParse(v?.trim() ?? '');
    return n == null || n < min || n > max
        ? context
              .tr(key)
              .replaceFirst('{min}', '$min')
              .replaceFirst('{max}', '$max')
        : null;
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final prior = widget.prior;
    final plan = GymPassPlan(
      id: prior?.id ?? '',
      gymId: prior?.gymId ?? '',
      name: _name.text.trim(),
      description: text(_description),
      category: _who,
      durationValue: _int(_length)!,
      durationUnit: _unit,
      beneficiaryLimit: switch (_who) {
        GymPassCategory.individual => 1,
        GymPassCategory.couples => 2,
        GymPassCategory.group => _int(_group)!,
      },
      priceTzs: _int(_price)!,
      terms: text(_terms),
      termsVersion: prior?.termsVersion ?? 1,
      status: _onSale ? 'active' : 'inactive',
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.passes.save(AppScope.of(context).api, plan, prior: prior);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorMessage(FFLocaleScope.of(context), e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = FFLocaleScope.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    const gap = SizedBox(height: FFTokens.spacingMd);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FFFieldLabel(context.tr('ownPass.length')),
          Wrap(
            spacing: FFTokens.spacingSm,
            children: [
              for (final (value, unit) in _commonLengths)
                FFFilterChip(
                  key: Key('own-pass-length-$value-$unit'),
                  label: value == 12
                      ? context.tr('ownPass.year')
                      : gymPassDurationText(locale, value, unit),
                  selection: FFChipSelection.radio,
                  selected:
                      !_otherLength && _int(_length) == value && _unit == unit,
                  onSelected: () => _setLength(value, unit),
                ),
              FFFilterChip(
                key: const Key('own-pass-length-other'),
                label: context.tr('ownPass.otherLength'),
                selection: FFChipSelection.radio,
                selected: _otherLength,
                onSelected: () => setState(() => _otherLength = true),
              ),
            ],
          ),
          if (_otherLength) ...[
            FFTextField(
              key: const Key('own-pass-length-value'),
              controller: _length,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              label: context.tr('ownPass.howMany'),
              onChanged: (_) => setState(_suggestName),
              validator: (v) =>
                  _inRange(v, 1, _maxDuration[_unit]!, 'ownPass.error.range'),
            ),
            const SizedBox(height: FFTokens.spacingSm),
            FFSegmented(
              value: _unit,
              options: [
                for (final u in _maxDuration.keys)
                  (u, context.tr('ownPass.unit.$u')),
              ],
              onChanged: (u) => setState(() {
                _unit = u;
                _suggestName();
              }),
            ),
          ],
          gap,
          FFFieldLabel(context.tr('ownPass.who')),
          FFSegmented(
            value: _who.name,
            options: [
              for (final c in GymPassCategory.values)
                (c.name, context.tr('ownPass.who.${c.name}')),
            ],
            onChanged: (v) => setState(() {
              _who = GymPassCategory.parse(v)!;
              _suggestName();
            }),
          ),
          if (_who == GymPassCategory.group) ...[
            const SizedBox(height: FFTokens.spacingSm),
            FFTextField(
              key: const Key('own-pass-group'),
              controller: _group,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              label: context.tr('ownPass.groupSize'),
              validator: (v) =>
                  _inRange(v, _groupMin, _groupMax, 'ownPass.error.range'),
            ),
          ],
          gap,
          FFTextField(
            key: const Key('own-pass-price'),
            controller: _price,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            label: context.tr('ownPass.price'),
            helperText: _who == GymPassCategory.individual
                ? null
                : context.tr('ownPass.priceForAll'),
            validator: (v) =>
                _inRange(v, 1, _maxPriceTzs, 'ownPass.error.price'),
          ),
          gap,
          FFTextField(
            key: const Key('own-pass-name'),
            controller: _name,
            label: context.tr('ownPass.name'),
            onChanged: (v) => _ownName = v.trim().isNotEmpty,
            inputFormatters: [LengthLimitingTextInputFormatter(80)],
            validator: (v) => (v?.trim().length ?? 0) < 2
                ? context.tr('onboarding.required')
                : null,
          ),
          gap,
          FFTextField(
            key: const Key('own-pass-description'),
            controller: _description,
            label: context.tr('ownPass.includes'),
            hint: context.tr('ownPass.includesHint'),
            inputFormatters: [LengthLimitingTextInputFormatter(500)],
            minLines: 1,
            maxLines: 3,
          ),
          gap,
          FFTextField(
            key: const Key('own-pass-terms'),
            controller: _terms,
            label: context.tr('ownPass.terms'),
            hint: context.tr('ownPass.termsHint'),
            helperText: context.tr('ownPass.termsHelp'),
            inputFormatters: [LengthLimitingTextInputFormatter(4000)],
            minLines: 2,
            maxLines: 6,
          ),
          SwitchListTile(
            key: const Key('own-pass-on-sale'),
            contentPadding: EdgeInsets.zero,
            tileColor: Colors.transparent,
            title: Text(context.tr('ownPass.onSale')),
            value: _onSale,
            onChanged: (v) => setState(() => _onSale = v),
          ),
          if (widget.prior != null && widget.passes.gymId != null)
            Text(context.tr('ownPass.boughtNote'), style: small),
          if (_error case final error?) ...[
            const SizedBox(height: FFTokens.spacingSm),
            FFAlert(message: error, tone: FFAlertTone.error),
          ],
          gap,
          FFButton(
            key: const Key('own-pass-save'),
            label: context.tr('ownPass.save'),
            fullWidth: true,
            loading: _busy,
            onPressed: _busy ? null : _save,
          ),
          if (widget.prior != null && widget.passes.gymId == null)
            FFButton(
              key: const Key('own-pass-remove'),
              label: context.tr('ownPass.remove'),
              variant: FFButtonVariant.ghost,
              onPressed: () {
                widget.passes.removeDraft(widget.prior!);
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    );
  }
}
