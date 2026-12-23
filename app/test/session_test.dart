import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/app_kind.dart';
import 'package:inspecttrail/src/session/profile.dart';
import 'package:inspecttrail/src/session/profile_store.dart';
import 'package:inspecttrail/src/session/session_problem.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'phone/open_phone.dart';

class _FullStore implements ProfileStore {
  @override
  Future<Profile?> read() async => throw Exception('disk is full');

  @override
  Future<void> save(Profile profile) async => throw Exception('disk is full');

  @override
  Future<void> clear() async => throw Exception('disk is full');
}

void main() {
  final email = find.widgetWithText(TextFormField, 'Email');
  final passwordField = find.widgetWithText(TextFormField, 'Password');
  final signInButton = find.byType(FilledButton);

  Future<void> submit(
    WidgetTester tester, {
    String typedEmail = 'ana@demo.test',
    String typedPassword = password,
  }) async {
    await tester.enterText(email, typedEmail);
    await tester.enterText(passwordField, typedPassword);
    await tester.tap(signInButton);
    await tester.pumpAndSettle();
  }

  testWidgets('a technician signs in and signs out', (tester) async {
    final signIn = FakeSignInService();
    await openPhone(
      tester,
      signIn: signIn,
      profile: () => profileOf('technician'),
    );

    await submit(tester, typedEmail: '  ana@demo.test ');
    expect(find.text('Hello, Ana Demo'), findsOneWidget);
    expect(signIn.lastEmail, 'ana@demo.test');

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(email, findsOneWidget);
    expect(signIn.signedIn, isFalse);
  });

  testWidgets('empty fields are not sent', (tester) async {
    final signIn = FakeSignInService();
    await openPhone(
      tester,
      signIn: signIn,
      profile: () => profileOf('technician'),
    );

    await submit(tester, typedEmail: ' ', typedPassword: '');

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(signIn.attempts, 0);
  });

  testWidgets('a wrong password keeps the typed email', (tester) async {
    final signIn = FakeSignInService();
    await openPhone(
      tester,
      signIn: signIn,
      profile: () => profileOf('technician'),
    );

    await submit(tester, typedPassword: 'wrong');

    expect(
      find.text('The email or the password is incorrect.'),
      findsOneWidget,
    );
    expect(find.text('ana@demo.test'), findsOneWidget);
  });

  testWidgets('a double tap sends one request', (tester) async {
    final signIn = FakeSignInService()..hold = Completer<void>();
    await openPhone(
      tester,
      signIn: signIn,
      profile: () => profileOf('technician'),
    );

    await tester.enterText(email, 'ana@demo.test');
    await tester.enterText(passwordField, password);
    await tester.tap(signInButton);
    await tester.tap(signInButton);
    await tester.pump();
    expect(find.text('Signing in…'), findsOneWidget);

    signIn.hold!.complete();
    await tester.pumpAndSettle();
    expect(signIn.attempts, 1);
    expect(find.text('Hello, Ana Demo'), findsOneWidget);
  });

  final refusals = <String, (http.Response, SessionProblem)>{
    'unregistered': (
      refusal(403, 'user_not_registered'),
      SessionProblem.notRegistered,
    ),
    'inactive': (refusal(403, 'user_inactive'), SessionProblem.inactive),
    'supervisor in the phone app': (
      profileOf('supervisor'),
      SessionProblem.wrongRole,
    ),
  };
  for (final MapEntry(key: name, value: (answer, problem))
      in refusals.entries) {
    testWidgets('$name does not enter and leaves no session', (tester) async {
      final signIn = FakeSignInService();
      await openPhone(tester, signIn: signIn, profile: () => answer);

      await submit(tester);

      expect(find.text(problem.message(AppKind.technician)), findsOneWidget);
      expect(signIn.signedIn, isFalse);
    });
  }

  testWidgets('a technician does not enter the panel', (tester) async {
    final signIn = FakeSignInService();
    await openApp(
      tester,
      signIn: signIn,
      api: () => profileOf('technician'),
      kind: AppKind.panel,
    );

    await submit(tester);

    expect(
      find.text(SessionProblem.wrongRole.message(AppKind.panel)),
      findsOneWidget,
    );
    expect(signIn.signedIn, isFalse);
  });

  testWidgets('a kept session opens without typing the password', (
    tester,
  ) async {
    await openPhone(
      tester,
      signIn: FakeSignInService(signedIn: true),
      profile: () => profileOf('technician', name: 'João Demo'),
    );
    expect(find.text('Hello, João Demo'), findsOneWidget);
  });

  testWidgets('a kept session survives an outage', (tester) async {
    final signIn = FakeSignInService(signedIn: true);
    var online = false;
    await openPhone(
      tester,
      signIn: signIn,
      profile: () => online
          ? profileOf('technician')
          : throw http.ClientException('offline'),
    );
    expect(
      find.text('No connection. Check your internet and try again.'),
      findsOneWidget,
    );
    expect(signIn.signedIn, isTrue);

    online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Ana Demo'), findsOneWidget);
  });

  testWidgets('a phone that cannot keep the profile says why', (tester) async {
    final signIn = FakeSignInService();
    await openApp(
      tester,
      signIn: signIn,
      api: () => profileOf('technician'),
      overrides: [profileStoreProvider.overrideWithValue(_FullStore())],
    );
    await submit(tester);
    expect(
      find.text(SessionProblem.storage.message(AppKind.technician)),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(signInButton).onPressed, isNotNull);
    expect(signIn.signedIn, isFalse);
  });

  testWidgets('a kept session that cannot be read can be tried again', (
    tester,
  ) async {
    final signIn = FakeSignInService(signedIn: true);
    await openApp(
      tester,
      signIn: signIn,
      api: () => profileOf('technician'),
      overrides: [profileStoreProvider.overrideWithValue(_FullStore())],
    );
    expect(find.text('Try again'), findsOneWidget);
    expect(signIn.signedIn, isTrue);
  });

  testWidgets('a deactivated account loses the kept session', (tester) async {
    final signIn = FakeSignInService(signedIn: true);
    await openPhone(
      tester,
      signIn: signIn,
      profile: () => refusal(403, 'user_inactive'),
    );
    expect(
      find.text(SessionProblem.inactive.message(AppKind.technician)),
      findsOneWidget,
    );
    expect(signIn.signedIn, isFalse);
  });

  testWidgets('large text fits a small screen', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final signIn = FakeSignInService()..failure = SessionProblem.unavailable;
    await openPhone(
      tester,
      signIn: signIn,
      profile: () => profileOf('technician'),
    );
    await tester.enterText(email, 'ana@demo.test');
    await tester.ensureVisible(passwordField);
    await tester.enterText(passwordField, password);
    await tester.ensureVisible(signInButton);
    await tester.pumpAndSettle();
    await tester.tap(signInButton);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.text(SessionProblem.unavailable.message(AppKind.technician)),
      findsOneWidget,
    );
  });
}
