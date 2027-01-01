import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb, RESERVED } from "@/lib/db";
import { hashManageToken, newPublicId } from "@/lib/tokens";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

/** The manage token is the only credential: hash it and match the page. */
async function pageByToken(token: string) {
  if (!token || token.length < 20 || token.length > 200) return null;
  const rows = await sql()`
    SELECT id, public_id, display_name, welcome_message, is_enabled, incoming_enabled
    FROM personal_pages WHERE manage_token_hash = ${hashManageToken(token)}`;
  return rows[0] || null;
}

const notFound = () => NextResponse.json({ error: "This private link is not valid." }, { status: 404 });

export async function GET(_req: Request, { params }: { params: { token: string } }) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    await ensureSchema();
    const page = await pageByToken(params.token);
    if (!page) return notFound();
    const notes = await sql()`
      SELECT id, sender_name, is_anonymous, message, is_read, created_at
      FROM notes WHERE page_id = ${page.id} ORDER BY created_at DESC LIMIT 500`;
    return NextResponse.json({
      page: {
        publicId: page.public_id,
        displayName: page.display_name || "",
        welcomeMessage: page.welcome_message,
        isEnabled: page.is_enabled,
        incomingEnabled: page.incoming_enabled,
      },
      stats: {
        total: notes.length,
        unread: notes.filter((n: any) => !n.is_read).length,
        read: notes.filter((n: any) => n.is_read).length,
      },
      notes: notes.map((n: any) => ({
        id: Number(n.id),
        sender: n.is_anonymous ? "Anonymous" : (n.sender_name || "Anonymous"),
        isAnonymous: n.is_anonymous, message: n.message,
        isRead: n.is_read, createdAt: n.created_at,
      })),
    });
  } catch (e) {
    console.error("manage GET", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}

/** PATCH actions: {action:"read", id, isRead} | {action:"settings", ...} | {action:"regenerate"} */
export async function PATCH(req: Request, { params }: { params: { token: string } }) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    const body = await req.json().catch(() => ({}));
    await ensureSchema();
    const page = await pageByToken(params.token);
    if (!page) return notFound();
    const q = sql();

    if (body.action === "read") {
      await q`UPDATE notes SET is_read = ${Boolean(body.isRead)}
              WHERE id = ${Number(body.id)} AND page_id = ${page.id}`;
      return NextResponse.json({ ok: true });
    }

    if (body.action === "regenerate") {
      for (let i = 0; i < 8; i++) {
        const candidate = newPublicId();
        if (RESERVED.has(candidate.toLowerCase())) continue;
        try {
          const rows = await q`UPDATE personal_pages SET public_id = ${candidate}
                               WHERE id = ${page.id} RETURNING public_id`;
          if (rows.length) return NextResponse.json({ ok: true, publicId: rows[0].public_id });
        } catch { /* collision, retry */ }
      }
      return NextResponse.json({ error: "Could not regenerate link." }, { status: 500 });
    }

    if (body.action === "settings") {
      const displayName = String(body.displayName || "").trim().slice(0, 60);
      const welcome = String(body.welcomeMessage || "").trim().slice(0, 200);
      if (!displayName) return NextResponse.json({ error: "Display name cannot be empty." }, { status: 400 });
      await q`UPDATE personal_pages SET display_name = ${displayName},
                welcome_message = ${welcome},
                is_enabled = ${Boolean(body.isEnabled)},
                incoming_enabled = ${Boolean(body.incomingEnabled)}
              WHERE id = ${page.id}`;
      return NextResponse.json({ ok: true });
    }

    return NextResponse.json({ error: "Unknown action." }, { status: 400 });
  } catch (e) {
    console.error("manage PATCH", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}

/** DELETE { id } — only notes on the token's own page. */
export async function DELETE(req: Request, { params }: { params: { token: string } }) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    const { id } = await req.json().catch(() => ({}));
    await ensureSchema();
    const page = await pageByToken(params.token);
    if (!page) return notFound();
    await sql()`DELETE FROM notes WHERE id = ${Number(id)} AND page_id = ${page.id}`;
    return NextResponse.json({ ok: true });
  } catch (e) {
    console.error("manage DELETE", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}
