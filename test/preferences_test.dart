import 'package:flutter_test/flutter_test.dart';
import 'package:focusnflow/profile/preferences.dart';

void main() {
  test('Preferences round trip with stable course IDs and private default', () {
    final input = StudyPreferences(
      displayName: 'Demo Student',
      courseIds: {'cs101', 'cs201'},
    );
    expect(input.validate(), isNull);
    final restored = StudyPreferences.fromMap(input.toMap());
    expect(restored.courseIds, {'cs101', 'cs201'});
    expect(restored.shareContactWithMembers, isFalse);
  });
  test('Availability accepts a full-day boundary and rejects reversed/empty blocks', () {
    expect(
      const DayAvailability(
        enabled: true,
        startMinute: 0,
        endMinute: 1440,
      ).valid,
      isTrue,
    );
    expect(
      const DayAvailability(startMinute: 600, endMinute: 600).valid,
      isFalse,
    );
    expect(
      const DayAvailability(startMinute: 900, endMinute: 500).valid,
      isFalse,
    );
  });
  test('Name boundary, unknown course and missing day are rejected', () {
    expect(StudyPreferences(displayName: '').validate(), isNotNull);
    expect(
      StudyPreferences(displayName: List.filled(60, 'a').join()).validate(),
      isNull,
    );
    expect(
      StudyPreferences(displayName: List.filled(61, 'a').join()).validate(),
      isNotNull,
    );
    expect(
      StudyPreferences(displayName: 'Demo', courseIds: {'unknown'}).validate(),
      isNotNull,
    );
    expect(
      StudyPreferences(displayName: 'Demo', availability: {}).validate(),
      isNotNull,
    );
  });
}
