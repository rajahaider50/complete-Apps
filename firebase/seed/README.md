# Seed Data Single Source of Truth

All initial system configuration (`settings/app`, `settings/integrations`, `config/cities`, `config/specialties`), default admin user, and optional §13.2 demo seed data (13 professionals, 4 patients + family members, 6 appointments + `slotLocks`, 10 reviews, 4 notifications, `counters/stats`, RTDB `/presence`, `/liveActivity`) are defined in a single place:

- **`admin/api/_lib/bootstrap.ts`** (`runBootstrap({ seed, reset, confirm })`)

Trigger via `POST /api/bootstrap` or the **Integrations & Setup Wizard (A9)** screen in the Admin Panel (`Initialize System`, `Load Demo Data`, `Reset Demo Data`).
