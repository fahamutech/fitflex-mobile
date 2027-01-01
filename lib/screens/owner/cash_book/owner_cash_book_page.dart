import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/api_error_message.dart';
import '../../../shared/cash_book/cash_book_models.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/tone_theme.dart';
import 'cash_book_text.dart';
import 'cash_entry_sheet.dart';

/// How many entries show before "See all".
const _firstEntries = 8;

/// A gym's money in one month: what came in, what went out and what is left
/// (fitflex-functions docs/gym-cash-book.md). Owners only; the server checks.
class OwnerCashBookPage extends StatefulWidget {
  const OwnerCashBookPage({super.key, required this.gymId});

  final String gymId;

  @override
  State<OwnerCashBookPage> createState() => _OwnerCashBookPageState();
}

class _OwnerCashBookPageState extends State<OwnerCashBookPage> {
  CashBookMonth? _book;
  String? _error;
  bool _loading = false;
  bool _started = false;
  bool _all = false;
  int _asked = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load({String? month}) async {
    final ask = ++_asked;
    setState(() {
      _loading = true;
      _error = null;
    });
    final locale = FFLocaleScope.of(context);
    try {
      final book = await AppScope.of(
        context,
      ).api.ownerCashBook(widget.gymId, month: month ?? _book?.month);
      if (!mounted || ask != _asked) return;
      setState(() {
        if (book.month != _book?.month) _all = false;
        _book = book;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || ask != _asked) return;
      setState(() {
        _error = errorMessage(locale, e);
        _loading = false;
      });
    }
  }

  Future<void> _record(bool isIn, {String? onDate, CashEntry? prior}) async {
    final saved = await showCashEntrySheet(
      context,
      gymId: widget.gymId,
      book: _book!,
      isIn: isIn,
      onDate: onDate,
      prior: prior,
    );
    if (saved && mounted) await _load();
  }

  Future<void> _completeDays() async {
    final day = await showFFSheet<String>(
      context,
      title: cashText(context, 'missing.title'),
      child: _MissingDays(gymId: widget.gymId, days: _book!.missingDays),
    );
    if (!mounted) return;
    await (day == null ? _load() : _record(true, onDate: day));
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cashText(context, 'title')),
            if (book != null && book.gymName.isNotEmpty)
              Text(
                book.gymName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      body: book == null
          ? Center(
              child: _error == null
                  ? const FFSpinner()
                  : Padding(
                      padding: const EdgeInsets.all(FFTokens.spacingMd),
                      child: FFErrorState(message: _error, onRetry: _load),
                    ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(FFTokens.spacingMd),
                children: _content(context, book),
              ),
            ),
      bottomNavigationBar: book == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  FFTokens.spacingMd,
                  FFTokens.spacingSm,
                  FFTokens.spacingMd,
                  FFTokens.spacingMd,
                ),
                child: Row(
                  children: [
                    for (final isIn in [true, false]) ...[
                      if (!isIn) const SizedBox(width: FFTokens.spacingSm),
                      Expanded(
                        child: FFButton(
                          key: Key('cash-add-${isIn ? 'in' : 'out'}'),
                          label: cashText(context, isIn ? 'addIn' : 'addOut'),
                          icon: Icons.add,
                          variant: isIn
                              ? FFButtonVariant.secondary
                              : FFButtonVariant.primary,
                          onPressed: () => _record(isIn),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  List<Widget> _content(BuildContext context, CashBookMonth book) {
    final theme = Theme.of(context);
    final shown = _all ? book.entries : book.entries.take(_firstEntries);
    return [
      _MonthPicker(
        book: book,
        loading: _loading,
        onMonth: (m) => _load(month: m),
      ),
      if (_error case final error?) ...[
        FFAlert(message: error, tone: FFAlertTone.error),
        const SizedBox(height: FFTokens.spacingSm),
      ],
      _LeftCard(book: book),
      if (book.missingDays.isNotEmpty) _missing(context, book),
      _MoneyIn(book: book),
      _MoneyOut(book: book),
      if (book.entries.isNotEmpty) ...[
        FFSectionTitle(cashText(context, 'entries')),
        FFCard(
          child: Column(
            children: [
              for (final e in shown)
                _EntryRow(
                  key: Key('cash-entry-${e.id}'),
                  entry: e,
                  onTap: () => _record(e.isIn, prior: e),
                ),
              if (book.entries.length > shown.length)
                FFButton(
                  key: const Key('cash-see-all'),
                  label: cashText(context, 'seeAll', {
                    'n': book.entries.length,
                  }),
                  variant: FFButtonVariant.ghost,
                  onPressed: () => setState(() => _all = true),
                )
              else if (book.moreEntries)
                Text(
                  cashText(context, 'moreEntries'),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
      ],
      if (book.removed.isNotEmpty)
        Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: const Key('cash-removed'),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: FFTokens.spacingXs,
            ),
            title: Text(
              cashText(context, 'removed', {'n': book.removed.length}),
              style: theme.textTheme.titleSmall,
            ),
            children: [for (final e in book.removed) _EntryRow(entry: e)],
          ),
        ),
      const SizedBox(height: FFTokens.spacingSm),
      Text(cashText(context, 'private'), style: theme.textTheme.bodySmall),
    ];
  }

  Widget _missing(BuildContext context, CashBookMonth book) {
    final tone = FFToneTheme.of(context).warning;
    final n = book.missingDays.length;
    final style = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(color: tone.fg);
    return Padding(
      padding: const EdgeInsets.only(bottom: FFTokens.spacingSm),
      child: FFSurface(
        color: tone.bg,
        radius: FFTokens.radiusLg,
        child: InkWell(
          key: const Key('cash-missing'),
          onTap: _completeDays,
          child: Padding(
            padding: const EdgeInsets.all(FFTokens.spacingSm + 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    cashText(context, n == 1 ? 'missing.one' : 'missing.many', {
                      'n': n,
                    }),
                    style: style,
                  ),
                ),
                const SizedBox(width: FFTokens.spacingSm),
                Text(
                  cashText(context, 'missing.fix'),
                  style: style?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthPicker extends StatelessWidget {
  const _MonthPicker({
    required this.book,
    required this.loading,
    required this.onMonth,
  });

  final CashBookMonth book;
  final bool loading;
  final ValueChanged<String> onMonth;

  @override
  Widget build(BuildContext context) {
    Widget step(Key key, IconData icon, String label, int by, bool can) =>
        IconButton(
          key: key,
          tooltip: cashText(context, label),
          icon: Icon(icon),
          onPressed: can && !loading
              ? () => onMonth(cashMonthPlus(book.month, by))
              : null,
        );
    return Row(
      children: [
        step(
          const Key('cash-month-before'),
          Icons.chevron_left,
          'monthBefore',
          -1,
          book.month.compareTo('2020-01') > 0,
        ),
        Expanded(
          child: Text(
            cashMonthName(book.month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        step(
          const Key('cash-month-after'),
          Icons.chevron_right,
          'monthAfter',
          1,
          !book.isCurrent,
        ),
      ],
    );
  }
}

class _LeftCard extends StatelessWidget {
  const _LeftCard({required this.book});

  final CashBookMonth book;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.apply(
      displayColor: FFTokens.onVolt,
      bodyColor: FFTokens.onVolt,
    );
    Widget side(String key, int amount) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(cashText(context, key), style: text.labelMedium),
          Text(formatCurrency(amount), style: text.titleSmall),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(
        top: FFTokens.spacingXs,
        bottom: FFTokens.spacingSm,
      ),
      child: FFSurface(
        color: FFTokens.volt,
        child: Padding(
          padding: const EdgeInsets.all(FFTokens.spacingMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cashText(context, 'left', {'month': cashMonthName(book.month)}),
                style: text.labelLarge,
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatCurrency(book.leftTzs),
                  key: const Key('cash-left'),
                  style: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(cashText(context, 'notProfit'), style: text.bodySmall),
              const SizedBox(height: FFTokens.spacingSm + 4),
              Row(children: [side('in', book.inTzs), side('out', book.outTzs)]),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.title, this.amount, {super.key});

  final String title;
  final int amount;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return Row(
      children: [
        Expanded(child: Text(title, style: style)),
        Text(formatCurrency(amount), style: style),
      ],
    );
  }
}

/// A line of money: an icon, what it is, and how much.
class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    required this.icon,
    required this.title,
    required this.amount,
    this.sub,
    this.bar,
    this.amountColor,
  });

  final IconData icon;
  final String title;
  final String? sub;
  final String amount;
  final Color? amountColor;

  /// This line's part of the largest one, drawn under it.
  final double? bar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingXs + 2),
      child: Row(
        children: [
          CashIcon(icon),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: theme.textTheme.labelLarge),
                    ),
                    const SizedBox(width: FFTokens.spacingSm),
                    Text(
                      amount,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: amountColor,
                      ),
                    ),
                  ],
                ),
                if (sub != null) Text(sub!, style: theme.textTheme.bodySmall),
                if (bar != null)
                  Padding(
                    padding: const EdgeInsets.only(top: FFTokens.spacingXs),
                    child: ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: bar,
                        minHeight: 4,
                        color: theme.colorScheme.primary,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(
                          FFTokens.radiusFull,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MoneyIn extends StatelessWidget {
  const _MoneyIn({required this.book});

  final CashBookMonth book;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return FFCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitle(
            cashText(context, 'in'),
            book.inTzs,
            key: const Key('cash-in'),
          ),
          _MoneyRow(
            icon: Icons.card_membership_outlined,
            title: 'FitFlex',
            sub: cashText(context, 'fitflexPaid'),
            amount: formatMoney(book.fitflexPaidTzs),
          ),
          _MoneyRow(
            icon: Icons.people_outline,
            title: cashText(context, 'desk'),
            sub: cashText(context, 'deskSub'),
            amount: formatMoney(book.deskTzs),
          ),
          for (final t in book.recordedIn)
            _MoneyRow(
              icon: cashCategoryIcon(true, t.category),
              title: cashCategoryName(context, true, t.category),
              sub: cashText(context, 'byYou'),
              amount: formatMoney(t.totalTzs),
            ),
          if (book.waitingTzs > 0 || book.appSalesCount > 0) ...[
            const Divider(),
            Text(cashText(context, 'notCounted'), style: small),
            if (book.waitingTzs > 0)
              _MoneyRow(
                icon: Icons.hourglass_empty,
                title: cashText(context, 'waiting'),
                amount: formatMoney(book.waitingTzs),
              ),
            if (book.appSalesCount > 0)
              _MoneyRow(
                icon: Icons.phone_android_outlined,
                title: cashText(context, 'appSales', {'n': book.appSalesCount}),
                sub: cashText(context, 'appSalesSub'),
                amount: formatMoney(book.appSalesTzs),
              ),
          ],
        ],
      ),
    );
  }
}

class _MoneyOut extends StatelessWidget {
  const _MoneyOut({required this.book});

  final CashBookMonth book;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    final most = book.recordedOut.fold(
      1,
      (m, t) => t.totalTzs > m ? t.totalTzs : m,
    );
    return FFCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitle(
            cashText(context, 'out'),
            book.outTzs,
            key: const Key('cash-out'),
          ),
          if (book.previousOutTzs > 0)
            Text(
              '${cashMonthName(book.previousMonth)}: ${formatCurrency(book.previousOutTzs)}',
              style: small,
            ),
          if (book.recordedOut.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: FFTokens.spacingSm),
              child: Text(cashText(context, 'noneOut'), style: small),
            ),
          for (final t in book.recordedOut)
            _MoneyRow(
              icon: cashCategoryIcon(false, t.category),
              title: cashCategoryName(context, false, t.category),
              amount: formatMoney(t.totalTzs),
              bar: t.totalTzs / most,
            ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({super.key, required this.entry, this.onTap});

  final CashEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return InkWell(
      onTap: onTap,
      child: _MoneyRow(
        icon: cashCategoryIcon(e.isIn, e.category),
        title: cashEntryTitle(context, e),
        sub: [
          ?cashSoldTo(context, e),
          cashDayShort(e.onDate),
          cashText(context, 'method.${e.method}'),
          if (e.note != null) e.note!,
        ].join(' · '),
        amount: '${e.isIn ? '+' : '-'} ${formatMoney(e.amountTzs)}',
        amountColor: e.isIn ? FFToneTheme.of(context).success.fg : null,
      ),
    );
  }
}

/// The days with no income written down. Closes with the day the owner wants
/// to fill in.
class _MissingDays extends StatefulWidget {
  const _MissingDays({required this.gymId, required this.days});

  final String gymId;
  final List<String> days;

  @override
  State<_MissingDays> createState() => _MissingDaysState();
}

class _MissingDaysState extends State<_MissingDays> {
  late final _left = [...widget.days];
  String? _busy;
  String? _error;

  Future<void> _none(String day) async {
    setState(() {
      _busy = day;
      _error = null;
    });
    final locale = FFLocaleScope.of(context);
    try {
      await AppScope.of(context).api.ownerCashBookNoneDay(widget.gymId, day);
      if (!mounted) return;
      setState(() {
        _busy = null;
        _left.remove(day);
      });
      if (_left.isEmpty) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _error = errorMessage(locale, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_error case final error?)
        FFAlert(message: error, tone: FFAlertTone.error),
      for (final day in _left)
        Row(
          children: [
            Text(
              cashDayShort(day),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            // The two answers go under each other on a small phone.
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.end,
                children: [
                  FFButton(
                    key: Key('cash-none-$day'),
                    label: cashText(context, 'missing.none'),
                    size: FFButtonSize.sm,
                    variant: FFButtonVariant.ghost,
                    loading: _busy == day,
                    onPressed: _busy == null ? () => _none(day) : null,
                  ),
                  FFButton(
                    key: Key('cash-fill-$day'),
                    label: cashText(context, 'missing.record'),
                    size: FFButtonSize.sm,
                    variant: FFButtonVariant.secondary,
                    onPressed: _busy == null
                        ? () => Navigator.of(context).pop(day)
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
    ],
  );
}
