const demoCourses = <String, String>{
  'cs101': 'CS101 · Demo Programming',
  'cs201': 'CS201 · Demo Data Structures',
  'cs301': 'CS301 · Demo Networks',
};
const weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

class DayAvailability {
  const DayAvailability({
    this.enabled = false,
    this.startMinute = 540,
    this.endMinute = 1020,
  });
  final bool enabled;
  final int startMinute;
  final int endMinute;
  bool get valid =>
      startMinute >= 0 &&
      startMinute < 1440 &&
      endMinute > startMinute &&
      endMinute <= 1440;
  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'startMinute': startMinute,
    'endMinute': endMinute,
  };
  factory DayAvailability.fromMap(Map<String, dynamic> data) => DayAvailability(
    enabled: data['enabled'] as bool? ?? false,
    startMinute: (data['startMinute'] as num?)?.toInt() ?? 540,
    endMinute: (data['endMinute'] as num?)?.toInt() ?? 1020,
  );
}

class StudyPreferences {
  StudyPreferences({
    this.displayName = '',
    Set<String>? courseIds,
    Map<String, DayAvailability>? availability,
    this.timezone = 'America/New_York',
    this.shareContactWithMembers = false,
  }) : courseIds = courseIds ?? <String>{},
       availability =
           availability ??
           {for (final day in weekdays) day: const DayAvailability()};
  final String displayName;
  final Set<String> courseIds;
  final Map<String, DayAvailability> availability;
  final String timezone;
  final bool shareContactWithMembers;

  String? validate() {
    if (displayName.trim().isEmpty || displayName.trim().length > 60) {
      return 'Enter a name between 1 and 60 characters.';
    }
    if (courseIds.any((id) => !demoCourses.containsKey(id))) {
      return 'Select courses from the available catalog.';
    }
    if (availability.length != 7 ||
        weekdays.any((day) => availability[day]?.valid != true)) {
      return 'Every day needs an end time after its start time.';
    }
    if (!['America/New_York', 'UTC'].contains(timezone)) {
      return 'Choose a supported timezone.';
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
    'schemaVersion': 1,
    'displayName': displayName.trim(),
    'courseIds': courseIds.toList()..sort(),
    'availability': availability.map(
      (day, block) => MapEntry(day, block.toMap()),
    ),
    'timezone': timezone,
    'shareContactWithMembers': shareContactWithMembers,
  };

  factory StudyPreferences.fromMap(Map<String, dynamic> data) {
    final raw = data['availability'] as Map<String, dynamic>? ?? {};
    return StudyPreferences(
      displayName: data['displayName'] as String? ?? '',
      courseIds: (data['courseIds'] as List<dynamic>? ?? [])
          .cast<String>()
          .toSet(),
      availability: {
        for (final day in weekdays)
          day: DayAvailability.fromMap(
            Map<String, dynamic>.from(raw[day] as Map? ?? {}),
          ),
      },
      timezone: data['timezone'] as String? ?? 'America/New_York',
      shareContactWithMembers:
          data['shareContactWithMembers'] as bool? ?? false,
    );
  }
}
