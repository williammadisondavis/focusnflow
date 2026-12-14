# FocusNFlow

A campus study organizer built with Flutter and Firebase.

Owner: William Davis  
Track: Undergraduate  
Target: Android  
Android application ID: com.williamdavis.focusnflow

## Current status

The original Flutter starter passed analysis and its widget test. The debug
APK built, installed and launched on the developer's Android emulator.
Initial navigation is supplied; its verification is pending.
Firebase and study features are not implemented yet.

## Development environment

- Flutter 3.47.3 and Dart 3.13.3
- macOS 15.3, Android SDK 36.0.0
- Android emulator: sdk gphone16k arm64, API 37

## Run and test

```bash
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d YOUR_ANDROID_DEVICE_ID
```

## Planned features

Accounts and preferences, room discovery, course groups, member chat,
session scheduling, a shared focus timer, and an explainable study planner.
Room occupancy will be simulated and labeled. The planner will be compared
with a deadline-first baseline.

## Documentation

- [Delivery checklist](docs/delivery_checklist.md)
- [AI usage log](AI_Usage_Log.md)
- [Progress and verification](docs/progress.md)

Architecture, schema, security and reproducible feature checks will be
added as implemented.

## Final submission artifacts

- PowerPoint: pending
- Tested release APK and installation instructions: pending
- 20–25 minute presentation video: pending
