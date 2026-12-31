import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../components/components.dart';
import '../design_tokens.dart';
import '../i18n.dart';
import '../weight.dart';
import 'unit_switch_row.dart';

/// Body weight in kilograms or, with the switch, in pounds. Used when a
/// member signs up and in Edit profile, beside [FFHeightField].
///
/// The value is always kilograms: [onChanged] gets the weight, or null while
/// the field is empty or not a possible weight. Switching the unit alone never
/// changes the value. Put it inside a [Form]: it validates with the rest.
class FFWeightField extends StatefulWidget {
  const FFWeightField({
    super.key,
    required this.label,
    required this.onChanged,
    this.initialKg,
    this.enabled = true,
  });

  final String label;
  final num? initialKg;
  final ValueChanged<num?> onChanged;
  final bool enabled;

  @override
  State<FFWeightField> createState() => _FFWeightFieldState();
}

class _FFWeightFieldState extends State<FFWeightField> {
  final _text = TextEditingController();

  WeightUnit _unit = WeightUnit.kg;
  bool _unitChosen = false;

  /// What was typed, or what was stored. Null when empty or not possible.
  num? _value;

  /// False until something is typed: a stored weight that is out of range
  /// must not stop the member from saving their other details.
  bool _typed = false;

  @override
  void initState() {
    super.initState();
    _value = widget.initialKg;
    _fill();
    WeightUnitPreference.load().then((unit) {
      if (!mounted || _unitChosen || _typed || unit == _unit) return;
      setState(() {
        _unit = unit;
        _fill();
      });
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Writes [_value] into the box in the unit on screen.
  void _fill() {
    final value = _value;
    _text.text = value == null
        ? ''
        : _unit == WeightUnit.kg
        ? formatKgNumber(value)
        : '${poundsFromKg(value)}';
  }

  void _setUnit(WeightUnit unit) {
    if (!widget.enabled || unit == _unit) return;
    setState(() {
      _unitChosen = true;
      _unit = unit;
      _fill();
    });
    WeightUnitPreference.save(unit);
  }

  num? _read() {
    final typed = num.tryParse(_text.text.trim().replaceAll(',', '.'));
    if (typed == null) return null;
    final kg = _unit == WeightUnit.kg ? typed : kgFromPounds(typed);
    return isPossibleWeightKg(kg) ? kg : null;
  }

  void _onTyped() {
    setState(() {
      _typed = true;
      _value = _read();
    });
    widget.onChanged(_value);
  }

  String? _problem(String? text) {
    if (!_typed || (text ?? '').trim().isEmpty || _read() != null) return null;
    final kg = _unit == WeightUnit.kg;
    return context
        .tr('weight.problem')
        .replaceAll('{min}', '${kg ? minWeightKg : _minPounds}')
        .replaceAll('{max}', '${kg ? maxWeightKg : _maxPounds}')
        .replaceAll('{unit}', _unit.name);
  }

  // Whole pounds inside the kilogram limits.
  static final _minPounds = poundsFromKg(minWeightKg) + 1;
  static final _maxPounds = poundsFromKg(maxWeightKg);

  /// The same weight in the other unit, so a typing slip shows at once.
  String? get _otherUnit {
    final value = _value;
    if (value == null || !isPossibleWeightKg(value)) return null;
    return _unit == WeightUnit.kg
        ? '= ${poundsFromKg(value)} lbs'
        : '= ${formatKgNumber(value)} kg';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UnitSwitchRow(
          label: widget.label,
          switchLabel: context.tr('weight.unit'),
          switchKey: const Key('weight-unit'),
          value: _unit.name,
          options: [(WeightUnit.kg.name, 'kg'), (WeightUnit.lbs.name, 'lbs')],
          onChanged: (id) => _setUnit(WeightUnit.values.byName(id)),
        ),
        const SizedBox(height: FFTokens.spacingSm),
        FFTextField(
          key: const Key('weight-value'),
          controller: _text,
          enabled: widget.enabled,
          label: context.tr(
            _unit == WeightUnit.kg ? 'weight.kilograms' : 'weight.pounds',
          ),
          suffixText: _unit.name,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            LengthLimitingTextInputFormatter(5),
          ],
          helperText: _otherUnit,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: _problem,
          onChanged: (_) => _onTyped(),
        ),
      ],
    );
  }
}
