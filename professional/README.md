# HOMIGO CARE — Professional Android App (`pk.homigocare.professional`)

Dedicated Flutter + Kotlin Android application for verified healthcare professionals (Doctors, Nurses, Physiotherapists, Midwives, Home Care Assistants) on the **HOMIGO CARE** platform.

## 1. Prerequisites
- **Flutter SDK**: `>= 3.24.0` (Dart `>= 3.5.0 < 4.0.0`)
- **Android SDK / Java**: JDK 17 (or 21), Android API 35/36
- **Shared Package**: `../shared/homigo_core` (referenced by relative path in `pubspec.yaml`)
- **Firebase Android Config**: Download `google-services.json` for `pk.homigocare.professional` from Firebase Console and place it at:
  `professional/android/app/google-services.json` (git-ignored; never commit)

## 2. Environment & Build Configuration
The app contains **no backend secrets** (all sensitive keys live in Vercel API env vars). Configure the Vercel API base URL at build time:

```bash
flutter pub get
flutter run --dart-define=HOMIGO_API_BASE_URL=https://your-vercel-app.vercel.app
```

> **Note:** If `HOMIGO_API_BASE_URL` is omitted, `AppConfig.apiBaseUrl` defaults to `https://homigo-care-admin.vercel.app` (replace with your deployed Vercel domain).

## 3. Running Tests & Static Checks
Run from the workspace root or `professional/` directory:

```bash
# Shared core unit tests (PhoneUtils, SlotUtils, transitions, i18n parity)
cd shared/homigo_core && flutter test

# Professional app static analysis & widget tests
cd ../../professional && flutter analyze && flutter test

# Android Kotlin unit tests (ImageCompressionHelper)
cd android && ./gradlew testDebugUnitTest
```

## 4. Building Release APK
### Option A — GitHub Actions (Recommended)
Push to `main` or run the workflow **Build Homigo APKs** (`.github/workflows/build-apk.yml`) with `HOMIGO_API_BASE_URL`, `FIREBASE_ANDROID_PRO_JSON` (base64 of `google-services.json`), and optional Android keystore secrets. It outputs `HomigoCare-Professional.apk`.

### Option B — Local Flutter CLI
```bash
cd professional
flutter build apk --release --dart-define=HOMIGO_API_BASE_URL=https://your-vercel-app.vercel.app
```
- Output APK: `professional/build/app/outputs/flutter-apk/app-release.apk`
- Signing: Copy `android/key.properties.example` to `android/key.properties` with your upload keystore credentials; if absent, `android/app/build.gradle.kts` falls back to debug signing so prototype builds always succeed.

## 5. Implemented Screens (`D1–D9` + Notifications)
- **D1**: Animated Splash + WhatsApp OTP Login (Demo OTP `123456`, EN/UR RTL toggle, disclaimer)
- **D2–D4**: 3-step Registration Wizard with local crash-safe draft, Kotlin `HomigoNative` EXIF + <=500 KB image compression, signed Cloudinary photo/doc uploads, and Rejected Re-apply edit mode
- **D5**: Live Status listener (`PENDING`, `APPROVED`, `REJECTED`, `SUSPENDED`) + locked feature guard (`Appointments` & `Availability` require Admin approval)
- **D6**: Dashboard with 6 count-up stats, `Accepting bookings` (`[ADD-15]`), `Online now` RTDB presence (`[ADD-09]`), and Next 3 appointments
- **D7**: Appointments (`Requests`, `Upcoming`, `Past`) with Accept (schedules 1h WorkManager reminder), Decline/Cancel (atomic `slotLocks` release), and Complete
- **D8**: Availability editor (Mon–Sun chips, time pickers, 15/30/45/60m slots, off-dates, live slot preview)
- **D9 + [ADD-11]**: Live profile editor, **Preview Public Profile** (exact patient view + `Verified` disclaimer modal + live reviews), EN/UR toggle, Help/FAQ, Logout
- **D-NOTIF + [ADD-13]**: Day-grouped in-app notifications + optional FCM listener

## 6. Known Limitations & Troubleshooting
- **Flutter SDK not in AI Studio container**: Compile/run/test via GitHub Actions (`.github/workflows/build-apk.yml`) or a local machine with Flutter `>=3.24`.
- **Missing `google-services.json`**: App displays an informative `"Firebase Setup Required"` diagnostic card instead of crashing.
- **Demo Mode (`123456`)**: Enabled by default until owner configures live WhatsApp server (§17 Q1), Cloudinary, and EmailJS in Admin -> Integrations.
