# Professional App APK Output (`APK/professional/`)

**Expected APK filename:** `HomigoCare-Professional.apk` (`pk.homigocare.professional`)

> **Why is the `.apk` file not generated inside this container?**
> This AI Studio build container does not include the `flutter` or `dart` SDK, so release APKs cannot be compiled directly here.

## How to Generate `APK/professional/HomigoCare-Professional.apk`
1. **GitHub Actions (Automated, Free):**
   - Push to `main` or open GitHub **Actions -> Build Homigo Care APKs -> Run workflow**.
   - Add GitHub repository secrets if available: `PROFESSIONAL_GOOGLE_SERVICES_JSON_B64` and `HOMIGO_API_BASE_URL`.
   - Download `HomigoCare-Professional-APK` artifact (contains `APK/professional/HomigoCare-Professional.apk`).
2. **Local Build (with Flutter `>=3.24.0`):**
   ```bash
   cd shared/homigo_core && flutter pub get && flutter gen-l10n
   cd ../../professional && flutter pub get && flutter build apk --release
   cp build/app/outputs/flutter-apk/app-release.apk ../APK/professional/HomigoCare-Professional.apk
   cp build/app/outputs/flutter-apk/app-release.apk ./HomigoCare-Professional.apk
   ```
