import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_scope.dart';
import '../../../router.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_redemption.dart';
import '../../../shared/rewards/rewards.dart';
import 'partner_rewards_widgets.dart';

/// M6D.6: rewards given at one gym, newest first. It works while redeeming
/// is switched off (the server serves it read-only). With [pickMistake] it
/// lists only redemptions that can still be corrected, to report a mistake.
class PartnerRewardHistoryPage extends StatefulWidget {
  const PartnerRewardHistoryPage({
    super.key,
    required this.gymId,
    this.pickMistake = false,
    this.now,
  });

  final String gymId;
  final bool pickMistake;
  final DateTime? now;

  @override
  State<PartnerRewardHistoryPage> createState() =>
      _PartnerRewardHistoryPageState();
}

class _PartnerRewardHistoryPageState extends State<PartnerRewardHistoryPage> {
  final List<PartnerRedemption> _rows = [];
  String? _next;
  String? _status;
  bool _loading = true;
  bool _more = false;
  Object? _error;
  bool _started = false;

  /// D-R72: the server searches the whole history for an exact reference and
  /// EAT days; nothing is filtered on the device.
  final _search = TextEditingController();
  String? _reference;
  String? _searchError;
  DateTimeRange? _range;
  int _asked = 0;

  DateTime get _now => widget.now ?? DateTime.now().toUtc();

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool get _filtered => _status != null || _reference != null || _range != null;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _applySearch() {
    final raw = _search.text.trim();
    final ref = raw.isEmpty ? null : normaliseRedemptionReference(raw);
    if (raw.isNotEmpty && ref == null) {
      setState(() => _searchError = context.tr('prewards.history.refHint'));
      return;
    }
    setState(() {
      _searchError = null;
      _reference = ref;
    });
    _load();
  }

  Future<void> _pickRange() async {
    // EAT calendar days (the device date picker shows plain dates).
    final today = _now.add(const Duration(hours: 3));
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 2),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDateRange: _range,
    );
    if (picked == null || !mounted) return;
    setState(() => _range = picked);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load({bool more = false}) async {
    final n = ++_asked;
    setState(() {
      if (more) {
        _more = true;
      } else {
        _loading = true;
        _rows.clear();
        _next = null;
      }
      _error = null;
    });
    try {
      final out = await AppScope.of(context).api.partnerRedemptions(
        widget.gymId,
        before: more ? _next : null,
        status: widget.pickMistake ? 'effective' : _status,
        reference: widget.pickMistake ? null : _reference,
        from: widget.pickMistake || _range == null ? null : _day(_range!.start),
        to: widget.pickMistake || _range == null ? null : _day(_range!.end),
      );
      if (!mounted || n != _asked) return;
      setState(() {
        _rows.addAll(PartnerRedemption.listFrom(out['redemptions']));
        _next = out['nextBefore']?.toString();
        _loading = false;
        _more = false;
      });
    } catch (e) {
      if (!mounted || n != _asked) return;
      setState(() {
        _error = e;
        _loading = false;
        _more = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        context.tr(
          widget.pickMistake ? 'prewards.hub.mistake' : 'prewards.hub.history',
        ),
      ),
    ),
    body: SafeArea(child: _body(context)),
  );

  Widget _body(BuildContext context) {
    final lang = FFLocaleScope.of(context).locale.languageCode;
    final rows = widget.pickMistake
        ? _rows.where((r) => r.canAskCorrection(_now)).toList()
        : _rows;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(FFTokens.spacingLg),
        children: [
          if (widget.pickMistake) ...[
            Text(context.tr('prewards.history.pickMistake')),
            const SizedBox(height: FFTokens.spacingSm),
            FFAlert(message: context.tr('prewards.corr.intro')),
            const SizedBox(height: FFTokens.spacingMd),
          ] else ...[
            Wrap(
              spacing: FFTokens.spacingSm,
              runSpacing: FFTokens.spacingXs,
              children: [
                for (final (value, key) in [
                  (null, 'prewards.history.all'),
                  ('effective', 'prewards.history.effective'),
                  ('corrected', 'prewards.history.corrected'),
                ])
                  ChoiceChip(
                    key: Key('prewards-filter-${value ?? 'all'}'),
                    label: Text(context.tr(key)),
                    selected: _status == value,
                    onSelected: (_) {
                      if (_status == value) return;
                      setState(() => _status = value);
                      _load();
                    },
                  ),
              ],
            ),
            const SizedBox(height: FFTokens.spacingSm),
            FFTextField(
              key: const Key('prewards-history-search'),
              controller: _search,
              label: context.tr('prewards.history.search'),
              hint: 'FFR-…',
              errorText: _searchError,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
              onFieldSubmitted: (_) => _applySearch(),
              suffixIcon: IconButton(
                key: const Key('prewards-history-search-go'),
                tooltip: context.tr('prewards.history.searchGo'),
                icon: const Icon(Icons.search),
                onPressed: _applySearch,
              ),
            ),
            const SizedBox(height: FFTokens.spacingSm),
            Wrap(
              spacing: FFTokens.spacingSm,
              runSpacing: FFTokens.spacingXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ActionChip(
                  key: const Key('prewards-history-dates'),
                  avatar: const Icon(Icons.date_range, size: 18),
                  label: Text(
                    _range == null
                        ? context.tr('prewards.history.anyDate')
                        : context
                              .tr('prewards.history.dates')
                              .replaceAll('{from}', _day(_range!.start))
                              .replaceAll('{to}', _day(_range!.end)),
                  ),
                  onPressed: _pickRange,
                ),
                if (_filtered)
                  TextButton(
                    key: const Key('prewards-history-clear'),
                    onPressed: () {
                      _search.clear();
                      setState(() {
                        _status = null;
                        _reference = null;
                        _range = null;
                        _searchError = null;
                      });
                      _load();
                    },
                    child: Text(context.tr('prewards.history.clear')),
                  ),
              ],
            ),
            const SizedBox(height: FFTokens.spacingMd),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(FFTokens.spacingXl),
              child: Center(child: FFSpinner(size: 32)),
            )
          else if (_error != null && _rows.isEmpty)
            FFEmptyState(
              key: const Key('prewards-history-error'),
              icon: Icons.wifi_off,
              title: context.tr(
                partnerErrorKey(_error!) == 'prewards.error.unavailable'
                    ? 'prewards.error.historyUnavailable'
                    : partnerErrorKey(_error!),
              ),
              action: FFButton(
                label: context.tr('prewards.retry'),
                onPressed: _load,
              ),
            )
          else if (rows.isEmpty)
            FFEmptyState(
              key: const Key('prewards-history-empty'),
              icon: Icons.receipt_long_outlined,
              title: context.tr(
                widget.pickMistake
                    ? 'prewards.history.noneToCorrect'
                    : _filtered
                    ? 'prewards.history.none'
                    : 'prewards.history.empty',
              ),
            )
          else
            for (final r in rows) ...[
              _row(context, r, lang),
              const SizedBox(height: FFTokens.spacingSm),
            ],
          if (_next != null && !_loading && !widget.pickMistake)
            FFButton(
              key: const Key('prewards-history-more'),
              label: context.tr('prewards.history.more'),
              variant: FFButtonVariant.secondary,
              loading: _more,
              onPressed: _more ? null : () => _load(more: true),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, PartnerRedemption r, String lang) {
    final theme = Theme.of(context);
    final at = r.confirmedAt;
    final canCorrect = r.canAskCorrection(_now);
    return FFCard(
      key: Key('prewards-row-${r.reference}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  r.rewardName.of(lang),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              PartnerStatusBadge(
                label: context.tr(
                  r.corrected
                      ? 'prewards.history.corrected'
                      : 'prewards.history.effective',
                ),
                tone: r.corrected ? FFBadgeTone.warning : FFBadgeTone.success,
              ),
            ],
          ),
          const SizedBox(height: FFTokens.spacingXs),
          Text('${r.reference} · ${r.memberName}'),
          if (at != null)
            Text(rewardStamp(at, lang), style: theme.textTheme.bodySmall),
          if (r.confirmedBy != null && r.confirmedBy!.isNotEmpty)
            Text(
              context
                  .tr('prewards.history.by')
                  .replaceFirst('{who}', r.confirmedBy!),
              style: theme.textTheme.bodySmall,
            ),
          if (r.corrected && r.correctedAt != null)
            Text(
              context
                  .tr('prewards.history.correctedOn')
                  .replaceFirst('{date}', rewardStamp(r.correctedAt!, lang)),
              style: theme.textTheme.bodySmall,
            ),
          if (canCorrect) ...[
            const SizedBox(height: FFTokens.spacingXs),
            Text(
              context
                  .tr('prewards.history.canCorrect')
                  .replaceFirst(
                    '{time}',
                    rewardClock(r.correctionWindowEndsAt!),
                  ),
              style: theme.textTheme.bodySmall,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: Key('prewards-correct-${r.reference}'),
                icon: const Icon(Icons.report_gmailerrorred_outlined),
                label: Text(context.tr('prewards.hub.mistake')),
                onPressed: () => context.push(
                  AppRoutes.partnerRewardCorrection(widget.gymId, r.reference),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
