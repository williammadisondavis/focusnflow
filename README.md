# FocusNFlow

Campus study organizer. William Davis, solo undergraduate project, Android.

## Status

Verified by William: starter/navigation build, email registration, email
verification, sign out, password sign in and Google sign in on Android.
The authentication package's six widget tests passed. Analyzer style fixes
were applied locally; repeat analysis after each package update.

This update supplies campus/demo authorization and private preferences.
Their device and security tests are pending. Rooms, groups, chat, sessions,
shared timer and planner remain planned. Room occupancy will be simulated
and labeled. Do not interpret placeholder screens as completed features.

## Environment and setup

- Flutter 3.47.3 / Dart 3.13.3, macOS 15.3
- Android SDK 36.0.0; tested development emulator API 37, arm64
- Project focusnflow-42310; package com.williamdavis.focusnflow
- Node 24.12.0; Firebase CLI 15.34.2; FlutterFire CLI 1.5.0
- Firebase: enable Email/Password and Google, register signing fingerprints,
  enable Analytics and create the default Standard Firestore database.

```bash
flutter pub get
flutterfire configure --project=focusnflow-42310 --platforms=android
python3 tools/check_auth_setup.py
python3 tools/configure_firestore.py
firebase deploy --only firestore:rules --project=focusnflow-42310
flutter analyze
flutter test
flutter run -d YOUR_ANDROID_DEVICE_ID
```

Verified campus accounts use gsu.edu/student.gsu.edu. Demo accounts require
administrator approval as described in the security notes. No passwords or
service account credentials belong in this repository.

## Documentation and tests

- [Delivery checklist](docs/delivery_checklist.md)
- [Authentication tests](docs/authentication.md)
- [Preferences, architecture and security](docs/preferences_security.md)
- [Progress](docs/progress.md)
- [AI usage log](AI_Usage_Log.md)

Rules testing instructions are in the security notes. Install dependencies in
tests/firestore, then run them through the Firestore emulator. Use synthetic
data. Record expected/observed results and limitations as work is verified.

## Submission artifacts

- PowerPoint: pending
- Tested release APK and installation instructions: pending
- Accessible 20–25 minute video: pending

The final README must link all artifacts. iCollege requires both repository
and video URLs. Campus preferences alone do not complete the final submission.
