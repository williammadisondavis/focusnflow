import 'package:flutter/material.dart';

import 'app.dart';
import 'auth/auth_repository.dart';
import 'backend/app_backend.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FirebaseStartup());
}

class FirebaseStartup extends StatefulWidget {
  const FirebaseStartup({super.key});
  @override
  State<FirebaseStartup> createState() => _FirebaseStartupState();
}

class _FirebaseStartupState extends State<FirebaseStartup> {
  late Future<AuthRepository> _startup = _initialize();

  Future<AuthRepository> _initialize() async {
    await AppBackend.initialize();
    return FirebaseAuthRepository(AppBackend.auth);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AuthRepository>(
      future: _startup,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return FocusNFlowApp(
            repository: snapshot.data!,
            enforceCampusAccess: true,
          );
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: Center(
              child: snapshot.hasError
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Firebase could not start. Check the app configuration and connection.',
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => setState(() {
                              _startup = _initialize();
                            }),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        );
      },
    );
  }
}
