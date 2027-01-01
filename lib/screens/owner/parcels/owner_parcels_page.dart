import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app_scope.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/formatters.dart';
import '../../../shared/gym_parcels/gym_parcels.dart';
import '../../../shared/i18n.dart';

/// Parcels: shop orders members collect at this gym (fitflex-functions
/// docs/gym-parcels.md). The front desk takes one in, types the member's
/// code, checks the items with them and hands it over. Owner, and staff with
/// the check-ins permission; the server checks both on every call.
class OwnerParcelsPage extends StatefulWidget {
  const OwnerParcelsPage({super.key, required this.gymId});

  final String gymId;

  @override
  State<OwnerParcelsPage> createState() => _OwnerParcelsPageState();
}

class _OwnerParcelsPageState extends State<OwnerParcelsPage> {
  ParcelDesk? _desk;
  String? _error;
  ({String text, FFAlertTone tone})? _notice;
  String _list = 'here';
  String? _busy;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final locale = FFLocaleScope.of(context);
    try {
      final desk = await AppScope.of(context).api.gymParcels(widget.gymId);
      if (!mounted) return;
      setState(() {
        _desk = desk;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = parcelError(locale, e));
    }
  }

  void _say(String text, [FFAlertTone tone = FFAlertTone.success]) =>
      setState(() => _notice = (text: text, tone: tone));

  /// One step at the desk, then the lists again.
  Future<void> _do(
    String what,
    Future<void> Function() step, {
    String? done,
  }) async {
    if (_busy != null) return;
    final locale = FFLocaleScope.of(context);
    setState(() {
      _busy = what;
      _notice = null;
    });
    try {
      await step();
      if (mounted && done != null) _say(done);
    } catch (e) {
      if (mounted) _say(parcelError(locale, e), FFAlertTone.error);
    }
    if (mounted) await _load();
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) {
    final desk = _desk;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(parcelText(context, 'title')),
            if (desk != null && desk.gymName.isNotEmpty)
              Text(
                desk.gymName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      body: desk == null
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
                children: [
                  for (final w in _content(context, desk)) ...[
                    w,
                    const SizedBox(height: FFTokens.spacingMd),
                  ],
                ],
              ),
            ),
    );
  }

  List<Widget> _content(BuildContext context, ParcelDesk desk) {
    final theme = Theme.of(context);
    final api = AppScope.of(context).api;
    final list = switch (_list) {
      'coming' => desk.coming,
      'collected' => desk.collected,
      _ => desk.atGym,
    };
    String tab(String key, int n) => '${parcelText(context, 'tab.$key')} ($n)';
    return [
      if (_notice case final n?)
        FFAlert(
          key: const Key('parcels-notice'),
          message: n.text,
          tone: n.tone,
        ),
      if (_error case final error?)
        FFAlert(message: error, tone: FFAlertTone.warning),
      if (desk.canChange)
        FFCard(
          padding: EdgeInsets.zero,
          child: SwitchListTile(
            key: const Key('parcels-accept'),
            title: Text(parcelText(context, 'accept')),
            subtitle: Text(parcelText(context, 'acceptHint')),
            value: desk.accepts,
            onChanged: _busy != null
                ? null
                : (on) => _do(
                    'accept',
                    () => api.gymParcelsAccept(widget.gymId, on),
                    done:
                        !on && (desk.atGym.isNotEmpty || desk.coming.isNotEmpty)
                        ? parcelText(context, 'acceptStopped')
                        : null,
                  ),
          ),
        )
      else if (!desk.accepts)
        FFAlert(
          key: const Key('parcels-off'),
          message: parcelText(context, 'acceptOff'),
        ),
      if (desk.used) ...[
        if (desk.atGym.isNotEmpty)
          _HandOver(
            gymId: widget.gymId,
            onDone: (text) {
              _say(text);
              _load();
            },
          ),
        FFSegmented(
          value: _list,
          options: [
            ('here', tab('here', desk.atGym.length)),
            ('coming', tab('coming', desk.coming.length)),
            ('collected', parcelText(context, 'tab.collected')),
          ],
          onChanged: (v) => setState(() => _list = v),
        ),
        if (list.isEmpty)
          Text(
            parcelText(context, 'none.$_list'),
            key: Key('parcels-none-$_list'),
            style: theme.textTheme.bodyMedium,
          ),
        for (final p in list)
          _ParcelCard(
            key: Key('parcel-${p.id}'),
            parcel: p,
            busy: _busy == p.id,
            onReceive: _list != 'coming'
                ? null
                : () => _do(
                    p.id,
                    () => api.gymParcelReceive(widget.gymId, p.id),
                    done: parcelText(context, 'received'),
                  ),
          ),
      ],
    ];
  }
}

/// "1 Jan, 17:30"; nothing without a time.
String _when(BuildContext context, DateTime? at) {
  if (at == null) return '';
  final lang = FFLocaleScope.of(context).locale.languageCode;
  return '${formatDayMonth(at, locale: lang)}, ${formatTimeOfDay(at, locale: lang)}';
}

class _ParcelCard extends StatelessWidget {
  const _ParcelCard({
    super.key,
    required this.parcel,
    required this.busy,
    this.onReceive,
  });

  final Parcel parcel;
  final bool busy;
  final VoidCallback? onReceive;

  @override
  Widget build(BuildContext context) {
    final p = parcel;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final someone = parcelText(context, 'someone');
    return FFCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: FFTokens.spacingXs,
        children: [
          Text(p.memberName ?? '–', style: theme.textTheme.titleMedium),
          Text(parcelText(context, 'order', {'ref': p.orderRef}), style: small),
          for (final item in p.items)
            Text(item, style: theme.textTheme.bodyMedium),
          if (p.sellerName case final seller?)
            Text(parcelText(context, 'from', {'seller': seller}), style: small),
          if (p.collectedAt != null)
            Text(
              parcelText(context, 'handedOver', {
                'when': _when(context, p.collectedAt),
                'who': p.handedBy ?? someone,
              }),
              style: small,
            )
          else if (p.receivedAt != null)
            Text(
              parcelText(context, 'takenIn', {
                'when': _when(context, p.receivedAt),
                'who': p.receivedBy ?? someone,
              }),
              style: small,
            ),
          if (p.collectorName case final name?)
            Text(parcelText(context, 'takenBy', {'name': name}), style: small),
          if (onReceive != null)
            FFBadge(
              label: parcelText(context, p.onTheWay ? 'onWay' : 'preparing'),
              tone: p.onTheWay ? FFBadgeTone.brand : FFBadgeTone.gray,
            ),
          if (p.goesBack)
            FFBadge(
              key: Key('parcel-back-${p.id}'),
              label: parcelText(context, 'goesBack'),
              tone: FFBadgeTone.danger,
              wrap: true,
            ),
          if (p.problem case final problem? when p.collectedAt == null)
            FFBadge(
              label: parcelText(context, 'problem.$problem'),
              tone: FFBadgeTone.warning,
              wrap: true,
            ),
          if (p.noCodeReason case final reason?)
            FFBadge(
              label: parcelText(context, 'noCode', {
                'reason': parcelText(context, 'reason.$reason'),
              }),
              tone: FFBadgeTone.warning,
              wrap: true,
            ),
          if (onReceive != null)
            FFButton(
              key: Key('parcel-receive-${p.id}'),
              label: parcelText(context, 'receive'),
              variant: p.onTheWay
                  ? FFButtonVariant.primary
                  : FFButtonVariant.secondary,
              loading: busy,
              fullWidth: true,
              onPressed: busy ? null : onReceive,
            ),
        ],
      ),
    );
  }
}

/// Prove whose it is, look at it together, hand it over. What is typed lives
/// only here, is sent to the server and is dropped.
class _HandOver extends StatefulWidget {
  const _HandOver({required this.gymId, required this.onDone});

  final String gymId;
  final void Function(String text) onDone;

  @override
  State<_HandOver> createState() => _HandOverState();
}

class _HandOverState extends State<_HandOver> {
  final _code = TextEditingController();
  final _ref = TextEditingController();
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _note = TextEditingController();
  bool _noPhone = false;
  String? _reason;
  ParcelMatch? _match;
  Map<String, String> _proof = const {};
  bool _other = false;

  /// Saying what is wrong with it, instead of handing it over.
  bool _wrong = false;
  String? _problem;

  /// Of two sellers' parcels, the one that is wrong.
  String? _which;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_code, _ref, _phone, _name, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _clear() {
    for (final c in [_code, _ref, _phone, _name, _note]) {
      c.clear();
    }
    setState(() {
      _noPhone = _other = _wrong = false;
      _reason = _problem = _which = _error = null;
      _match = null;
      _proof = const {};
    });
  }

  Future<void> _run(Future<void> Function() step) async {
    if (_busy) return;
    final locale = FFLocaleScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await step();
    } catch (e) {
      if (mounted) setState(() => _error = parcelError(locale, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  void _refuse(String key) =>
      setState(() => _error = parcelText(context, 'err.$key'));

  void _check() {
    if (_noPhone && _reason == null) return _refuse('reason');
    final code = _code.text.replaceAll(' ', '');
    if (!_noPhone && code.length != 6) return _refuse('code');
    final proof = _noPhone
        ? {'orderRef': _ref.text.trim(), 'phone': _phone.text.trim()}
        : {'code': code};
    final api = AppScope.of(context).api;
    _run(() async {
      final m = await api.gymParcelCheck(widget.gymId, proof);
      if (!mounted) return;
      setState(() {
        _match = m;
        _proof = proof;
      });
    });
  }

  void _give() {
    final m = _match!;
    final name = _name.text.trim();
    if (_other && name.length < 2) return _refuse('collectorName');
    final api = AppScope.of(context).api;
    final done = m.memberName == null
        ? parcelText(context, 'doneUnnamed')
        : parcelText(context, 'done', {'name': m.memberName!});
    _run(() async {
      await api.gymParcelHandOver(widget.gymId, {
        'parcelIds': [for (final p in m.parcels) p.id],
        'collector': _other ? 'other' : 'self',
        if (_other) 'collectorName': name,
        if (!m.byCode) 'noCodeReason': _reason,
        ..._proof,
      });
      if (!mounted) return;
      _clear();
      widget.onDone(done);
    });
  }

  void _report() {
    final m = _match!;
    final note = _note.text.trim();
    if (_problem == null || (_problem == 'other' && note.isEmpty)) {
      return _refuse('problem');
    }
    final api = AppScope.of(context).api;
    final done = parcelText(context, 'problemDone');
    _run(() async {
      await api.gymParcelProblem(widget.gymId, {
        'parcelId': _which ?? m.parcels.first.id,
        'reason': _problem,
        if (note.isNotEmpty) 'note': note,
      });
      if (!mounted) return;
      _clear();
      widget.onDone(done);
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = _match;
    return FFCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FFTokens.spacingMd,
        children: [
          ...(m == null
              ? _ask(context)
              : _wrong
              ? _whatIsWrong(context)
              : _together(context, m)),
        ],
      ),
    );
  }

  List<Widget> _errorLine() => [
    if (_error case final e?)
      FFAlert(
        key: const Key('parcels-error'),
        message: e,
        tone: FFAlertTone.error,
      ),
  ];

  List<Widget> _ask(BuildContext context) {
    final theme = Theme.of(context);
    return [
      Text(
        parcelText(context, 'hand.title'),
        style: theme.textTheme.titleMedium,
      ),
      if (_noPhone) ...[
        FFTextField(
          key: const Key('parcels-ref'),
          controller: _ref,
          label: parcelText(context, 'hand.ref'),
          helperText: parcelText(context, 'hand.refHint'),
          textCapitalization: TextCapitalization.characters,
          maxLength: 6,
        ),
        FFTextField(
          key: const Key('parcels-phone'),
          controller: _phone,
          label: parcelText(context, 'hand.phone'),
          helperText: parcelText(context, 'hand.phoneHint'),
          keyboardType: TextInputType.phone,
        ),
        FFDropdownField<String>(
          key: const Key('parcels-reason'),
          value: _reason,
          label: parcelText(context, 'hand.reason'),
          isExpanded: true,
          items: [
            for (final r in parcelNoCodeReasons)
              DropdownMenuItem(
                value: r,
                child: Text(parcelText(context, 'reason.$r')),
              ),
          ],
          onChanged: (v) => setState(() => _reason = v),
        ),
      ] else
        FFTextField(
          key: const Key('parcels-code'),
          controller: _code,
          label: parcelText(context, 'hand.code'),
          helperText: parcelText(context, 'hand.codeHint'),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
            LengthLimitingTextInputFormatter(7),
          ],
          onFieldSubmitted: (_) => _check(),
        ),
      ..._errorLine(),
      FFButton(
        key: const Key('parcels-check'),
        label: parcelText(context, 'hand.check'),
        fullWidth: true,
        loading: _busy,
        onPressed: _busy ? null : _check,
      ),
      FFButton(
        key: const Key('parcels-no-phone'),
        label: parcelText(context, _noPhone ? 'hand.haveCode' : 'hand.noPhone'),
        variant: FFButtonVariant.ghost,
        onPressed: () => setState(() {
          _noPhone = !_noPhone;
          _error = null;
        }),
      ),
    ];
  }

  List<Widget> _together(BuildContext context, ParcelMatch m) {
    final theme = Theme.of(context);
    return [
      Semantics(
        header: true,
        liveRegion: true,
        child: Text(
          m.memberName == null
              ? parcelText(context, 'match.unnamed')
              : parcelText(context, 'match.title', {'name': m.memberName!}),
          key: const Key('parcels-match'),
          style: theme.textTheme.headlineSmall,
        ),
      ),
      Text(
        parcelText(context, 'order', {'ref': m.orderRef}),
        style: theme.textTheme.bodySmall,
      ),
      for (final p in m.parcels)
        for (final item in p.items)
          Text(item, style: theme.textTheme.titleSmall),
      Text(parcelText(context, 'match.open')),
      if (m.stillComing > 0)
        FFAlert(
          message: parcelText(context, 'match.stillComing'),
          tone: FFAlertTone.warning,
        ),
      if (!m.byCode)
        Text(
          parcelText(context, 'match.phoneOnly'),
          key: const Key('parcels-phone-only'),
          style: theme.textTheme.bodySmall,
        )
      else
        RadioGroup<bool>(
          groupValue: _other,
          onChanged: (v) => setState(() => _other = v ?? false),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                parcelText(context, 'match.who'),
                style: theme.textTheme.titleSmall,
              ),
              for (final other in [false, true])
                RadioListTile<bool>(
                  key: Key('parcels-${other ? 'other' : 'self'}'),
                  contentPadding: EdgeInsets.zero,
                  value: other,
                  title: Text(
                    parcelText(context, other ? 'match.other' : 'match.self'),
                  ),
                ),
            ],
          ),
        ),
      if (_other)
        FFTextField(
          key: const Key('parcels-other-name'),
          controller: _name,
          label: parcelText(context, 'match.otherName'),
          textCapitalization: TextCapitalization.words,
        ),
      ..._errorLine(),
      FFButton(
        key: const Key('parcels-give'),
        label: parcelText(context, 'match.give'),
        fullWidth: true,
        loading: _busy,
        onPressed: _busy ? null : _give,
      ),
      FFButton(
        key: const Key('parcels-wrong'),
        label: parcelText(context, 'match.problem'),
        variant: FFButtonVariant.secondary,
        fullWidth: true,
        onPressed: _busy
            ? null
            : () => setState(() {
                _wrong = true;
                _error = null;
              }),
      ),
      FFButton(
        key: const Key('parcels-back'),
        label: parcelText(context, 'match.back'),
        variant: FFButtonVariant.ghost,
        onPressed: _busy ? null : _clear,
      ),
    ];
  }

  List<Widget> _whatIsWrong(BuildContext context) => [
    Text(
      parcelText(context, 'problem.title'),
      style: Theme.of(context).textTheme.titleMedium,
    ),
    if (_match!.parcels.length > 1)
      FFDropdownField<String>(
        key: const Key('parcels-which'),
        value: _which ?? _match!.parcels.first.id,
        label: parcelText(context, 'problem.which'),
        isExpanded: true,
        items: [
          for (final p in _match!.parcels)
            DropdownMenuItem(
              value: p.id,
              child: Text(p.items.join(', '), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => setState(() => _which = v),
      ),
    RadioGroup<String>(
      groupValue: _problem,
      onChanged: (v) => setState(() => _problem = v),
      child: Column(
        children: [
          for (final r in parcelProblems)
            RadioListTile<String>(
              key: Key('parcels-problem-$r'),
              contentPadding: EdgeInsets.zero,
              value: r,
              title: Text(parcelText(context, 'problem.$r')),
            ),
        ],
      ),
    ),
    FFTextField(
      key: const Key('parcels-note'),
      controller: _note,
      label: parcelText(context, 'problem.note'),
      maxLength: 200,
    ),
    ..._errorLine(),
    FFButton(
      key: const Key('parcels-report'),
      label: parcelText(context, 'problem.send'),
      fullWidth: true,
      loading: _busy,
      onPressed: _busy ? null : _report,
    ),
    FFButton(
      label: parcelText(context, 'match.back'),
      variant: FFButtonVariant.ghost,
      onPressed: _busy ? null : _clear,
    ),
  ];
}
