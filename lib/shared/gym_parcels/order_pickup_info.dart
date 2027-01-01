import 'package:flutter/material.dart';

import '../components/components.dart';
import '../design_tokens.dart';
import '../shop_checkout.dart';
import '../tone_theme.dart';
import 'gym_parcels.dart';

/// On the buyer's own order: which gym has it, and the code for the front
/// desk while it waits there. Nothing for an order no gym holds.
class OrderPickupInfo extends StatelessWidget {
  const OrderPickupInfo({super.key, required this.order});

  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) {
    final pickup = OrderPickup.of(order);
    if (pickup == null || order['status'] == 'cancelled') {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final id = order['id'];
    final others = {
      for (final p in pickup.parcels)
        if (p.collectorName case final name?) name,
    };
    final code = pickup.code;
    final tone = FFToneTheme.of(context).success;
    return Column(
      key: Key('order-pickup-$id'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pickup.gymName case final gym?)
          Text(
            parcelText(context, 'buyer.at', {
              'gym': [gym, ?pickup.gymLocation].join(', '),
            }),
            style: theme.textTheme.bodyMedium,
          ),
        if (code != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingSm),
            child: FFSurface(
              color: tone.bg,
              radius: FFTokens.radiusLg,
              child: Padding(
                padding: const EdgeInsets.all(FFTokens.spacingMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      parcelText(context, 'buyer.code'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tone.fg,
                      ),
                    ),
                    Text(
                      '${code.substring(0, 3)} ${code.substring(3)}',
                      key: Key('order-code-$id'),
                      semanticsLabel: code.split('').join(' '),
                      style: theme.textTheme.headlineLarge?.copyWith(
                        color: tone.fg,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 4,
                      ),
                    ),
                    Text(
                      parcelText(context, 'buyer.codeHint', {
                        'ref': shopOrderRef(order),
                      }),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tone.fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        // Two sellers: a parcel each, which may come on different days.
        if (pickup.parcels.length > 1)
          for (final p in pickup.parcels)
            Text(
              '${p.items}: ${parcelText(context, 'buyer.${switch (p.status) {
                'at_gym' => 'here',
                'collected' => 'collected',
                _ => 'coming',
              }}')}',
              style: theme.textTheme.bodySmall,
            ),
        if (others.isNotEmpty)
          Text(
            parcelText(context, 'takenBy', {'name': others.join(', ')}),
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
