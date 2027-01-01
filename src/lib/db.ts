import { neon, type NeonQueryFunction } from "@neondatabase/serverless";

export const hasDb = () => Boolean(process.env.DATABASE_URL);

let _sql: NeonQueryFunction<false, false> | null = null;
export function sql() {
  if (!process.env.DATABASE_URL) throw new Error("DATABASE_URL is not configured");
  if (!_sql) _sql = neon(process.env.DATABASE_URL);
  return _sql;
}

let schemaPromise: Promise<void> | null = null;
/**
 * Creates tables on first use and migrates older (account-based) schemas:
 * personal_pages gains display_name + manage_token_hash, user_id becomes
 * nullable, display names are backfilled from the old users table if present.
 */
export function ensureSchema(): Promise<void> {
  if (!schemaPromise) {
    schemaPromise = (async () => {
      const q = sql();
      await q`
        CREATE TABLE IF NOT EXISTS personal_pages (
          id BIGSERIAL PRIMARY KEY,
          user_id BIGINT UNIQUE,
          public_id TEXT NOT NULL UNIQUE,
          display_name TEXT NOT NULL DEFAULT '',
          welcome_message TEXT NOT NULL DEFAULT 'Leave me a quiet note.',
          manage_token_hash TEXT UNIQUE,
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
      /* --- migration for the previous account-based schema --- */
      await q`ALTER TABLE personal_pages ADD COLUMN IF NOT EXISTS display_name TEXT NOT NULL DEFAULT ''`;
      await q`ALTER TABLE personal_pages ADD COLUMN IF NOT EXISTS manage_token_hash TEXT`;
      await q`ALTER TABLE personal_pages ALTER COLUMN user_id DROP NOT NULL`;
      await q`
        DO $$
        BEGIN
          IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'users') THEN
            UPDATE personal_pages p SET display_name = u.display_name
            FROM users u
            WHERE p.user_id = u.id AND (p.display_name IS NULL OR p.display_name = '');
          END IF;
        END $$`;
      await q`CREATE UNIQUE INDEX IF NOT EXISTS idx_pages_manage_token
              ON personal_pages(manage_token_hash) WHERE manage_token_hash IS NOT NULL`;
      await q`CREATE INDEX IF NOT EXISTS idx_notes_page_created ON notes(page_id, created_at DESC)`;
      await q`CREATE INDEX IF NOT EXISTS idx_notes_page_unread ON notes(page_id, is_read)`;
      await q`CREATE INDEX IF NOT EXISTS idx_pages_public ON personal_pages(public_id)`;
    })().catch((e) => { schemaPromise = null; throw e; });
  }
  return schemaPromise;
}

/** First path segments that can never be a publicId. */
export const RESERVED = new Set([
  "manage", "create", "login", "signup", "dashboard", "settings",
  "forgot-password", "reset-password", "api", "favicon.ico",
  "robots.txt", "sitemap.xml",
]);
