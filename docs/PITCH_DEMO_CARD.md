# HOMIGO CARE — 10-Minute Pitch Demo Card (`REL-01`)

## 1. Environment & Connected Firebase Backend
- **Firebase Project ID:** `gen-lang-client-0790075532` (`project_number`: `189309002462`)
- **Firestore Database ID:** `ai-studio-android-homigoca-24b3df66-dda1-4227-8dd0-2416c1259fb7` (live security rules deployed via `DeployRules`)
- **Android Packages Registered:**
  - `pk.homigocare.patient` -> `patient/android/app/google-services.json` (git-ignored)
  - `pk.homigocare.professional` -> `professional/android/app/google-services.json` (git-ignored)
  - `com.aistudio.homigocare.kmpqzx` -> `app/google-services.json` (git-ignored)
- **Admin Panel + Vercel API:** `admin/` (deployed to Vercel Hobby at `/admin/` & `/api/`)
- **APK Output Locations (after GitHub Actions `.github/workflows/build-apk.yml` or local Flutter CLI build):**
  - `APK/patient/HomigoCare-Patient.apk` (+ `patient/HomigoCare-Patient.apk`)
  - `APK/professional/HomigoCare-Professional.apk` (+ `professional/HomigoCare-Professional.apk`)

---

## 2. Demo Credentials & Seeded Accounts
> **Demo Mode Default:** ON (OTP is always `123456` for demo whitelist phones and whenever Demo Mode is enabled in Admin -> Settings).

| Role | Phone / Email | Password / OTP | Starting State in Seed |
|---|---|---|---|
| **Admin** | `admin@homigocare.pk` (env `ADMIN_EMAIL`) | `Admin@123` (env `ADMIN_PASSWORD`) | Full Admin + `Initialize System` / `Reset Demo Data` |
| **Patient Demo** | `0300-1234567` | OTP `123456` | Active Patient (`Ali Raza`, Lahore, `Family Members` pre-seeded) |
| **Approved Pro Demo** | `0301-7654321` | OTP `123456` | `APPROVED` (`Dr. Ayesha Khan`, General Physician, Lahore, online-ready) |
| **Approved Pro 2** | `0300-2223344` | OTP `123456` | `APPROVED` (`Dr. Bilal Ahmed`, Cardiologist, Karachi, online-ready) |
| **Pending Pro Demo** | `0302-1112223` | OTP `123456` | `PENDING` (`Dr. Sara Malik`, Gynecologist, waiting in Admin Pending Queue `A3`) |

---

## 3. Step-by-Step 10-Minute Live Pitch Script

### Minute 0–1: Setup & Admin Control Room (`A1`, `A2`, `A9`)
1. Open Admin Panel (`/admin/login`), sign in with `admin@homigocare.pk`.
2. Show **Dashboard (`A2`)**: 6 live stat cards, specialty/status charts, and live RTDB activity feed.
3. Briefly open **Integrations (`A9`)** to show Firebase/Cloudinary/EmailJS/WhatsApp Free-tier health checks, Demo Mode toggle, and **Reset Demo Data** safety button.

### Minute 1–3: Professional Onboarding & Admin Approval (`D1–D5` -> `A3` -> `D6`)
1. Open **Professional App** (`pk.homigocare.professional`).
2. Toggle **EN <-> UR** (`LTR` <-> `RTL`), enter pending demo phone `0302-1112223` (or register fresh phone e.g. `0309-7778899` via OTP `123456` + `D2–D4` wizard).
3. Show **Status Screen (`D5`)**: `"Under review"`, `DEMO` ribbon, and locked `Appointments` / `Availability` tabs.
4. In **Admin Panel -> Pending Queue (`A3` / `A4`)**, inspect photo/docs and click **Approve**.
5. Show **Professional App** immediately unlocking **4 tabs (`D6–D9`)** in real time without restarting! Turn on **Online now** (`[ADD-09]`) & **Accepting bookings** (`[ADD-15]`).

### Minute 3–7: Patient Discovery, Safety & Atomic Booking (`P1–P7` + `[ADD-01/02/03/12/14]`)
1. Open **Patient App** (`pk.homigocare.patient`): swipe **Onboarding (`P1`)**, sign in with `0300-1234567` + OTP `123456` (`P2`), confirm unticked **Consent Screen (`[ADD-03]`)**.
2. Show **Patient Home (`P4`)**: greeting, search bar, specialty chips, `Online now` badge on approved doctor, `Coming Soon` tiles (`[ADD-14]`), and tap **Emergency (`[ADD-01]`)** to show direct **`1122`** dialer with explicit disclaimer (*no false ambulance dispatch*).
3. Open **Professional Detail (`P6`)** -> tap **Verified** pill to display honest `"Verified (demo)"` modal -> tap **Book Home Visit (`P7`)**.
4. In Step 2 (`[ADD-02]`), toggle the emergency red-flag check ON to demonstrate booking block + `1122` safety sheet, then toggle OFF and complete booking with **Add to Calendar (`[ADD-12]`)** + 1h WorkManager reminder.

### Minute 7–9: Visit Lifecycle, Reschedule, Rating & Audit (`D7` <-> `P8/P10` -> `A7/A10`)
1. In **Professional App -> Appointments (`D7`)**, tap **Accept**, then **Complete**.
2. In **Patient App -> Appointments (`P8`)**, show real-time status change and submit a **5-star Rating & Review (`P10`)** -> verify updated `avgRating` on the Professional card.
3. In **Admin Panel -> Appointments (`A7`)** & **Activity Log (`A10`)**, export CSV (`[ADD-17]`) and show immutable audit trail entries.

### Minute 9–10: Reset & Safety Recap
1. Click **Reset Demo Data** in Admin Integrations (`A9`) before the next run so all 13 seeded professionals, appointments, and RTDB feeds return to a clean baseline.
