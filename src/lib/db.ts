import { neon, type NeonQueryFunction } from "@neondatabase/serverless";

export const hasDb = () => Boolean(process.env.DATABASE_URL);

let _sql: NeonQueryFunction<false, false> | null = null;
export function sql() {
  if (!process.env.DATABASE_URL) throw new Error("DATABASE_URL is not configured");
  if (!_sql) _sql = neon(process.env.DATABASE_URL);
  return _sql;
}

let schemaPromise: Promise<void> | null = null;
/** Creates tables on first use so a fresh Neon DB works with zero manual setup. */
export function ensureSchema(): Promise<void> {
  if (!schemaPromise) {
    schemaPromise = (async () => {
      const q = sql();
      await q`
        CREATE TABLE IF NOT EXISTS users (
          id BIGSERIAL PRIMARY KEY,
          email TEXT NOT NULL UNIQUE,
          password_hash TEXT NOT NULL,
          display_name TEXT NOT NULL DEFAULT '',
          created_at TIMESTAMPTZ NOT NULL DEFAULT now()
        )`;
      await q`
        CREATE TABLE IF NOT EXISTS personal_pages (
          id BIGSERIAL PRIMARY KEY,
          user_id BIGINT NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
          public_id TEXT NOT NULL UNIQUE,
          welcome_message TEXT NOT NULL DEFAULT 'Leave me a quiet note.',
          is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
          incoming_enabled BOOLEAN NOT NULL DEFAULT TRUE,
          created_at TIMESTAMPTZ NOT NULL DEFAULT now()
        )`;
      await q`
        CREATE TABLE IF NOT EXISTS notes (
          id BIGSERIAL PRIMARY KEY,
          page_id BIGINT NOT NULL REFERENCES personal_pages(id) ON DELETE CASCADE,
          sender_name TEXT,
          is_anonymous BOOLEAN NOT NULL DEFAULT TRUE,
          message TEXT NOT NULL,
          is_read BOOLEAN NOT NULL DEFAULT FALSE,
          sender_ip_hash TEXT,
          created_at TIMESTAMPTZ NOT NULL DEFAULT now()
        )`;
      await q`
        CREATE TABLE IF NOT EXISTS password_resets (
          id BIGSERIAL PRIMARY KEY,
          user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          token_hash TEXT NOT NULL UNIQUE,
          expires_at TIMESTAMPTZ NOT NULL,
          used_at TIMESTAMPTZ,
          created_at TIMESTAMPTZ NOT NULL DEFAULT now()
        )`;
      await q`CREATE INDEX IF NOT EXISTS idx_notes_page_created ON notes(page_id, created_at DESC)`;
      await q`CREATE INDEX IF NOT EXISTS idx_notes_page_unread ON notes(page_id, is_read)`;
      await q`CREATE INDEX IF NOT EXISTS idx_pages_public ON personal_pages(public_id)`;
    })().catch((e) => { schemaPromise = null; throw e; });
  }
  return schemaPromise;
}

export const RESERVED = new Set([
  "login", "signup", "dashboard", "settings", "forgot-password",
  "reset-password", "api", "favicon.ico", "robots.txt", "sitemap.xml",
]);
