import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:focusnflow/planner/planner.dart';

void main() {
  final cases = jsonDecode(
    File('test/fixtures/planner_cases.json').readAsStringSync(),
  ) as List;
  for (final raw in cases) {
    final fixture = raw as Map<String, dynamic>;
    test('Fixed fixture ${fixture['id']}', () {
      if (fixture['expectInvalid'] == true) {
        expect(() => parsePlannerCase(fixture), throwsFormatException);
        return;
      }
      final parsed = parsePlannerCase(fixture);
      final result = generatePlan(
        parsed.tasks,
        parsed.blocks,
        parsed.start,
        dailyLimit: parsed.dailyLimit,
      );
      final baseline = generatePlan(
        parsed.tasks,
        parsed.blocks,
        parsed.start,
        dailyLimit: parsed.dailyLimit,
        balanced: false,
      );
      expect(result.violations, 0);
      expect(baseline.violations, 0);
      expect(
        result.assignments.length + result.unscheduled.length,
        parsed.tasks.length,
      );
      if (fixture['id'] == 'A2_ExactBoundary') {
        expect(result.unscheduled, isEmpty);
        expect(result.assignments.single.end, parsed.tasks.single.dueAt);
      }
      if (fixture['id'] == 'A3_Overload') {
        expect(result.unscheduled.length, 2);
      }
      if (fixture['id'] == 'A4_OverlappingBlocks') {
        expect(result.unscheduled, isEmpty);
        expect(
          normalizeBlocks(parsed.blocks, parsed.start).single.end
              .difference(
                normalizeBlocks(parsed.blocks, parsed.start).single.start,
              )
              .inMinutes,
          90,
        );
      }
      if (fixture['id'] == 'A6_Balance') {
        expect(result.imbalance, lessThan(baseline.imbalance));
      }
    });
  }
  test(
    'Invalid duration and reversed availability are rejected independently',
    () {
      final start = DateTime.utc(2026, 12, 1);
      expect(
        () => generatePlan(
          [StudyTask(id: 'bad', title: 'Bad', dueAt: start, minutes: 0)],
          [],
          start,
        ),
        throwsFormatException,
      );
      expect(
        () => normalizeBlocks([
          TimeBlock(start.add(const Duration(hours: 1)), start),
        ], start),
        throwsFormatException,
      );
    },
  );
}
