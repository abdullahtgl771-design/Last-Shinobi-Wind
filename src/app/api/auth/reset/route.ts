import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb } from "@/lib/db";
import { sha256, hashPassword } from "@/lib/auth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    const { token, password } = await req.json().catch(() => ({}));
    if (!token) return NextResponse.json({ error: "Reset link is invalid." }, { status: 400 });
    if (!password || String(password).length < 8)
      return NextResponse.json({ error: "Password must be at least 8 characters." }, { status: 400 });
    await ensureSchema();
    const q = sql();
    const rows = await q`
      SELECT id, user_id FROM password_resets
      WHERE token_hash = ${sha256(String(token))} AND used_at IS NULL AND expires_at > now()`;
    if (!rows.length)
      return NextResponse.json({ error: "Reset link is invalid or has expired." }, { status: 400 });
    await q`UPDATE users SET password_hash = ${hashPassword(String(password))} WHERE id = ${rows[0].user_id}`;
    await q`UPDATE password_resets SET used_at = now() WHERE id = ${rows[0].id}`;
    return NextResponse.json({ ok: true });
  } catch (e) {
    console.error("reset", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}
