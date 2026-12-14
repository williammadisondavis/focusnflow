import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusnflow/app.dart';
import 'package:focusnflow/auth/auth_repository.dart';

class FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AuthAccount?>.broadcast();
  int signInCalls = 0;
  int registerCalls = 0;
  bool failSignIn = false;
  @override
  Stream<AuthAccount?> get changes => _controller.stream;
  void emit(AuthAccount? account) => _controller.add(account);
  Future<void> dispose() => _controller.close();
  @override
  Future<void> signIn(String email, String password) async {
    signInCalls++;
    if (failSignIn) {
      throw const AuthFailure(
        'Unable to connect. Check your internet and try again.',
      );
    }
    emit(
      const AuthAccount(uid: 'demo', email: 'demo@example.com', verified: true),
    );
  }

  @override
  Future<void> register(String email, String password) async {
    registerCalls++;
  }

  @override
  Future<void> signInWithGoogle() async {}
  @override
  Future<void> resetPassword(String email) async {}
  @override
  Future<void> sendVerification() async {}
  @override
  Future<void> refreshAccount() async {}
  @override
  Future<void> signOut() async {
    emit(null);
  }
}

Future<void> mount(WidgetTester tester, FakeAuthRepository repository) async {
  await tester.pumpWidget(FocusNFlowApp(repository: repository));
  repository.emit(null);
  await tester.pumpAndSettle();
}

void main() {
  late FakeAuthRepository repository;
  setUp(() {
    repository = FakeAuthRepository();
  });
  tearDown(() async {
    await repository.dispose();
  });

  testWidgets('Signed out users cannot reach study navigation', (tester) async {
    await mount(tester, repository);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Invalid email and short password never call Firebase adapter', (
    tester,
  ) async {
    await mount(tester, repository);
    await tester.enterText(find.byType(TextFormField).at(0), 'invalid');
    await tester.enterText(find.byType(TextFormField).at(1), '12345');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
    expect(repository.signInCalls, 0);
  });

  testWidgets('Unverified users stay behind verification gate', (tester) async {
    await mount(tester, repository);
    repository.emit(
      const AuthAccount(
        uid: 'demo',
        email: 'demo@example.com',
        verified: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets(
    'Six-character boundary signs in; tabs work; sign out removes access',
    (tester) async {
      await mount(tester, repository);
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'demo@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), '123456');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(repository.signInCalls, 1);
      for (final icon in [
        Icons.meeting_room_outlined,
        Icons.groups_outlined,
        Icons.calendar_month_outlined,
        Icons.home_outlined,
        Icons.person_outline,
      ]) {
        await tester.tap(find.byIcon(icon));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    },
  );

  testWidgets('Network failure remains signed out and allows retry', (
    tester,
  ) async {
    repository.failSignIn = true;
    await mount(tester, repository);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'demo@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(
      find.text('Unable to connect. Check your internet and try again.'),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsNothing);
    repository.failSignIn = false;
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('Mismatched confirmation blocks registration', (tester) async {
    await mount(tester, repository);
    await tester.ensureVisible(find.text('Need an account? Register'));
    await tester.tap(find.text('Need an account? Register'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'demo@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.enterText(find.byType(TextFormField).at(2), 'different');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords must match.'), findsOneWidget);
    expect(repository.registerCalls, 0);
  });
}
