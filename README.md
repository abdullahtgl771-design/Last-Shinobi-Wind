# Whispr — Some words deserve a quiet place

A private note-sharing platform with **no accounts**. Anyone can create their
own personal note page in seconds (just a display name), share one public
link, receive anonymous or named notes, and read them in a private inbox
opened only by a secret manage link.

## How it works

1. **Create** — enter a display name (and optional welcome message) on the
   homepage. No email, no password.
2. You instantly get two links:
   - **Public link** — `whispr-note.vercel.app/<publicId>` — share it anywhere;
     anyone can leave a note, anonymously or with their name. Senders never
     need an account.
   - **Private manage link** — `whispr-note.vercel.app/manage/<token>` — the
     only key to your inbox (stats, search, filters, read/unread, delete,
     page settings, regenerate public link). Keep it secret; it is also saved
     in the browser on the device where you created the page, so the
     "Open my inbox" button works there.

## Stack

- Next.js 14 (App Router) + TypeScript + Tailwind CSS
- Neon PostgreSQL (`@neondatabase/serverless`)
- Vercel hosting
- No auth: the manage token (32 random bytes) is shown once at creation;
  only its SHA-256 hash is stored in the database.

## Routes

| Route | Purpose |
|---|---|
| `/` | Landing + instant page creation |
| `/[publicId]` | Public note page (random 12-char id, reserved routes excluded) |
| `/manage/[token]` | Private inbox + settings (secret token link) |
| `POST /api/pages` | Create a page, returns public id + manage token |
| `POST /api/notes` | Submit a note to a public page |
| `GET/PATCH/DELETE /api/manage/[token]` | Inbox data, note read/settings/regenerate, delete |

## Deploy on Vercel + Neon

1. Import this repo into Vercel (framework preset: Next.js, root directory: `./`).
2. In the Vercel project: **Storage → Create Database → Neon** (choose a region
   near your users, e.g. Singapore for Bangladesh), and connect it to the
   project. This sets `DATABASE_URL` automatically.
   - Or create a database at [neon.tech](https://neon.tech) and paste its
     connection string as `DATABASE_URL` in **Settings → Environment Variables**.
3. Optionally set `NEXT_PUBLIC_SITE_URL` to `https://whispr-note.vercel.app`.
   No other secrets are needed — there is no login system.
4. Set the Vercel Functions region to match the Neon region
   (**Settings → Functions → Region**, e.g. Singapore) for low latency.
5. Deploy. Tables (`personal_pages`, `notes`) are created automatically on
   first use — no manual SQL needed. Older account-based databases are
   migrated in place (display names backfilled, `user_id` made nullable).
6. Name the Vercel project / domain `whispr-note` so the URL is
   `https://whispr-note.vercel.app`.

Until `DATABASE_URL` is set, the site loads and shows a friendly setup notice
instead of crashing.

## Local development

```bash
cp .env.example .env.local   # fill in DATABASE_URL
npm install
npm run dev
```

## Security & privacy notes

- The manage token is 256 bits of randomness; only its SHA-256 hash is stored,
  so a database leak does not expose inbox links. Every inbox/settings query
  is scoped server-side to the page that owns the token — inboxes are isolated.
- If a manage link is lost, it cannot be recovered (there is no account to
  reset). Create a new page instead; the old public link keeps receiving
  notes nobody can read, so share the new one.
- Public ids are random 12-character URL-safe strings; internal ids are never
  exposed. Public and manage pages are `noindex`.
- Note submission: 1000-character limit, honeypot spam trap, per-IP burst limit
  (5/min) and hourly cap (20/hour per page). Page creation is rate-limited
  per IP. Sender IPs are stored only as a hash for rate limiting.
- "Anonymous" means the sender's name is hidden from the recipient; it is not a
  promise of absolute anonymity.
