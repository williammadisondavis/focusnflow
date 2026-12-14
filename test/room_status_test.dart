import 'package:flutter_test/flutter_test.dart';
import 'package:focusnflow/rooms/room_status.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1, 12);
  test('Available, full boundary, stale and unknown are distinct', () {
    expect(
      roomState(capacity: 4, occupancy: 3, reportedAt: now, now: now),
      OccupancyState.available,
    );
    expect(
      roomState(capacity: 4, occupancy: 4, reportedAt: now, now: now),
      OccupancyState.full,
    );
    expect(
      roomState(
        capacity: 4,
        occupancy: 1,
        reportedAt: now.subtract(const Duration(minutes: 5)),
        now: now,
      ),
      OccupancyState.available,
    );
    expect(
      roomState(
        capacity: 4,
        occupancy: 1,
        reportedAt: now.subtract(const Duration(minutes: 5, seconds: 1)),
        now: now,
      ),
      OccupancyState.stale,
    );
    expect(roomState(capacity: 4, now: now), OccupancyState.unknown);
  });
  test('Unavailable and invalid/future reports are handled conservatively', () {
    expect(
      roomState(capacity: 4, now: now, unavailable: true),
      OccupancyState.unavailable,
    );
    expect(
      roomState(capacity: 4, now: now, occupancy: -1, reportedAt: now),
      OccupancyState.unknown,
    );
    expect(
      roomState(
        capacity: 4,
        now: now,
        occupancy: 0,
        reportedAt: now.add(const Duration(minutes: 1)),
      ),
      OccupancyState.unknown,
    );
  });
}
