import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../backend/app_backend.dart';
import '../backend/campus_api.dart';
import 'room_status.dart';
import '../services/live_services.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key, required this.uid});
  final String uid;
  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  int _minimumCapacity = 1;
  String _amenity = 'all';
  Timer? _timer;
  late final _rooms = AppBackend.firestore
      .collection('rooms')
      .snapshots(includeMetadataChanges: true);
  late final _access = AppBackend.firestore
      .collection('campusAccess')
      .doc(widget.uid)
      .snapshots();
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _access,
      builder: (context, access) {
        final publisher = access.data?.data()?['publisher'] == true;
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _rooms,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(
                child: Text(
                  'Rooms could not load. Check your access and connection.',
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snapshot.data!.docs;
            final visible = all.where((room) {
              final data = room.data();
              return (data['capacity'] as num? ?? 0) >= _minimumCapacity &&
                  (_amenity == 'all' ||
                      (data['amenities'] as List? ?? []).contains(_amenity));
            }).toList();
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Find a study room',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Simulated campus feed · not real campus availability',
                ),
                if (snapshot.data!.metadata.isFromCache)
                  const Text('Cached room list · check report ages'),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: _minimumCapacity,
                  decoration: const InputDecoration(
                    labelText: 'Minimum room capacity',
                  ),
                  items: [1, 2, 4, 6, 8, 12]
                      .map(
                        (n) =>
                            DropdownMenuItem(value: n, child: Text('$n seats')),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    _minimumCapacity = value!;
                  }),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _amenity,
                  decoration: const InputDecoration(labelText: 'Amenity'),
                  items: ['all', 'quiet', 'power', 'whiteboard']
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    _amenity = value!;
                  }),
                ),
                const SizedBox(height: 16),
                const Text('Demo floor plan · schematic'),
                Container(
                  height: 240,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.teal),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) => Stack(
                      children: [
                        for (final room in visible)
                          Positioned(
                            left:
                                (room.data()['mapX'] as num? ?? 0.1)
                                    .toDouble() *
                                (constraints.maxWidth - 80),
                            top:
                                (room.data()['mapY'] as num? ?? 0.1)
                                    .toDouble() *
                                170,
                            child: OutlinedButton(
                              onPressed: () => _open(room, publisher),
                              child: Text(room.id.toUpperCase()),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No rooms match these filters.'),
                  ),
                for (final room in visible)
                  Card(
                    child: ListTile(
                      title: Text(room.data()['name'] as String? ?? room.id),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${room.data()['capacity']} seats · ${(room.data()['amenities'] as List? ?? []).join(', ')}',
                          ),
                          RoomStatusView(
                            roomId: room.id,
                            capacity: (room.data()['capacity'] as num).toInt(),
                          ),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(room, publisher),
                    ),
                  ),
                if (publisher)
                  TextButton(
                    onPressed: () async {
                      final error = await campusCall('seedCampusDemo', {});
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              error ?? 'Missing demo rooms and courses added.',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('Restore missing demo rooms and courses'),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  void _open(QueryDocumentSnapshot<Map<String, dynamic>> room, bool publisher) {
    LiveServices.event('room_view');
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => RoomDetails(
          roomId: room.id,
          room: room.data(),
          publisher: publisher,
        ),
      ),
    );
  }
}

class RoomStatusView extends StatelessWidget {
  const RoomStatusView({
    super.key,
    required this.roomId,
    required this.capacity,
  });
  final String roomId;
  final int capacity;
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: AppBackend.firestore
          .doc('rooms/$roomId/status/current')
          .snapshots(includeMetadataChanges: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('Status unavailable · connection/access error');
        }
        if (!snapshot.hasData) {
          return const Text('Loading occupancy...');
        }
        final data = snapshot.data!.data() ?? {};
        final report = (data['reportedAt'] as Timestamp?)?.toDate();
        final occupancy = data['occupancy'] is int
            ? data['occupancy'] as int
            : null;
        final state = roomState(
          capacity: capacity,
          occupancy: occupancy,
          reportedAt: report,
          unavailable: data['unavailable'] == true,
          now: DateTime.now(),
        );
        final age = report == null
            ? 'No report'
            : 'Reported ${DateTime.now().difference(report).inMinutes.clamp(0, 9999)} min ago';
        return Text(
          '${occupancyLabel(state)} · ${occupancy ?? '?'}/$capacity · $age'
          '${snapshot.data!.metadata.isFromCache ? ' · cached' : ''}',
        );
      },
    );
  }
}

class RoomDetails extends StatefulWidget {
  const RoomDetails({
    super.key,
    required this.roomId,
    required this.room,
    required this.publisher,
  });
  final String roomId;
  final Map<String, dynamic> room;
  final bool publisher;
  @override
  State<RoomDetails> createState() => _RoomDetailsState();
}

class _RoomDetailsState extends State<RoomDetails> {
  bool _busy = false;
  String? _message;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.room['name'] as String)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('Simulated occupancy · not a real campus sensor'),
          const SizedBox(height: 20),
          RoomStatusView(
            roomId: widget.roomId,
            capacity: (widget.room['capacity'] as num).toInt(),
          ),
          Text('Amenities: ${(widget.room['amenities'] as List).join(', ')}'),
          const SizedBox(height: 20),
          const Text(
            'Rooms can be selected for group sessions when scheduling is added.',
          ),
          if (_message != null) Text(_message!),
          if (widget.publisher) ...[
            const Divider(),
            const Text('Controlled demo publisher'),
            const Text(
              'These controls update Firestore through an authorized server function.',
            ),
            for (final mode in [
              'fresh',
              'full',
              'stale',
              'unknown',
              'unavailable',
            ])
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() {
                          _busy = true;
                        });
                        final error = await campusCall('publishRoomStatus', {
                          'roomId': widget.roomId,
                          'mode': mode,
                        });
                        if (mounted) {
                          setState(() {
                            _busy = false;
                            _message = error ?? 'Published $mode status.';
                          });
                        }
                      },
                child: Text('Publish $mode'),
              ),
          ],
        ],
      ),
    );
  }
}
