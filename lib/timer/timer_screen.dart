import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../backend/app_backend.dart';
import '../backend/campus_api.dart';
import '../services/live_services.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key, required this.groupId, required this.owner});
  final String groupId;
  final bool owner;
  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> with WidgetsBindingObserver {
  final _watch = Stopwatch()..start();
  Timer? _tick;
  int? _serverAnchor;
  int _watchAnchor = 0;
  int _duration = 1500;
  int? _reportedRevision;
  bool _busy = false;
  String? _message;
  late final _stream = AppBackend.firestore
      .doc('groups/${widget.groupId}/timer/current')
      .snapshots(includeMetadataChanges: true);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _watch.stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sync();
    }
  }

  Future<void> _sync() async {
    final before = _watch.elapsedMilliseconds;
    try {
      final response = await AppBackend.functions
          .httpsCallable(
            'getTimerClock',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 10)),
          )
          .call<dynamic>({'groupId': widget.groupId});
      final after = _watch.elapsedMilliseconds;
      if (mounted) {
        setState(() {
          _serverAnchor =
              (response.data['serverNowMs'] as num).toInt() +
              (after - before) ~/ 2;
          _watchAnchor = after;
          _message = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message =
              'Clock sync unavailable. Countdown is an estimate until synced.';
        });
      }
    }
  }

  int get _now => _serverAnchor == null
      ? DateTime.now().millisecondsSinceEpoch
      : _serverAnchor! + _watch.elapsedMilliseconds - _watchAnchor;
  Future<void> _control(String action, int revision) async {
    setState(() {
      _busy = true;
    });
    final error = await campusCall('controlTimer', {
      'groupId': widget.groupId,
      'action': action,
      'expectedRevision': revision,
      'durationSeconds': _duration,
    });
    if (mounted) {
      setState(() {
        _busy = false;
        _message = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Timer unavailable. Check membership and connection.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!.data() ?? {};
        final state = data['state'] as String? ?? 'idle';
        final revision = (data['revision'] as num?)?.toInt() ?? 0;
        final endsAt = data['endsAt'] as Timestamp?;
        final seconds = state == 'running' && endsAt != null
            ? max(0, ((endsAt.millisecondsSinceEpoch - _now) / 1000).ceil())
            : (data['remainingAtPause'] as num?)?.toInt() ?? 0;
        final label = state == 'running' && seconds == 0 ? 'completed' : state;
        if (label == 'completed' &&
            revision > 0 &&
            _reportedRevision != revision) {
          _reportedRevision = revision;
          LiveServices.event('focus_complete');
        }
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Shared focus timer',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            Center(
              child: Text(
                '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}',
                style: Theme.of(context).textTheme.displayLarge,
              ),
            ),
            Center(child: Text('$label · revision $revision')),
            Text(
              _serverAnchor == null
                  ? 'Clock not synced'
                  : 'Server clock synced; elapsed time uses a monotonic clock.',
            ),
            if (snapshot.data!.metadata.isFromCache)
              const Text(
                'Cached timer · reconnect to confirm current controls',
              ),
            if (_message != null) Text(_message!),
            TextButton(
              onPressed: _sync,
              child: const Text('Sync clock / reconnect'),
            ),
            if (widget.owner) ...[
              DropdownButtonFormField<int>(
                initialValue: _duration,
                decoration: const InputDecoration(labelText: 'Focus duration'),
                items: const [
                  DropdownMenuItem(value: 10, child: Text('10 seconds · demo')),
                  DropdownMenuItem(value: 60, child: Text('1 minute')),
                  DropdownMenuItem(value: 1500, child: Text('25 minutes')),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() {
                        _duration = value!;
                      }),
              ),
              if (label == 'idle' || label == 'completed')
                FilledButton(
                  onPressed: _busy ? null : () => _control('start', revision),
                  child: const Text('Start timer'),
                ),
              if (label == 'running')
                FilledButton(
                  onPressed: _busy ? null : () => _control('pause', revision),
                  child: const Text('Pause timer'),
                ),
              if (label == 'paused')
                FilledButton(
                  onPressed: _busy ? null : () => _control('resume', revision),
                  child: const Text('Resume timer'),
                ),
            ] else
              const Text('Only the group owner can start, pause or resume.'),
          ],
        );
      },
    );
  }
}
