import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb } from "@/lib/db";
import { sessionUserId, newPublicId, hashPassword, verifyPassword } from "@/lib/auth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET() {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  const userId = sessionUserId();
  if (!userId) return NextResponse.json({ error: "Not signed in." }, { status: 401 });
  await ensureSchema();
  const rows = await sql()`
    SELECT u.display_name, u.email, p.public_id, p.welcome_message, p.is_enabled, p.incoming_enabled
    FROM users u JOIN personal_pages p ON p.user_id = u.id WHERE u.id = ${userId}`;
  if (!rows.length) return NextResponse.json({ error: "Account not found." }, { status: 404 });
  const r = rows[0];
  return NextResponse.json({
    displayName: r.display_name, email: r.email, publicId: r.public_id,
    welcomeMessage: r.welcome_message, isEnabled: r.is_enabled, incomingEnabled: r.incoming_enabled,
  });
}

export async function PATCH(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  const userId = sessionUserId();
  if (!userId) return NextResponse.json({ error: "Not signed in." }, { status: 401 });
  const body = await req.json().catch(() => ({}));
  await ensureSchema();
  const q = sql();

  if (body.action === "regenerate") {
    for (let i = 0; i < 5; i++) {
      const candidate = newPublicId();
      try {
        const rows = await q`UPDATE personal_pages SET public_id = ${candidate}
                             WHERE user_id = ${userId} RETURNING public_id`;
        if (rows.length) return NextResponse.json({ ok: true, publicId: rows[0].public_id });
      } catch { /* collision, retry */ }
    }
    return NextResponse.json({ error: "Could not regenerate link." }, { status: 500 });
  }

  if (body.action === "password") {
    const rows = await q`SELECT password_hash FROM users WHERE id = ${userId}`;
    if (!rows.length || !verifyPassword(String(body.currentPassword || ""), rows[0].password_hash))
      return NextResponse.json({ error: "Current password is incorrect." }, { status: 401 });
    if (!body.newPassword || String(body.newPassword).length < 8)
      return NextResponse.json({ error: "New password must be at least 8 characters." }, { status: 400 });
    await q`UPDATE users SET password_hash = ${hashPassword(String(body.newPassword))} WHERE id = ${userId}`;
    return NextResponse.json({ ok: true });
  }

  const displayName = String(body.displayName || "").trim().slice(0, 60);
  const welcome = String(body.welcomeMessage || "").trim().slice(0, 200);
  if (!displayName) return NextResponse.json({ error: "Display name cannot be empty." }, { status: 400 });
  await q`UPDATE users SET display_name = ${displayName} WHERE id = ${userId}`;
  await q`UPDATE personal_pages SET welcome_message = ${welcome},
            is_enabled = ${Boolean(body.isEnabled)},
            incoming_enabled = ${Boolean(body.incomingEnabled)}
          WHERE user_id = ${userId}`;
  return NextResponse.json({ ok: true });
}
