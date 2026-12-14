# FocusNFlow

William Davis

FocusNFlow is an Android study organizer built with Flutter and Firebase. Students can browse simulated study rooms, join course groups, exchange messages, propose sessions, use a shared focus timer, and save a personal study plan.

## Current demo

The shared backend runs locally through Firebase emulators. Room occupancy and the floor plan use synthetic data. Live email/password sign-in, verification, Google sign-in and private preferences were checked separately. The supplied APK uses local mode and needs the host services described below. It is not a standalone live campus deployment.

## Run locally

Use Flutter, Python 3, Firebase CLI, Java supported by the Firebase emulators, and Node.js. Functions declares Node 22. Local tests were run with Node 24, which produced an engine warning.

From the project directory:

```bash
flutter pub get
npm ci --prefix functions
npm ci --prefix tests/firestore
python3 tools/start_local.py
```

Leave that terminal running. In another terminal, seed the synthetic demo records, then run the app:

```bash
npm --prefix functions run seed:local
flutter run -d emulator-5554 --dart-define=USE_FIREBASE_EMULATORS=true
```

Local demo accounts are student1@example.com, student2@example.com and student3@example.com. Their demo-only password is `FocusDemo123!`. Student 1 has publisher/owner controls. These credentials belong to the local synthetic accounts, not the live project.

The Android emulator reaches the host through 10.0.2.2. Local services use Auth 9099, Firestore 8080, Functions 5001 and Storage 9199. Emulator UI is normally http://127.0.0.1:4000. A physical phone needs a different host/network setup. Exit the server with Ctrl+C and allow its export to finish. The startup helper restores the saved .local-data export when present.

## Main screens

- Rooms: capacity and amenity filters, schematic floor plan and timestamped occupancy. Student 1 can publish controlled demo states from room details.
- Groups: course-based groups with capacity checks, ownership and membership controls.
- Group workspace: member chat, session proposals and revisions, shared timer and in-app alerts.
- Planner: private tasks and generated time blocks using deadlines, estimated durations and saved availability. Scroll below the comparison table to review and save the result.
- Profile: account status, saved study preferences and profile image upload.

## Checks

```bash
flutter analyze
flutter test
dart run tools/evaluate_planner.dart
```

The latest Flutter run passed 18 tests. The analyzer reported two deprecation notices for Firebase messaging token APIs. Earlier core checks passed 12 Firestore rules tests and 12 backend tests. The later Storage integration is not covered by those Firestore rules tests.

To run isolated backend/rules tests, stop the long-running local server first so port 8080 is free:

```bash
firebase emulators:exec --config firebase.local.json --project demo-focusnflow --only firestore "npm --prefix tests/firestore test && npm --prefix functions run test:emulator"
```

Restart the server afterward before running the app. Existing npm audit findings still need review. Do not treat the passing tests as a clean dependency audit.

## Planner evaluation

The reproducible cases are in test/fixtures/planner_cases.json. Running tools/evaluate_planner.dart writes evidence/planner_evaluation.csv. The suggested least-slack method is compared with deadline-first ordering using identical inputs and daily limits.

Metrics include constraint violations, on-time completion, workload standard deviation in minutes and uncovered tasks. Lower workload SD means daily study minutes are more evenly distributed across all seven UTC days, including empty days. Both methods had zero violations in the valid fixed cases. In A6, SD was 29.6923 minutes for the suggested method and 43.7059 for the baseline. A3 left two tasks uncovered with both methods. A5 rejected invalid input.

The planner handles up to 20 unfinished tasks. Tasks must fit as whole blocks. It does not guarantee an optimal schedule and does not reserve a group room. Uncovered tasks remain visible so the student can change availability, estimates or deadlines.

## Build and install the local demo APK

```bash
flutter build apk --debug --dart-define=USE_FIREBASE_EMULATORS=true
```

Output: build/app/outputs/flutter-apk/app-debug.apk. The debug build completed successfully. Install it on the running Android emulator while the Firebase services remain running:

```bash
"$HOME/Library/Android/sdk/platform-tools/adb" -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
```

Launch FocusNFlow from the emulator app list. The APK is a coursework debug build. The successful build alone does not establish that every feature in that exact APK has been checked.

## Services and limits

Firestore rules protect private user records and member chat. Functions checks shared operations such as joins, session acceptance and timer controls. Storage rules restrict profile images to their verified owner. Local upload displayed the synthetic demo image.

Live shared Functions and Storage deployment are pending. Actual device push delivery, Remote Config console toggling, Analytics dashboard/funnel receipt and Crashlytics report receipt remain unverified. In-app alerts are separate from operating-system push notifications. Timer synchronization accuracy between two devices has not been measured. See docs/service_checks.md and the feature documents for details.

## Repository and recording

Repository: https://github.com/williammadisondavis/focusnflow

The final recording should demonstrate the app and explain FOC-U1, FOC-U2 and UG-03. Add the accessible recording URL here after uploading it. The separate Demo Guidelines and Grading Rubric still need a final cross-check.
