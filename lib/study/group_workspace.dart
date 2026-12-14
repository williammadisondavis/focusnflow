import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../backend/app_backend.dart';
import 'messages_screen.dart';
import 'sessions_screen.dart';
import '../timer/timer_screen.dart';

class GroupWorkspace extends StatelessWidget {
  const GroupWorkspace({
    super.key,
    required this.groupId,
    required this.uid,
    this.initialTab = 0,
  });
  final int initialTab;
  final String groupId;
  final String uid;
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: AppBackend.firestore
          .doc('groups/$groupId/members/$uid')
          .snapshots(),
      builder: (context, membership) {
        if (membership.hasError ||
            (membership.hasData && !membership.data!.exists)) {
          return Scaffold(
            appBar: AppBar(title: const Text('Study group')),
            body: const Center(
              child: Text('Current group membership is required.'),
            ),
          );
        }
        if (!membership.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return DefaultTabController(
          initialIndex: initialTab,
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Study group'),
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Chat'),
                  Tab(text: 'Sessions'),
                  Tab(text: 'Timer'),
                  Tab(text: 'Alerts'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                MessagesScreen(groupId: groupId, uid: uid),
                SessionsScreen(
                  groupId: groupId,
                  uid: uid,
                  owner: membership.data!.data()?['role'] == 'owner',
                ),
                TimerScreen(
                  groupId: groupId,
                  owner: membership.data!.data()?['role'] == 'owner',
                ),
                GroupAlerts(groupId: groupId, uid: uid),
              ],
            ),
          ),
        );
      },
    );
  }
}

class GroupAlerts extends StatelessWidget {
  const GroupAlerts({super.key, required this.groupId, required this.uid});
  final String groupId;
  final String uid;
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: AppBackend.firestore
          .collection('notifications')
          .where('recipientUid', isEqualTo: uid)
          .where('groupId', isEqualTo: groupId)
          .orderBy('createdAt', descending: true)
          .limit(30)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Alerts could not load. Check access, indexes and connection.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No group alerts yet.'));
        }
        return ListView(
          children: snapshot.data!.docs
              .map(
                (doc) => ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: Text(
                    doc.data()['type'] == 'message'
                        ? 'New group message'
                        : 'New session proposal or revision',
                  ),
                  subtitle: const Text(
                    'Open Chat or Sessions to review the update.',
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}
