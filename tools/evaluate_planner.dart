import 'dart:convert';
import 'dart:io';

import 'package:focusnflow/planner/planner.dart';

void main() {
  final cases = jsonDecode(
    File('test/fixtures/planner_cases.json').readAsStringSync(),
  ) as List;
  final lines = <String>[
    'case,method,status,constraint_violations,on_time_completion_rate,workload_sd_minutes,unscheduled_tasks',
  ];
  for (final raw in cases) {
    final fixture = raw as Map<String, dynamic>;
    for (final balanced in [true, false]) {
      final method = balanced ? 'least_slack_balanced' : 'deadline_first';
      try {
        final parsed = parsePlannerCase(fixture);
        final result = generatePlan(
          parsed.tasks,
          parsed.blocks,
          parsed.start,
          dailyLimit: parsed.dailyLimit,
          balanced: balanced,
        );
        lines.add(
          '${fixture['id']},$method,valid,${result.violations},${result.onTimeRate.toStringAsFixed(4)},${result.imbalance.toStringAsFixed(4)},${result.unscheduled.length}',
        );
      } on FormatException {
        lines.add('${fixture['id']},$method,validation_rejected,,,,');
      }
    }
  }
  Directory('evidence').createSync(recursive: true);
  File('evidence/planner_evaluation.csv')
      .writeAsStringSync('${lines.join('\n')}\n');
  stdout.writeln(lines.join('\n'));
  stdout.writeln(
    'Saved evidence/planner_evaluation.csv. Scores are from this run. A7 offline recovery needs a device check.',
  );
}
