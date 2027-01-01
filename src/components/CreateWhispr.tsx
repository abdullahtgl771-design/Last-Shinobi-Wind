"use client";
import { useEffect, useState } from "react";
import Link from "next/link";
import { MANAGE_KEY, PUBLIC_KEY } from "./Nav";

type Created = { publicId: string; manageToken: string };

function CopyRow({ label, url, hint }: { label: string; url: string; hint: string }) {
  const [copied, setCopied] = useState(false);
  return (
    <div className="rounded-2xl border border-white/10 bg-white/[0.03] p-4 text-left">
      <p className="label !mb-1">{label}</p>
      <div className="flex items-center gap-2">
        <span className="min-w-0 flex-1 truncate text-sm text-mist">{url}</span>
        <button type="button"
          onClick={async () => { await navigator.clipboard.writeText(url).catch(() => {}); setCopied(true); setTimeout(() => setCopied(false), 1800); }}
          className="shrink-0 rounded-full border border-white/15 px-3.5 py-1.5 text-xs text-mist transition hover:border-lavender/60 hover:text-lavender">
          {copied ? "Copied" : "Copy"}
        </button>
      </div>
      <p className="mt-1.5 text-xs leading-relaxed text-dim">{hint}</p>
    </div>
  );
}

export default function CreateWhispr() {
  const [name, setName] = useState("");
  const [welcome, setWelcome] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [created, setCreated] = useState<Created | null>(null);
  const [existing, setExisting] = useState<Created | null>(null);

  useEffect(() => {
    const t = localStorage.getItem(MANAGE_KEY);
    const p = localStorage.getItem(PUBLIC_KEY);
    if (t && p) setExisting({ manageToken: t, publicId: p });
  }, []);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true); setError("");
    try {
      const res = await fetch("/api/pages", {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ displayName: name, welcomeMessage: welcome }),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error(data.error || "Something went wrong. Please try again.");
      localStorage.setItem(MANAGE_KEY, data.manageToken);
      localStorage.setItem(PUBLIC_KEY, data.publicId);
      setCreated(data);
    } catch (err: any) {
      setError(err.message || "Something went wrong. Please try again.");
    } finally { setBusy(false); }
  }

  const origin = typeof window !== "undefined" ? window.location.origin : "";

  if (created) {
    return (
      <div className="card animate-fade-up p-6 text-center sm:p-8">
        <p className="eyebrow">Your quiet place is ready</p>
        <h3 className="mt-3 font-serif text-3xl font-light text-mist">Two links, <em className="text-lavender">only yours.</em></h3>
        <div className="mt-6 space-y-3">
          <CopyRow label="Share this link" url={`${origin}/${created.publicId}`}
            hint="Anyone with this link can leave you a note — no account needed." />
          <CopyRow label="Your private inbox link" url={`${origin}/manage/${created.manageToken}`}
            hint="Keep this secret. It is the only key to your inbox — save it somewhere safe. It is also saved on this device." />
        </div>
        <div className="mt-6 flex flex-wrap justify-center gap-3">
          <Link href={`/manage/${created.manageToken}`} className="btn-primary">Open my inbox</Link>
          <Link href={`/${created.publicId}`} className="btn-ghost">View my page</Link>
        </div>
      </div>
    );
  }

  return (
    <form onSubmit={submit} className="card p-6 sm:p-8">
      {existing && (
        <div className="mb-5 flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-lavender/25 bg-lavender/[0.06] px-4 py-3">
          <span className="text-sm text-mist">You already have a Whispr on this device.</span>
          <Link href={`/manage/${existing.manageToken}`} className="text-sm font-medium text-lavender hover:underline">Open my inbox</Link>
        </div>
      )}
      <div className="space-y-4 text-left">
        <div>
          <label className="label" htmlFor="cw-name">Your display name</label>
          <input id="cw-name" className="input" value={name} maxLength={60} required
            onChange={(e) => setName(e.target.value)} placeholder="e.g. Abdullah" autoComplete="name" />
        </div>
        <div>
          <label className="label" htmlFor="cw-welcome">Welcome message <span className="normal-case tracking-normal text-dim/70">(optional)</span></label>
          <input id="cw-welcome" className="input" value={welcome} maxLength={200}
            onChange={(e) => setWelcome(e.target.value)} placeholder="Leave me a quiet note." />
        </div>
      </div>
      {error && <p className="mt-4 rounded-xl border border-red-400/25 bg-red-400/10 px-4 py-2.5 text-sm text-red-200">{error}</p>}
      <button type="submit" disabled={busy} className="btn-primary mt-6 w-full">
        {busy ? "Creating your quiet place…" : "Create Your Whispr"}
      </button>
      <p className="mt-3.5 text-center text-xs leading-relaxed text-dim">
        No email. No password. Your page is ready in seconds.
      </p>
    </form>
  );
}
