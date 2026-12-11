# HOMIGO CARE — Admin Panel & Vercel Serverless API

TypeScript + React + Vite + Tailwind web administration console and Vercel serverless API (`/api/*`) for HOMIGO CARE.

## Status
- **Stage 0 (Current):** Folder skeleton, `.env.example`, and CSS design tokens (`src/styles/tokens.css`) created.
- **Stage 1 (Next):** Full Admin UI (A1–A10), Vercel catch-all serverless API (`api/[...path].ts`), and Firebase integration.

## Prerequisites
- Node.js 20+ (LTS) and `npm`
- Vercel Hobby account (root directory set to `admin`)
- Configured Firebase, Cloudinary, and EmailJS accounts (see `../docs/SETUP_CHECKLIST.md`)

## Commands (available after Stage 1 setup)
```bash
npm install
npm run dev
npm run build
npx tsc --noEmit
```

## Environment Variables
Copy `.env.example` to `.env.local` for local runs, and paste all keys into Vercel Project -> Settings -> Environment Variables. Never commit `.env*` files.

## Post-Deploy Steps
1. Open `/admin` and sign in with the seed admin account or run `POST /api/bootstrap` with `BOOTSTRAP_SECRET`.
2. Open **Integrations & Setup Wizard (A9)** and click **Initialize System**.
3. Change the default demo admin password in **Settings (A8)**.
4. Toggle **Demo Mode** ON/OFF as needed.
