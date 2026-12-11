# Android APK builds

The GitHub Actions workflow builds Patient and Professional release APKs and uploads both artifacts.

Required GitHub Actions secrets:

- `PATIENT_GOOGLE_SERVICES_JSON_B64`
- `PROFESSIONAL_GOOGLE_SERVICES_JSON_B64`

Required repository variable:

- `HOMIGO_API_BASE_URL`

The current GitHub connector returned HTTP 403 for Actions-secret writes, so those secrets are not claimed as configured. Local `google-services.json` files exist but remain ignored and untracked.
