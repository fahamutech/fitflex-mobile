// D-R76: a UAT device build is marked on screen and refuses to start unless it
// is isolated from production (its own backend and its own Firebase project).
// Production builds never set UAT_BUILD, so none of this applies to them.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// `--dart-define=UAT_BUILD=true` (set only by the UAT workflow).
const bool kUatBuild = bool.fromEnvironment('UAT_BUILD');

/// The production Firebase project and API; a UAT build must use neither.
const String kProductionFirebaseProject = 'fitflex-af-pilot';

/// Why this UAT build must not run, or null when it is isolated.
/// [apiBase] is the API the app will call; [firebaseProject] the Firebase
/// project it will sign in to; [liveApiBase] the production API.
String? uatIsolationProblem({
  required bool uatBuild,
  required String apiBase,
  required String firebaseProject,
  required String liveApiBase,
}) {
  if (!uatBuild) return null;
  String norm(String s) =>
      s.trim().replaceAll(RegExp(r'/+$'), '').toLowerCase();
  if (norm(apiBase) == norm(liveApiBase) || apiBase.trim().isEmpty) {
    return 'api';
  }
  if (firebaseProject.trim().isEmpty ||
      firebaseProject.trim() == kProductionFirebaseProject) {
    return 'firebase';
  }
  return null;
}

/// D-R76: the backend must declare itself UAT (`GET /health` →
/// `"environment": "uat"`). Anything else — no answer, another label, no label
/// — means isolation cannot be established, and the UAT build does not start.
Future<bool> uatBackendDeclaresUat(
  String apiBase, {
  http.Client? client,
  Duration timeout = const Duration(seconds: 8),
}) async {
  final c = client ?? http.Client();
  try {
    final base = apiBase.trim().replaceAll(RegExp(r'/+$'), '');
    final res = await c.get(Uri.parse('$base/health')).timeout(timeout);
    if (res.statusCode != 200) return false;
    final body = jsonDecode(res.body);
    return body is Map && body['environment'] == 'uat';
  } catch (_) {
    return false;
  } finally {
    if (client == null) c.close();
  }
}

/// A corner ribbon on every screen of a UAT build (not translated: "UAT" is a
/// marker for testers, the same in English and Swahili).
class UatMark extends StatelessWidget {
  const UatMark({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => !kUatBuild
      ? child
      : Banner(
          key: const Key('uat-mark'),
          message: 'UAT',
          location: BannerLocation.topStart,
          color: const Color(0xFFB45309),
          child: child,
        );
}

/// Shown instead of the app when a UAT build is not isolated.
class UatRefusedApp extends StatelessWidget {
  const UatRefusedApp({super.key, required this.problem});
  final String problem;
  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            // Testers only; English + Swahili side by side (draft, review).
            'UAT build stopped: it is not isolated from production ($problem).\n\n'
            'Programu ya UAT imesimamishwa: haijatenganishwa na mfumo halisi ($problem).',
            key: const Key('uat-refused'),
          ),
        ),
      ),
    ),
  );
}
