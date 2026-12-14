import 'package:flutter/material.dart';

import '../auth/auth_repository.dart';
import '../profile/preferences_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.account,
    this.enablePreferences = false,
  });
  final bool enablePreferences;
  final AuthRepository repository;
  final AuthAccount account;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _signingOut = false;
  String? _error;
  static const _titles = ['Home', 'Rooms', 'Groups', 'Planner', 'Profile'];
  static const _descriptions = [
    'Find a room, organize a study group, and plan your next session.',
    'Discover rooms by capacity and amenities. Occupancy will use a clearly labeled simulated campus feed.',
    'Create course groups, chat with members, schedule sessions, and share a focus timer.',
    'Plan study tasks around deadlines and availability, with reasons for each recommendation.',
    'Manage your account, courses, availability, and profile image.',
  ];

  Future<void> _signOut() async {
    setState(() {
      _signingOut = true;
      _error = null;
    });
    try {
      await widget.repository.signOut();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to sign out. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _signingOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('FocusNFlow')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              _titles[_selectedIndex],
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            Text(_descriptions[_selectedIndex]),
            const SizedBox(height: 24),
            if (_selectedIndex == 4) ...[
              Text('Email: ${widget.account.email}'),
              const Text('Email verified'),
              if (widget.enablePreferences) ...[
                const Text('Campus or administrator-approved demo access'),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) =>
                          PreferencesScreen(uid: widget.account.uid),
                    ),
                  ),
                  child: const Text('Edit study preferences'),
                ),
              ],
              const SizedBox(height: 16),
              if (_error != null) Text(_error!),
              FilledButton(
                onPressed: _signingOut ? null : _signOut,
                child: Text(_signingOut ? 'Signing out...' : 'Sign out'),
              ),
            ],
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Development preview\n\nAuthentication is connected. '
                  'Campus access and private preferences are connected. Room, group, and planner features are still being built.',
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() {
          _selectedIndex = index;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.meeting_room_outlined),
            label: 'Rooms',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            label: 'Groups',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Planner',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
