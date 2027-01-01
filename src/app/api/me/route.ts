import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb } from "@/lib/db";
import { sessionUserId } from "@/lib/auth";
export const runtime = "nodejs";
export const dynamic = "force-dynamic";
export async function GET() {
  const userId = sessionUserId();
  if (!userId || !hasDb()) return NextResponse.json({ user: null });
  await ensureSchema();
  const rows = await sql()`
    SELECT u.display_name, u.email, p.public_id FROM users u
    JOIN personal_pages p ON p.user_id = u.id WHERE u.id = ${userId}`;
  if (!rows.length) return NextResponse.json({ user: null });
  return NextResponse.json({ user: {
    displayName: rows[0].display_name, email: rows[0].email, publicId: rows[0].public_id,
  }});
}
