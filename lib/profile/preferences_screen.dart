import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../backend/app_backend.dart';
import 'preferences.dart';

class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key, required this.uid});
  final String uid;
  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  final _name = TextEditingController();
  final _courses = <String>{};
  final _days = {for (final day in weekdays) day: const DayAvailability()};
  late final DocumentReference<Map<String, dynamic>> _document = AppBackend
      .firestore
      .collection('users')
      .doc(widget.uid)
      .collection('private')
      .doc('preferences');
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  String _timezone = 'America/New_York';
  bool _share = false;
  bool _loaded = false;
  bool _saving = false;
  bool _cached = true;
  bool _pending = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = _document
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) {
            if (!mounted) {
              return;
            }
            setState(() {
              _cached = snapshot.metadata.isFromCache;
              _pending = snapshot.metadata.hasPendingWrites;
              if (!_loaded) {
                // Wait for a server answer when there is no cached record.
                if (!snapshot.exists && _cached) {
                  return;
                }
                final prefs = StudyPreferences.fromMap(snapshot.data() ?? {});
                _name.text = prefs.displayName;
                _courses.addAll(prefs.courseIds);
                _days.addAll(prefs.availability);
                _timezone = prefs.timezone;
                _share = prefs.shareContactWithMembers;
                _loaded = true;
              }
            });
          },
          onError: (Object error) {
            if (mounted) {
              setState(() {
                _message = 'Preferences could not load. Check access and connection, then retry.';
              });
            }
          },
        );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickTime(String day, bool start) async {
    final old = _days[day]!;
    final minutes = start ? old.startMinute : old.endMinute;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60),
    );
    if (time == null || !mounted) {
      return;
    }
    final value = time.hour * 60 + time.minute;
    setState(() {
      _days[day] = DayAvailability(
        enabled: old.enabled,
        startMinute: start ? value : old.startMinute,
        endMinute: start ? old.endMinute : value,
      );
    });
  }

  Future<void> _save() async {
    final prefs = StudyPreferences(
      displayName: _name.text,
      courseIds: _courses,
      availability: _days,
      timezone: _timezone,
      shareContactWithMembers: _share,
    );
    final error = prefs.validate();
    if (error != null) {
      setState(() {
        _message = error;
      });
      return;
    }
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await _document
          .set({...prefs.toMap(), 'updatedAt': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 12));
      if (mounted) {
        setState(() {
          _message = 'Preferences saved to Firestore.';
        });
      }
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _message = 'Server confirmation is delayed. This write may still sync after reconnect. Check the sync status above.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Save failed. Check access and connection, then retry.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  String _time(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Study preferences')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              _pending
                  ? 'Pending server confirmation'
                  : _cached
                  ? 'Cached data · may be out of date'
                  : 'Connected · server confirmed',
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(_message!),
              ),
            if (!_loaded) ...[
              const Text(
                'Loading preferences. A connection is needed for the first load.',
              ),
              TextButton(
                onPressed: _listen,
                child: const Text('Retry loading'),
              ),
            ] else ...[
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                maxLength: 60,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Text('Courses', style: Theme.of(context).textTheme.titleLarge),
              const Text('Synthetic demo catalog for course organization.'),
              for (final course in demoCourses.entries)
                CheckboxListTile(
                  title: Text(course.value),
                  value: _courses.contains(course.key),
                  onChanged: _saving
                      ? null
                      : (selected) => setState(() {
                          if (selected == true) {
                            _courses.add(course.key);
                          } else {
                            _courses.remove(course.key);
                          }
                        }),
                ),
              DropdownButtonFormField<String>(
                initialValue: _timezone,
                decoration: const InputDecoration(
                  labelText: 'Availability timezone',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'America/New_York',
                    child: Text('America/New_York'),
                  ),
                  DropdownMenuItem(value: 'UTC', child: Text('UTC')),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                        _timezone = value!;
                      }),
              ),
              const SizedBox(height: 20),
              Text(
                'Weekly availability',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Text(
                'One same-day block per selected day. End must be after start; overnight blocks are not supported.',
              ),
              for (final day in weekdays)
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(day.toUpperCase()),
                        value: _days[day]!.enabled,
                        onChanged: _saving
                            ? null
                            : (enabled) => setState(() {
                                final old = _days[day]!;
                                _days[day] = DayAvailability(
                                  enabled: enabled,
                                  startMinute: old.startMinute,
                                  endMinute: old.endMinute,
                                );
                              }),
                      ),
                      if (_days[day]!.enabled)
                        Wrap(
                          spacing: 12,
                          children: [
                            TextButton(
                              onPressed: _saving
                                  ? null
                                  : () => _pickTime(day, true),
                              child: Text(
                                'Start ${_time(_days[day]!.startMinute)}',
                              ),
                            ),
                            TextButton(
                              onPressed: _saving
                                  ? null
                                  : () => _pickTime(day, false),
                              child: Text(
                                'End ${_time(_days[day]!.endMinute)}',
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              SwitchListTile(
                title: const Text('Allow contact sharing with group members'),
                subtitle: const Text(
                  'Preference only. Contact details are not collected or shared in this version.',
                ),
                value: _share,
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                        _share = value;
                      }),
              ),
              if (_saving) const LinearProgressIndicator(),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Save preferences'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
