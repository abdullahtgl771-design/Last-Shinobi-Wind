"use client";
import Link from "next/link";
import { useState } from "react";
import Logo from "@/components/Logo";

export default function Page() {
  const [email, setEmail] = useState("");
  const [msg, setMsg] = useState("");
  const [devLink, setDevLink] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault(); setBusy(true); setMsg("");
    const res = await fetch("/api/auth/forgot", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email }),
    }).catch(() => null);
    const data = res ? await res.json().catch(() => ({})) : {};
    setBusy(false);
    setMsg(data.message || data.error || "Network error. Please try again.");
    if (data.devLink) setDevLink(data.devLink);
  }

  return (
    <main className="flex min-h-screen flex-col items-center justify-center px-5 py-12">
      <Link href="/"><Logo size={38} /></Link>
      <div className="card mt-9 w-full max-w-md animate-fade-up p-7">
        <h1 className="font-serif text-2xl text-mist">Forgot your password?</h1>
        <p className="mt-2 text-sm text-dim">Enter your email and we will create a reset link for you.</p>
        <form onSubmit={submit} className="mt-6 space-y-4">
          <div>
            <label className="label" htmlFor="email">Email</label>
            <input id="email" type="email" className="input" placeholder="you@example.com"
              value={email} required onChange={(e) => setEmail(e.target.value)} />
          </div>
          {msg && <p className="rounded-2xl border border-lavender/25 bg-lavender/10 px-4 py-3 text-sm text-mist">{msg}</p>}
          {devLink && <p className="break-all text-[13px] text-dim">Development reset link: <a className="text-lavender underline" href={devLink}>{devLink}</a></p>}
          <button className="btn-primary w-full py-3.5" disabled={busy}>{busy ? "Please wait…" : "Create reset link"}</button>
        </form>
        <p className="mt-6 text-sm text-dim">Remembered it? <Link href="/login" className="text-lavender hover:underline">Log in</Link></p>
      </div>
    </main>
  );
}
