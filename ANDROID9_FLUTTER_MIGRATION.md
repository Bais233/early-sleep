# EarlySleep 2.0 — Prism UI / Android 9 migration

This branch contains an initial Flutter/Prism UI migration scaffold and does **not** yet produce a standalone APK. The existing Android Gradle project is still Kotlin/Compose; Flutter Android host scaffolding and native MethodChannel integration must be completed before building.

## Compatibility

- Minimum Android version: API 28 / Android 9.
- UI: Flutter and `prism_ui: ^0.1.3` (Flutter >=3.47, Dart >=3.10).
- Native reminders: keep the existing Kotlin AlarmManager, BroadcastReceiver, and service implementation; do not move alarm delivery to Dart.
- The Flutter UI expects `MethodChannel('com.earlysleep.app/alarm')` with `status`, `enableReminder`, `disableReminder`, and `testReminder`.
- Native methods are **not yet implemented**. This is a scaffold, not a release.
- Keep package id `com.earlysleep.app` and existing signing keys if overlay installation is required.

## Permissions and reliability

Android 9 does not require runtime notification permission or Android 12+ exact alarm authorization. Still detect user-disabled notification channels, background restrictions, and battery optimization. Do not promise alerts after force-stop or vendor-level task killing.

## License

`prism_ui` is GPL-3.0, so integration and distribution must comply with GPL obligations. Retain license and third-party notices.

## Build caveat

The current repository retains an Android Gradle layout. A working Flutter project requires `flutter create --platforms android`, careful integration of the existing manifest/services/receivers, Android 9 minSdk 28, and preservation of release signing. Do not publish until a successful build and device test.
