# HOMIGO CARE — Feature Tracker

Status values: `TODO` · `WIP` · `DONE` · `VERIFIED` (or `BLOCKED`)

## Infrastructure & Shared Core
| ID | Feature | Project | Technology | Done in file | Status |
|---|---|---|---|---|---|
| INF-01 | Firebase project files: rules, indexes, RTDB rules, emulator tests | firebase | Firestore, RTDB, Node test + Emulator | `firebase/firebase.json`, `firebase/firestore.rules`, `firebase/firestore.indexes.json`, `firebase/database.rules.json`, `firebase/rules-tests/rules.test.mjs` | VERIFIED |
| INF-02 | Initialize System + seed + reset | admin/api | TypeScript, Firebase Admin SDK | `admin/api/_lib/bootstrap.ts`, `admin/api/[...path].ts`, `firebase/seed/README.md` | VERIFIED |
| INF-03 | OTP send/verify + custom token (demo + live) | admin/api | TypeScript, Firebase Auth | `admin/api/_lib/otp.ts`, `admin/api/_lib/phone.ts`, `admin/tests/emulator-flow.e2e.test.ts` | VERIFIED |
| INF-04 | WhatsApp adapter (asks owner; mock until then) | admin/api | TypeScript/JS, owner server | `admin/api/_lib/whatsapp.ts` (mock active pending §17 Q1) | DONE |
| INF-05 | Cloudinary signed upload + private doc URL | admin/api | TypeScript, Cloudinary | `admin/api/_lib/cloudinary.ts`, `admin/api/_lib/handlers.ts` | DONE |
| INF-06 | EmailJS notifications | admin/api | TypeScript, EmailJS REST | `admin/api/_lib/emailjs.ts`, `admin/api/_lib/handlers.ts` | DONE |
| INF-07 | Health endpoint + Setup Wizard data | admin/api | TypeScript | `admin/api/_lib/handlers.ts`, `admin/api/[...path].ts` | DONE |
| INF-08 | Vercel deployment config + env checklist | admin | Vercel, `.env.example` | `admin/vercel.json`, `admin/.env.example`, `admin/tsconfig.api.json`, `docs/SETUP_CHECKLIST.md` | DONE |
| INF-09 | Shared design tokens, widgets, i18n, NativeBridge | shared | Dart, Kotlin, CSS tokens | `shared/homigo_core/lib/design/*`, `shared/homigo_core/lib/l10n/*`, `shared/homigo_core/lib/widgets/*`, `shared/homigo_core/lib/services/*`, `admin/src/styles/tokens.css`, `admin/tailwind.config.js` | DONE (286/286 EN/UR parity verified; Flutter test CI-pending) |

## Admin Panel Screens (A1–A10)
| ID | Feature | Project | Technology | Done in file | Status |
|---|---|---|---|---|---|
| A1 | Admin Login (split brand panel, 5-fail lockout, admin claim) | admin | React, TS, Firebase Auth | `admin/src/pages/LoginPage.tsx`, `admin/src/context/AuthContext.tsx` | DONE |
| A2 | Dashboard (6 stat cards, charts, RTDB live feed) | admin | React, TS, Recharts, Firestore | `admin/src/pages/DashboardPage.tsx`, `admin/src/components/StatCard.tsx` | DONE |
| A3 | Pending Queue (table, filters, Approve/Reject dialogs) | admin | React, TS, TanStack Table | `admin/src/pages/PendingQueuePage.tsx`, `admin/src/components/DataTable.tsx` | DONE |
| A4 | Professional Detail (photo, signed doc viewer, timeline) | admin | React, TS, Cloudinary API | `admin/src/pages/ProfessionalDetailPage.tsx` | DONE |
| A5 | All Professionals (approved/rejected/suspended, actions) | admin | React, TS, TanStack Table | `admin/src/pages/ProfessionalsPage.tsx` | DONE |
| A6 | Patients (table, search, detail + medical notes, suspend/delete) | admin | React, TS, TanStack Table | `admin/src/pages/PatientsPage.tsx` | DONE |
| A7 | Appointments (table, filters, drawer, batch cancel, CSV) | admin | React, TS, TanStack Table | `admin/src/pages/AppointmentsPage.tsx` | DONE |
| A8 | Settings (admin profile, Demo Mode, EN/UR disclaimer editor) | admin | React, TS, Firestore | `admin/src/pages/SettingsPage.tsx` | DONE |
| A9 | Integrations & Setup Wizard (Firebase, Cloudinary, EmailJS, WhatsApp, health) | admin | React, TS, Vercel API | `admin/src/pages/IntegrationsPage.tsx` | DONE |
| A10 | Activity Log (realtime auditLogs table + filters) | admin | React, TS, Firestore | `admin/src/pages/ActivityLogPage.tsx` | DONE |

## Professional App Screens (D1–D9 + Notifications)
| ID | Feature | Project | Technology | Done in file | Status |
|---|---|---|---|---|---|
| D1 | Splash + Login (phone + OTP, demo box, disclaimer) | professional | Flutter/Dart | `professional/lib/features/auth/splash_screen.dart`, `professional/lib/features/auth/login_screen.dart` | DONE (Flutter/APK CI-pending) |
| D2 | Registration 1/3 Personal (photo crop + Kotlin compress + upload) | professional | Flutter/Dart, Kotlin | `professional/lib/features/registration/registration_wizard_screen.dart`, `professional/lib/features/registration/registration_draft.dart`, `professional/android/app/src/main/kotlin/pk/homigocare/professional/ImageCompressionHelper.kt` | DONE (Flutter/Gradle CI-pending) |
| D3 | Registration 2/3 Professional (type -> specialty, fee, bio) | professional | Flutter/Dart | `professional/lib/features/registration/registration_wizard_screen.dart` | DONE (Flutter/APK CI-pending) |
| D4 | Registration 3/3 Documents (CNIC/Licence/Degree private upload) | professional | Flutter/Dart, Cloudinary | `professional/lib/features/registration/registration_wizard_screen.dart`, `professional/lib/core/services/professional_repository.dart`, `firebase/firestore.rules` | DONE (DRAFT->PENDING rule VERIFIED; Flutter/APK CI-pending) |
| D5 | Status Screen (live PENDING/APPROVED/REJECTED/SUSPENDED + re-apply) | professional | Flutter/Dart, Firestore | `professional/lib/features/status/status_screen.dart`, `professional/lib/core/router/app_router.dart` | DONE (Flutter/APK CI-pending) |
| D6 | Dashboard (stats, next 3, quick actions, presence/accepting) | professional | Flutter/Dart, Firestore, RTDB | `professional/lib/features/dashboard/dashboard_screen.dart`, `professional/lib/core/services/professional_repository.dart` | DONE (Flutter/APK CI-pending) |
| D7 | Appointments (Requests/Upcoming/Past, Accept/Decline/Complete/Cancel) | professional | Flutter/Dart, Firestore | `professional/lib/features/appointments/appointments_screen.dart`, `professional/lib/core/services/professional_repository.dart` | DONE (Flutter/APK CI-pending) |
| D8 | Availability (Mon-Sun toggles, time pickers, slot length, off-dates) | professional | Flutter/Dart, Firestore | `professional/lib/features/availability/availability_screen.dart`, `shared/homigo_core/lib/utils/slot_utils.dart` | DONE (Flutter/APK CI-pending) |
| D9 | Profile / Settings (edit fields, public preview, EN/UR, logout) | professional | Flutter/Dart | `professional/lib/features/profile/profile_screen.dart`, `professional/lib/features/profile/public_preview_sheet.dart` | DONE (Flutter/APK CI-pending) |
| D-NOTIF | In-app notifications + 1h WorkManager reminder | professional | Flutter/Dart, Kotlin | `professional/lib/features/notifications/notifications_screen.dart`, `professional/lib/core/services/fcm_service.dart`, `professional/android/app/src/main/kotlin/pk/homigocare/professional/ReminderWorker.kt`, `MainActivity.kt` | DONE (Flutter/Gradle CI-pending) |

## Patient App Screens (P1–P12 + Emergency)
| ID | Feature | Project | Technology | Done in file | Status |
|---|---|---|---|---|---|
| P1 | Splash + Onboarding (3 slides, language pill, disclaimer) | patient | Flutter/Dart | `patient/lib/features/auth/splash_screen.dart`, `patient/lib/features/auth/onboarding_screen.dart`, `patient/assets/images/onboarding_*.jpg` | DONE (Flutter/APK CI-pending) |
| P2 | Login Phone + OTP + first-time consent | patient | Flutter/Dart | `patient/lib/features/auth/login_screen.dart`, `patient/lib/features/auth/consent_screen.dart` | DONE (Flutter/APK CI-pending) |
| P3 | Create / Edit Profile (avatar picker, medical notes, emergency contact) | patient | Flutter/Dart, Firestore | `patient/lib/features/profile/profile_setup_screen.dart`, `patient/lib/core/widgets/patient_avatar.dart`, `patient/lib/core/services/patient_repository.dart` | DONE (Flutter/APK CI-pending) |
| P4 | Home (greeting, search, specialty chips, top rated, banner, coming soon) | patient | Flutter/Dart, Firestore | `patient/lib/features/home/home_screen.dart`, `patient/assets/images/home_promo_banner.jpg` | DONE (Flutter/APK CI-pending) |
| P5 | Professionals List + Filters (search, filter sheet, sort, Hero) | patient | Flutter/Dart, Firestore | `patient/lib/features/professionals/professionals_list_screen.dart` | DONE (Flutter/APK CI-pending) |
| P6 | Professional Detail (verified info sheet, reviews, call/share/book) | patient | Flutter/Dart, Kotlin | `patient/lib/features/professionals/professional_detail_screen.dart`, `patient/android/app/src/main/kotlin/pk/homigocare/patient/MainActivity.kt` | DONE (Flutter/APK CI-pending) |
| P7 | Book Appointment (4-step wizard, live slotLocks transaction, calendar intent) | patient | Flutter/Dart, Firestore, Kotlin | `patient/lib/features/booking/booking_wizard_screen.dart`, `patient/lib/core/services/patient_repository.dart`, `patient/android/app/src/main/kotlin/pk/homigocare/patient/ReminderWorker.kt` | DONE (slotLocks rule VERIFIED; Flutter/APK CI-pending) |
| P8 | Appointments (Upcoming/Past/Cancelled, reschedule, cancel, proUnavailable) | patient | Flutter/Dart, Firestore | `patient/lib/features/appointments/appointments_screen.dart`, `patient/lib/features/appointments/appointment_detail_screen.dart`, `patient/lib/core/services/patient_repository.dart` | DONE (Flutter/APK CI-pending) |
| P9 | Notifications (grouped by day, unread dot, 1h reminder) | patient | Flutter/Dart, Kotlin | `patient/lib/features/notifications/notifications_screen.dart`, `patient/lib/core/services/fcm_service.dart`, `patient/android/app/src/main/kotlin/pk/homigocare/patient/ReminderWorker.kt` | DONE (Flutter/APK CI-pending) |
| P10 | Rating & Review (bottom sheet, 1-5 stars, avg transaction) | patient | Flutter/Dart, Firestore | `patient/lib/features/appointments/rating_sheet.dart`, `patient/lib/core/services/patient_repository.dart`, `firebase/firestore.rules` | DONE (rating rule VERIFIED; Flutter/APK CI-pending) |
| P11 | Chat (UI-only realistic sample + disabled input) | patient | Flutter/Dart | `patient/lib/features/chat/chat_screen.dart` | DONE (Flutter/APK CI-pending) |
| P12 | Profile / Settings (family members, EN/UR, FAQ, delete account, logout) | patient | Flutter/Dart, Firestore | `patient/lib/features/profile/profile_screen.dart`, `patient/lib/features/profile/family_members_screen.dart`, `firebase/firestore.rules` | DONE (soft-delete rule VERIFIED; Flutter/APK CI-pending) |
| P-EMERG | Emergency Info Sheet (call 1122 + emergency contact, no dispatch claim) | patient | Flutter/Dart, Kotlin | `patient/lib/features/emergency/emergency_sheet.dart`, `patient/android/app/src/main/kotlin/pk/homigocare/patient/MainActivity.kt` | DONE (Flutter/APK CI-pending) |

## Additions (§11.2 — owner may keep/remove)
| ID | Feature | Keep/Remove | Project | Done in file | Status |
|---|---|---|---|---|---|
| ADD-01 | Emergency info sheet with native Call 1122 | Keep (default) | patient | `patient/lib/features/emergency/emergency_sheet.dart`, `patient/lib/features/home/home_screen.dart`, `patient/lib/features/profile/profile_screen.dart` | DONE (Flutter/APK CI-pending) |
| ADD-02 | Red-flag check in booking | Keep (default) | patient | `patient/lib/features/booking/booking_wizard_screen.dart`, `patient/test/patient_widget_test.dart` | DONE (Flutter/APK CI-pending) |
| ADD-03 | Consent screen (Terms, Privacy, unticked separate checkboxes) | Keep (default) | patient | `patient/lib/features/auth/consent_screen.dart`, `patient/core/router/app_router.dart`, `patient/test/patient_widget_test.dart` | DONE (Flutter/APK CI-pending) |
| ADD-04 | Audit log + Activity page | Keep (default) | admin | `admin/src/pages/ActivityLogPage.tsx`, `admin/api/_lib/handlers.ts` | DONE |
| ADD-05 | Integrations & Setup Wizard + health check in Admin | Keep (default) | admin | `admin/src/pages/IntegrationsPage.tsx`, `admin/api/_lib/handlers.ts` | DONE |
| ADD-06 | Demo Mode, demo-phone whitelist, demo reset | Keep (default) | admin/api, apps | `admin/api/_lib/otp.ts`, `admin/api/_lib/bootstrap.ts`, `professional/lib/features/auth/login_screen.dart`, `patient/lib/features/auth/login_screen.dart` | VERIFIED (API + emulator) / DONE (pro & patient; Flutter CI-pending) |
| ADD-07 | Email (EmailJS) and WhatsApp notifications on key events | Keep (default) | admin/api | `admin/api/_lib/emailjs.ts`, `admin/api/_lib/whatsapp.ts`, `admin/api/_lib/handlers.ts` | DONE (mock WA) |
| ADD-08 | Private real document upload (Cloudinary authenticated) | Keep (default) | professional, admin | `admin/api/_lib/cloudinary.ts`, `shared/homigo_core/lib/services/api_client.dart`, `professional/lib/features/registration/registration_wizard_screen.dart` | DONE (live upload awaits Cloudinary env) |
| ADD-09 | "Online now" presence (RTDB) | Keep (default) | all | `firebase/database.rules.json`, `admin/src/pages/DashboardPage.tsx`, `professional/lib/core/services/professional_repository.dart`, `patient/lib/core/services/patient_repository.dart` | DONE (pro, patient & admin) |
| ADD-10 | Offline banner + Firestore cache | Keep (default) | all | `admin/src/components/States.tsx`, `shared/homigo_core/lib/widgets/homigo_states.dart`, `professional/lib/main.dart`, `patient/lib/main.dart` | DONE (pro, patient & admin) |
| ADD-11 | Public-profile preview for professionals | Keep (default) | professional | `professional/lib/features/profile/public_preview_sheet.dart`, `professional/lib/features/profile/profile_screen.dart` | DONE (Flutter/APK CI-pending) |
| ADD-12 | Real Add-to-Calendar | Keep (default) | patient, Kotlin | `shared/homigo_core/lib/services/native_bridge.dart`, `patient/android/app/src/main/kotlin/pk/homigocare/patient/MainActivity.kt`, `patient/lib/features/booking/booking_wizard_screen.dart` | DONE (Flutter/Gradle CI-pending) |
| ADD-13 | FCM push notifications via Vercel (optional, last) | Keep (last) | all | `professional/lib/core/services/fcm_service.dart`, `patient/lib/core/services/fcm_service.dart`, `patient/lib/features/notifications/notifications_screen.dart` | DONE (pro & patient) |
| ADD-14 | Coming Soon tiles (Lab, Pharmacy, Equipment, Hospital Support) | Keep (default) | patient | `patient/lib/features/home/home_screen.dart` | DONE (Flutter/APK CI-pending) |
| ADD-15 | "Accepting bookings" pause toggle | Keep (default) | professional | `professional/lib/features/dashboard/dashboard_screen.dart`, `professional/lib/core/services/professional_repository.dart` | DONE (Flutter/APK CI-pending) |
| ADD-16 | Accessibility pass: TalkBack, 48dp targets, 1.3x font scale, contrast | Keep (default) | all | `shared/homigo_core/lib/widgets/*`, `shared/homigo_core/lib/design/*`, `professional/lib/*`, `patient/lib/*` | DONE (shared, pro & patient; Flutter CI-pending) |
| ADD-17 | Admin CSV export of appointments | Keep (default) | admin | `admin/src/pages/AppointmentsPage.tsx`, `admin/src/lib/helpers.ts` | VERIFIED |

## QA & Release
| ID | Feature | Project | Technology | Done in file | Status |
|---|---|---|---|---|---|
| QA-01 | Rules tests, unit/widget tests, manual matrix, 3x demo rehearsal | all | emulator, flutter test, vitest | `firebase/rules-tests/rules.test.mjs`, `admin/tests/pitch-flow-stage4.e2e.test.ts`, `patient/test/patient_widget_test.dart`, `professional/test/professional_widget_test.dart`, `docs/QA_STAGE_4.md` | DONE (11/11 Vitest + 4/4 Rules VERIFIED; Flutter widget/device CI-pending) |
| REL-01 | APK patient, APK professional, Admin URL, docs, demo card | all | Flutter, GitHub Actions, Vercel | `.github/workflows/build-apk.yml`, `docs/BUILD.md`, `docs/DEMO_SCRIPT.md`, `docs/PITCH_DEMO_CARD.md`, `APK/patient/README.md`, `APK/professional/README.md`, `patient/README.md`, `professional/README.md` | DONE (Firebase live + Demo Script/Card + APK folders + CI ready; Flutter APK compile CI-pending) |
