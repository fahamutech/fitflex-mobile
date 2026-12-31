import 'package:flutter/material.dart';

import '../components/components.dart';
import '../design_tokens.dart';

/// A field's label with its two-unit switch beside it (cm or ft, in; kg or
/// lbs). At large text sizes the switch goes under the label.
class UnitSwitchRow extends StatelessWidget {
  const UnitSwitchRow({
    super.key,
    required this.label,
    required this.switchLabel,
    required this.switchKey,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;

  /// What a screen reader says for the switch ("Height unit").
  final String switchLabel;
  final Key switchKey;
  final String value;
  final List<(String id, String label)> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, style: Theme.of(context).textTheme.labelLarge);
    final unitSwitch = Semantics(
      container: true,
      label: switchLabel,
      child: FFSegmented(
        key: switchKey,
        value: value,
        options: options,
        onChanged: onChanged,
      ),
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          text,
          const SizedBox(height: FFTokens.spacingXs),
          unitSwitch,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: text),
        const SizedBox(width: FFTokens.spacingSm),
        SizedBox(width: 152, child: unitSwitch),
      ],
    );
  }
}
