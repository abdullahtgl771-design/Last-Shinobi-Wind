import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb } from "@/lib/db";
import { sha256 } from "@/lib/auth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const MAX_LEN = 1000;
// Simple in-memory burst limit per IP (per serverless instance) + DB hourly cap.
const bursts = new Map<string, number[]>();

export async function POST(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    const body = await req.json().catch(() => ({}));
    const publicId = String(body.publicId || "");
    const message = String(body.message || "").trim();
    const anonymous = body.anonymous !== false;
    const senderName = anonymous ? null : String(body.senderName || "").trim().slice(0, 60) || null;

    if (body.website) return NextResponse.json({ ok: true }); // honeypot: silently drop bots
    if (!message) return NextResponse.json({ error: "Write something first." }, { status: 400 });
    if (message.length > MAX_LEN)
      return NextResponse.json({ error: `Notes are limited to ${MAX_LEN} characters.` }, { status: 400 });
    if (!anonymous && !senderName)
      return NextResponse.json({ error: "Enter your name, or send anonymously." }, { status: 400 });

    const ip = (req.headers.get("x-forwarded-for") || "unknown").split(",")[0].trim();
    const ipHash = sha256(ip + (process.env.AUTH_SECRET || ""));
    const now = Date.now();
    const recent = (bursts.get(ipHash) || []).filter((t) => now - t < 60_000);
    if (recent.length >= 5)
      return NextResponse.json({ error: "Too many notes. Please wait a minute." }, { status: 429 });
    recent.push(now); bursts.set(ipHash, recent);

    await ensureSchema();
    const q = sql();
    const pages = await q`
      SELECT id, is_enabled, incoming_enabled FROM personal_pages WHERE public_id = ${publicId}`;
    if (!pages.length) return NextResponse.json({ error: "This page does not exist." }, { status: 404 });
    if (!pages[0].is_enabled || !pages[0].incoming_enabled)
      return NextResponse.json({ error: "This page is not accepting notes right now." }, { status: 403 });

    const hourly = await q`
      SELECT count(*)::int AS c FROM notes
      WHERE page_id = ${pages[0].id} AND sender_ip_hash = ${ipHash}
        AND created_at > now() - interval '1 hour'`;
    if (hourly[0].c >= 20)
      return NextResponse.json({ error: "Rate limit reached. Please try again later." }, { status: 429 });

    await q`
      INSERT INTO notes (page_id, sender_name, is_anonymous, message, sender_ip_hash)
      VALUES (${pages[0].id}, ${senderName}, ${anonymous}, ${message}, ${ipHash})`;
    return NextResponse.json({ ok: true });
  } catch (e) {
    console.error("notes POST", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}
