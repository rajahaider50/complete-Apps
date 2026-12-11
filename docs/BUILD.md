# HOMIGO CARE — APK Build & Delivery Guide

> **Environment Note (Rule R2 / §16):** The AI Studio cloud container used during generation has Node.js, Java 21, Gradle, Firebase CLI, and Android SDK installed, but does **not** include the Flutter or Dart SDK. Therefore, release APKs cannot be compiled directly inside this container. Use either the automated GitHub Actions workflow (`.github/workflows/build-apk.yml`) or the local commands below.

---

## Option A — Automated Free Cloud Build (GitHub Actions)

1. Push the repository to GitHub.
2. Open the **Actions** tab -> select **Build Homigo Care APKs** -> click **Run workflow** (or push to `main` after Stage 2 / Stage 3).
3. Optional GitHub Secrets for Firebase Android configuration (since `google-services.json` is gitignored):
   - `PATIENT_GOOGLE_SERVICES_JSON_B64` (base64 of `patient/android/app/google-services.json`)
   - `PROFESSIONAL_GOOGLE_SERVICES_JSON_B64` (base64 of `professional/android/app/google-services.json`)
4. Download the workflow artifacts `HomigoCare-Patient-APK` and `HomigoCare-Professional-APK` (each archive already places a copy under `APK/patient/` and `APK/professional/`), or copy the `.apk` files directly to:
   - `APK/patient/HomigoCare-Patient.apk` (and `patient/HomigoCare-Patient.apk`)
   - `APK/professional/HomigoCare-Professional.apk` (and `professional/HomigoCare-Professional.apk`)

---

## Option B — Local Build (Android Studio / Terminal)

### Prerequisites
- Flutter SDK (stable, `>=3.24.0`) and Dart SDK (`>=3.5.0`)
- Android Studio / Android SDK (`minSdk 24`, `targetSdk` latest stable)
- `patient/android/app/google-services.json` and `professional/android/app/google-services.json` downloaded from Firebase Console.

### 1. Generate localizations in shared core
```bash
cd shared/homigo_core
flutter pub get
flutter gen-l10n
```

### 2. Build Patient App APK (`pk.homigocare.patient`)
```bash
cd ../../patient
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=HOMIGO_API_BASE_URL=https://your-vercel-project.vercel.app/api
mkdir -p ../APK/patient
cp build/app/outputs/flutter-apk/app-release.apk ./HomigoCare-Patient.apk
cp build/app/outputs/flutter-apk/app-release.apk ../APK/patient/HomigoCare-Patient.apk
```

### 3. Build Professional App APK (`pk.homigocare.professional`)
```bash
cd ../professional
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=HOMIGO_API_BASE_URL=https://your-vercel-project.vercel.app/api
mkdir -p ../APK/professional
cp build/app/outputs/flutter-apk/app-release.apk ./HomigoCare-Professional.apk
cp build/app/outputs/flutter-apk/app-release.apk ../APK/professional/HomigoCare-Professional.apk
```

### Signing Note
- A `key.properties.example` template will be provided in each app's `android/` folder during Stage 2/3. For the school pitching prototype, default debug signing is permitted if no release keystore is configured; release builds via `key.properties` are supported out of the box.
