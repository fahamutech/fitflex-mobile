import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../app_scope.dart';
import '../../../shared/api_error_message.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';
import '../members/data/member_models.dart';
import 'cash_book_text.dart';

/// How many members show at once; the rest are found by searching.
const _shown = 5;

/// Who a pass is sold to: a member of the gym, or someone new to it. Kept outside
/// the field so that the form can read it when it saves.
class CashBuyer extends ChangeNotifier {
  OwnerMember? _member;
  bool _isNew = false;
  final name = TextEditingController();
  final contact = TextEditingController();

  OwnerMember? get member => _member;
  bool get isNew => _isNew;
  bool get chosen => _member != null || _isNew;

  set member(OwnerMember? m) {
    _member = m;
    _isNew = false;
    notifyListeners();
  }

  set isNew(bool v) {
    _isNew = v;
    notifyListeners();
  }

  /// The `member` of a sale.
  Map<String, dynamic> get body {
    if (_member case final m?) return {'id': m.id};
    final to = contact.text.trim();
    return {'name': name.text.trim(), to.contains('@') ? 'email' : 'phone': to};
  }

  @override
  void dispose() {
    name.dispose();
    contact.dispose();
    super.dispose();
  }
}

class CashBuyerField extends StatefulWidget {
  const CashBuyerField({super.key, required this.gymId, required this.buyer});

  final String gymId;
  final CashBuyer buyer;

  @override
  State<CashBuyerField> createState() => _CashBuyerFieldState();
}

class _CashBuyerFieldState extends State<CashBuyerField> {
  final _search = TextEditingController();
  Timer? _pause;
  List<OwnerMember>? _found;
  int _total = 0;
  int _asked = 0;
  String? _error;
  bool _started = false;

  CashBuyer get _buyer => widget.buyer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _pause?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ask = ++_asked;
    final locale = FFLocaleScope.of(context);
    try {
      final res = MembersResult.fromJson(
        await AppScope.of(
          context,
        ).api.ownerMembers(gymId: widget.gymId, search: _search.text),
      );
      if (!mounted || ask != _asked) return;
      setState(() {
        _error = null;
        _total = res.members.length;
        _found = res.members.take(_shown).toList();
      });
    } catch (e) {
      if (!mounted || ask != _asked) return;
      setState(() => _error = errorMessage(locale, e));
    }
  }

  void _typed(String _) {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 350), _load);
  }

  /// "+255 712 345 678, until 22 Jan", or that it has ended.
  String _about(BuildContext context, OwnerMember m) {
    final until = m.expiresAt;
    return [
      if (m.phone?.isNotEmpty ?? false) m.phone!,
      if (m.memberType == OwnerMemberType.fitflex)
        'FitFlex Pass'
      else if (until != null)
        cashText(
          context,
          until.isAfter(DateTime.now()) ? 'member.until' : 'member.ended',
          {'day': DateFormat('d MMM').format(until)},
        ),
    ].join(', ');
  }

  Widget _tile(
    BuildContext context,
    OwnerMember m, {
    required Key key,
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingXs + 2),
        child: Row(
          children: [
            const CashIcon(Icons.person_outline),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.displayName ?? m.publicId,
                    style: theme.textTheme.labelLarge,
                  ),
                  Text(_about(context, m), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }

  List<Widget> _pick(BuildContext context) {
    final found = _found;
    return [
      FFTextField(
        key: const Key('cash-member-search'),
        controller: _search,
        hint: cashText(context, 'member.search'),
        prefixIcon: const Icon(Icons.search, size: FFTokens.iconMd),
        onChanged: _typed,
      ),
      if (_error case final error?)
        FFAlert(message: error, tone: FFAlertTone.error)
      else if (found == null)
        const Padding(
          padding: EdgeInsets.all(FFTokens.spacingMd),
          child: Center(child: FFSpinner()),
        )
      else ...[
        for (final m in found)
          _tile(
            context,
            m,
            key: Key('cash-member-${m.id}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              FocusScope.of(context).unfocus();
              _buyer.member = m;
            },
          ),
        if (found.isEmpty && _search.text.trim().isNotEmpty ||
            _total > found.length)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: FFTokens.spacingSm),
            child: Text(
              found.isEmpty
                  ? cashText(context, 'member.none')
                  : cashText(context, 'member.more', {
                      'n': _total - found.length,
                    }),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
      const SizedBox(height: FFTokens.spacingXs),
      FFButton(
        key: const Key('cash-member-new'),
        label: cashText(context, 'member.new'),
        icon: Icons.person_add_alt,
        variant: FFButtonVariant.secondary,
        onPressed: () => _buyer.isNew = true,
      ),
    ];
  }

  List<Widget> _new(BuildContext context) => [
    FFTextField(
      key: const Key('cash-member-name'),
      controller: _buyer.name,
      label: cashText(context, 'member.name'),
      textCapitalization: TextCapitalization.words,
      inputFormatters: [LengthLimitingTextInputFormatter(80)],
      validator: (v) => (v?.trim().length ?? 0) < 2
          ? context.tr('onboarding.required')
          : null,
    ),
    const SizedBox(height: FFTokens.spacingMd),
    FFTextField(
      key: const Key('cash-member-contact'),
      controller: _buyer.contact,
      label: cashText(context, 'member.contact'),
      helperText: cashText(context, 'member.contactHelp'),
      keyboardType: TextInputType.emailAddress,
      validator: (v) =>
          RegExp(
            r'^(\+?[\d\s().-]{9,20}|[^@\s]+@[^@\s]+\.[^@\s]+)$',
          ).hasMatch(v?.trim() ?? '')
          ? null
          : cashText(context, 'member.contactError'),
    ),
    FFButton(
      key: const Key('cash-member-list'),
      label: cashText(context, 'member.list'),
      variant: FFButtonVariant.ghost,
      onPressed: () => _buyer.isNew = false,
    ),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _buyer,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FFFieldLabel(cashText(context, 'member')),
        if (_buyer.member case final m?)
          _tile(
            context,
            m,
            key: const Key('cash-member-chosen'),
            trailing: Text(
              cashText(context, 'member.change'),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            onTap: () => _buyer.member = null,
          )
        else if (_buyer.isNew)
          ..._new(context)
        else
          ..._pick(context),
      ],
    ),
  );
}
