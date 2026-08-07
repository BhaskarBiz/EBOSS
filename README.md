# Freshpod OS

Field operations platform — fleet, work orders, attendance, invoicing, quotations and expenses.

Built with React + Vite, backed by Supabase (Postgres + Auth).

## Setup

1. Copy `.env.example` to `.env` (already done if you received this as a zip).
2. Install and run:

```bash
npm install
npm run dev
```

Open the URL it prints (usually http://localhost:5173).

## First run

The very first person to open the app creates the founding admin account.
After that, everyone else signs in with their own email and password, and
admins add teammates from **Team → Accounts**.

## Deploying to Vercel

1. Push this folder to a GitHub repo.
2. On vercel.com: **Add New → Project**, import that repo.
3. Under **Environment Variables**, add these two (values are in your `.env`):
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_ANON_KEY`
4. Deploy.

Vercel auto-detects Vite; the included `vercel.json` handles routing.

## Database

The schema lives in `freshpod-os-schema.sql` (run once in the Supabase SQL
Editor). Data is stored in your own Supabase project — you can browse, export
or back it up any time from the Supabase dashboard under **Table Editor**.

## Notes on auth

Passwords are handled entirely by Supabase Auth — hashed and stored
server-side, never in this codebase. "Forgot password" and admin-triggered
resets both send a real email link.

If password-reset emails aren't arriving, check **Authentication → Providers →
Email** in Supabase and confirm email is enabled. For production volume,
connect your own SMTP provider under **Project Settings → Auth → SMTP**.
