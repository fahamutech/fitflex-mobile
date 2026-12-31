import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../components/components.dart';
import '../design_tokens.dart';
import '../height.dart';
import '../i18n.dart';

/// Height in centimetres or, with the switch, in feet and inches (5'11").
/// Used when a member signs up and in Edit profile.
///
/// The value is always centimetres: [onChanged] gets the height, or null while
/// the field is empty or not a possible height. Switching the unit alone never
/// changes the value. Put it inside a [Form]: it validates with the rest.
class FFHeightField extends StatefulWidget {
  const FFHeightField({
    super.key,
    required this.label,
    required this.onChanged,
    this.initialCm,
    this.enabled = true,
  });

  final String label;
  final num? initialCm;
  final ValueChanged<num?> onChanged;
  final bool enabled;

  @override
  State<FFHeightField> createState() => _FFHeightFieldState();
}

class _FFHeightFieldState extends State<FFHeightField> {
  final _cm = TextEditingController();
  final _feet = TextEditingController();
  final _inches = TextEditingController();
  final _inchesFocus = FocusNode();

  HeightUnit _unit = HeightUnit.cm;
  bool _unitChosen = false;

  /// What was typed, or what was stored. Null when empty or not possible.
  num? _value;

  /// False until something is typed: a stored height that is out of range
  /// must not stop the member from saving their other details.
  bool _typed = false;

  @override
  void initState() {
    super.initState();
    _value = widget.initialCm;
    _fill();
    HeightUnitPreference.load().then((unit) {
      if (!mounted || _unitChosen || _typed || unit == _unit) return;
      setState(() {
        _unit = unit;
        _fill();
      });
    });
  }

  @override
  void dispose() {
    _cm.dispose();
    _feet.dispose();
    _inches.dispose();
    _inchesFocus.dispose();
    super.dispose();
  }

  /// Writes [_value] into the boxes of the unit on screen.
  void _fill() {
    final value = _value;
    if (_unit == HeightUnit.cm) {
      _cm.text = value == null ? '' : formatCmNumber(value);
      return;
    }
    final parts = value == null ? null : feetInchesFromCm(value);
    _feet.text = parts == null ? '' : '${parts.$1}';
    _inches.text = parts == null ? '' : '${parts.$2}';
  }

  void _setUnit(HeightUnit unit) {
    if (!widget.enabled || unit == _unit) return;
    setState(() {
      _unitChosen = true;
      _unit = unit;
      _fill();
    });
    HeightUnitPreference.save(unit);
  }

  num? _read() {
    final num? cm;
    if (_unit == HeightUnit.cm) {
      cm = num.tryParse(_cm.text.trim().replaceAll(',', '.'));
    } else {
      final feet = int.tryParse(_feet.text.trim());
      final inches = _inches.text.trim().isEmpty
          ? 0
          : int.tryParse(_inches.text.trim());
      cm = feet == null || inches == null || inches > 11
          ? null
          : cmFromFeetInches(feet, inches);
    }
    return cm != null && isPossibleHeightCm(cm) ? cm : null;
  }

  void _onTyped() {
    setState(() {
      _typed = true;
      _value = _read();
    });
    widget.onChanged(_value);
  }

  String? _cmProblem(String? text) {
    if (!_typed || (text ?? '').trim().isEmpty || _read() != null) return null;
    return context
        .tr('height.cmProblem')
        .replaceAll('{min}', '$minHeightCm')
        .replaceAll('{max}', '$maxHeightCm');
  }

  String? _feetProblem(String? text) {
    if (!_typed) return null;
    if ((text ?? '').trim().isEmpty) {
      return _inches.text.trim().isEmpty
          ? null
          : context.tr('height.feetMissing');
    }
    // Inches over 11 are said under the inches box.
    return _read() != null || _inchesProblem(_inches.text) != null
        ? null
        : context
              .tr('height.feetProblem')
              .replaceAll('{min}', formatFeetInches(minHeightCm))
              .replaceAll('{max}', formatFeetInches(maxHeightCm));
  }

  String? _inchesProblem(String? text) {
    final inches = int.tryParse((text ?? '').trim());
    return _typed && inches != null && inches > 11
        ? context.tr('height.inchesProblem')
        : null;
  }

  /// The same height in the other unit, so a typing slip shows at once.
  String? get _otherUnit {
    final value = _value;
    if (value == null || !isPossibleHeightCm(value)) return null;
    return _unit == HeightUnit.cm
        ? '= ${formatFeetInches(value)}'
        : '${formatFeetInches(value)} = ${formatCmNumber(value)} cm';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = Text(widget.label, style: theme.textTheme.labelLarge);
    final unitSwitch = Semantics(
      container: true,
      label: context.tr('height.unit'),
      child: FFSegmented(
        key: const Key('height-unit'),
        value: _unit.name,
        options: [
          (HeightUnit.cm.name, context.tr('height.unitCm')),
          (HeightUnit.ftIn.name, context.tr('height.unitFtIn')),
        ],
        onChanged: (id) => _setUnit(HeightUnit.values.byName(id)),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // At large text sizes the switch goes under the label.
        if (MediaQuery.textScalerOf(context).scale(1) > 1.3) ...[
          label,
          const SizedBox(height: FFTokens.spacingXs),
          unitSwitch,
        ] else
          Row(
            children: [
              Expanded(child: label),
              const SizedBox(width: FFTokens.spacingSm),
              SizedBox(width: 152, child: unitSwitch),
            ],
          ),
        const SizedBox(height: FFTokens.spacingSm),
        if (_unit == HeightUnit.cm)
          FFTextField(
            key: const Key('height-cm'),
            controller: _cm,
            enabled: widget.enabled,
            label: context.tr('height.centimeters'),
            suffixText: 'cm',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              LengthLimitingTextInputFormatter(5),
            ],
            helperText: _otherUnit,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: _cmProblem,
            onChanged: (_) => _onTyped(),
          )
        else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FFTextField(
                  key: const Key('height-feet'),
                  controller: _feet,
                  enabled: widget.enabled,
                  label: context.tr('height.feet'),
                  suffixText: 'ft',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(1),
                  ],
                  autovalidateMode: AutovalidateMode.always,
                  validator: _feetProblem,
                  onChanged: (text) {
                    _onTyped();
                    // Feet are one digit: go straight on to the inches.
                    if (text.isNotEmpty) _inchesFocus.requestFocus();
                  },
                ),
              ),
              const SizedBox(width: FFTokens.spacingSm),
              Expanded(
                child: FFTextField(
                  key: const Key('height-inches'),
                  controller: _inches,
                  focusNode: _inchesFocus,
                  enabled: widget.enabled,
                  label: context.tr('height.inches'),
                  suffixText: 'in',
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  autovalidateMode: AutovalidateMode.always,
                  validator: _inchesProblem,
                  onChanged: (_) => _onTyped(),
                ),
              ),
            ],
          ),
          if (_otherUnit != null)
            Padding(
              padding: const EdgeInsets.only(left: 16, top: 4),
              child: Text(
                _otherUnit!,
                key: const Key('height-other-unit'),
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }
}
