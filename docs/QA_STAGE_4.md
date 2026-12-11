# HOMIGO CARE — Stage 4 Integration QA Report (`QA-01`)

Date: 2026-12-11
Scope: Full cross-app Stage 4 integration QA (`admin/` + `admin/api/` + `firebase/` + `shared/homigo_core/` + `professional/` + `patient/`).

---

## 1. Automated Verification Executed in Container

| Check | Command | Result | Coverage |
|---|---|---|---|
| **Firebase Rules & Emulator Suite** | `firebase emulators:exec --config firebase/firebase.json --only auth,firestore,database "node --test firebase/rules-tests/rules.test.mjs && npm --prefix admin run test"` | **PASS** (`4/4` rules suites + `11/11` Vitest tests) | `DRAFT->PENDING`, `REJECTED->PENDING`, patient privacy, secrets block, `slotLocks` anti-double-booking, immutable reviews, aggregate rating batch, patient `ACTIVE->DELETED` soft delete, `auditLogs` append-only, Stage 1 E2E, **Stage 4 10-min Pitch Flow E2E**, Admin helpers/API unit suite |
| **Admin TypeScript Typecheck** | `npm --prefix admin run typecheck` | **PASS** (`0` errors) | Both Vite React SPA (`tsconfig.json`) and Vercel serverless API (`tsconfig.api.json`) |
| **Admin ESLint** | `npm --prefix admin run lint` | **PASS** (`0` errors / warnings) | React hooks, refresh, TS strict rules |
| **Admin Production Build** | `npm --prefix admin run build` | **PASS** (`dist/` built cleanly in 10.91s) | Tailwind CSS via PostCSS (0 CDN), bundled `@fontsource/inter` & Noto Urdu fonts, Recharts, TanStack Table |
| **EN / UR i18n Key Parity** | Node key audit script | **PASS** (`286/286` ARB & Dart parity; `267/267` used keys resolved) | `app_en.arb`, `app_ur.arb`, `homigo_strings.dart._en`, `homigo_strings.dart._ur` |
| **Static Code Hygiene** | `grep` scan across `admin/`, `shared/`, `professional/`, `patient/` | **PASS** (`0` TODO/FIXME/lorem, `0` Tailwind CDN, `0` hardcoded `Color(0x` outside `design/`, `0` Material `Icons.`) | Cross-monorepo UI/token compliance |
| **Live Firebase Provisioning & Rules Deploy** | `rpc_action` (`GetFirebaseTos`, `ProvisionFirebase`, `DeployRules`) | **PASS** | Live project `gen-lang-client-0790075532`, named DB `ai-studio-android-homigoca-24b3df66-dda1-4227-8dd0-2416c1259fb7`, all 3 Android apps (`com.aistudio.homigocare.kmpqzx`, `pk.homigocare.patient`, `pk.homigocare.professional`) registered, `google-services.json` placed in `app/`, `patient/android/app/`, `professional/android/app/`, `/firestore.rules` deployed |
| **Root Android Wrapper Compile** | `compile_applet` & `./gradlew assembleDebug` | **PASS** | Root Android app compiles cleanly with live `app/google-services.json` + `firebase_applet_config.xml` (Note: `ExampleRobolectricTest` requires network Maven download unavailable in offline sandbox) |

---

## 2. Issues Caught & Fixed During Stage 4 QA
1. **Concurrent `runBootstrap` Admin Creation Race (`admin/api/_lib/bootstrap.ts`):** When Vitest ran multiple E2E test suites concurrently against a fresh Auth Emulator, simultaneous `auth.createUser` calls collided with `"The email address is already in use by another account."`. Fixed by making `admin` creation catch concurrent conflicts cleanly and re-fetch via `auth.getUserByEmail`, plus setting `--no-file-parallelism` in `admin/package.json` for Emulator E2E determinism.
2. **Named Firestore Database Alignment (`patient/`, `professional/`, `admin/`):** Provisioning Firebase via AI Studio created named database `ai-studio-android-homigoca-24b3df66-dda1-4227-8dd0-2416c1259fb7` instead of `(default)`. Wired `HOMIGO_FIRESTORE_DATABASE_ID` (`AppConfig.firestoreDatabaseId`), `resolvePatientFirestore()`, `resolveProFirestore()`, `VITE_FIREBASE_DATABASE_ID`, and `FIREBASE_DATABASE_ID` across all three apps so live provisioned builds work out of the box while remaining overrideable.
3. **Dart Mid-File Import Ordering (`patient/` & `professional/` `app_providers.dart`):** Moved `package:firebase_core/firebase_core.dart` into the top import directives block before static analysis runs in CI.

---

## 3. Pending Verification Requiring Flutter SDK (CI or Local)
Because the AI Studio cloud container does not install `flutter` or `dart`, run the following once in GitHub Actions (`.github/workflows/build-apk.yml`) or on a workstation with Flutter `>= 3.24.0`:
1. `cd shared/homigo_core && flutter pub get && flutter gen-l10n && flutter test`
2. `cd ../../professional && flutter pub get && flutter analyze && flutter test && flutter build apk --release`
3. `cd ../patient && flutter pub get && flutter analyze && flutter test && flutter build apk --release`
4. Copy artifacts to `APK/patient/HomigoCare-Patient.apk` & `APK/professional/HomigoCare-Professional.apk` (automated by `.github/workflows/build-apk.yml`).
5. Execute 3x end-to-end physical/emulator device walkthroughs using `docs/PITCH_DEMO_CARD.md`.
