import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb, RESERVED } from "@/lib/db";
import { newPublicId, newManageToken, hashManageToken, sha256 } from "@/lib/tokens";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

// In-memory creation limit per IP (per serverless instance).
const bursts = new Map<string, number[]>();

/** POST { displayName, welcomeMessage } — creates a page, no account.
 *  Returns the public id and the private manage token (shown once;
 *  only its SHA-256 hash is stored). */
export async function POST(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    const body = await req.json().catch(() => ({}));
    if (body.website) return NextResponse.json({ error: "Invalid request." }, { status: 400 }); // honeypot
    const displayName = String(body.displayName || "").trim().slice(0, 60);
    const welcome = String(body.welcomeMessage || "").trim().slice(0, 200) || "Leave me a quiet note.";
    if (!displayName) return NextResponse.json({ error: "Enter a display name." }, { status: 400 });

    const ip = (req.headers.get("x-forwarded-for") || "unknown").split(",")[0].trim();
    const ipHash = sha256(ip);
    const now = Date.now();
    const recent = (bursts.get(ipHash) || []).filter((t) => now - t < 600_000);
    if (recent.length >= 5)
      return NextResponse.json({ error: "Too many pages created. Please wait a few minutes." }, { status: 429 });
    recent.push(now); bursts.set(ipHash, recent);

    await ensureSchema();
    const q = sql();
    const manageToken = newManageToken();
    const tokenHash = hashManageToken(manageToken);
    for (let i = 0; i < 8; i++) {
      const publicId = newPublicId();
      if (RESERVED.has(publicId.toLowerCase())) continue;
      try {
        await q`INSERT INTO personal_pages (public_id, display_name, welcome_message, manage_token_hash)
                VALUES (${publicId}, ${displayName}, ${welcome}, ${tokenHash})`;
        return NextResponse.json({ publicId, manageToken });
      } catch { /* public id collision, retry */ }
    }
    return NextResponse.json({ error: "Could not create your page. Please try again." }, { status: 500 });
  } catch (e) {
    console.error("pages POST", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}
