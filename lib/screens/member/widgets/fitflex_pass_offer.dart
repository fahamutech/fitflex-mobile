import 'package:flutter/material.dart';

import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/models.dart';
import '../../../shared/pass_gyms.dart';
import '../../../shared/pass_visits.dart';
import '../member_shell.dart';
import 'gym_card.dart';
import 'pass_gyms_sheet.dart';
import 'pass_level_visits.dart';
import 'pass_state.dart';

/// What the FitFlex Pass can do for this member at one gym.
enum PassOfferKind {
  /// No pass yet: the cheapest pass that opens this gym.
  subscribe,

  /// Has a pass that does not open this gym: the next one that does.
  upgrade,

  /// Has a pass that already opens this gym.
  covered,

  /// A pass payment is still waiting.
  pending,
}

/// The FitFlex Pass beside a gym's own daily / weekly / monthly prices.
/// Prices, visits and gym access all come from the passes on sale.
class PassOffer {
  const PassOffer(
    this.kind, {
    this.tier,
    this.currentTierId,
    this.otherGyms = 0,
    this.gymVerified = true,
    this.noVisitsLeft = false,
    this.visitsHere,
    this.passVisits,
    this.level,
  });

  final PassOfferKind kind;

  /// The pass to buy or move up to.
  final PassTier? tier;

  /// The pass the member has today.
  final String? currentTierId;

  /// Active gyms [tier] opens besides this one.
  final int otherGyms;

  /// Pass members may be refused at a gym whose owner is not verified yet.
  final bool gymVerified;

  /// The member's pass opens this gym, but its visits are used up.
  final bool noVisitsLeft;

  /// On an every-gym pass: how many times a month [tier] opens THIS gym, or
  /// how many times the member's own pass still does.
  final int? visitsHere;

  /// The member's own every-gym pass, and the level this gym counts as.
  final PassVisits? passVisits;
  final String? level;
}

/// The offer for [gym], or null when there is nothing true to say: the passes
/// are not loaded, none on sale opens this gym, or a company already pays.
PassOffer? passOfferFor(Gym gym, MemberData data) {
  if (gym.isFreeOnline || !isActiveGym(gym) || !data.passesLoaded) return null;
  final opening =
      data.passes
          .where((p) => p.price > 0 && passOpensGym(p.gymAccess, gym))
          .toList()
        ..sort((a, b) => a.price.compareTo(b.price));
  if (opening.isEmpty) return null;

  final verified = gymIsVerified(gym);
  int others(PassTier p) =>
      gymsForPass(p.gymAccess, data.gyms).where((g) => g.id != gym.id).length;

  final held = data.me?.activeFitflexPass;
  if (held != null) {
    final current = data.passes.where((p) => p.id == held.tier).firstOrNull;
    // A pass no longer on sale: what it opens is not known here.
    if (current == null) return null;
    final mine = data.me?.passVisits;
    final level = passLevelOfGym(gym);
    if (mine?.at(level) case final here?) {
      return PassOffer(
        PassOfferKind.covered,
        currentTierId: current.id,
        gymVerified: verified,
        noVisitsLeft: here.left == 0,
        visitsHere: here.left,
        passVisits: mine,
        level: level == passGymTierKey(gym.tier) ? level : null,
      );
    }
    if (passOpensGym(current.gymAccess, gym)) {
      return PassOffer(
        PassOfferKind.covered,
        currentTierId: current.id,
        gymVerified: verified,
        // The visit count on `/me` is the current subscription's.
        noVisitsLeft: data.subscription?.id == held.id && visitsLeft(data) == 0,
      );
    }
    if (data.pendingPass != null) return const PassOffer(PassOfferKind.pending);
    // A pass a company pays for cannot be upgraded by the member.
    if (held.isSponsored) return null;
    final next = opening.where((p) => p.price > current.price).firstOrNull;
    if (next == null) return null;
    return PassOffer(
      PassOfferKind.upgrade,
      tier: next,
      currentTierId: current.id,
      otherGyms: others(next),
      gymVerified: verified,
    );
  }

  if (data.pendingPass != null) return const PassOffer(PassOfferKind.pending);
  if (data.sponsoredGymAccess) return null;
  return PassOffer(
    PassOfferKind.subscribe,
    tier: opening.first,
    otherGyms: others(opening.first),
    gymVerified: verified,
    visitsHere: opening.first.byLevel
        .where((l) => l.level == passLevelOfGym(gym))
        .firstOrNull
        ?.max,
  );
}

/// The card under a gym's own prices. [onPressed] leads to the FitFlex Pass
/// page, or to the member's QR when their pass already opens the gym.
class FitflexPassOfferCard extends StatelessWidget {
  const FitflexPassOfferCard({
    super.key,
    required this.offer,
    required this.onPressed,
  });

  final PassOffer offer;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tier = offer.tier;
    final tierName = tier == null ? '' : passTierName(context, tier.id);
    final currentName = offer.currentTierId == null
        ? ''
        : passTierName(context, offer.currentTierId!);
    String fill(String key) => context
        .tr(key)
        .replaceAll('{tier}', tierName)
        .replaceAll('{current}', currentName)
        .replaceAll('{n}', '${offer.otherGyms}');

    final (title, body, button) = switch (offer.kind) {
      PassOfferKind.subscribe => (
        fill('passOffer.title'),
        fill(switch (offer.otherGyms) {
          0 => 'passOffer.bodyOnly',
          1 => 'passOffer.bodyOne',
          _ => 'passOffer.body',
        }),
        context.tr('passOffer.get'),
      ),
      PassOfferKind.upgrade => (
        fill('passOffer.upgradeTitle'),
        fill('passOffer.upgradeBody'),
        context.tr('member.upgradePlan'),
      ),
      PassOfferKind.covered => (
        fill('passOffer.coveredTitle'),
        offer.passVisits != null && offer.noVisitsLeft
            ? passUsedUpSentence(context, offer.passVisits!, offer.level)
            : offer.visitsHere != null
            ? context
                  .tr('passLevels.here')
                  .replaceAll('{times}', passTimes(context, offer.visitsHere!))
            : offer.noVisitsLeft
            ? context.tr('pass.state.noVisits')
            : offer.gymVerified
            ? context.tr('passOffer.coveredBody')
            : null,
        offer.noVisitsLeft ? null : context.tr('member.showQr'),
      ),
      PassOfferKind.pending => (
        context.tr('pay.product.fitflexPass'),
        context.tr('pass.state.pending'),
        context.tr('pass.state.viewPayment'),
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (offer.kind == PassOfferKind.subscribe ||
            offer.kind == PassOfferKind.upgrade) ...[
          FFDividerLabel(label: context.tr('auth.or')),
          const SizedBox(height: FFTokens.spacingSm),
        ],
        FFCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    offer.kind == PassOfferKind.covered
                        ? Icons.check_circle_outline
                        : Icons.card_membership_outlined,
                    color: theme.colorScheme.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (body != null) ...[
                const SizedBox(height: 6),
                Text(body, style: theme.textTheme.bodyMedium),
              ],
              if (offer.kind == PassOfferKind.subscribe && tier != null) ...[
                const SizedBox(height: 8),
                Text(
                  context
                      .tr('passOffer.from')
                      .replaceFirst('{price}', formatCurrency(tier.price)),
                  key: const Key('pass-offer-price'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  offer.visitsHere != null
                      ? context
                            .tr(
                              offer.visitsHere! >= 30
                                  ? 'passLevels.offerDaily'
                                  : 'passLevels.offer',
                            )
                            .replaceAll('{tier}', tierName)
                            .replaceAll(
                              '{times}',
                              passTimes(context, offer.visitsHere!),
                            )
                      : tier.visitCap == null
                      ? fill('passOffer.unlimited')
                      : fill(
                          'passOffer.visits',
                        ).replaceFirst('{visits}', '${tier.visitCap}'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (!offer.gymVerified) ...[
                const SizedBox(height: 8),
                Text(
                  context.tr('passOffer.unverified'),
                  key: const Key('pass-offer-unverified'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (button != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FFButton(
                    key: const Key('pass-offer-button'),
                    label: button,
                    onPressed: onPressed,
                    variant: FFButtonVariant.secondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
