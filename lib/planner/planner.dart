import 'dart:math';

class StudyTask {
  const StudyTask({
    required this.id,
    required this.title,
    required this.dueAt,
    required this.minutes,
  });
  final String id, title;
  final DateTime dueAt;
  final int minutes;
}

class TimeBlock {
  const TimeBlock(this.start, this.end);
  final DateTime start, end;
}

class Assignment {
  const Assignment(this.task, this.start, this.end, this.reason);
  final StudyTask task;
  final DateTime start, end;
  final String reason;
}

class PlanResult {
  const PlanResult(
    this.assignments,
    this.unscheduled,
    this.dailyMinutes,
    this.violations,
    this.validTasks,
  );
  final List<Assignment> assignments;
  final List<StudyTask> unscheduled;
  final List<int> dailyMinutes;
  final int violations, validTasks;
  double get onTimeRate =>
      validTasks == 0 ? 0 : assignments.length / validTasks;
  double get imbalance {
    final mean = dailyMinutes.reduce((a, b) => a + b) / dailyMinutes.length;
    return sqrt(
      dailyMinutes.map((n) => pow(n - mean, 2)).reduce((a, b) => a + b) /
          dailyMinutes.length,
    );
  }
}

List<TimeBlock> normalizeBlocks(List<TimeBlock> input, DateTime start) {
  final day0 = DateTime.utc(start.year, start.month, start.day);
  final horizon = day0.add(const Duration(days: 7));
  final pieces = <TimeBlock>[];
  for (final block in input) {
    if (!block.end.isAfter(block.start)) {
      throw const FormatException('Availability end must be after start.');
    }
    var a = block.start.toUtc().isBefore(start) ? start : block.start.toUtc();
    final end = block.end.toUtc().isAfter(horizon)
        ? horizon
        : block.end.toUtc();
    while (a.isBefore(end)) {
      final midnight = DateTime.utc(a.year, a.month, a.day + 1);
      final b = end.isBefore(midnight) ? end : midnight;
      pieces.add(TimeBlock(a, b));
      a = b;
    }
  }
  pieces.sort((a, b) => a.start.compareTo(b.start));
  final merged = <TimeBlock>[];
  for (final block in pieces) {
    if (merged.isNotEmpty) {
      final last = merged.last;
      final sameDay =
          last.start.year == block.start.year &&
          last.start.month == block.start.month &&
          last.start.day == block.start.day;
      if (sameDay && !block.start.isAfter(last.end)) {
        merged[merged.length - 1] = TimeBlock(
          last.start,
          block.end.isAfter(last.end) ? block.end : last.end,
        );
        continue;
      }
    }
    merged.add(block);
  }
  return merged;
}

PlanResult generatePlan(
  List<StudyTask> tasks,
  List<TimeBlock> blocks,
  DateTime planningStart, {
  int dailyLimit = 120,
  bool balanced = true,
}) {
  final start = planningStart.toUtc();
  if (tasks.length > 20) {
    throw const FormatException('Use at most 20 unfinished tasks.');
  }
  if (dailyLimit < 60 || dailyLimit > 240) {
    throw const FormatException('Daily limit must be 60 to 240 minutes.');
  }
  if (tasks.any(
    (task) =>
        task.minutes < 15 || task.minutes > 180 || task.title.trim().isEmpty,
  )) {
    throw const FormatException('Tasks need a title and 15 to 180 minutes.');
  }
  if (tasks.map((task) => task.id).toSet().length != tasks.length) {
    throw const FormatException('Task IDs must be unique.');
  }
  final original = normalizeBlocks(blocks, start);
  final free = [...original];
  final ordered = [...tasks]
    ..sort((a, b) {
      final scoreA = balanced
          ? a.dueAt.difference(start).inMinutes - a.minutes
          : a.dueAt.millisecondsSinceEpoch;
      final scoreB = balanced
          ? b.dueAt.difference(start).inMinutes - b.minutes
          : b.dueAt.millisecondsSinceEpoch;
      final compare = scoreA.compareTo(scoreB);
      return compare == 0 ? a.id.compareTo(b.id) : compare;
    });
  final day0 = DateTime.utc(start.year, start.month, start.day);
  final daily = List<int>.filled(7, 0);
  final assigned = <Assignment>[], uncovered = <StudyTask>[];
  for (final task in ordered) {
    int? chosen;
    for (var i = 0; i < free.length; i++) {
      final block = free[i];
      final day = DateTime.utc(
        block.start.year,
        block.start.month,
        block.start.day,
      ).difference(day0).inDays;
      final finish = block.start.add(Duration(minutes: task.minutes));
      if (day < 0 ||
          day > 6 ||
          finish.isAfter(block.end) ||
          finish.isAfter(task.dueAt) ||
          daily[day] + task.minutes > dailyLimit) {
        continue;
      }
      if (chosen == null) {
        chosen = i;
        continue;
      }
      final old = free[chosen];
      final oldDay = DateTime.utc(
        old.start.year,
        old.start.month,
        old.start.day,
      ).difference(day0).inDays;
      if (balanced && daily[day] < daily[oldDay]) {
        chosen = i;
      }
    }
    if (chosen == null) {
      uncovered.add(task);
      continue;
    }
    final block = free[chosen];
    final end = block.start.add(Duration(minutes: task.minutes));
    final day = DateTime.utc(
      block.start.year,
      block.start.month,
      block.start.day,
    ).difference(day0).inDays;
    daily[day] += task.minutes;
    assigned.add(
      Assignment(
        task,
        block.start,
        end,
        balanced
            ? 'Least slack first; prefer a less busy feasible day.'
            : 'Earliest deadline first; earliest fitting block.',
      ),
    );
    if (end == block.end) {
      free.removeAt(chosen);
    } else {
      free[chosen] = TimeBlock(end, block.end);
    }
  }
  assigned.sort((a, b) => a.start.compareTo(b.start));
  var violations = 0;
  for (var i = 0; i < assigned.length; i++) {
    final item = assigned[i];
    if (item.start.isBefore(start) ||
        item.end.isAfter(item.task.dueAt) ||
        item.end.difference(item.start).inMinutes != item.task.minutes ||
        !original.any(
          (block) =>
              !item.start.isBefore(block.start) && !item.end.isAfter(block.end),
        )) {
      violations++;
    }
    if (i > 0 && item.start.isBefore(assigned[i - 1].end)) {
      violations++;
    }
  }
  violations += daily.where((minutes) => minutes > dailyLimit).length;
  return PlanResult(assigned, uncovered, daily, violations, tasks.length);
}

({
  List<StudyTask> tasks,
  List<TimeBlock> blocks,
  DateTime start,
  int dailyLimit,
})
parsePlannerCase(Map<String, dynamic> data) {
  final start = DateTime.parse(data['start'] as String).toUtc();
  final tasks = (data['tasks'] as List).map((raw) {
    final task = raw as Map<String, dynamic>;
    if (task['dueAt'] == null) {
      throw const FormatException('A deadline is required.');
    }
    return StudyTask(
      id: task['id'] as String,
      title: task['title'] as String,
      dueAt: DateTime.parse(task['dueAt'] as String).toUtc(),
      minutes: task['minutes'] as int,
    );
  }).toList();
  final blocks = (data['blocks'] as List)
      .map(
        (raw) => TimeBlock(
          DateTime.parse(raw['start'] as String).toUtc(),
          DateTime.parse(raw['end'] as String).toUtc(),
        ),
      )
      .toList();
  return (
    tasks: tasks,
    blocks: blocks,
    start: start,
    dailyLimit: data['dailyLimit'] as int,
  );
}
