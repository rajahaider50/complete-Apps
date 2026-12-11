# HOMIGO CARE — Patient Android App (`pk.homigocare.patient`)

Dedicated Flutter + Kotlin Android application for patients and families booking trusted home-visit doctors, nurses, physiotherapists, midwives, and home care assistants on the **HOMIGO CARE** platform.

## 1. Prerequisites
- **Flutter SDK**: `>= 3.24.0` (Dart `>= 3.5.0 < 4.0.0`)
- **Android SDK / Java**: JDK 17 (or 21), Android API 35/36
- **Shared Package**: `../shared/homigo_core` (referenced by relative path in `pubspec.yaml`)
- **Firebase Android Config**: Download `google-services.json` for `pk.homigocare.patient` from Firebase Console and place it at:
  `patient/android/app/google-services.json` (git-ignored; never commit)

## 2. Environment & Build Configuration
The app contains **no backend secrets** (all sensitive keys live in Vercel API env vars). Configure the Vercel API base URL at build time:

```bash
flutter pub get
flutter run --dart-define=HOMIGO_API_BASE_URL=https://your-vercel-app.vercel.app
```

> **Note:** If `HOMIGO_API_BASE_URL` is omitted, `AppConfig.apiBaseUrl` defaults to `https://homigo-care-admin.vercel.app` (replace with your deployed Vercel domain).

## 3. Running Tests & Static Checks
Run from the workspace root or `patient/` directory:

```bash
# Shared core unit tests (PhoneUtils, SlotUtils, transitions, i18n parity)
cd shared/homigo_core && flutter test

# Patient app static analysis & widget tests
cd ../../patient && flutter analyze && flutter test

# Android Kotlin unit tests (ImageCompressionHelper)
cd android && ./gradlew testDebugUnitTest
```

## 4. Building Release APK
### Option A — GitHub Actions (Recommended)
Push to `main` or run the workflow **Build Homigo APKs** (`.github/workflows/build-apk.yml`) with `HOMIGO_API_BASE_URL`, `FIREBASE_ANDROID_PATIENT_JSON` (base64 of `google-services.json`), and optional Android keystore secrets. It outputs both `patient/HomigoCare-Patient.apk` and `APK/patient/HomigoCare-Patient.apk`.

### Option B — Local Flutter CLI
```bash
cd patient
flutter build apk --release --dart-define=HOMIGO_API_BASE_URL=https://your-vercel-app.vercel.app
mkdir -p ../APK/patient
cp build/app/outputs/flutter-apk/app-release.apk HomigoCare-Patient.apk
cp build/app/outputs/flutter-apk/app-release.apk ../APK/patient/HomigoCare-Patient.apk
```
- Primary build artifact: `patient/build/app/outputs/flutter-apk/app-release.apk`
- Root release folder copy: `APK/patient/HomigoCare-Patient.apk`
- Signing: Copy `android/key.properties.example` to `android/key.properties` with your upload keystore credentials; if absent, `android/app/build.gradle.kts` falls back to debug signing so prototype builds always succeed.

## 5. Implemented Screens (`P1–P12` + Emergency & Additions)
- **P1**: Animated Splash + 3-slide bilingual Onboarding carousel (`onboarding_1..3.jpg`, Skip, Get Started, EN/UR RTL toggle, disclaimer)
- **P2 + [ADD-03]**: WhatsApp OTP Login (Demo OTP `123456`) + Mandatory first-time Consent Screen with unticked Terms & Privacy checkboxes
- **P3**: Create / Edit Patient Profile (6 custom non-emoji vector portrait avatars + optional Cloudinary photo, age, city, medical notes, emergency contact)
- **P4 + [ADD-14] + [ADD-09]**: Patient Home (personalized greeting, search bar, specialty filter chips, top-rated live professionals with RTDB `Online now` badges, promo banner, Emergency 1122 shortcut, Coming Soon tiles)
- **P5 + [ADD-09]**: Professionals List + Filter Bottom Sheet (search, specialty, city, gender, work mode, sort by rating/experience/fee, Hero avatars)
- **P6**: Professional Detail (Verified disclaimer modal, live reviews, native Call/Share via `HomigoNative`, Book Home Visit CTA)
- **P7 + [ADD-02] + [ADD-12]**: 4-step Booking & Reschedule Wizard (Karachi 14-day picker + live `slotLocks`, Self/Family toggle + Red-flag emergency safety check, fee & simulated payment summary, atomic Firestore booking transaction, native Add-to-Calendar intent & 1h WorkManager reminder)
- **P8 & P10**: Appointments (`Upcoming`, `Past`, `Cancelled`) + Detail screen + Reschedule/Cancel (atomic `slotLocks` release) + `proUnavailable` banner + Rating & Review bottom sheet (`avgRating` batch transaction)
- **P9 + [ADD-13]**: Day-grouped In-App Notifications + unread dot + optional FCM listener
- **P11**: Chat UI preview (`DEMO` badge, realistic sample transcript, disabled input explaining future live rollout)
- **P12**: Patient Profile & Settings (Saved Family Members sub-page, EN/UR RTL toggle, Help/FAQ, Emergency Sheet shortcut, soft-delete account, Logout)
- **P-EMERG + [ADD-01]**: Emergency Info Sheet with direct native dialer (`1122` + personal emergency contact) — explicitly states HOMIGO CARE is not an emergency dispatch service

## 6. Known Limitations & Troubleshooting
- **Flutter SDK not in AI Studio container**: Compile/run/test via GitHub Actions (`.github/workflows/build-apk.yml`) or a local machine with Flutter `>=3.24`.
- **Missing `google-services.json`**: App displays an informative `"Firebase Setup Required"` diagnostic card instead of crashing.
- **Demo Mode (`123456`)**: Enabled by default until owner configures live WhatsApp server (§17 Q1), Cloudinary, and EmailJS in Admin -> Integrations.
