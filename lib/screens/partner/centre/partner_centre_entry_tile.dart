import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/components/components.dart';
import '../../../shared/partner_centre/partner_centre_flag.dart';
import 'centre_common.dart';

/// The "Plans & billing" entry on the owner, trainer and vendor homes (P6). Nothing with
/// `PARTNER_COMMERCIAL_CENTRE` off. Staff see it too: the server shows them only what the
/// plan includes, never money or actions.
class PartnerCentreEntryTile extends StatelessWidget {
  const PartnerCentreEntryTile({
    super.key,
    required this.route,
    this.staff = false,
  });

  /// `/owner/billing`, `/trainer/billing` or `/vendor/billing`.
  final String route;
  final bool staff;

  @override
  Widget build(BuildContext context) {
    if (!partnerCommercialCentre) return const SizedBox.shrink();
    return FFActionTile(
      key: const Key('partner-centre-entry'),
      icon: Icons.credit_card_outlined,
      title: pcc(context, 'nav'),
      subtitle: pcc(context, staff ? 'entryHintStaff' : 'entryHint'),
      onTap: () => context.push(route),
    );
  }
}
