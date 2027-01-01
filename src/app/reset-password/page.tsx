"use client";
import Link from "next/link";
import { Suspense, useState } from "react";
import { useSearchParams } from "next/navigation";
import Logo from "@/components/Logo";

function ResetForm() {
  const token = useSearchParams().get("token") || "";
  const [password, setPassword] = useState("");
  const [msg, setMsg] = useState("");
  const [done, setDone] = useState(false);
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault(); setBusy(true); setMsg("");
    const res = await fetch("/api/auth/reset", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ token, password }),
    }).catch(() => null);
    const data = res ? await res.json().catch(() => ({})) : {};
    setBusy(false);
    if (res?.ok) setDone(true);
    else setMsg(data.error || "Network error. Please try again.");
  }

  return (
    <div className="card mt-9 w-full max-w-md animate-fade-up p-7">
      <h1 className="font-serif text-2xl text-mist">Set a new password</h1>
      {done ? (
        <>
          <p className="mt-3 text-sm text-dim">Your password has been changed.</p>
          <Link href="/login" className="btn-primary mt-6 w-full py-3.5">Log in</Link>
        </>
      ) : (
        <form onSubmit={submit} className="mt-6 space-y-4">
          <div>
            <label className="label" htmlFor="password">New password</label>
            <input id="password" type="password" className="input" placeholder="At least 8 characters"
              value={password} required minLength={8} autoComplete="new-password"
              onChange={(e) => setPassword(e.target.value)} />
          </div>
          {msg && <p className="rounded-2xl border border-red-400/25 bg-red-400/10 px-4 py-3 text-sm text-red-200">{msg}</p>}
          <button className="btn-primary w-full py-3.5" disabled={busy}>{busy ? "Please wait…" : "Change password"}</button>
        </form>
      )}
    </div>
  );
}

export default function Page() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center px-5 py-12">
      <Link href="/"><Logo size={38} /></Link>
      <Suspense fallback={<p className="mt-9 text-sm text-dim">Loading…</p>}>
        <ResetForm />
      </Suspense>
    </main>
  );
}
