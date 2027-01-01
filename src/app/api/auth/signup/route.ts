import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb } from "@/lib/db";
import { hashPassword, createSession, newPublicId, validEmail } from "@/lib/auth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    const { email, password, displayName } = await req.json().catch(() => ({}));
    const em = String(email || "").trim().toLowerCase();
    const name = String(displayName || "").trim().slice(0, 60);
    if (!validEmail(em)) return NextResponse.json({ error: "Enter a valid email address." }, { status: 400 });
    if (!password || String(password).length < 8)
      return NextResponse.json({ error: "Password must be at least 8 characters." }, { status: 400 });
    if (!name) return NextResponse.json({ error: "Enter a display name." }, { status: 400 });

    await ensureSchema();
    const q = sql();
    const existing = await q`SELECT id FROM users WHERE email = ${em}`;
    if (existing.length) return NextResponse.json({ error: "An account with this email already exists." }, { status: 409 });

    const users = await q`
      INSERT INTO users (email, password_hash, display_name)
      VALUES (${em}, ${hashPassword(String(password))}, ${name}) RETURNING id`;
    const userId = Number(users[0].id);

    // Create personal page, retrying on the (very unlikely) public_id collision
    let publicId = "";
    for (let i = 0; i < 5 && !publicId; i++) {
      const candidate = newPublicId();
      const rows = await q`
        INSERT INTO personal_pages (user_id, public_id) VALUES (${userId}, ${candidate})
        ON CONFLICT (public_id) DO NOTHING RETURNING public_id`;
      if (rows.length) publicId = rows[0].public_id;
    }
    if (!publicId) throw new Error("Could not create personal page");

    createSession(userId);
    return NextResponse.json({ ok: true, publicId });
  } catch (e) {
    console.error("signup", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}
