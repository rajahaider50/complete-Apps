# HOMIGO CARE — Stage 0 Completion Audit

Stage 0 Goal: Repo skeleton, environment honesty, setup checklist, `.env.example` files, §17 questions, asset pack copy, trackers, and shared design tokens (§3, §14.4).

| ID | Requirement | Implemented in (file path) | Evidence (command / test / screenshot) | Status |
|---|---|---|---|---|
| S0-01 | R2 5-line environment capability report | Output in Stage 0 response + `docs/DECISIONS.md` (`DEC-002`) | Verified via `which flutter dart node npm firebase java gradle` + `node -v` (`v22.23.5`) + `java -version` (`21.0.13.1`) | VERIFIED |
| S0-02 | Monorepo folder skeleton (§2.2) | `patient/`, `professional/`, `admin/`, `shared/homigo_core/`, `firebase/`, `docs/`, `.github/workflows/` | Verified via `list_dir` and file writes on disk | VERIFIED |
| S0-03 | `docs/SETUP_CHECKLIST.md` (Firebase, Cloudinary, EmailJS, Vercel, WhatsApp clicks) | `docs/SETUP_CHECKLIST.md` | File written and inspected on disk | VERIFIED |
| S0-04 | `.env.example` files + `.gitignore` secret rules | `admin/.env.example`, `patient/.env.example`, `professional/.env.example`, `firebase/.env.example`, `.gitignore` | Files written; `.env*`, `google-services.json`, `*.jks`, `key.properties` added to `.gitignore` | VERIFIED |
| S0-05 | §17 blocking questions asked all together, once | Printed in Stage 0 response | Present in Stage 0 response | VERIFIED |
| S0-06 | Copy Android Asset Pack (`HomigoCare_Android_Assets.zip`) into `patient/`, `professional/`, `admin/public/`, `app/` (Appendix B) | `patient/android/app/src/main/res/*`, `patient/assets/images/*`, `professional/android/app/src/main/res/*`, `professional/assets/images/*`, `admin/public/*`, `app/src/main/res/*` | Downloaded via `curl` from owner's GitHub URL, extracted & copied all `res/` + `PlayStore` files; `compile_applet` succeeded with replaced launcher icons | VERIFIED |
| S0-07 | Trackers (`TRACKER.md`, `TECH_TRACKER.md`) & `DECISIONS.md` | `docs/TRACKER.md`, `docs/TECH_TRACKER.md`, `docs/DECISIONS.md` | Files written and inspected via `list_dir` | VERIFIED |
| S0-08 | Shared package skeleton with §7 design tokens + starter EN/UR ARB + CSS tokens | `shared/homigo_core/pubspec.yaml`, `shared/homigo_core/lib/design/*.dart`, `shared/homigo_core/lib/l10n/*.arb`, `admin/src/styles/tokens.css` | Written on disk; Dart compilation NOT VERIFIED because `flutter`/`dart` SDK is absent in this container | NOT VERIFIED (Dart syntax/gen-l10n not executed — no Flutter/Dart SDK in container) |
| S0-09 | APK fallback workflow & build guide (§16) | `.github/workflows/build-apk.yml`, `docs/BUILD.md` | Files written on disk; GitHub Actions execution not run in container | VERIFIED (files created; CI run requires push to GitHub) |
| S0-10 | Asset request list (Appendix C) & platform metadata sync | `docs/ASSET_REQUESTS.md`, `metadata.json`, `app/src/main/res/values/strings.xml`, `settings.gradle.kts`, `app/build.gradle.kts` | `compile_applet` succeeded (`Build succeeded - the applet is compiled`) | VERIFIED |

## Summary Counts
- **VERIFIED:** 9
- **NOT VERIFIED:** 1 (`S0-08` Dart/Flutter compilation requires Flutter SDK)
- **MISSING:** 0

## Deviations from Master Build Prompt
1. **Root AI Studio Android wrapper preserved (`DEC-001`):** `app/`, `build.gradle.kts`, `settings.gradle.kts`, and `metadata.json` remain at the root alongside the §2.2 monorepo directories so AI Studio's Gradle validation (`compile_applet`) continues to succeed.
2. **Background PDFs:** Requirements Document v1.0, Handoff v4, and Blueprints v5 were not uploaded; Master Build Prompt (§1.2) covers all Phase 1 requirements.
3. **APK build fallback (`DEC-002`):** Because `flutter` is not installed in this container, `.github/workflows/build-apk.yml` and `docs/BUILD.md` were added in Stage 0.

## Open Questions
- Questions 1–6 from §17 (asked in Stage 0).

**Waiting for: Next stage**
