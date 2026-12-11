# HOMIGO CARE — Architecture & Product Decisions Log

Every decision, sensible default (Rule R7), or free-tier trade-off (Rule R5) is recorded here with its rationale and how to change it.

---

## DEC-001: Preserve AI Studio Android Template Wrapper Alongside §2.2 Monorepo
- **Decision:** Keep the root AI Studio Android Gradle template (`app/`, `build.gradle.kts`, `settings.gradle.kts`, `metadata.json`) updated with `Homigo Care` branding while placing the three deliverables in the exact §2.2 root directories (`patient/`, `professional/`, `admin/`, `shared/homigo_core/`, `firebase/`, `docs/`, `.github/workflows/`).
- **Reason:** AI Studio's platform metadata and Android build validation expect `metadata.json`, `settings.gradle.kts`, and `app/build.gradle.kts` to remain intact at the repository root, while the Master Build Prompt requires the `patient/`, `professional/`, `admin/` monorepo layout.
- **How to change:** If exporting exclusively as a standalone monorepo outside AI Studio, the root `app/` wrapper files can be removed without affecting `patient/`, `professional/`, or `admin/`.

## DEC-002: Cloud APK Build via GitHub Actions (Environment Honesty R2 / §16)
- **Decision:** Provide `.github/workflows/build-apk.yml` and `docs/BUILD.md` for compiling `patient/HomigoCare-Patient.apk` and `professional/HomigoCare-Professional.apk` in CI or locally via Android Studio.
- **Reason:** The current container has Node.js 22, Java 21, Gradle 9.3, Firebase CLI, and Android SDK installed, but does **not** have `flutter` or `dart` installed. Per Rule R1/R2 and §16, we never fake an APK and instead supply the reproducible CI workflow and local build commands.
- **How to change:** Install Flutter SDK locally (or push to GitHub to trigger `.github/workflows/build-apk.yml`) and copy the produced universal release APKs into `patient/HomigoCare-Patient.apk` and `professional/HomigoCare-Professional.apk`.

## DEC-003: Stage 0 Asset Pack & Reference PDFs
- **Decision:** Downloaded `HomigoCare_Android_Assets.zip` from the owner's GitHub repository and installed its `res/` and logo PNGs into `patient/`, `professional/`, `admin/public/`, and the root `app/` wrapper. Reference PDFs (Requirements v1.0, Handoff v4, Blueprints v5) remain optional background; per §1.2/§1.3, the Master Build Prompt is the final authority.
- **Reason:** Owner provided the GitHub URL for `HomigoCare_Android_Assets.zip` so Appendix B is now fulfilled.
- **How to change:** Replace files in `patient/android/app/src/main/res/`, `professional/android/app/src/main/res/`, `*/assets/images/`, and `admin/public/` if updated branding assets are supplied later.

## DEC-004: Sensible Defaults Pending §17 Owner Answers
- **Decision:** Adopt the Master Build Prompt's recommended defaults until the owner overrides them in §17:
  1. WhatsApp adapter: mock adapter + Demo Mode ON (`OTP 123456`) until owner provides their JavaScript snippet.
  2. Firebase regions: Firestore `asia-south1` (Mumbai), RTDB `asia-southeast1` (Singapore).
  3. EmailJS: free single generic template (`to_email`, `to_name`, `subject`, `title`, `message`, `cta_text`, `cta_url`) with a daily cap setting in Admin.
  4. Demo phone whitelist: `0300-1234567`, `0301-7654321`, `0302-1112223` always accept `123456`.
  5. Additions: keep `[ADD-01]` through `[ADD-17]` (`ADD-13` FCM implemented last after all Must-Haves pass).
- **Reason:** Rule R7 requires applying sensible defaults so Stage 0 setup and documentation are complete without blocking on non-critical preferences.
- **How to change:** Answer the §17 questions in the next message; all defaults are configurable in `admin/api/` and `settings/app` / `settings/integrations`.

---

## DEC-005: Single Seed Source in `admin/api/_lib/bootstrap.ts`
- **Decision:** Keep all Firestore/RTDB bootstrap, demo seed (`§13.2`), and demo reset logic exclusively inside `admin/api/_lib/bootstrap.ts` (`runBootstrap`), documented by `firebase/seed/README.md`, rather than duplicating a second seed script under `firebase/seed/`.
- **Reason:** Prevents schema drift between Admin Panel's `Initialize System` / `Load demo data` / `Reset demo data` buttons (`POST /api/bootstrap`) and CLI seeding, and keeps `slotLocks`, `admins/{uid}`, Auth custom claims, and RTDB nodes synchronized in one atomic flow.
- **How to change:** Import `runBootstrap` from `admin/api/_lib/bootstrap.ts` if a separate Node CLI runner is added later.

## DEC-006: `DRAFT` Intermediate Status for First-Time Professional Onboarding
- **Decision:** Added `'DRAFT'` to `ProfessionalStatus` (`admin/src/types.ts` and `firebase/firestore.rules`) when `POST /api/auth/otp-verify` provisions a brand-new professional stub before registration Steps 1–3 (`D2–D4`) are completed. Submitting Step 3 (`D4`) transitions `status` from `'DRAFT'` to `'PENDING'`.
- **Reason:** Avoids surfacing incomplete registration stubs inside the Admin Pending Approval Queue (`A3`) while letting the Professional App save step-by-step progress safely under Firestore security rules.
- **How to change:** Remove `'DRAFT'` in `admin/src/types.ts` and `firebase/firestore.rules` if professional accounts are only written on final Step 3 submission.

## DEC-007: Catch-All Serverless Router (`admin/api/[...path].ts`) + `/admin/` Vite Base
- **Decision:** Consolidated all Vercel serverless endpoints behind `admin/api/[...path].ts` paired with `admin/vercel.json` rewrites (`/api/(.*)` -> `/api/[...path]`, `/` -> `/admin`, `/admin/(.*)` -> `/index.html`) and `vite.config.ts` `base: '/admin/'`.
- **Reason:** Vercel Hobby plan caps serverless functions per deployment; using one catch-all TypeScript router stays well under Hobby function limits while routing cleanly to `/api/health`, `/api/bootstrap`, `/api/auth/otp-*`, `/api/upload/sign`, `/api/notify`, and `/api/admin/*`.
- **How to change:** Split routes into individual `admin/api/*.ts` files only if upgrading beyond Vercel Hobby limits.

## DEC-008: `ContinuousRectangleBorder` for Flutter `>=3.24` Squircle Compatibility
- **Decision:** Used Flutter's built-in `ContinuousRectangleBorder` in `HomigoSpacing` and `HomigoCard` instead of `RoundedSuperellipseBorder` (which requires Flutter `3.32+`).
- **Reason:** Both `shared/homigo_core` and `professional` declare `flutter: ">=3.24.0"` to compile reliably across both older stable toolchains and latest Flutter releases without SDK mismatch, while keeping the exact continuous squircle corner aesthetic (§7.3).
- **How to change:** Swap `ContinuousRectangleBorder` back to `RoundedSuperellipseBorder` if the minimum Flutter SDK constraint is raised to `>=3.32.0`.

## DEC-009: 2-Tab Unapproved Navigation Shell & `LockedFeatureScreen` Guard
- **Decision:** Configured `go_router` `ShellRoute` in `professional/lib/core/router/app_router.dart` so unapproved (`DRAFT`/`PENDING`/`REJECTED`/`SUSPENDED`) accounts display a 2-tab `HomigoGlassBottomNav` (`Status`, `Profile`), while `APPROVED` accounts display 4 tabs (`Dashboard`, `Appointments`, `Availability`, `Profile`). Direct routes to `/appointments` or `/availability` when unapproved render `LockedFeatureScreen`.
- **Reason:** Matches §9 Professional navigation rules and prevents accidental schedule/booking actions before Admin approval while giving clear feedback if deep-linked.
- **How to change:** Adjust `_ProfessionalShell` and `_ApprovedGate` in `professional/lib/core/router/app_router.dart`.

## DEC-010: Root `APK/` Mirror Folder Alongside App-Level APKs
- **Decision:** Created root `APK/patient/` and `APK/professional/` folders and updated `.github/workflows/build-apk.yml` + `docs/BUILD.md` so every release build copies `HomigoCare-Patient.apk` and `HomigoCare-Professional.apk` both to `<app>/HomigoCare-*.apk` (§14.1) and `APK/<app>/HomigoCare-*.apk`.
- **Reason:** Owner explicitly requested dedicated root `APK/patient/` and `APK/professional/` folders so compiled APK artifacts stay easy to locate and verify on every update.
- **How to change:** Remove the `APK/` copy steps in `.github/workflows/build-apk.yml` and `docs/BUILD.md` if only `<app>/HomigoCare-*.apk` paths are desired.

## DEC-011: Patient Rating Aggregate Rule & Custom Vector Portrait Avatars
- **Decision:** Updated `firebase/firestore.rules` to allow a signed-in `patient` updating an `APPROVED` professional document **exclusively** for `['avgRating', 'totalRatings', 'updatedAt']` with `totalRatings == old + 1` and `avgRating` bounded in `[1.0, 5.0]` (never `feePKR`, `status`, or `documents`), and built `PatientAvatarWidget` using 6 non-emoji `CustomPainter` portrait medallions styled from `HomigoColors` tokens.
- **Reason:** Free-tier Spark backend uses no Cloud Functions, so P10's atomic review + average rating batch runs directly from the Patient client safely via strict field-whitelist rules, while `PatientAvatarWidget` satisfies §7.2 (no emoji icons or placeholder grey circles).
- **How to change:** Tighten rating calculation to a Cloud Function later if migrating off Spark, or swap `PatientAvatarWidget` presets with PNG portraits in `patient/assets/images/`.

## DEC-012: Live Provisioned Firebase Project (`gen-lang-client-0790075532`) & Named Firestore Database Wiring
- **Decision:** Provisioned Firebase via AI Studio RPC (`gen-lang-client-0790075532`, named database `ai-studio-android-homigoca-24b3df66-dda1-4227-8dd0-2416c1259fb7`) for all three Android package IDs (`com.aistudio.homigocare.kmpqzx`, `pk.homigocare.patient`, `pk.homigocare.professional`), copied git-ignored `google-services.json` to `patient/android/app/` and `professional/android/app/`, deployed live `/firestore.rules` via `DeployRules`, and added configurable `HOMIGO_FIRESTORE_DATABASE_ID` / `FIREBASE_DATABASE_ID` / `VITE_FIREBASE_DATABASE_ID`.
- **Reason:** User requested real Firebase connection in Stage 4; registering all 3 package IDs under one project lets Admin, Patient, and Professional share one live Spark backend seamlessly while keeping `(default)` database overrideable if migrating to a separate Firebase console project.
- **How to change:** Pass `--dart-define=HOMIGO_FIRESTORE_DATABASE_ID=(default)` during `flutter build apk` and replace `google-services.json` if pointing to another Firebase project.
