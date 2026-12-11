# HOMIGO CARE — Asset Requests & Pack Status

Generated from Master Build Prompt **Appendix B** and **Appendix C**.

## 1. Official Android Asset Pack (`HomigoCare_Android_Assets.zip`)
- **Current status:** **INSTALLED & VERIFIED** (downloaded from `https://github.com/rajahaider50/complete-Apps/blob/main/HomigoCare_Android_Assets.zip`).
- **Installed destinations:**
  - `res/` -> `patient/android/app/src/main/res/`, `professional/android/app/src/main/res/`, and `app/src/main/res/` (default template `.webp` and conflicting launcher XMLs removed)
  - `drawable-nodpi/*.png` + `PlayStore/ic_launcher_512.png` -> `patient/assets/images/`, `professional/assets/images/`, and `admin/public/` (plus `admin/public/favicon.png` from `homigo_logo_icon.png`)

## 2. Photo & Illustration Asset List (Appendix C)
Until the owner uploads real licence-clean photographs/illustrations (or uploads them to Cloudinary under `homigo/ui/...` and `homigo/demo/...`), neutral placeholders named `placeholder_*` will be used. Never use watermarked or copyrighted images.

| Asset | Size | Used in | Cloudinary Public ID Target | Status |
|---|---|---|---|---|
| Home promo banner (real photo) | `1080x540` | Patient Home (P4) | `patient/assets/images/home_promo_banner.jpg` | Generated & bundled |
| Onboarding photos x3 | `1080x1350` | Patient Onboarding (P1) | `patient/assets/images/onboarding_1..3.jpg` | Generated & bundled |
| Professional portraits x13 (10 approved, 2 pending, 1 rejected) | `800x800` square, face centred | Seed data, lists, detail (P5, P6, A3–A5) | `homigo/demo/pro_01..13` | Pending upload |
| Illustrated patient avatars x6 | `512x512` | Patient profile avatar picker (P3, P12) | Built-in custom vector medallions (`PatientAvatarPicker`) + Cloudinary upload | Bundled (code) |
| Empty-state pictures x5 (no appointments, no results, no notifications, offline, error) | `720x540` | All apps | `homigo/ui/empty_appointments`, `empty_results`, `empty_notifications`, `empty_offline`, `empty_error` | Pending upload |
| Chat sample avatars | `256x256` | Patient Chat UI-only (P11) | `homigo/ui/chat_avatar_1..3` | Pending upload |
| Sample demo documents x3 (clearly fake CNIC / licence / degree images) | `1200x800` | Seed documents for Admin viewer (A4) | `homigo/demo/doc_cnic_demo`, `doc_license_demo`, `doc_degree_demo` (authenticated) | Pending upload |
