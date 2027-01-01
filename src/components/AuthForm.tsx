"use client";
import Link from "next/link";
import { useState } from "react";
import Logo from "./Logo";

export default function AuthForm({ mode }: { mode: "login" | "signup" }) {
  const [form, setForm] = useState({ displayName: "", email: "", password: "" });
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const signup = mode === "signup";

  async function submit(e: React.FormEvent) {
    e.preventDefault(); setError(""); setBusy(true);
    try {
      const res = await fetch(`/api/auth/${mode}`, {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify(form),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) { setError(data.error || "Something went wrong."); setBusy(false); return; }
      location.href = "/dashboard";
    } catch { setError("Network error. Please try again."); setBusy(false); }
  }

  return (
    <main className="flex min-h-screen flex-col items-center justify-center px-5 py-12">
      <Link href="/"><Logo size={38} /></Link>
      <div className="card mt-9 w-full max-w-md animate-fade-up p-7">
        <h1 className="font-serif text-2xl text-mist">{signup ? "Create your Whispr" : "Welcome back"}</h1>
        <p className="mt-2 text-sm text-dim">
          {signup ? "Your private note page is created the moment you sign up."
                  : "Log in to read the quiet words waiting for you."}
        </p>
        <form onSubmit={submit} className="mt-6 space-y-4">
          {signup && (
            <div>
              <label className="label" htmlFor="name">Display name</label>
              <input id="name" className="input" placeholder="The name people see on your page"
                value={form.displayName} maxLength={60} required
                onChange={(e) => setForm({ ...form, displayName: e.target.value })} />
            </div>
          )}
          <div>
            <label className="label" htmlFor="email">Email</label>
            <input id="email" type="email" className="input" placeholder="you@example.com"
              value={form.email} required autoComplete="email"
              onChange={(e) => setForm({ ...form, email: e.target.value })} />
          </div>
          <div>
            <label className="label" htmlFor="password">Password</label>
            <input id="password" type="password" className="input" placeholder={signup ? "At least 8 characters" : "Your password"}
              value={form.password} required minLength={signup ? 8 : undefined}
              autoComplete={signup ? "new-password" : "current-password"}
              onChange={(e) => setForm({ ...form, password: e.target.value })} />
          </div>
          {error && <p className="rounded-2xl border border-red-400/25 bg-red-400/10 px-4 py-3 text-sm text-red-200">{error}</p>}
          <button className="btn-primary w-full py-3.5" disabled={busy}>
            {busy ? "Please wait…" : signup ? "Create Your Whispr" : "Log in"}
          </button>
        </form>
        <div className="mt-6 flex items-center justify-between text-sm text-dim">
          {signup
            ? <span>Already have a page? <Link href="/login" className="text-lavender hover:underline">Log in</Link></span>
            : <span>New here? <Link href="/signup" className="text-lavender hover:underline">Create yours</Link></span>}
          {!signup && <Link href="/forgot-password" className="hover:text-mist">Forgot password?</Link>}
        </div>
      </div>
    </main>
  );
}
