# homigo_core

Shared Dart package consumed as a path dependency (`path: ../shared/homigo_core`) by both `patient` and `professional` Flutter apps.

## Contents
- `lib/design/` — Brand colours (§7.1), typography (§7.2), spacing/radii/shadows (§7.3), motion tokens (§7.6), and Material 3 theme builder.
- `lib/l10n/` — Starter EN/UR ARB files (§12) with full RTL support (§7.8).
- `lib/models/` — Shared Firestore models (implemented in Stage 1/2).
- `lib/services/` — Shared `NativeBridge` and repository helpers (implemented in Stage 2).
- `lib/widgets/` — Shared iOS-grade Material 3 UI components (implemented in Stage 2).

## Commands (when Flutter SDK is available)
```bash
flutter pub get
flutter gen-l10n
flutter analyze
```
