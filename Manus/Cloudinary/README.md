# Cloudinary setup

- Cloud name: `dv3auxvfg`
- Admin API operations use server-only Vercel variables.
- Patient and Professional apps request signed upload parameters from the Admin API. API secrets are not embedded in either APK.
- Existing private document delivery uses short-lived signed URLs.
- The connected Cloudinary account is on the Free plan and currently reports 7 resources and about 5.25 MB storage.

Credentials are intentionally excluded from this guide. Rotate the Cloudinary API secret after project completion because it was exposed during setup.
