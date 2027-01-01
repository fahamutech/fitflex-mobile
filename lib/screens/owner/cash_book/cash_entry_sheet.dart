import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../app_scope.dart';
import '../../../shared/api_client.dart';
import '../../../shared/api_error_message.dart';
import '../../../shared/cash_book/cash_book_models.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/i18n.dart';
import '../../../shared/widgets/invitations.dart';
import 'cash_book_text.dart';
import 'cash_buyer_field.dart';

/// Someone new was invited by this sale: their link, and the name typed.
typedef _Invited = ({String token, String name});

/// Write down money in ([isIn]) or out, or correct [prior]. True when
/// something was saved or removed.
Future<bool> showCashEntrySheet(
  BuildContext context, {
  required String gymId,
  required CashBookMonth book,
  required bool isIn,
  String? onDate,
  CashEntry? prior,
}) async {
  final saved = await showFFSheet<(bool, _Invited?)>(
    context,
    title: cashText(
      context,
      '${prior == null ? 'record' : 'correct'}.${isIn ? 'in' : 'out'}',
    ),
    isDismissible: false,
    child: _CashEntryForm(
      gymId: gymId,
      book: book,
      isIn: isIn,
      onDate: onDate,
      prior: prior,
    ),
  );
  if (saved?.$2 case final invited? when context.mounted) {
    await showFFSheet<void>(
      context,
      title: cashText(context, 'invited.title'),
      child: _InviteLink(invited),
    );
  }
  return saved?.$1 ?? false;
}

/// Someone new joins through a link: the owner sends it to them.
class _InviteLink extends StatelessWidget {
  const _InviteLink(this.invited);

  final _Invited invited;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(cashText(context, 'invited.body', {'name': invited.name})),
      const SizedBox(height: FFTokens.spacingMd),
      FFButton(
        key: const Key('cash-invite-copy'),
        label: context.tr('invite.copyLink'),
        icon: Icons.link,
        onPressed: () async {
          final snack = FFSnack.of(context);
          final copied = context.tr('invite.linkCopied');
          await Clipboard.setData(
            ClipboardData(text: inviteLink(invited.token)),
          );
          snack.success(copied);
        },
      ),
    ],
  );
}

/// A pass that is on no list: its name, price and length are typed.
const _otherPass = CashPassOption(kind: 'other');

class _CashEntryForm extends StatefulWidget {
  const _CashEntryForm({
    required this.gymId,
    required this.book,
    required this.isIn,
    this.onDate,
    this.prior,
  });

  final String gymId;
  final CashBookMonth book;
  final bool isIn;
  final String? onDate;
  final CashEntry? prior;

  @override
  State<_CashEntryForm> createState() => _CashEntryFormState();
}

class _CashEntryFormState extends State<_CashEntryForm> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _passName = TextEditingController();
  final _length = TextEditingController(text: '1');
  final _buyer = CashBuyer();
  final _ref = newCashEntryRef();

  late String _category;
  late String _day;
  String _method = 'cash';
  late CashPassOption _pass;
  String _unit = 'months';

  /// The amount follows the price of the pass until the owner types what was
  /// really paid.
  bool _ownAmount = false;
  bool _busy = false;
  String? _error;
  _Invited? _invited;
  List<CashEntryChange>? _history;

  CashEntry? get _prior => widget.prior;

  /// A pass being sold now. One already sold keeps its pass and its member.
  bool get _selling => widget.isIn && _category == 'pass' && _prior == null;
  bool get _wasSale => _prior?.pass != null;

  @override
  void initState() {
    super.initState();
    final p = _prior;
    _pass = widget.book.passes.firstOrNull ?? _otherPass;
    _category =
        p?.category ??
        (widget.isIn ? cashInCategories : cashOutCategories).first;
    _day = p?.onDate ?? widget.onDate ?? widget.book.today;
    _method = p?.method ?? 'cash';
    _note.text = p?.note ?? '';
    if (p != null) _amount.text = '${p.amountTzs}';
    _followPrice();
  }

  @override
  void dispose() {
    for (final c in [_amount, _note, _passName, _length]) {
      c.dispose();
    }
    _buyer.dispose();
    super.dispose();
  }

  void _followPrice() {
    if (_ownAmount || !_selling) return;
    _amount.text = '${_pass.priceTzs ?? ''}';
  }

  void _choose(String category) => setState(() {
    if (category == _category) return;
    final wasPass = _selling;
    _category = category;
    if (_selling) {
      _ownAmount = false;
      _followPrice();
    } else if (wasPass && !_ownAmount) {
      _amount.clear(); // the price of a pass is not the price of a drink
    }
  });

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: cashDay(_day),
      firstDate: DateTime(2020),
      lastDate: cashDay(widget.book.today),
    );
    if (picked != null && mounted) setState(() => _day = cashDayText(picked));
  }

  Map<String, dynamic> get _body => {
    'direction': widget.isIn ? 'in' : 'out',
    'category': _category,
    'amountTzs': int.parse(_amount.text.trim()),
    'onDate': _day,
    'method': _method,
    'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
    if (_selling) ...{
      'pass': {
        'kind': _pass.kind,
        'planId': ?_pass.planId,
        if (_pass.kind == 'other') ...{
          'name': _passName.text.trim(),
          'durationValue': int.parse(_length.text.trim()),
          'durationUnit': _unit,
        },
      },
      'member': _buyer.body,
    },
  };

  /// What went wrong, in the book's own words where it has them.
  String _reason(Object e) {
    final key = switch (e is ApiException ? e.code : null) {
      'plan_not_offered' => 'passGone',
      'already_a_member' => 'error.alreadyMember',
      'already_invited' => 'error.alreadyInvited',
      'member_suspended' => 'error.suspended',
      'sale_in_progress' => 'error.inProgress',
      _ => null,
    };
    return key != null
        ? context.tr('cashBook.$key')
        : errorMessage(FFLocaleScope.of(context), e);
  }

  /// Record the entry. Someone new to the gym can be on FitFlex already: the
  /// owner says whether it is them, and the pass goes to the account they have.
  /// Null when it is not them.
  Future<Map<String, dynamic>?> _add(
    ApiClient api,
    Map<String, dynamic> entry,
  ) async {
    try {
      return await api.ownerCashBookAdd(widget.gymId, entry);
    } on ApiException catch (e) {
      if (e.code != 'on_fitflex' || !mounted) rethrow;
      final name = (e.body as Map)['maskedName']?.toString();
      setState(() => _busy = false);
      final same = await showFFConfirmDialog(
        context,
        title: name == null
            ? cashText(context, 'onFitflex.title')
            : cashText(context, 'onFitflex.who', {'name': name}),
        message: cashText(context, 'onFitflex.body', {
          'contact': _buyer.contact.text.trim(),
        }),
        confirmLabel: cashText(context, 'onFitflex.yes'),
        cancelLabel: cashText(context, 'onFitflex.no'),
        confirmKey: const Key('cash-on-fitflex-yes'),
        cancelKey: const Key('cash-on-fitflex-no'),
      );
      if (!same || !mounted) return null;
      setState(() => _busy = true);
      return api.ownerCashBookAdd(widget.gymId, {
        ...entry,
        'member': {..._buyer.body, 'existing': true},
      });
    }
  }

  Future<void> _run(Future<bool> Function(ApiClient api) act) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final done = await act(AppScope.of(context).api);
      if (!mounted) return;
      if (done) return Navigator.of(context).pop((true, _invited));
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _reason(e);
      });
    }
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (_selling && !_buyer.chosen) {
      setState(() => _error = cashText(context, 'member.required'));
      return;
    }
    final body = _body;
    await _run((api) async {
      if (_prior case final prior?) {
        await api.ownerCashBookCorrect(widget.gymId, prior.id, body);
        return true;
      }
      final res = await _add(api, {...body, 'clientRef': _ref});
      if (res == null) return false;
      // An earlier try did reach the server, maybe with other values: keep
      // what the owner sees now.
      final id = (res['entry'] as Map?)?['id'];
      if (res['already'] == true && id is String) {
        await api.ownerCashBookCorrect(widget.gymId, id, body);
      }
      if ((res['invitation'] as Map?)?['token'] case final String token) {
        _invited = (token: token, name: _buyer.name.text.trim());
      }
      return true;
    });
  }

  Future<void> _remove() async {
    final yes = await showFFConfirmDialog(
      context,
      title: cashText(context, 'remove.title'),
      message: _wasSale
          ? cashText(context, 'remove.saleBody')
          : cashText(context, 'remove.body'),
      confirmLabel: cashText(context, 'remove'),
      destructive: true,
      confirmKey: const Key('cash-remove-confirm'),
    );
    if (!yes || !mounted) return;
    final snack = FFSnack.of(context);
    final kept = cashText(context, 'remove.kept');
    await _run((api) async {
      final left = await api.ownerCashBookRemove(widget.gymId, _prior!.id);
      if (left == 'kept') snack.success(kept);
      return true;
    });
  }

  Future<void> _loadHistory() async {
    final locale = FFLocaleScope.of(context);
    try {
      final rows = await AppScope.of(
        context,
      ).api.ownerCashBookHistory(widget.gymId, _prior!.id);
      if (mounted) setState(() => _history = rows);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(locale, e));
    }
  }

  Widget _chips<T>(
    List<T> values, {
    required String Function(T) id,
    required String Function(T) label,
    required bool Function(T) selected,
    required ValueChanged<T> onSelected,
  }) => Wrap(
    spacing: FFTokens.spacingSm,
    children: [
      for (final v in values)
        FFFilterChip(
          key: Key(id(v)),
          label: label(v),
          selection: FFChipSelection.radio,
          selected: selected(v),
          onSelected: () => onSelected(v),
        ),
    ],
  );

  List<Widget> _passFields(BuildContext context) => [
    FFFieldLabel(cashText(context, 'whichPass')),
    _chips<CashPassOption>(
      [...widget.book.passes, _otherPass],
      id: (p) => 'cash-pass-${p.id}',
      label: (p) => p.priceTzs == null
          ? cashPassName(context, p.kind, p.name)
          : '${cashPassName(context, p.kind, p.name)}, ${formatCurrency(p.priceTzs!)}',
      selected: (p) => _pass.id == p.id,
      onSelected: (p) => setState(() {
        _pass = p;
        _ownAmount = false;
        _followPrice();
      }),
    ),
    if (_pass.kind == 'other') ...[
      const SizedBox(height: FFTokens.spacingSm),
      FFTextField(
        key: const Key('cash-pass-name'),
        controller: _passName,
        label: cashText(context, 'passName'),
        inputFormatters: [LengthLimitingTextInputFormatter(80)],
        validator: (v) => (v?.trim().length ?? 0) < 2
            ? context.tr('onboarding.required')
            : null,
      ),
      const SizedBox(height: FFTokens.spacingMd),
      FFTextField(
        key: const Key('cash-length'),
        controller: _length,
        label: cashText(context, 'length'),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        validator: (v) {
          final n = int.tryParse(v?.trim() ?? '') ?? 0;
          final max = cashMaxDuration[_unit]!;
          return n < 1 || n > max
              ? cashText(context, 'lengthError', {'max': max})
              : null;
        },
      ),
      const SizedBox(height: FFTokens.spacingSm),
      FFSegmented(
        value: _unit,
        options: [
          for (final u in cashMaxDuration.keys)
            (u, context.tr('cashBook.unit.$u')),
        ],
        onChanged: (u) => setState(() => _unit = u),
      ),
    ],
    const SizedBox(height: FFTokens.spacingMd),
    CashBuyerField(gymId: widget.gymId, buyer: _buyer),
    const SizedBox(height: FFTokens.spacingSm),
    FFAlert(
      message: cashText(context, _pass.people > 1 ? 'groupNote' : 'passNote'),
    ),
    const SizedBox(height: FFTokens.spacingMd),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const gap = SizedBox(height: FFTokens.spacingMd);
    final price = _selling ? _pass.priceTzs : null;
    // Said back with its commas, so that a zero too many is seen.
    final typed = int.tryParse(_amount.text.trim()) ?? 0;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_wasSale) ...[
            Text(
              cashEntryTitle(context, _prior!),
              style: theme.textTheme.titleMedium,
            ),
            Text(
              [?cashSoldTo(context, _prior!), cashDayShort(_day)].join(', '),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: FFTokens.spacingSm),
            FFAlert(message: cashText(context, 'saleFixed')),
          ] else ...[
            FFFieldLabel(cashText(context, widget.isIn ? 'whatIn' : 'whatOut')),
            _chips<String>(
              [
                for (final c
                    in widget.isIn ? cashInCategories : cashOutCategories)
                  // A pass is sold to somebody, so it is always a new record.
                  if (c != 'pass' || _prior == null) c,
              ],
              id: (c) => 'cash-category-$c',
              label: (c) => cashCategoryName(context, widget.isIn, c),
              selected: (c) => c == _category,
              onSelected: _choose,
            ),
          ],
          gap,
          if (_selling) ..._passFields(context),
          FFTextField(
            key: const Key('cash-amount'),
            autovalidateMode: AutovalidateMode.onUserInteraction,
            controller: _amount,
            label: cashText(context, 'amount'),
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            helperText: price != null
                ? cashText(context, 'amountHelp', {
                    'price': formatCurrency(price),
                  })
                : _category == 'salaries'
                ? cashText(context, 'salariesHelp')
                : typed >= 1000
                ? formatCurrency(typed)
                : null,
            // Emptied: go back to following the price of the pass.
            onChanged: (v) => setState(() => _ownAmount = v.trim().isNotEmpty),
            validator: (v) {
              final n = int.tryParse(v?.trim() ?? '') ?? 0;
              return n < 1 || n > cashMaxAmountTzs
                  ? cashText(context, 'amountError')
                  : null;
            },
          ),
          gap,
          if (!_wasSale) ...[
            FFFieldLabel(cashText(context, 'day')),
            FFButton(
              key: const Key('cash-day'),
              label: _day == widget.book.today
                  ? '${context.tr('owner.filterToday')}, ${cashDayShort(_day)}'
                  : DateFormat('EEE, d MMM y').format(cashDay(_day)),
              icon: Icons.calendar_today_outlined,
              variant: FFButtonVariant.secondary,
              onPressed: _pickDay,
            ),
            gap,
          ],
          FFFieldLabel(cashText(context, 'method')),
          FFSegmented(
            value: _method,
            options: [
              for (final m in cashMethods) (m, cashText(context, 'method.$m')),
            ],
            onChanged: (m) => setState(() => _method = m),
          ),
          gap,
          FFTextField(
            key: const Key('cash-note'),
            controller: _note,
            label: cashText(context, 'note'),
            inputFormatters: [LengthLimitingTextInputFormatter(cashMaxNote)],
            minLines: 1,
            maxLines: 3,
          ),
          if (_error case final error?) ...[
            gap,
            FFAlert(message: error, tone: FFAlertTone.error),
          ],
          gap,
          FFButton(
            key: const Key('cash-save'),
            label: cashText(context, 'save'),
            fullWidth: true,
            loading: _busy,
            onPressed: _busy ? null : _save,
          ),
          if (_prior != null) ...[
            const SizedBox(height: FFTokens.spacingSm),
            Row(
              children: [
                Expanded(
                  child: FFButton(
                    key: const Key('cash-history'),
                    label: cashText(context, 'history'),
                    variant: FFButtonVariant.ghost,
                    onPressed: _busy || _history != null ? null : _loadHistory,
                  ),
                ),
                Expanded(
                  child: FFButton(
                    key: const Key('cash-remove'),
                    label: cashText(context, 'remove'),
                    variant: FFButtonVariant.ghost,
                    foregroundColor: theme.colorScheme.error,
                    onPressed: _busy ? null : _remove,
                  ),
                ),
              ],
            ),
            for (final c in _history ?? const <CashEntryChange>[])
              Padding(
                padding: const EdgeInsets.only(top: FFTokens.spacingXs),
                child: Text(
                  _changeText(context, c),
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _changeText(BuildContext context, CashEntryChange c) {
    final at = localDateTime(c.at);
    final was = c.beforeTzs != null && c.beforeTzs != c.afterTzs
        ? c.beforeTzs
        : null;
    return [
      cashText(context, 'history.${c.action}'),
      if (at != null) DateFormat('d MMM, HH:mm').format(at),
      if (c.by != null) c.by!,
      if (c.action == 'corrected' && was != null)
        cashText(context, 'history.was', {'amount': formatCurrency(was)}),
    ].join(', ');
  }
}
