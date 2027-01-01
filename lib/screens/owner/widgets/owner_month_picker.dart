import 'package:flutter/material.dart';

import '../../../shared/cash_book/cash_book_models.dart';
import '../../../shared/i18n.dart';
import '../cash_book/cash_book_text.dart';

/// One month at a time, with an arrow on each side.
class OwnerMonthPicker extends StatelessWidget {
  const OwnerMonthPicker({
    super.key,
    required this.month,
    required this.hasBefore,
    required this.hasAfter,
    required this.onMonth,
  });

  /// "2026-12".
  final String month;
  final bool hasBefore;
  final bool hasAfter;
  final ValueChanged<String> onMonth;

  @override
  Widget build(BuildContext context) {
    Widget step(Key key, IconData icon, String label, int by, bool can) =>
        IconButton(
          key: key,
          tooltip: context.tr('cashBook.$label'),
          icon: Icon(icon),
          onPressed: can ? () => onMonth(cashMonthPlus(month, by)) : null,
        );
    return Row(
      children: [
        step(
          const Key('cash-month-before'),
          Icons.chevron_left,
          'monthBefore',
          -1,
          hasBefore,
        ),
        Expanded(
          child: Text(
            cashMonthName(month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        step(
          const Key('cash-month-after'),
          Icons.chevron_right,
          'monthAfter',
          1,
          hasAfter,
        ),
      ],
    );
  }
}
