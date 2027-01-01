import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_scope.dart';
import '../../../shared/activity/activity.dart';
import '../../../shared/activity/strava_flag.dart';
import '../../../shared/api_client.dart';
import '../../../shared/api_error_message.dart';
import '../../../shared/components/components.dart';
import '../../../shared/design_tokens.dart';
import '../../../shared/i18n.dart';

/// Opens a page outside the app. Replaced in tests.
@visibleForTesting
Future<bool> Function(Uri uri) openStravaPage = (uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Only ever Strava's own site, whatever the server answered.
Uri? stravaPage(Object? url) {
  final uri = Uri.tryParse(url?.toString() ?? '');
  return uri != null && uri.scheme == 'https' && uri.host == 'www.strava.com'
      ? uri
      : null;
}

Future<void> _open(BuildContext context, Object? url) async {
  final snack = FFSnack.of(context);
  final failed = context.tr('strava.openFailed');
  final uri = stravaPage(url);
  var ok = false;
  try {
    ok = uri != null && await openStravaPage(uri);
  } catch (_) {}
  if (!ok) snack.error(failed);
}

enum _RunState { none, processing, sent }

/// On a recorded run: connect Strava, send the run there, or that it is there.
/// Hidden with the switch off, here or on the server, and for anything
/// FitFlex did not record itself.
class StravaRunTile extends StatefulWidget {
  const StravaRunTile({super.key, required this.activity});

  final Activity activity;

  @override
  State<StravaRunTile> createState() => _StravaRunTileState();
}

class _StravaRunTileState extends State<StravaRunTile>
    with WidgetsBindingObserver {
  bool _shown = false;
  bool _connected = false;
  bool _busy = false;
  _RunState _state = _RunState.none;
  String? _url;
  bool _started = false;

  bool get _offered =>
      stravaSendOn &&
      widget.activity.source == ActivitySource.fitflex &&
      widget.activity.hasRoute &&
      !widget.activity.isSample;

  @override
  void initState() {
    super.initState();
    if (_offered) WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || !_offered) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from Strava's page: see what the member answered there.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (!_connected || _state == _RunState.processing)) {
      _load();
    }
  }

  void _take(Map<String, dynamic> res) {
    _state = switch (res['state']) {
      'sent' => _RunState.sent,
      'processing' => _RunState.processing,
      _ => _RunState.none,
    };
    final url = stravaPage(res['url']);
    if (url != null) _url = '$url';
  }

  Future<void> _load() async {
    if (_busy) return;
    try {
      final res = await AppScope.of(
        context,
      ).api.runOnStrava(widget.activity.id);
      if (!mounted || _busy) return;
      setState(() {
        _shown = true;
        _connected = res['connected'] == true;
        _take(res);
      });
    } catch (_) {
      // Off on the server, or offline: leave it as it was.
    }
  }

  Future<void> _connect() async {
    final api = AppScope.of(context).api;
    final snack = FFSnack.of(context);
    final locale = FFLocaleScope.of(context);
    setState(() => _busy = true);
    try {
      final res = await api.connectStrava(web: kIsWeb);
      if (mounted) await _open(context, res['url']);
    } catch (e) {
      snack.error(errorMessage(locale, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final api = AppScope.of(context).api;
    final snack = FFSnack.of(context);
    final locale = FFLocaleScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('strava.confirmTitle')),
        content: Text(context.tr('strava.confirmBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('strava.cancel')),
          ),
          TextButton(
            key: const Key('strava-send-yes'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('strava.confirm')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final res = await api.sendRunToStrava(widget.activity.id);
      if (!mounted) return;
      setState(() => _take(res));
      if (_state == _RunState.sent) snack.success(locale.t('strava.sentToast'));
    } catch (e) {
      final code = e is ApiException ? e.code : null;
      if (mounted && code == 'strava_reconnect') {
        setState(() => _connected = false);
      }
      snack.error(switch (code) {
        'strava_reconnect' => locale.t('strava.reconnect'),
        'strava_rejected' => locale.t('strava.rejected'),
        'strava_busy' || 'strava_unavailable' => locale.t('strava.later'),
        _ => errorMessage(locale, e),
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_offered || !_shown) return const SizedBox.shrink();
    final url = _url;
    final (icon, title, body, onTap) = switch (_state) {
      _RunState.sent => (
        Icons.check_circle_outline,
        'strava.sent',
        url == null ? 'strava.sentBody' : 'strava.view',
        url == null ? null : () => _open(context, url),
      ),
      _RunState.processing => (
        Icons.hourglass_empty,
        'strava.processing',
        'strava.processingBody',
        _load,
      ),
      _RunState.none when _connected => (
        Icons.ios_share,
        'strava.send',
        'strava.sendBody',
        _send,
      ),
      _RunState.none => (
        Icons.link,
        'strava.connect',
        'strava.connectBody',
        _connect,
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: FFTokens.spacingSm),
      child: FFActionTile(
        key: const Key('strava-run'),
        icon: icon,
        title: context.tr(title),
        subtitle: context.tr(body),
        trailing: _busy
            ? const FFSpinner(size: 20)
            : onTap == null
            ? const SizedBox.shrink()
            : null,
        onTap: _busy ? null : onTap ?? () {},
      ),
    );
  }
}

/// Settings → Privacy & data: stop sending to Strava. Shows only while it is
/// connected; connecting happens on a run, where it is needed.
class StravaPrivacyTile extends StatefulWidget {
  const StravaPrivacyTile({super.key});

  @override
  State<StravaPrivacyTile> createState() => _StravaPrivacyTileState();
}

class _StravaPrivacyTileState extends State<StravaPrivacyTile> {
  bool _connected = false;
  bool _busy = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || !stravaSendOn) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await AppScope.of(context).api.stravaStatus();
      if (mounted) setState(() => _connected = res['connected'] == true);
    } catch (_) {
      // Off on the server, or offline: nothing to show.
    }
  }

  Future<void> _stop() async {
    final api = AppScope.of(context).api;
    final snack = FFSnack.of(context);
    final locale = FFLocaleScope.of(context);
    setState(() => _busy = true);
    try {
      await api.disconnectStrava();
      if (mounted) setState(() => _connected = false);
      snack.success(locale.t('strava.stopped'));
    } catch (e) {
      snack.error(errorMessage(locale, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!stravaSendOn || !_connected) return const SizedBox.shrink();
    return FFCard(
      margin: const EdgeInsets.only(top: FFTokens.spacingMd),
      child: SwitchListTile(
        key: const Key('strava-switch'),
        contentPadding: EdgeInsets.zero,
        value: true,
        title: Text(context.tr('strava.switchTitle')),
        subtitle: Text(context.tr('strava.switchBody')),
        onChanged: _busy ? null : (_) => _stop(),
      ),
    );
  }
}
