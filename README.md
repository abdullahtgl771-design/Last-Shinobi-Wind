# Whispr — Some words deserve a quiet place

A multi-user private note-sharing platform. Anyone can register, automatically
receive a unique personal note page (e.g. `whispr-note.vercel.app/FhakYJahdayY`),
share it anywhere, receive anonymous or named notes, and manage them from a
private dashboard. Senders never need an account.

## Stack

- Next.js 14 (App Router) + TypeScript + Tailwind CSS
- Neon PostgreSQL (`@neondatabase/serverless`)
- Vercel hosting
- Auth: email + password (scrypt hashing), HMAC-signed httpOnly session cookie

## Routes

| Route | Purpose |
|---|---|
| `/` | Landing page |
| `/signup`, `/login` | Registration / login |
| `/dashboard` | Private inbox (stats, search, filters, read/unread, delete) |
| `/settings` | Display name, welcome message, page toggles, regenerate link, password |
| `/[publicId]` | Public note page (random 12-char id, reserved routes excluded) |
| `/forgot-password`, `/reset-password` | Password recovery |

## Deploy on Vercel + Neon

1. Import this repo into Vercel (framework preset: Next.js, root directory: `./`).
2. In the Vercel project: **Storage → Create Database → Neon** (choose a region
   near your users, e.g. Singapore `sin1` for Bangladesh), and connect it to the
   project. This sets `DATABASE_URL` automatically.
   - Or create a database at [neon.tech](https://neon.tech) and paste its
     connection string as `DATABASE_URL` in **Settings → Environment Variables**.
3. Add environment variables (Production + Preview):
   - `AUTH_SECRET` — long random string (`openssl rand -hex 32`)
   - `NEXT_PUBLIC_SITE_URL` — `https://whispr-note.vercel.app`
4. Set the Vercel Functions region to match the Neon region
   (**Settings → Functions → Region**, e.g. Singapore) for low latency.
5. Deploy. Tables (`users`, `personal_pages`, `notes`, `password_resets`) are
   created automatically on first use — no manual SQL needed.
6. Rename the Vercel project / domain to `whispr-note` so the URL is
   `https://whispr-note.vercel.app`.

Until `DATABASE_URL` is set, the site loads and shows a friendly setup notice
instead of crashing.

## Local development

```bash
cp .env.example .env.local   # fill in DATABASE_URL + AUTH_SECRET
npm install
npm run dev
```

## Security & privacy notes

- Passwords hashed with scrypt; sessions are HMAC-signed, httpOnly cookies.
- Every dashboard/settings query is scoped server-side to the signed-in user's
  own page — users cannot see or modify each other's notes.
- Public ids are random 12-character URL-safe strings; internal ids are never exposed.
- Note submission: 1000-character limit, honeypot spam trap, per-IP burst limit
  (5/min) and hourly cap (20/hour per page). Sender IPs are stored only as a
  salted hash for rate limiting.
- "Anonymous" means the sender's name is hidden from the recipient; it is not a
  promise of absolute anonymity.
- Password reset: single-use tokens (1 hour). **No email provider is bundled** —
  the reset link is currently logged on the server (and shown in the UI only in
  development). To email links, add a provider such as Resend and send the link
  in `src/app/api/auth/forgot/route.ts` where marked.
