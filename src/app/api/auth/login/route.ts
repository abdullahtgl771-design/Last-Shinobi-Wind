import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb } from "@/lib/db";
import { verifyPassword, createSession } from "@/lib/auth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    const { email, password } = await req.json().catch(() => ({}));
    const em = String(email || "").trim().toLowerCase();
    await ensureSchema();
    const rows = await sql()`SELECT id, password_hash FROM users WHERE email = ${em}`;
    if (!rows.length || !verifyPassword(String(password || ""), rows[0].password_hash))
      return NextResponse.json({ error: "Email or password is incorrect." }, { status: 401 });
    createSession(Number(rows[0].id));
    return NextResponse.json({ ok: true });
  } catch (e) {
    console.error("login", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}
