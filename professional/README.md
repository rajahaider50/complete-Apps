# HOMIGO CARE — Professional Android App (`pk.homigocare.professional`)

Flutter + Riverpod + `go_router` + Kotlin native module (`HomigoNative`) Android app for healthcare professionals.

## Status
- **Stage 0 (Current):** Folder skeleton and documentation initialized.
- **Stage 2 (Planned):** Full implementation of D1–D9, Notifications, NativeBridge, and APK build.

## Prerequisites
- Flutter SDK (stable) & Dart SDK
- Android Studio / Android SDK (minSdk 24, targetSdk 36)
- `google-services.json` from Firebase Console placed in `professional/android/app/google-services.json` (never commit)
- Official Android Asset Pack (`HomigoCare_Android_Assets.zip`) merged into `professional/android/app/src/main/res/` and `professional/assets/images/`

## Commands (available after Stage 2 setup)
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Build Output
Release APK target path: `professional/HomigoCare-Professional.apk` (see `../docs/BUILD.md`).
