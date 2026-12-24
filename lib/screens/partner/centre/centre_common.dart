// Shared bits of the partner "Plans & billing" centre (partner monetisation P6).
import 'package:flutter/material.dart';

import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/partner_centre/partner_pay_state.dart';

/// `pcc.*` text with `{name}` filled in.
String pcc(
  BuildContext context,
  String key, [
  Map<String, Object?> vars = const {},
]) {
  var s = context.tr('pcc.$key');
  vars.forEach((k, v) => s = s.replaceAll('{$k}', '${v ?? ''}'));
  return s;
}

/// Whether a `pcc.*` key exists (so unknown server codes fall back cleanly).
bool pccHas(BuildContext context, String key) =>
    context.tr('pcc.$key') != 'pcc.$key';

String tzs(num? v) => formatCurrency(v ?? 0);

String day(BuildContext context, Object? v) =>
    formatDate(v, locale: FFLocaleScope.of(context).locale.languageCode);

/// A plan or add-on name in the reader's language (Swahili only when it exists).
String named(BuildContext context, Map? o) {
  if (o == null) return '';
  final sw = FFLocaleScope.of(context).locale.languageCode == 'sw';
  final s = sw ? o['nameSw'] : null;
  return '${(s is String && s.isNotEmpty) ? s : (o['name'] ?? '')}';
}

/// A refusal from the server in the partner's words. A 429 says how long to wait.
String refusal(BuildContext context, Object e) {
  if (e is ApiException) {
    final b = e.body is Map ? e.body as Map : const {};
    if (e.status == 429) {
      final known = e.code != null && pccHas(context, 'err.${e.code}');
      return pcc(context, known ? 'err.${e.code}' : 'err.rate_limited', {
        'seconds': b['retryAfterSeconds'] ?? 60,
      });
    }
    if (e.status == 403) return pcc(context, 'err.forbidden');
    final code = e.code;
    if (code != null && pccHas(context, 'err.$code')) {
      return pcc(context, 'err.$code', {
        'reference': b['reference'] ?? '',
        'max': b['max'] ?? '',
      });
    }
    if (code != null) return pcc(context, 'err.code', {'code': code});
  }
  return pcc(context, 'err.generic');
}

Map<String, dynamic> asMap(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> asList(Object? v) =>
    v is List ? v.map(asMap).toList() : const [];

FFBadgeTone payTone(PartnerPayState s) => switch (s) {
  PartnerPayState.confirmed ||
  PartnerPayState.fulfilled ||
  PartnerPayState.credited => FFBadgeTone.success,
  PartnerPayState.failed || PartnerPayState.reversed => FFBadgeTone.danger,
  PartnerPayState.outcomeUnknown ||
  PartnerPayState.underReview ||
  PartnerPayState.paidNotApplied ||
  PartnerPayState.partiallySettled => FFBadgeTone.warning,
  _ => FFBadgeTone.info,
};

/// The partner-facing payment state as a labelled badge.
class PayStateBadge extends StatelessWidget {
  const PayStateBadge(this.state, {super.key});
  final PartnerPayState state;

  @override
  Widget build(BuildContext context) => FFBadge(
    key: Key('pay-state-${state.key}'),
    label: pcc(context, 'pay.${state.key}'),
    tone: payTone(state),
    dot: true,
  );
}

/// Loads [load] and builds [builder]; error and retry in between.
class CentreLoad extends StatefulWidget {
  const CentreLoad({super.key, required this.load, required this.builder});
  final Future<Map<String, dynamic>> Function() load;
  final Widget Function(
    BuildContext context,
    Map<String, dynamic> data,
    VoidCallback reload,
  )
  builder;

  @override
  State<CentreLoad> createState() => _CentreLoadState();
}

class _CentreLoadState extends State<CentreLoad> {
  late Future<Map<String, dynamic>> _f = widget.load();
  void _reload() => setState(() => _f = widget.load());

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _f,
    builder: (context, snap) {
      if (snap.hasError) {
        return FFErrorState(
          message: pcc(context, 'err.load'),
          onRetry: _reload,
          retryLabel: pcc(context, 'retry'),
        );
      }
      if (!snap.hasData) return const FFSkeletonList();
      return widget.builder(context, snap.data!, _reload);
    },
  );
}

/// Vertical padding list used by every tab.
class CentreList extends StatelessWidget {
  const CentreList({super.key, required this.children, this.onRefresh});
  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        for (final c in children)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
      ],
    );
    return onRefresh == null
        ? list
        : RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

class SmallText extends StatelessWidget {
  const SmallText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}
