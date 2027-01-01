import crypto from "crypto";

/* Random URL-safe public id, 12 chars (~71 bits) */
export function newPublicId(): string {
  const chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789";
  const bytes = crypto.randomBytes(12);
  return Array.from(bytes, (b) => chars[b % chars.length]).join("");
}

/* Private manage token: 32 random bytes, base64url (~256 bits).
   Only its SHA-256 hash is stored in the database. */
export function newManageToken(): string {
  return crypto.randomBytes(32).toString("base64url");
}

export const sha256 = (s: string) =>
  crypto.createHash("sha256").update(s).digest("hex");

export const hashManageToken = (token: string) => sha256(`manage:${token}`);
