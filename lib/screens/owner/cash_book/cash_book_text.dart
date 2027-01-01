import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../shared/cash_book/cash_book_models.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/ff_datetime.dart';
import '../../../shared/i18n.dart';

/// A text with its `{name}` parts filled in.
String cashText(
  BuildContext context,
  String key, [
  Map<String, Object> parts = const {},
]) {
  var text = context.tr('cashBook.$key');
  parts.forEach((k, v) => text = text.replaceAll('{$k}', '$v'));
  return text;
}

/// "December 2026" for "2026-12".
String cashMonthName(String month) {
  final d = cashDay('$month-01');
  return monthAndYear(d.year, d.month);
}

/// "28 Dec" for "2026-12-28".
String cashDayShort(String day) => DateFormat('d MMM').format(cashDay(day));

/// "Day pass", or the gym's own name for it.
String cashPassName(BuildContext context, String kind, String? name) =>
    name ?? context.tr('cashBook.pass.$kind');

String cashCategoryName(BuildContext context, bool isIn, String category) =>
    context.tr('cashBook.${isIn ? 'in' : 'out'}.$category');

/// What an entry was for: "Day pass", "Electricity".
String cashEntryTitle(BuildContext context, CashEntry e) => switch (e.pass) {
  final p? => cashPassName(context, p.kind, p.name),
  null => cashCategoryName(context, e.isIn, e.category),
};

/// Who bought a pass: "Asha Mfano", and whether they have accepted yet.
String? cashSoldTo(BuildContext context, CashEntry e) => switch (e.soldTo) {
  null => null,
  final to => [
    to.name ?? context.tr('cashBook.member.unknown'),
    if (to.state != 'member')
      '(${context.tr('cashBook.member.${to.state == 'invited' ? 'invited' : 'lapsed'}')})',
  ].join(' '),
};

IconData cashCategoryIcon(bool isIn, String category) => switch (category) {
  'pass' => Icons.confirmation_number_outlined,
  'drinks' => Icons.local_cafe_outlined,
  'products' => Icons.shopping_bag_outlined,
  'studio_rent' => Icons.meeting_room_outlined,
  'parking' => Icons.local_parking_outlined,
  'electricity' => Icons.bolt_outlined,
  'water' => Icons.water_drop_outlined,
  'rent' => Icons.home_outlined,
  'salaries' => Icons.people_outline,
  'cleaning' => Icons.cleaning_services_outlined,
  'maintenance' => Icons.build_outlined,
  'equipment' => Icons.fitness_center_outlined,
  'internet' => Icons.wifi,
  'security' => Icons.shield_outlined,
  'tax_licences' => Icons.account_balance_outlined,
  'marketing' => Icons.campaign_outlined,
  _ => isIn ? Icons.add_circle_outline : Icons.receipt_long_outlined,
};

/// The round icon in front of a line of money.
class CashIcon extends StatelessWidget {
  const CashIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      margin: const EdgeInsetsDirectional.only(end: FFTokens.spacingSm + 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 18, color: cs.onSurface),
    );
  }
}
