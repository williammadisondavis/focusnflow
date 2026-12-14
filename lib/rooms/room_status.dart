enum OccupancyState { available, full, stale, unknown, unavailable }

OccupancyState roomState({
  required int capacity,
  required DateTime now,
  int? occupancy,
  DateTime? reportedAt,
  bool unavailable = false,
}) {
  if (unavailable) {
    return OccupancyState.unavailable;
  }
  if (occupancy == null ||
      occupancy < 0 ||
      reportedAt == null ||
      reportedAt.isAfter(now.add(const Duration(seconds: 30)))) {
    return OccupancyState.unknown;
  }
  if (now.difference(reportedAt) > const Duration(minutes: 5)) {
    return OccupancyState.stale;
  }
  if (occupancy >= capacity) {
    return OccupancyState.full;
  }
  return OccupancyState.available;
}

String occupancyLabel(OccupancyState state) => switch (state) {
  OccupancyState.available => 'Available',
  OccupancyState.full => 'Full',
  OccupancyState.stale => 'Stale report',
  OccupancyState.unknown => 'Unknown',
  OccupancyState.unavailable => 'Unavailable',
};
