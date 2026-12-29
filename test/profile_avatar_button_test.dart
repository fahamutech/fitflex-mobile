// The round Profile button in the light system's app bar shows the member's
// own photo, the one Profile shows. The initial stays for a member without a
// photo, while the photo loads and when it can't be drawn.

import 'dart:convert';

import 'package:fitflexmobile/app_scope.dart';
import 'package:fitflexmobile/screens/member/member_shell.dart';
import 'package:fitflexmobile/screens/member/widgets/profile_avatar_button.dart';
import 'package:fitflexmobile/shared/api_client.dart';
import 'package:fitflexmobile/shared/auth_state.dart';
import 'package:fitflexmobile/shared/design_tokens.dart';
import 'package:fitflexmobile/shared/i18n.dart';
import 'package:fitflexmobile/shared/light_system_flag.dart';
import 'package:fitflexmobile/shared/models.dart';
import 'package:fitflexmobile/shared/theme_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _png1 =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGM4YaMBAAL8AS3/gzpXAAAAAElFTkSuQmCC';
const _png2 =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGPQsDkBAAG8AS2dTWR6AAAAAElFTkSuQmCC';

/// Starts like a JPEG, so it passes the source check, then can't be decoded.
final _brokenJpeg =
    'data:image/jpeg;base64,${base64Encode([0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10, 0x4A, 0x46])}';

final _button = find.byKey(const Key('member-nav-profile'));
Finder _in(Finder f) => find.descendant(of: _button, matching: f);

/// The photo itself is on screen (its first frame is drawn).
final _photo = _in(find.byType(RawImage));

MemberMeResponse _me({String? name = 'Chollo Test', String? photo}) =>
    MemberMeResponse.fromJson({
      'user': {'id': 'm1', 'displayName': name, 'photoUrl': photo},
    });

/// Lets a photo decode (or fail to), then draws the result.
Future<void> _decode(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

Future<void> _pump(
  WidgetTester tester,
  MemberData data, {
  Map<String, dynamic>? stored,
  bool dark = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final api = ApiClient(baseUrl: 'http://fixtures.local');
  final auth = AuthState(api);
  if (stored != null) await auth.signIn('t', stored);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => MemberDataScope(
          data: data,
          child: Scaffold(
            appBar: AppBar(actions: const [ProfileAvatarButton()]),
          ),
        ),
      ),
      GoRoute(
        path: '/member/profile',
        builder: (_, _) => const Scaffold(body: Text('profile page')),
      ),
    ],
  );
  await tester.pumpWidget(
    AppScope(
      api: api,
      auth: auth,
      child: FFLocaleScope(
        notifier: FFLocale(),
        child: MaterialApp.router(
          theme: dark ? buildDarkTheme() : buildTheme(),
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('a member with a photo sees it ($mode)', (tester) async {
      await _pump(tester, MemberData()..me = _me(photo: _png1), dark: dark);
      await _decode(tester);
      expect(_photo, findsOneWidget);
      expect(_in(find.text('C')), findsNothing);
      expect(tester.getSize(_photo), const Size(40, 40));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a member without a photo keeps the initial ($mode)', (
      tester,
    ) async {
      for (final photo in [null, '', ' ']) {
        await _pump(tester, MemberData()..me = _me(photo: photo), dark: dark);
        await _decode(tester);
        expect(_in(find.text('C')), findsOneWidget, reason: '"$photo"');
        expect(_photo, findsNothing);
        final avatar = tester.widget<CircleAvatar>(
          _in(find.byType(CircleAvatar)),
        );
        expect(avatar.backgroundColor, dark ? FFTokens.volt : FFTokens.ink);
        expect(avatar.foregroundColor, dark ? FFTokens.onVolt : FFTokens.volt);
      }
    });
  }

  testWidgets('no name and no photo: the person icon', (tester) async {
    await _pump(tester, MemberData()..me = _me(name: null));
    expect(_in(find.byIcon(Icons.person)), findsOneWidget);
  });

  testWidgets('the initial stands in while the photo loads', (tester) async {
    await _pump(tester, MemberData()..me = _me(photo: _png1));
    expect(_in(find.text('C')), findsOneWidget);
    await _decode(tester);
    expect(_in(find.text('C')), findsNothing);
    expect(_photo, findsOneWidget);
  });

  testWidgets('a photo that can\'t be drawn falls back to the initial', (
    tester,
  ) async {
    for (final photo in [
      _brokenJpeg,
      'https://elsewhere.example/me.jpg', // not an allowed host
      'http://fixtures.local/storage/c1/gone.jpg', // the test client says 400
    ]) {
      await _pump(tester, MemberData()..me = _me(photo: photo));
      await _decode(tester);
      expect(_in(find.text('C')), findsOneWidget, reason: photo);
      expect(_photo, findsNothing, reason: photo);
      expect(tester.takeException(), isNull, reason: photo);
    }
  });

  testWidgets('it follows a photo added, changed or broken on Profile', (
    tester,
  ) async {
    final data = MemberData()..me = _me();
    await _pump(tester, data);
    expect(_in(find.text('C')), findsOneWidget);

    // Profile does this after a save.
    data.update((d) => d.me = _me(photo: _png1));
    await tester.pump();
    await _decode(tester);
    expect(_photo, findsOneWidget);
    final first = tester.widget<RawImage>(_photo).image!;

    data.update((d) => d.me = _me(photo: _png2));
    await tester.pump();
    await _decode(tester);
    expect(_photo, findsOneWidget);
    final second = tester.widget<RawImage>(_photo).image!;
    expect(second.isCloneOf(first), isFalse);

    data.update((d) => d.me = _me(name: 'Asha', photo: _brokenJpeg));
    await tester.pump();
    await _decode(tester);
    expect(_in(find.text('A')), findsOneWidget);
    expect(_photo, findsNothing);
  });

  testWidgets('before the profile loads it uses the stored session', (
    tester,
  ) async {
    final data = MemberData();
    await _pump(
      tester,
      data,
      stored: {
        'id': 'm1',
        'userType': 'member',
        'displayName': 'Chollo Test',
        'photoUrl': _png1,
      },
    );
    await _decode(tester);
    expect(_photo, findsOneWidget);

    // The loaded profile wins, also when it has no photo.
    data.update((d) => d.me = _me());
    await tester.pump();
    expect(_photo, findsNothing);
    expect(_in(find.text('C')), findsOneWidget);
  });

  testWidgets('it keeps its label and still opens Profile', (tester) async {
    await _pump(tester, MemberData()..me = _me(photo: _png1));
    await _decode(tester);
    final context = tester.element(_button);
    expect(
      tester.widget<IconButton>(_button).tooltip,
      context.tr('member.profile'),
    );
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(find.text('profile page'), findsOneWidget);
  });

  testWidgets(
    'the member app bar shows the photo in the light system',
    skip: !kLightSystemUi,
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = _PhotoApi();
      final auth = AuthState(api);
      await auth.setRole('member');
      final router = GoRouter(
        initialLocation: '/member',
        routes: [
          ShellRoute(
            builder: (_, state, child) =>
                MemberShell(state: state, child: child),
            routes: [
              GoRoute(path: '/member', builder: (_, _) => const SizedBox()),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        AppScope(
          api: api,
          auth: auth,
          child: ThemeScope(
            notifier: ThemeNotifier(),
            child: FFLocaleScope(
              notifier: FFLocale(),
              child: MaterialApp.router(
                theme: buildTheme(),
                routerConfig: router,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _decode(tester);
      expect(_photo, findsOneWidget);
      expect(_in(find.text('C')), findsNothing);
    },
  );
}

class _PhotoApi extends ApiClient {
  _PhotoApi() : super(baseUrl: 'http://fixtures.local');

  @override
  Future<Map<String, dynamic>> me() async => {
    'user': {
      'id': 'm1',
      'displayName': 'Chollo Test',
      'photoUrl': _png1,
      'onboardingCompleted': true,
    },
  };
}
