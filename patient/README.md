# HOMIGO CARE — Patient Android App (`pk.homigocare.patient`)

Flutter + Riverpod + `go_router` + Kotlin native module (`HomigoNative`) Android app for patients.

## Status
- **Stage 0 (Current):** Folder skeleton and documentation initialized.
- **Stage 3 (Planned):** Full implementation of P1–P12, Emergency Info sheet, NativeBridge, and APK build.

## Prerequisites
- Flutter SDK (stable) & Dart SDK
- Android Studio / Android SDK (minSdk 24, targetSdk 36)
- `google-services.json` from Firebase Console placed in `patient/android/app/google-services.json` (never commit)
- Official Android Asset Pack (`HomigoCare_Android_Assets.zip`) merged into `patient/android/app/src/main/res/` and `patient/assets/images/`

## Commands (available after Stage 3 setup)
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Build Output
Release APK target path: `patient/HomigoCare-Patient.apk` (see `../docs/BUILD.md`).
