"use client";
import { useEffect, useState } from "react";
import Nav from "@/components/Nav";

function Toggle({ label, hint, value, onChange }: any) {
  return (
    <button type="button" onClick={() => onChange(!value)}
      className="flex w-full items-center justify-between gap-4 rounded-2xl bg-panel px-4 py-3.5 text-left">
      <span>
        <span className="block text-[15px] text-mist">{label}</span>
        <span className="block text-[13px] text-dim">{hint}</span>
      </span>
      <span className={`relative h-7 w-12 shrink-0 rounded-full transition ${value ? "bg-lavender" : "bg-white/15"}`}>
        <span className={`absolute top-1 h-5 w-5 rounded-full bg-white transition-all ${value ? "left-6" : "left-1"}`} />
      </span>
    </button>
  );
}

export default function Settings() {
  const [s, setS] = useState<any>(null);
  const [msg, setMsg] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [pw, setPw] = useState({ currentPassword: "", newPassword: "" });
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    fetch("/api/settings").then(async (r) => {
      const d = await r.json().catch(() => ({}));
      if (r.status === 401) { location.href = "/login"; return; }
      if (!r.ok) { setError(d.error || "Could not load settings."); return; }
      setS(d);
    }).catch(() => setError("Network error. Please refresh."));
  }, []);

  const link = s ? `${location.origin}/${s.publicId}` : "";
  async function call(body: any, okMsg: string) {
    setBusy(true); setMsg(""); setError("");
    const res = await fetch("/api/settings", { method: "PATCH",
      headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) }).catch(() => null);
    const d = res ? await res.json().catch(() => ({})) : {};
    setBusy(false);
    if (!res?.ok) { setError(d.error || "Something went wrong."); return null; }
    setMsg(okMsg); return d;
  }
  async function save(e: React.FormEvent) {
    e.preventDefault();
    await call({ displayName: s.displayName, welcomeMessage: s.welcomeMessage,
      isEnabled: s.isEnabled, incomingEnabled: s.incomingEnabled }, "Settings saved.");
  }
  async function regenerate() {
    if (!confirm("Create a new link? Your old link will stop working immediately.")) return;
    const d = await call({ action: "regenerate" }, "New link created. The old one no longer works.");
    if (d?.publicId) setS({ ...s, publicId: d.publicId });
  }
  async function changePassword(e: React.FormEvent) {
    e.preventDefault();
    const d = await call({ action: "password", ...pw }, "Password changed.");
    if (d) setPw({ currentPassword: "", newPassword: "" });
  }

  return (
    <main>
      <Nav />
      <section className="mx-auto w-full max-w-2xl px-5 pb-20">
        <h1 className="font-serif text-3xl text-mist">Settings</h1>
        {error && <p className="mt-6 rounded-2xl border border-red-400/25 bg-red-400/10 px-4 py-3 text-sm text-red-200">{error}</p>}
        {msg && <p className="mt-6 rounded-2xl border border-lavender/25 bg-lavender/10 px-4 py-3 text-sm text-mist">{msg}</p>}
        {!s && !error && <div className="mt-8 h-64 animate-pulse2 rounded-3xl bg-card" />}
        {s && (
          <>
            <div className="card mt-6 p-5">
              <p className="text-[13px] text-dim">Your Whispr link</p>
              <p className="mt-1.5 break-all text-[15px] font-medium text-lavender">{link}</p>
              <div className="mt-4 flex flex-wrap gap-2">
                <button className="btn-primary px-5 py-2.5 text-sm" onClick={async () => {
                  try { await navigator.clipboard.writeText(link); setCopied(true); setTimeout(() => setCopied(false), 2000); } catch {}
                }}>{copied ? "Copied" : "Copy link"}</button>
                <button className="btn-ghost" onClick={() => navigator.share?.({ title: "Whispr", text: "Leave me a quiet note", url: link }).catch(() => {})}>Share</button>
                <button className="btn-ghost" disabled={busy} onClick={regenerate}>Regenerate link</button>
              </div>
              <p className="mt-3 text-[13px] text-dim">Account: {s.email}</p>
            </div>

            <form onSubmit={save} className="card mt-5 space-y-4 p-5">
              <h2 className="text-lg font-medium text-mist">Your page</h2>
              <div>
                <label className="label" htmlFor="dn">Display name</label>
                <input id="dn" className="input" maxLength={60} value={s.displayName}
                  onChange={(e) => setS({ ...s, displayName: e.target.value })} />
              </div>
              <div>
                <label className="label" htmlFor="wm">Welcome message</label>
                <textarea id="wm" className="input resize-none" rows={2} maxLength={200} value={s.welcomeMessage}
                  onChange={(e) => setS({ ...s, welcomeMessage: e.target.value })} />
              </div>
              <Toggle label="Page is public" hint="Anyone with your link can open your page"
                value={s.isEnabled} onChange={(v: boolean) => setS({ ...s, isEnabled: v })} />
              <Toggle label="Accept new notes" hint="Turn off to pause incoming notes"
                value={s.incomingEnabled} onChange={(v: boolean) => setS({ ...s, incomingEnabled: v })} />
              <button className="btn-primary w-full py-3" disabled={busy}>{busy ? "Saving…" : "Save settings"}</button>
            </form>

            <form onSubmit={changePassword} className="card mt-5 space-y-4 p-5">
              <h2 className="text-lg font-medium text-mist">Change password</h2>
              <div>
                <label className="label" htmlFor="cp">Current password</label>
                <input id="cp" type="password" className="input" autoComplete="current-password"
                  value={pw.currentPassword} required
                  onChange={(e) => setPw({ ...pw, currentPassword: e.target.value })} />
              </div>
              <div>
                <label className="label" htmlFor="np">New password</label>
                <input id="np" type="password" className="input" autoComplete="new-password" minLength={8}
                  placeholder="At least 8 characters" value={pw.newPassword} required
                  onChange={(e) => setPw({ ...pw, newPassword: e.target.value })} />
              </div>
              <button className="btn-ghost w-full py-3" disabled={busy}>Change password</button>
            </form>
          </>
        )}
      </section>
    </main>
  );
}
