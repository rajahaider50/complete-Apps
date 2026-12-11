# Firebase setup

- Project: `gen-lang-client-0790075532`
- Authenticated owner account: `aunabbas42201@gmail.com`
- Named Firestore database: `ai-studio-android-homigoca-24b3df66-dda1-4227-8dd0-2416c1259fb7`
- Region: `asia-south1`
- Android packages: `pk.homigocare.patient` and `pk.homigocare.professional`
- Admin Web app is registered and its public config is in Vercel variables.

The repository rules validate successfully. Firestore deployment is blocked because this Firebase project has billing disabled; Firebase returned HTTP 403 when attempting to deploy rules/indexes. No billing action is performed automatically.

Never commit `google-services.json`, service-account JSON, private keys, or copied dashboard secrets.
