import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../shared/api_client.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';

/// What a member can say they want at a gym, as the server knows it.
const List<String> listedGymInterests = [
  'fitflex_pass',
  'gym_plans',
  'classes',
  'personal_training',
  'corporate_wellness',
];

/// What can be wrong with a listing, as the server knows it.
const List<String> listedGymReportKinds = [
  'wrong_details',
  'closed',
  'moved',
  'duplicate',
  'other',
];

typedef _Wish = ({List<String> interests, bool notify});

/// "I want this gym on FitFlex" and "something here is wrong", on the page of
/// a listed gym (docs/design/listed-gyms.md). Shows nothing until the server
/// says requests are on, so an older server or a switched-off one leaves the
/// page as it was.
class ListedGymVoice extends StatefulWidget {
  const ListedGymVoice({super.key, required this.gymId});

  final String gymId;

  @override
  State<ListedGymVoice> createState() => _ListedGymVoiceState();
}

class _ListedGymVoiceState extends State<ListedGymVoice> {
  bool _on = false;
  bool _busy = false;
  _Wish? _wish;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(ListedGymVoice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gymId != widget.gymId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  static _Wish _read(Map<dynamic, dynamic> row) => (
    interests: [
      if (row['interests'] is List)
        for (final i in row['interests'] as List)
          if (listedGymInterests.contains(i)) i as String,
    ],
    notify: row['notify'] == true,
  );

  Future<void> _load() async {
    if (!mounted) return;
    final id = widget.gymId;
    try {
      final rows = await AppScope.of(context).api.myGymRequests();
      if (!mounted || id != widget.gymId) return;
      final mine = rows.whereType<Map>().where((r) => r['gymId'] == id);
      setState(() {
        _on = true;
        _wish = mine.isEmpty ? null : _read(mine.first);
      });
    } catch (_) {
      // Off, or not reachable now: the rest of the page is what matters.
      if (mounted && id == widget.gymId) setState(() => _on = false);
    }
  }

  Future<void> _ask() async {
    final picked = await showFFSheet<_Wish>(
      context,
      title: context.tr('listedGym.want.title'),
      child: _WishForm(wish: _wish),
    );
    if (picked == null || !mounted) return;
    final snack = FFSnack.of(context);
    final done = context.tr('listedGym.want.done');
    final failed = context.tr('listedGym.voice.failed');
    setState(() => _busy = true);
    try {
      final answer = await AppScope.of(context).api.requestListedGym(
        widget.gymId,
        interests: picked.interests,
        notify: picked.notify,
      );
      final saved = answer['request'];
      if (mounted) {
        setState(() => _wish = saved is Map ? _read(saved) : picked);
      }
      snack.success(done);
    } catch (_) {
      snack.error(failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _takeBack() async {
    final snack = FFSnack.of(context);
    final done = context.tr('listedGym.want.takenBack');
    final failed = context.tr('listedGym.voice.failed');
    setState(() => _busy = true);
    try {
      await AppScope.of(context).api.withdrawListedGymRequest(widget.gymId);
      if (mounted) setState(() => _wish = null);
      snack.success(done);
    } catch (_) {
      snack.error(failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() async {
    final report = await showFFSheet<({String kind, String message})>(
      context,
      title: context.tr('listedGym.report'),
      child: const _ReportForm(),
    );
    if (report == null || !mounted) return;
    final snack = FFSnack.of(context);
    final done = context.tr('listedGym.report.done');
    final failed = context.tr('listedGym.voice.failed');
    final tooMany = context.tr('listedGym.report.tooMany');
    try {
      await AppScope.of(context).api.reportListedGym(
        widget.gymId,
        kind: report.kind,
        message: report.message,
      );
      snack.success(done);
    } catch (e) {
      snack.error(e is ApiException && e.status == 409 ? tooMany : failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_on) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    final wish = _wish;
    return Column(
      key: const Key('listed-gym-voice'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: FFTokens.spacingMd),
        FFCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(
                  wish == null
                      ? 'listedGym.want.title'
                      : 'listedGym.want.asked',
                ),
                style: tt.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  wish == null
                      ? 'listedGym.want.note'
                      : wish.notify
                      ? 'listedGym.want.willTell'
                      : 'listedGym.want.counted',
                ),
                style: tt.bodySmall?.copyWith(fontSize: 14),
              ),
              const SizedBox(height: FFTokens.spacingMd),
              FFButton(
                key: const Key('listed-gym-ask'),
                label: context.tr(
                  wish == null
                      ? 'listedGym.want.ask'
                      : 'listedGym.want.change',
                ),
                variant: wish == null
                    ? FFButtonVariant.primary
                    : FFButtonVariant.secondary,
                maxLines: 2,
                loading: _busy,
                onPressed: _ask,
              ),
              if (wish != null) ...[
                const SizedBox(height: 4),
                FFButton(
                  key: const Key('listed-gym-take-back'),
                  label: context.tr('listedGym.want.takeBack'),
                  variant: FFButtonVariant.ghost,
                  maxLines: 2,
                  onPressed: _busy ? null : _takeBack,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        FFButton(
          key: const Key('listed-gym-report'),
          label: context.tr('listedGym.report'),
          icon: Icons.flag_outlined,
          variant: FFButtonVariant.ghost,
          maxLines: 2,
          onPressed: _report,
        ),
      ],
    );
  }
}

class _WishForm extends StatefulWidget {
  const _WishForm({this.wish});

  final _Wish? wish;

  @override
  State<_WishForm> createState() => _WishFormState();
}

class _WishFormState extends State<_WishForm> {
  late final Set<String> _picked = {...?widget.wish?.interests};
  // Off unless the member ticks it: being told is their choice.
  late bool _notify = widget.wish?.notify ?? false;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.tr('listedGym.want.what'), style: tt.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final i in listedGymInterests)
              FFFilterChip(
                key: Key('listed-gym-interest-$i'),
                label: context.tr('listedGym.interest.$i'),
                selected: _picked.contains(i),
                tone: FFFilterChipTone.tint,
                selection: FFChipSelection.checkbox,
                onSelected: () => setState(() {
                  if (!_picked.remove(i)) _picked.add(i);
                }),
              ),
          ],
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          key: const Key('listed-gym-notify'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _notify,
          onChanged: (v) => setState(() => _notify = v ?? false),
          title: Text(context.tr('listedGym.want.tellMe')),
        ),
        const SizedBox(height: 8),
        FFButton(
          key: const Key('listed-gym-ask-send'),
          label: context.tr('listedGym.voice.send'),
          fullWidth: true,
          onPressed: () => Navigator.of(context).pop<_Wish>((
            interests: [
              for (final i in listedGymInterests)
                if (_picked.contains(i)) i,
            ],
            notify: _notify,
          )),
        ),
      ],
    );
  }
}

class _ReportForm extends StatefulWidget {
  const _ReportForm();

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _message = TextEditingController();
  String? _kind;
  bool _needsWords = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _send() {
    final kind = _kind;
    if (kind == null) return;
    final message = _message.text.trim();
    if (kind == 'other' && message.isEmpty) {
      setState(() => _needsWords = true);
      return;
    }
    Navigator.of(context).pop((kind: kind, message: message));
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final k in listedGymReportKinds)
        FFChoiceTile(
          key: Key('listed-gym-report-$k'),
          title: context.tr('listedGym.report.$k'),
          selected: _kind == k,
          minHeight: 48,
          onSelected: () => setState(() {
            _kind = k;
            _needsWords = false;
          }),
        ),
      const SizedBox(height: 8),
      FFTextField(
        key: const Key('listed-gym-report-message'),
        controller: _message,
        label: context.tr('listedGym.report.message'),
        maxLines: 3,
        minLines: 2,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        errorText: _needsWords
            ? context.tr('listedGym.report.needsWords')
            : null,
      ),
      const SizedBox(height: 8),
      FFButton(
        key: const Key('listed-gym-report-send'),
        label: context.tr('listedGym.voice.send'),
        fullWidth: true,
        onPressed: _kind == null ? null : _send,
      ),
    ],
  );
}
