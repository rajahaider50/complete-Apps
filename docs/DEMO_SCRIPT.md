# HOMIGO CARE — 10-Minute Live Pitch Script & Printable Demo Card (`REL-01`)

> Generated per Master Build Prompt **§2.2, §13.3, and §13.4**. Keep this one-page card beside you during the live pitch.

---

## 1. Endpoints & Connected Firebase Backend

| Component | Location / Target | Status |
|---|---|---|
| **Admin Panel URL** | `https://<your-vercel-project>.vercel.app/admin` | Ready for Vercel deploy (`admin/`) |
| **Vercel Serverless API** | `https://<your-vercel-project>.vercel.app/api` | Configured (`admin/api/[...path].ts`) |
| **Firebase Project** | `gen-lang-client-0790075532` (Firestore DB: `ai-studio-android-homigoca-24b3df66-dda1-4227-8dd0-2416c1259fb7`) | Provisioned + live `firestore.rules` deployed |
| **Patient APK (`pk.homigocare.patient`)** | `APK/patient/HomigoCare-Patient.apk` (+ `patient/HomigoCare-Patient.apk`) | Build via `.github/workflows/build-apk.yml` or local Flutter CLI |
| **Professional APK (`pk.homigocare.professional`)** | `APK/professional/HomigoCare-Professional.apk` (+ `professional/HomigoCare-Professional.apk`) | Build via `.github/workflows/build-apk.yml` or local Flutter CLI |

---

## 2. Demo Logins (Demo Mode ON — OTP `123456`)

| Role | Phone / Email | OTP / Password | Seeded Profile |
|---|---|---|---|
| **Admin** | `admin@homigocare.pk` | `Admin@123` (change via `ADMIN_PASSWORD`) | Full Admin + `Initialize System` / `Reset Demo Data` |
| **Patient Demo** | `0300-1234567` | `123456` | `Ali Raza` (Lahore, `Mother (Nasreen Begum)` family member seeded) |
| **Approved Pro** | `0301-7654321` | `123456` | `Dr. Ayesha Khan` (General Physician, Lahore, `APPROVED`, online-ready) |
| **Pending Pro** | `0302-1112223` | `123456` | `Dr. Sara Malik` (Gynecologist, Lahore, `PENDING` in Queue `A3`) |

---

## 3. Ten-Minute Live Pitch Flow (§13.4)

1. **Setup & Admin Control Room (1 min — `A1`, `A2`, `A9`):**
   - Open Admin Panel -> sign in -> show **Dashboard (`A2`)** metrics, charts, and live RTDB feed -> open **Integrations (`A9`)** health checks and **Reset Demo Data** button.
2. **Professional Onboarding + Real-Time Approval (2 min — `D1–D5` -> `A3/A4` -> `D6`):**
   - Open **Professional App**, toggle **EN <-> UR (RTL)**, log in as `0302-1112223` (`Dr. Sara Malik`) or register a new test phone (`0309-7778899`) through Steps 1–3 (`D2–D4`).
   - Show **Status Screen (`D5`)**: `"Under review"`, `DEMO` ribbon, and locked schedule tabs.
   - Switch to **Admin -> Pending Queue (`A3` / `A4`)**, view document preview, click **Approve** -> Professional App unlocks **4 tabs (`D6–D9`)** immediately in real time. Turn **Online now** & **Accepting bookings** ON.
3. **Patient Discovery, Safety & Atomic Booking (4 min — `P1–P7` + `[ADD-01/02/03/12/14]`):**
   - Open **Patient App** -> swipe **Onboarding (`P1`)** -> log in with `0300-1234567` + `123456` (`P2`) -> show unticked **Consent Screen (`[ADD-03]`)**.
   - On **Home (`P4`)**, highlight `Online now` badge, `Coming Soon` tiles (`[ADD-14]`), and **Emergency (`[ADD-01]`)** direct **`1122`** dialer with explicit *not an emergency response service* disclaimer.
   - Open **Professional Detail (`P6`)** -> tap **Verified** pill (`Verified (demo)` explanation) -> launch **Book Home Visit (`P7`)** -> test red-flag safety block (`[ADD-02]`), then complete atomic `slotLocks` booking + **Add to Calendar (`[ADD-12]`)** + 1h WorkManager reminder.
4. **Visit Lifecycle, Rating & Audit Trail (2 min — `D7` <-> `P8/P10` -> `A7/A10`):**
   - On **Professional App (`D7`)**, tap **Accept** -> **Complete**.
   - On **Patient App (`P8` / `P10`)**, confirm real-time `COMPLETED` update, submit a **5-star rating**, and show updated `avgRating` on the Professional card.
   - On **Admin (`A7` / `A10`)**, export appointments **CSV (`[ADD-17]`)** and inspect the append-only `auditLogs` entry.
5. **Pre-Next-Run Reset (1 min — `A9`):**
   - Click **Reset Demo Data** in Admin Integrations (`A9`) before handing over or restarting the pitch.
