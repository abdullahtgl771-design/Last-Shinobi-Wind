import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb } from "@/lib/db";
import { sessionUserId } from "@/lib/auth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

async function ownPage(userId: number) {
  const rows = await sql()`
    SELECT p.id, p.public_id, p.welcome_message, p.is_enabled, p.incoming_enabled,
           u.display_name, u.email
    FROM personal_pages p JOIN users u ON u.id = p.user_id
    WHERE p.user_id = ${userId}`;
  return rows[0] || null;
}

export async function GET() {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  const userId = sessionUserId();
  if (!userId) return NextResponse.json({ error: "Not signed in." }, { status: 401 });
  await ensureSchema();
  const page = await ownPage(userId);
  if (!page) return NextResponse.json({ error: "Page not found." }, { status: 404 });
  const notes = await sql()`
    SELECT id, sender_name, is_anonymous, message, is_read, created_at
    FROM notes WHERE page_id = ${page.id} ORDER BY created_at DESC LIMIT 500`;
  const stats = {
    total: notes.length,
    unread: notes.filter((n: any) => !n.is_read).length,
    read: notes.filter((n: any) => n.is_read).length,
  };
  return NextResponse.json({
    page: { publicId: page.public_id, displayName: page.display_name, email: page.email },
    stats,
    notes: notes.map((n: any) => ({
      id: Number(n.id),
      sender: n.is_anonymous ? "Anonymous" : (n.sender_name || "Anonymous"),
      isAnonymous: n.is_anonymous, message: n.message,
      isRead: n.is_read, createdAt: n.created_at,
    })),
  });
}

/** PATCH { id, isRead } — only notes on the caller's own page. */
export async function PATCH(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  const userId = sessionUserId();
  if (!userId) return NextResponse.json({ error: "Not signed in." }, { status: 401 });
  const { id, isRead } = await req.json().catch(() => ({}));
  await ensureSchema();
  const page = await ownPage(userId);
  if (!page) return NextResponse.json({ error: "Page not found." }, { status: 404 });
  await sql()`UPDATE notes SET is_read = ${Boolean(isRead)}
              WHERE id = ${Number(id)} AND page_id = ${page.id}`;
  return NextResponse.json({ ok: true });
}

/** DELETE { id } — only notes on the caller's own page. */
export async function DELETE(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  const userId = sessionUserId();
  if (!userId) return NextResponse.json({ error: "Not signed in." }, { status: 401 });
  const { id } = await req.json().catch(() => ({}));
  await ensureSchema();
  const page = await ownPage(userId);
  if (!page) return NextResponse.json({ error: "Page not found." }, { status: 404 });
  await sql()`DELETE FROM notes WHERE id = ${Number(id)} AND page_id = ${page.id}`;
  return NextResponse.json({ ok: true });
}
