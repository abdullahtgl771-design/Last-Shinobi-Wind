import crypto from "crypto";
import { NextResponse } from "next/server";
import { sql, ensureSchema, hasDb } from "@/lib/db";
import { sha256 } from "@/lib/auth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

/**
 * Creates a single-use reset token (1 hour). No email provider is bundled:
 * set up e.g. Resend and send `resetUrl` here. Until then the link is logged
 * server-side and, in development only, returned in the response.
 */
export async function POST(req: Request) {
  if (!hasDb()) return NextResponse.json({ error: "Database is not configured yet." }, { status: 503 });
  try {
    const { email } = await req.json().catch(() => ({}));
    const em = String(email || "").trim().toLowerCase();
    await ensureSchema();
    const q = sql();
    const rows = await q`SELECT id FROM users WHERE email = ${em}`;
    let devLink: string | undefined;
    if (rows.length) {
      const token = crypto.randomBytes(32).toString("base64url");
      await q`INSERT INTO password_resets (user_id, token_hash, expires_at)
              VALUES (${rows[0].id}, ${sha256(token)}, now() + interval '1 hour')`;
      const base = process.env.NEXT_PUBLIC_SITE_URL || new URL(req.url).origin;
      const resetUrl = `${base}/reset-password?token=${token}`;
      console.log(`[whispr] password reset for ${em}: ${resetUrl}`);
      if (process.env.NODE_ENV !== "production") devLink = resetUrl;
    }
    // Always the same response, so accounts cannot be enumerated.
    return NextResponse.json({
      ok: true,
      message: "If an account exists for that email, a reset link has been created.",
      ...(devLink ? { devLink } : {}),
    });
  } catch (e) {
    console.error("forgot", e);
    return NextResponse.json({ error: "Something went wrong. Please try again." }, { status: 500 });
  }
}
