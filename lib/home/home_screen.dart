import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../auth/auth_repository.dart';
import '../backend/app_backend.dart';
import '../profile/preferences_screen.dart';
import '../rooms/rooms_screen.dart';
import '../groups/groups_screen.dart';
import '../planner/planner_screen.dart';
import '../profile/service_settings.dart';
import '../services/live_services.dart';
import '../study/group_workspace.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.account,
    this.enablePreferences = false,
  });
  final AuthRepository repository;
  final AuthAccount account;
  final bool enablePreferences;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  LiveSession? _live;
  @override
  void initState() {
    super.initState();
    if (widget.enablePreferences && !AppBackend.local) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _live = LiveSession(
            widget.account.uid,
            onNotice: _notice,
            onOpen: _openPushGroup,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _live?.dispose();
    super.dispose();
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _openPushGroup(String groupId, int tab) async {
    try {
      final membership = await AppBackend.firestore
          .doc('groups/$groupId/members/${widget.account.uid}')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 10));
      if (!membership.exists) {
        _notice('You no longer have access to that group.');
        return;
      }
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => GroupWorkspace(
              groupId: groupId,
              uid: widget.account.uid,
              initialTab: tab,
            ),
          ),
        );
      }
    } catch (_) {
      _notice(
        'Could not verify notification access. Reconnect and open the group manually.',
      );
    }
  }

  int _selectedIndex = 0;
  bool _busy = false;
  String? _error;
  Future<void> _signOut() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.signOut();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to sign out. Please retry.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (widget.enablePreferences && _selectedIndex == 1) {
      body = RoomsScreen(uid: widget.account.uid);
    } else if (widget.enablePreferences && _selectedIndex == 2) {
      body = GroupsScreen(uid: widget.account.uid);
    } else if (widget.enablePreferences && _selectedIndex == 3) {
      body = PlannerScreen(uid: widget.account.uid);
    } else {
      final title = [
        'Home',
        'Rooms',
        'Groups',
        'Planner',
        'Profile',
      ][_selectedIndex];
      body = ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          if (_selectedIndex == 0) ...[
            const Text(
              'Find a room, organize a study group, and plan your next session.',
            ),
            const SizedBox(height: 16),
            const Text(
              'Rooms: filter the demo floor plan and inspect occupancy reports.',
            ),
            const Text(
              'Groups: create or join a group for one of your saved courses.',
            ),
            const Text('Profile: edit courses and weekly availability.'),
          ],
          if (_selectedIndex == 3)
            const Text('The study planner is coming in a later milestone.'),
          if (_selectedIndex == 4) ...[
            Text('Email: ${widget.account.email}'),
            const Text('Email verified'),
            if (widget.enablePreferences)
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) =>
                        PreferencesScreen(uid: widget.account.uid),
                  ),
                ),
                child: const Text('Edit study preferences'),
              ),
            if (_error != null) Text(_error!),
            FilledButton(
              onPressed: _busy ? null : _signOut,
              child: const Text('Sign out'),
            ),
          ],
          if (_selectedIndex == 4 && widget.enablePreferences)
            ServiceSettings(uid: widget.account.uid),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                AppBackend.local
                    ? 'Local demo: separate accounts and data. Room occupancy is simulated.'
                    : 'Room occupancy is simulated. The shared study backend is being tested locally before deployment.',
              ),
            ),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('FocusNFlow')),
      body: SafeArea(child: body),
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
