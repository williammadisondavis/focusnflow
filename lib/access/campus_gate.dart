import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../backend/app_backend.dart';

import 'package:flutter/services.dart';

import '../auth/auth_repository.dart';
import '../home/home_screen.dart';

class CampusGate extends StatefulWidget {
  const CampusGate({
    super.key,
    required this.repository,
    required this.account,
  });
  final AuthRepository repository;
  final AuthAccount account;
  @override
  State<CampusGate> createState() => _CampusGateState();
}

class _CampusGateState extends State<CampusGate> {
  late Future<bool> _access = _check();
  String? _message;

  Future<bool> _check() async {
    final account = widget.account;
    if (!account.verified) {
      return false;
    }
    final domain = account.email.split('@').last.toLowerCase();
    if (domain == 'gsu.edu' || domain == 'student.gsu.edu') {
      return true;
    }
    final document = await AppBackend.firestore
        .collection('campusAccess')
        .doc(account.uid)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 12));
    return document.data()?['approved'] == true;
  }

  Future<void> _signOut() async {
    try {
      await widget.repository.signOut();
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Sign out failed. Please retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _access,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.data == true) {
          return HomeScreen(
            repository: widget.repository,
            account: widget.account,
            enablePreferences: true,
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Campus access')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  snapshot.hasError
                      ? 'Unable to check access'
                      : 'Campus or approved demo account required',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Verified gsu.edu and student.gsu.edu accounts qualify. Other verified accounts need explicit administrator approval for the demo. Students cannot approve themselves.',
                ),
                const SizedBox(height: 16),
                Text(widget.account.email),
                const SizedBox(height: 12),
                const Text('Account UID for administrator approval:'),
                SelectableText(widget.account.uid),
                TextButton(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: widget.account.uid),
                    );
                  },
                  child: const Text('Copy UID'),
                ),
                if (_message != null) Text(_message!),
                if (snapshot.hasError)
                  const Text(
                    'Check your connection and deployed Firestore rules, then retry.',
                  ),
                FilledButton(
                  onPressed: () => setState(() {
                    _access = _check();
                  }),
                  child: const Text('Check access again'),
                ),
                TextButton(onPressed: _signOut, child: const Text('Sign out')),
              ],
            ),
          ),
        );
      },
    );
  }
}
