import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../backend/app_backend.dart';
import '../backend/campus_api.dart';

String sessionTime(Timestamp timestamp) =>
    timestamp.toDate().toLocal().toString().substring(0, 16);

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({
    super.key,
    required this.groupId,
    required this.uid,
    required this.owner,
  });
  final String groupId;
  final String uid;
  final bool owner;
  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  bool _busy = false;
  String? _message;
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: AppBackend.firestore
          .collection('groups')
          .doc(widget.groupId)
          .collection('sessions')
          .orderBy('startAt')
          .limit(50)
          .snapshots(includeMetadataChanges: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Sessions could not load. Check membership and connection.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Times below use the device timezone. Acceptance checks your saved availability timezone.',
            ),
            FilledButton(
              onPressed: () => _edit(),
              child: const Text('Propose session'),
            ),
            if (snapshot.data!.metadata.isFromCache)
              const Text(
                'Cached sessions · review current revision before accepting',
              ),
            if (_message != null) Text(_message!),
            if (snapshot.data!.docs.isEmpty)
              const Text('No sessions proposed yet.'),
            for (final session in snapshot.data!.docs) _card(session),
          ],
        );
      },
    );
  }

  Widget _card(QueryDocumentSnapshot<Map<String, dynamic>> session) {
    final data = session.data();
    final accepted = (data['acceptedUids'] as List? ?? []).contains(widget.uid);
    final future = (data['startAt'] as Timestamp).toDate().isAfter(
      DateTime.now(),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${sessionTime(data['startAt'] as Timestamp)} → ${sessionTime(data['endAt'] as Timestamp)}',
            ),
            Text('Room ${data['roomId']} · revision ${data['revision']}'),
            Text(
              '${data['status']} · ${(data['acceptedUids'] as List? ?? []).length} accepted',
            ),
            if (accepted) const Text('You accepted this revision.'),
            if (!accepted && future)
              FilledButton(
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() {
                          _busy = true;
                        });
                        final error = await campusCall('acceptSession', {
                          'groupId': widget.groupId,
                          'sessionId': session.id,
                          'expectedRevision': data['revision'],
                        });
                        if (mounted) {
                          setState(() {
                            _busy = false;
                            _message = error ?? 'Session accepted.';
                          });
                        }
                      },
                child: const Text('Accept this revision'),
              ),
            if (future && (widget.owner || data['creatorId'] == widget.uid))
              TextButton(
                onPressed: () => _edit(session: session),
                child: const Text('Revise session'),
              ),
          ],
        ),
      ),
    );
  }

  void _edit({QueryDocumentSnapshot<Map<String, dynamic>>? session}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SessionEditor(
          groupId: widget.groupId,
          sessionId: session?.id,
          existing: session?.data(),
        ),
      ),
    );
  }
}

class SessionEditor extends StatefulWidget {
  const SessionEditor({
    super.key,
    required this.groupId,
    this.sessionId,
    this.existing,
  });
  final String groupId;
  final String? sessionId;
  final Map<String, dynamic>? existing;
  @override
  State<SessionEditor> createState() => _SessionEditorState();
}

class _SessionEditorState extends State<SessionEditor> {
  late final String _sessionId =
      widget.sessionId ?? AppBackend.firestore.collection('groups').doc().id;
  late DateTime _start = widget.existing == null
      ? _nextMonday()
      : (widget.existing!['startAt'] as Timestamp).toDate().toLocal();
  late int _duration = widget.existing == null
      ? 60
      : (widget.existing!['endAt'] as Timestamp)
            .toDate()
            .difference((widget.existing!['startAt'] as Timestamp).toDate())
            .inMinutes;
  late String? _room = widget.existing?['roomId'] as String?;
  bool _busy = false;
  String? _message;
  static DateTime _nextMonday() {
    final now = DateTime.now();
    var date = DateTime(now.year, now.month, now.day, 10);
    while (!date.isAfter(now) || date.weekday != DateTime.monday) {
      date = DateTime(date.year, date.month, date.day + 1, 10);
    }
    return date;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final date = await showDatePicker(
      context: context,
      initialDate: _start.isBefore(first) ? first : _start,
      firstDate: first,
      lastDate: first.add(const Duration(days: 30)),
    );
    if (date != null && mounted) {
      setState(() {
        _start = DateTime(
          date.year,
          date.month,
          date.day,
          _start.hour,
          _start.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (time != null && mounted) {
      setState(() {
        _start = DateTime(
          _start.year,
          _start.month,
          _start.day,
          time.hour,
          time.minute,
        );
      });
    }
  }

  Future<void> _save(String roomId) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await AppBackend.functions
          .httpsCallable(
            'proposeSession',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 15)),
          )
          .call<dynamic>({
            'groupId': widget.groupId,
            'sessionId': _sessionId,
            'roomId': roomId,
            'startAtMs': _start.toUtc().millisecondsSinceEpoch,
            'endAtMs': _start
                .add(Duration(minutes: _duration))
                .toUtc()
                .millisecondsSinceEpoch,
            'expectedRevision': widget.existing?['revision'] ?? 0,
          });
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        setState(() {
          _message =
              error.message ?? 'Request failed. Reopen the session and retry.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message =
              'Could not reach the server. Retry this form after reconnecting.';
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
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Propose session' : 'Revise session',
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AppBackend.firestore.collection('rooms').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Rooms could not load.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rooms = snapshot.data!.docs;
          if (rooms.isEmpty) {
            return const Center(
              child: Text('No rooms available. Seed the local demo first.'),
            );
          }
          final roomId = rooms.any((room) => room.id == _room)
              ? _room!
              : rooms.first.id;
          final durations = {15, 30, 45, 60, 90, 120, 180, _duration}.toList()
            ..sort();
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'The default local demo availability is Monday, 09:00–17:00 in America/New_York. Edit preferences to use other times.',
              ),
              const SizedBox(height: 16),
              Text('Device-local start: ${_start.toString().substring(0, 16)}'),
              TextButton(
                onPressed: _busy ? null : _pickDate,
                child: const Text('Choose date'),
              ),
              TextButton(
                onPressed: _busy ? null : _pickTime,
                child: const Text('Choose time'),
              ),
              DropdownButtonFormField<int>(
                initialValue: _duration,
                decoration: const InputDecoration(labelText: 'Duration'),
                items: durations
                    .map(
                      (n) =>
                          DropdownMenuItem(value: n, child: Text('$n minutes')),
                    )
                    .toList(),
                onChanged: _busy
                    ? null
                    : (value) => setState(() {
                        _duration = value!;
                      }),
              ),
              DropdownButtonFormField<String>(
                initialValue: roomId,
                decoration: const InputDecoration(
                  labelText: 'Room · simulated campus',
                ),
                items: rooms
                    .map(
                      (room) => DropdownMenuItem(
                        value: room.id,
                        child: Text(room.data()['name'] as String? ?? room.id),
                      ),
                    )
                    .toList(),
                onChanged: _busy
                    ? null
                    : (value) => setState(() {
                        _room = value;
                      }),
              ),
              const SizedBox(height: 16),
              if (widget.existing != null)
                const Text(
                  'Revising clears earlier acceptances and releases those reservations.',
                ),
              if (_message != null) Text(_message!),
              if (_busy) const LinearProgressIndicator(),
              FilledButton(
                onPressed: _busy ? null : () => _save(roomId),
                child: const Text('Save proposal'),
              ),
            ],
          );
        },
      ),
    );
  }
}
