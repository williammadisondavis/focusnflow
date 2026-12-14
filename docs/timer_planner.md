# Shared timer and study planner

The Timer tab is inside each study group. Only the owner can start, pause and
resume. Firestore stores a revision and authoritative end time. The display
uses a sampled server clock plus Stopwatch elapsed time, so changing the
device clock after synchronization does not change its countdown. Reconnect
and resume refresh the sample. Cached data and unsynced clocks are labeled.
At zero, the end timestamp still restores a completed countdown after relaunch.
Network latency and clock drift remain limits; the two-second target still
needs an observed two-instance comparison. The owner can select 10 seconds
for a short demo. No client can write the timer document.

Planner tasks are private and persistent, linked to the same demo course IDs.
Suggestions use saved weekly availability and its IANA timezone. The engine
clips/merges availability, allocates whole tasks and compares least-slack
ordering with earliest-deadline ordering. The suggested method prefers less
busy feasible UTC days. Both methods use identical blocks and daily limits.
Neither claims optimality. The output lists uncovered work and gives a manual
planning fallback when time is insufficient, data is invalid or no cached
inputs are available. Plan saving is private and never books a group session.

Limits: 20 unfinished tasks, 15–180 minutes each, seven UTC calendar days and
60–240 minutes per UTC day. Availability is converted from the saved timezone
with timezone database offsets. Workload metrics use UTC days, including empty
days. A task must fit a single free block; task splitting is not implemented.
Estimates are user inputs, not claims about learning ability or health.
Tasks can be marked complete and replaced when inputs change.

Fixed cases are in test/fixtures/planner_cases.json. The start is December 1,
2026 at 00:00 UTC. Cases cover normal, exact deadline, overload, overlapping
blocks, invalid input and balance. Run tools/evaluate_planner.dart to produce
evidence/planner_evaluation.csv. The file is computed on each run; no scores
are supplied in advance. A5 is validation-rejected, with numeric metrics blank.
A3 is the infeasible failure case. A7 offline recovery is a separate device
check. Named metrics: constraint violations, on-time completion rate, standard
deviation of seven daily workloads and uncovered task count. Report ties or
worse results honestly. No task, contact or chat data goes to an outside model.

Tests and setup:

```bash
flutter analyze
flutter test
dart run tools/evaluate_planner.dart
firebase emulators:exec --config firebase.local.json --project demo-focusnflow --only firestore "npm --prefix tests/firestore test && npm --prefix functions run test:emulator"
```

Restart the persistent local server after replacing Functions and rules. The
seeder preserves existing records and adds three sample tasks to students 1/2.
Record actual device results and measured evaluation output before recording
the presentation. Storage, device push and live monitoring are still pending;
this package does not claim those integrations are complete.
