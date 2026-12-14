import 'package:flutter/material.dart';

import 'auth/auth_repository.dart';
import 'auth/auth_screens.dart';
import 'home/home_screen.dart';
import 'access/campus_gate.dart';
import 'backend/app_backend.dart';
import 'services/live_services.dart';

class FocusNFlowApp extends StatelessWidget {
  const FocusNFlowApp({
    super.key,
    required this.repository,
    this.enforceCampusAccess = false,
  });
  final bool enforceCampusAccess;
  final AuthRepository repository;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: LiveServices.seasonal,
      builder: (context, seasonal, child) => MaterialApp(
        title: 'FocusNFlow',
        builder: AppBackend.local
            ? (context, child) => Banner(
                message: 'LOCAL DEMO',
                location: BannerLocation.topEnd,
                child: child!,
              )
            : null,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: seasonal ? Colors.indigo : Colors.teal,
          ),
          useMaterial3: true,
        ),
        home: AuthGate(
          repository: repository,
          enforceCampusAccess: enforceCampusAccess,
        ),
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.repository,
    required this.enforceCampusAccess,
  });
  final bool enforceCampusAccess;
  final AuthRepository repository;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<AuthAccount?> _changes = widget.repository.changes;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthAccount?>(
      stream: _changes,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text(
                'Unable to read account state. Restart the app to retry.',
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final account = snapshot.data;
        if (account == null) {
          return SignInScreen(repository: widget.repository);
        }
        if (!account.verified) {
          return VerificationScreen(
            repository: widget.repository,
            account: account,
          );
        }
        if (widget.enforceCampusAccess) {
          return CampusGate(
            key: ValueKey(account.uid),
            repository: widget.repository,
            account: account,
          );
        }
        return HomeScreen(repository: widget.repository, account: account);
      },
    );
  }
}
