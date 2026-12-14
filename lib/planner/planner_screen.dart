import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../backend/app_backend.dart';
import 'planner.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key, required this.uid});
  final String uid;
  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  int _limit = 120;
  PlanResult? _plan, _baseline;
  String? _message;
  late final _tasks = AppBackend.firestore
      .collection('users')
      .doc(widget.uid)
      .collection('tasks');
  late final _stream = _tasks
      .where('completed', isEqualTo: false)
      .orderBy('dueAt')
      .limit(21)
      .snapshots(includeMetadataChanges: true);
  late final _preferences = AppBackend.firestore
      .doc('users/${widget.uid}/private/preferences')
      .snapshots(includeMetadataChanges: true);
  @override
  void initState() {
    super.initState();
    tzdata.initializeTimeZones();
  }

  Future<void> _add() async {
    final title = TextEditingController();
    final minutes = TextEditingController(text: '60');
    final days = TextEditingController(text: '1');
    var courseId = 'cs101';
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add study task'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: courseId,
              items: ['cs101', 'cs201', 'cs301']
                  .map(
                    (id) => DropdownMenuItem(
                      value: id,
                      child: Text(id.toUpperCase()),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                courseId = value!;
              },
            ),
            TextField(
              controller: title,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Task title'),
            ),
            TextField(
              controller: minutes,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Minutes (15–180)'),
            ),
            TextField(
              controller: days,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Due in days (1–7), at 18:00 device time',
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
              'title': title.text.trim(),
              'minutes': int.tryParse(minutes.text),
              'days': int.tryParse(days.text),
            }),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));
    title.dispose();
    minutes.dispose();
    days.dispose();
    if (result == null || !mounted) {
      return;
    }
    final length = result['minutes'] as int?, dayCount = result['days'] as int?;
    if ((result['title'] as String).isEmpty ||
        length == null ||
        length < 15 ||
        length > 180 ||
        dayCount == null ||
        dayCount < 1 ||
        dayCount > 7) {
      setState(() {
        _message =
            'Enter a title, 15–180 minutes and a deadline 1–7 days away.';
      });
      return;
    }
    final date = DateTime.now().add(Duration(days: dayCount));
    try {
      await _tasks
          .add({
            'courseId': courseId,
            'title': result['title'],
            'minutes': length,
            'dueAt': Timestamp.fromDate(
              DateTime(date.year, date.month, date.day, 18).toUtc(),
            ),
            'completed': false,
            'updatedAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 12));
      if (mounted) {
        setState(() {
          _message = 'Task saved.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Task save not confirmed. Check the list after reconnecting before adding it again.';
        });
      }
    }
  }

  void _generate(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
    Map<String, dynamic> preferences,
  ) {
    try {
      final now = DateTime.now().toUtc();
      final start = DateTime.fromMillisecondsSinceEpoch(
        ((now.millisecondsSinceEpoch + 59999) ~/ 60000) * 60000,
        isUtc: true,
      );
      final location = tz.getLocation(
        preferences['timezone'] as String? ?? 'America/New_York',
      );
      final local = tz.TZDateTime.from(start, location);
      final availability =
          preferences['availability'] as Map<String, dynamic>? ?? {};
      final blocks = <TimeBlock>[];
      const names = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
      for (var n = 0; n < 8; n++) {
        final day = tz.TZDateTime(
          location,
          local.year,
          local.month,
          local.day + n,
        );
        final entry =
            availability[names[day.weekday - 1]] as Map<String, dynamic>?;
        if (entry == null || entry['enabled'] != true) {
          continue;
        }
        final a = entry['startMinute'] as int, b = entry['endMinute'] as int;
        blocks.add(
          TimeBlock(
            tz.TZDateTime(
              location,
              day.year,
              day.month,
              day.day,
              a ~/ 60,
              a % 60,
            ).toUtc(),
            tz.TZDateTime(
              location,
              day.year,
              day.month,
              day.day,
              b ~/ 60,
              b % 60,
            ).toUtc(),
          ),
        );
      }
      final tasks = documents
          .map(
            (doc) => StudyTask(
              id: doc.id,
              title: doc.data()['title'] as String,
              dueAt: (doc.data()['dueAt'] as Timestamp).toDate().toUtc(),
              minutes: doc.data()['minutes'] as int,
            ),
          )
          .toList();
      final plan = generatePlan(tasks, blocks, start, dailyLimit: _limit);
      final baseline = generatePlan(
        tasks,
        blocks,
        start,
        dailyLimit: _limit,
        balanced: false,
      );
      setState(() {
        _plan = plan;
        _baseline = baseline;
        _message = tasks.isEmpty
            ? 'Add a task first.'
            : plan.unscheduled.isEmpty
            ? 'Review the suggested sequence before saving.'
            : 'Some work does not fit. Add availability, shorten estimates or plan those tasks manually.';
      });
    } catch (error) {
      setState(() {
        _message = 'Cannot generate a plan: $error';
        _plan = null;
        _baseline = null;
      });
    }
  }

  Future<void> _save() async {
    try {
      await AppBackend.firestore
          .doc('users/${widget.uid}/plans/current')
          .set({
            'generatedAt': FieldValue.serverTimestamp(),
            'dailyLimit': _limit,
            'method': 'least-slack-balanced',
            'assignments': _plan!.assignments
                .map(
                  (a) => {
                    'taskId': a.task.id,
                    'title': a.task.title,
                    'startAt': Timestamp.fromDate(a.start),
                    'endAt': Timestamp.fromDate(a.end),
                  },
                )
                .toList(),
          })
          .timeout(const Duration(seconds: 12));
      if (mounted) {
        setState(() {
          _message =
              'Plan saved privately. This does not book a group session.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Save not confirmed. Reconnect and check the saved plan.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _preferences,
      builder: (context, preferences) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, tasks) {
            if (preferences.hasError || tasks.hasError) {
              return const Center(
                child: Text(
                  'Planner data unavailable. Check access/connection; use manual planning until restored.',
                ),
              );
            }
            if (!preferences.hasData || !tasks.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final documents = tasks.data!.docs;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Study planner',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Seven-day suggestions from your tasks and saved availability. Estimates are editable; this is not an optimality guarantee.',
                ),
                if (tasks.data!.metadata.isFromCache ||
                    preferences.data!.metadata.isFromCache)
                  const Text(
                    'Cached inputs · may be out of date. Without saved inputs, use manual planning.',
                  ),
                FilledButton(onPressed: _add, child: const Text('Add task')),
                for (final task in documents)
                  ListTile(
                    title: Text(task.data()['title'] as String),
                    subtitle: Text(
                      '${task.data()['minutes']} minutes · due ${(task.data()['dueAt'] as Timestamp).toDate().toLocal().toString().substring(0, 16)}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Mark complete',
                      onPressed: () async {
                        try {
                          await task.reference
                              .update({
                                'completed': true,
                                'updatedAt': FieldValue.serverTimestamp(),
                              })
                              .timeout(const Duration(seconds: 12));
                        } catch (_) {
                          if (mounted) {
                            setState(() {
                              _message = 'Completion not confirmed. Check after reconnecting.';
                            });
                          }
                        }
                      },
                      icon: const Icon(Icons.check_circle_outline),
                    ),
                  ),
                DropdownButtonFormField<int>(
                  initialValue: _limit,
                  decoration: const InputDecoration(
                    labelText: 'Daily study limit, UTC days',
                  ),
                  items: [60, 120, 180, 240]
                      .map(
                        (n) => DropdownMenuItem(
                          value: n,
                          child: Text('$n minutes'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    _limit = value!;
                    _plan = null;
                    _baseline = null;
                  }),
                ),
                FilledButton(
                  onPressed: () =>
                      _generate(documents, preferences.data!.data() ?? {}),
                  child: const Text('Generate study sequence'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => SavedPlanView(uid: widget.uid),
                    ),
                  ),
                  child: const Text('Open saved plan'),
                ),
                if (_message != null) Text(_message!),
                if (_plan != null && _baseline != null) ...[
                  const SizedBox(height: 16),
                  const Text('Suggested sequence vs deadline-first'),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Metric')),
                        DataColumn(label: Text('Suggested')),
                        DataColumn(label: Text('Baseline')),
                      ],
                      rows: [
                        _row(
                          'Constraint violations',
                          '${_plan!.violations}',
                          '${_baseline!.violations}',
                        ),
                        _row(
                          'On-time completion',
                          '${(_plan!.onTimeRate * 100).toStringAsFixed(0)}%',
                          '${(_baseline!.onTimeRate * 100).toStringAsFixed(0)}%',
                        ),
                        _row(
                          'Workload SD, min',
                          _plan!.imbalance.toStringAsFixed(1),
                          _baseline!.imbalance.toStringAsFixed(1),
                        ),
                        _row(
                          'Uncovered tasks',
                          '${_plan!.unscheduled.length}',
                          '${_baseline!.unscheduled.length}',
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'Workload balance includes all seven UTC days. Lower SD means a more even spread.',
                  ),
                  for (final item in _plan!.assignments)
                    ListTile(
                      title: Text(item.task.title),
                      subtitle: Text(
                        '${item.start.toLocal().toString().substring(0, 16)} → ${item.end.toLocal().toString().substring(11, 16)}\n${item.reason}',
                      ),
                    ),
                  for (final task in _plan!.unscheduled)
                    ListTile(
                      title: Text('Unscheduled: ${task.title}'),
                      subtitle: const Text(
                        'No whole block fits before the deadline within your daily limit.',
                      ),
                    ),
                  FilledButton(
                    onPressed: _save,
                    child: const Text('Save this plan'),
                  ),
                  const Text(
                    'Regenerate after changing tasks, availability or estimates.',
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  DataRow _row(String name, String a, String b) => DataRow(
    cells: [DataCell(Text(name)), DataCell(Text(a)), DataCell(Text(b))],
  );
}

class SavedPlanView extends StatelessWidget {
  const SavedPlanView({super.key, required this.uid});
  final String uid;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved study plan')),
    body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: AppBackend.firestore
          .doc('users/$uid/plans/current')
          .snapshots(includeMetadataChanges: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Saved plan unavailable.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.data!.exists) {
          return const Center(child: Text('No saved plan yet.'));
        }
        final entries = snapshot.data!.data()?['assignments'] as List? ?? [];
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Saved snapshot. Regenerate if inputs have changed. This is not a group reservation.',
            ),
            if (snapshot.data!.metadata.isFromCache) const Text('Cached plan'),
            for (final item in entries)
              ListTile(
                title: Text(item['title'] as String),
                subtitle: Text(
                  (item['startAt'] as Timestamp)
                      .toDate()
                      .toLocal()
                      .toString()
                      .substring(0, 16),
                ),
              ),
          ],
        );
      },
    ),
  );
}
