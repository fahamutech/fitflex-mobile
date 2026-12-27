import 'package:flutter/material.dart';

import '../../../shared/api_client.dart';
import '../../../app_scope.dart';
import '../../../shared/components/components.dart';
import '../../../shared/i18n.dart';
import '../../../shared/rewards/partner_redemption.dart';
import '../../../shared/rewards/rewards_flag.dart';
import 'partner_redeem_page.dart';

/// Where the check of a person's right to give rewards at a gym stands.
enum PartnerRedeemAccess { checking, allowed, refused, unknown }

/// D-R130 (M75-D6): nobody reaches the working redeem screen without the
/// right to give rewards at this gym, whichever way they arrive (a menu, a
/// typed or shared address, a restored screen).
///
/// Nothing of the redeem screen is built until the check has passed: no
/// camera is started and no code field exists before then. The check is the
/// device's own view of the account first (no request when that already says
/// no), then the server's answer for THIS gym, and it runs again when the
/// account changes, when the app comes back to the front, when the person
/// picks another gym, and when the server refuses an action. The server
/// stays the authority on every request either way.
class PartnerRedeemGate extends StatefulWidget {
  const PartnerRedeemGate({super.key, required this.gymId, this.pageBuilder});

  final String gymId;

  /// Builds the working screen once access is confirmed (tests replace it).
  final Widget Function(
    BuildContext context,
    String gymId,
    Future<bool> Function(String gymId) authorise,
    VoidCallback onRefused,
  )?
  pageBuilder;

  @override
  State<PartnerRedeemGate> createState() => _PartnerRedeemGateState();
}

class _PartnerRedeemGateState extends State<PartnerRedeemGate>
    with WidgetsBindingObserver {
  late String _gymId = widget.gymId;
  PartnerRedeemAccess _access = PartnerRedeemAccess.checking;
  Listenable? _auth;
  String? _account;
  int _ask = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = AppScope.of(context).auth;
    if (!identical(auth, _auth)) {
      _auth?.removeListener(_onAccount);
      _auth = auth..addListener(_onAccount);
      _account = _accountKey;
      _check();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth?.removeListener(_onAccount);
    super.dispose();
  }

  /// The signed-in account and its permissions, as the device holds them.
  String get _accountKey {
    final u = AppScope.of(context).auth.user;
    return '${u?['id']}|${u?['userType']}|${u?['aclPermissions']}|${u?['gymIds']}';
  }

  void _onAccount() {
    if (!mounted) return;
    final now = _accountKey;
    if (now == _account) return;
    _account = now;
    // Another account or other permissions: start over, with nothing shown.
    setState(() => _access = PartnerRedeemAccess.checking);
    _check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back at the front: a permission may have been taken away meanwhile.
    if (state == AppLifecycleState.resumed && mounted) _check();
  }

  bool get _locallyAllowed =>
      loyaltyPartnerRedemptionEnabled &&
      canRedeemRewards(AppScope.of(context).auth.user);

  /// Asks the server whether this account may give rewards at [gymId].
  /// true = yes, false = refused, null = no answer (offline, server error).
  Future<bool?> _serverAllows(String gymId) async {
    try {
      await AppScope.of(context).api.partnerRedemptions(gymId, limit: 1);
      return true;
    } on ApiException catch (e) {
      if (e.status == 401 || e.status == 403) return false;
      if (e.status == 404 && (e.code == null || e.code == 'feature_disabled')) {
        return false;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _check() async {
    final ask = ++_ask;
    if (!_locallyAllowed) {
      setState(() => _access = PartnerRedeemAccess.refused);
      return;
    }
    final answer = await _serverAllows(_gymId);
    if (!mounted || ask != _ask) return;
    setState(() {
      _access = switch (answer) {
        true => PartnerRedeemAccess.allowed,
        false => PartnerRedeemAccess.refused,
        // No answer: a screen already open stays (the server still refuses
        // every action it must); a screen not yet open stays closed.
        null =>
          _access == PartnerRedeemAccess.allowed
              ? PartnerRedeemAccess.allowed
              : PartnerRedeemAccess.unknown,
      };
    });
  }

  /// The working screen asks before it moves to another gym.
  Future<bool> _authorise(String gymId) async {
    if (!_locallyAllowed) {
      if (mounted) {
        setState(() {
          _gymId = gymId;
          _access = PartnerRedeemAccess.refused;
        });
      }
      return false;
    }
    final answer = await _serverAllows(gymId);
    if (!mounted) return false;
    if (answer == true) {
      _gymId = gymId;
      return true;
    }
    setState(() {
      _gymId = gymId;
      _access = answer == false
          ? PartnerRedeemAccess.refused
          : PartnerRedeemAccess.unknown;
    });
    return false;
  }

  void _refused() {
    if (!mounted) return;
    setState(() => _access = PartnerRedeemAccess.checking);
    _check();
  }

  @override
  Widget build(BuildContext context) {
    if (_access == PartnerRedeemAccess.allowed) {
      final build = widget.pageBuilder;
      return build != null
          ? build(context, _gymId, _authorise, _refused)
          : PartnerRedeemPage(
              gymId: _gymId,
              authorise: _authorise,
              onRefused: _refused,
            );
    }
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('prewards.title'))),
      body: SafeArea(
        child: Center(
          child: switch (_access) {
            PartnerRedeemAccess.checking => const FFSpinner(
              key: Key('prewards-redeem-checking'),
              size: 32,
            ),
            PartnerRedeemAccess.unknown => FFEmptyState(
              key: const Key('prewards-redeem-unknown'),
              icon: Icons.wifi_off,
              title: context.tr('prewards.loadError'),
              action: FFButton(
                label: context.tr('prewards.retry'),
                onPressed: () {
                  setState(() => _access = PartnerRedeemAccess.checking);
                  _check();
                },
              ),
            ),
            _ => FFEmptyState(
              key: const Key('prewards-redeem-no-access'),
              icon: Icons.lock_outline,
              title: context.tr('prewards.noAccess.title'),
              body: context.tr('prewards.noAccess.body'),
            ),
          },
        ),
      ),
    );
  }
}
