import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../backend/app_backend.dart';
import '../backend/campus_api.dart';
import '../profile/preferences.dart';
import '../study/group_workspace.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key, required this.uid});
  final String uid;
  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  String? _course;
  bool _busy = false;
  String? _message;
  late final _preferences = AppBackend.firestore
      .doc('users/${widget.uid}/private/preferences')
      .snapshots();

  Future<void> _perform(String name, Map<String, dynamic> data) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = await campusCall(name, data);
    if (mounted) {
      setState(() {
        _busy = false;
        _message = error ?? 'Group updated.';
      });
    }
  }

  Future<void> _create(String courseId) async {
    final name = TextEditingController();
    final capacity = TextEditingController(text: '4');
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create course group'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Group name'),
            ),
            TextField(
              controller: capacity,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Capacity (2–12, including owner)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              'name': name.text.trim(),
              'capacity': int.tryParse(capacity.text),
              'courseId': courseId,
            }),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    // Dialog route animations may still reference its controllers briefly.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    name.dispose();
    capacity.dispose();
    if (values != null && mounted) {
      await _perform('createGroup', values);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _preferences,
      builder: (context, preferences) {
        if (preferences.hasError) {
          return const Center(
            child: Text('Preferences could not load. Check access and retry.'),
          );
        }
        if (!preferences.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final selected = (preferences.data!.data()?['courseIds'] as List? ?? [])
            .cast<String>()
            .where(demoCourses.containsKey)
            .toList();
        if (selected.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Choose and save courses in Profile → Edit study preferences first.',
              ),
            ),
          );
        }
        final course = selected.contains(_course) ? _course! : selected.first;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Course groups',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            DropdownButtonFormField<String>(
              key: ValueKey(course),
              initialValue: course,
              items: selected
                  .map(
                    (id) => DropdownMenuItem(
                      value: id,
                      child: Text(demoCourses[id]!),
                    ),
                  )
                  .toList(),
              onChanged: _busy
                  ? null
                  : (value) => setState(() {
                      _course = value;
                    }),
            ),
            FilledButton(
              onPressed: _busy ? null : () => _create(course),
              child: const Text('Create group'),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_message!),
              ),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: AppBackend.firestore
                  .collection('groups')
                  .where('courseId', isEqualTo: course)
                  .orderBy('createdAt', descending: true)
                  .limit(50)
                  .snapshots(includeMetadataChanges: true),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text(
                    'Groups could not load. Check connection, access and the course/createdAt index.',
                  );
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(),
                  );
                }
                return Column(
                  children: [
                    if (snapshot.data!.metadata.isFromCache)
                      const Text(
                        'Cached group list · server checks every action',
                      ),
                    if (snapshot.data!.docs.isEmpty)
                      const Text('No groups for this course yet.'),
                    for (final group in snapshot.data!.docs) _groupCard(group),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _groupCard(QueryDocumentSnapshot<Map<String, dynamic>> group) {
    final data = group.data();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: group.reference.collection('members').doc(widget.uid).snapshots(),
      builder: (context, membership) {
        final member = membership.data?.exists == true;
        final owner = data['ownerId'] == widget.uid;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['name'] as String? ?? 'Study group',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text('${data['memberCount']} / ${data['capacity']} members'),
                if (membership.hasError)
                  const Text('Membership could not be checked.'),
                if (member)
                  Text(owner ? 'Your role: owner' : 'Your role: member'),
                if (member)
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) => GroupWorkspace(
                                groupId: group.id,
                                uid: widget.uid,
                              ),
                            ),
                          ),
                    child: const Text('Open study group'),
                  ),
                if (member)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) => GroupMembers(
                                groupId: group.id,
                                uid: widget.uid,
                                owner: owner,
                              ),
                            ),
                          ),
                    child: const Text('View members'),
                  ),
                if (member && !owner)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _perform('leaveGroup', {'groupId': group.id}),
                    child: const Text('Leave group'),
                  ),
                if (!member && membership.hasData && !membership.hasError)
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _perform('joinGroup', {'groupId': group.id}),
                    child: const Text('Join group'),
                  ),
                if (owner)
                  const Text(
                    'The owner stays in the group. Only the owner can remove other members.',
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class GroupMembers extends StatefulWidget {
  const GroupMembers({
    super.key,
    required this.groupId,
    required this.uid,
    required this.owner,
  });
  final String groupId;
  final String uid;
  final bool owner;
  @override
  State<GroupMembers> createState() => _GroupMembersState();
}

class _GroupMembersState extends State<GroupMembers> {
  bool _busy = false;
  String? _message;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Group members')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AppBackend.firestore
            .collection('groups')
            .doc(widget.groupId)
            .collection('members')
            .orderBy('joinedAt')
            .snapshots(includeMetadataChanges: true),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Member access denied or connection failed. You may have been removed.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (snapshot.data!.metadata.isFromCache)
                const Text(
                  'Cached members · reconnect to confirm current access',
                ),
              if (_message != null) Text(_message!),
              for (final member in snapshot.data!.docs)
                ListTile(
                  title: Text(
                    member.data()['displayName'] as String? ?? 'Study member',
                  ),
                  subtitle: Text(member.data()['role'] as String? ?? 'member'),
                  trailing: widget.owner && member.id != widget.uid
                      ? IconButton(
                          tooltip: 'Remove member',
                          onPressed: _busy
                              ? null
                              : () async {
                                  setState(() {
                                    _busy = true;
                                  });
                                  final error = await campusCall(
                                    'removeGroupMember',
                                    {
                                      'groupId': widget.groupId,
                                      'memberUid': member.id,
                                    },
                                  );
                                  if (mounted) {
                                    setState(() {
                                      _busy = false;
                                      _message = error ?? 'Member removed.';
                                    });
                                  }
                                },
                          icon: const Icon(Icons.person_remove_outlined),
                        )
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}
