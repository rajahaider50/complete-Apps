# HOMIGO CARE — Firebase Configuration, Rules & Seed Data

Shared Firebase Spark-plan configuration for Patient App, Professional App, and Admin Panel.

## Status
- **Stage 0 (Current):** Folder skeleton initialized (`seed/`, `rules-tests/`).
- **Stage 1 (Next):** `firestore.rules`, `firestore.indexes.json`, `database.rules.json`, `firebase.json`, emulator rule tests (`@firebase/rules-unit-testing`), and demo seed script (`seed/`).

## Commands (available after Stage 1 setup)
```bash
firebase emulators:exec --only firestore,database "npm test"
firebase deploy --only firestore,database
```
