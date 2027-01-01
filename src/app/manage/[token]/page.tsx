"use client";
import { useCallback, useEffect, useMemo, useState } from "react";
import Link from "next/link";
import Logo, { MoonMark } from "@/components/Logo";
import Stars from "@/components/Stars";
import { MANAGE_KEY, PUBLIC_KEY } from "@/components/Nav";

type Note = { id: number; sender: string; isAnonymous: boolean; message: string; isRead: boolean; createdAt: string };
type PageInfo = { publicId: string; displayName: string; welcomeMessage: string; isEnabled: boolean; incomingEnabled: boolean };
type Filter = "all" | "unread" | "anonymous" | "named";

function timeAgo(iso: string) {
  const s = Math.max(1, Math.floor((Date.now() - new Date(iso).getTime()) / 1000));
  if (s < 60) return "just now";
  const m = Math.floor(s / 60); if (m < 60) return `${m}m ago`;
  const h = Math.floor(m / 60); if (h < 24) return `${h}h ago`;
  const d = Math.floor(h / 24); if (d < 30) return `${d}d ago`;
  return new Date(iso).toLocaleDateString(undefined, { day: "numeric", month: "short", year: "numeric" });
}

export default function Manage({ params }: { params: { token: string } }) {
  const token = params.token;
  const [page, setPage] = useState<PageInfo | null>(null);
  const [notes, setNotes] = useState<Note[]>([]);
  const [state, setState] = useState<"loading" | "ready" | "invalid" | "error">("loading");
  const [tab, setTab] = useState<"inbox" | "settings">("inbox");
  const [filter, setFilter] = useState<Filter>("all");
  const [search, setSearch] = useState("");
  const [openId, setOpenId] = useState<number | null>(null);
  const [copied, setCopied] = useState("");
  const [notice, setNotice] = useState("");

  // settings form
  const [name, setName] = useState("");
  const [welcome, setWelcome] = useState("");
  const [enabled, setEnabled] = useState(true);
  const [incoming, setIncoming] = useState(true);
  const [saving, setSaving] = useState(false);

  const load = useCallback(async () => {
    try {
      const res = await fetch(`/api/manage/${token}`, { cache: "no-store" });
      if (res.status === 404) { setState("invalid"); return; }
      const data = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error(data.error || "load failed");
      setPage(data.page); setNotes(data.notes);
      setName(data.page.displayName); setWelcome(data.page.welcomeMessage);
      setEnabled(data.page.isEnabled); setIncoming(data.page.incomingEnabled);
      localStorage.setItem(MANAGE_KEY, token);
      localStorage.setItem(PUBLIC_KEY, data.page.publicId);
      setState("ready");
    } catch { setState("error"); }
  }, [token]);

  useEffect(() => { load(); }, [load]);

  const stats = useMemo(() => ({
    total: notes.length,
    unread: notes.filter((n) => !n.isRead).length,
    read: notes.filter((n) => n.isRead).length,
  }), [notes]);

  const visible = useMemo(() => notes.filter((n) => {
    if (filter === "unread" && n.isRead) return false;
    if (filter === "anonymous" && !n.isAnonymous) return false;
    if (filter === "named" && n.isAnonymous) return false;
    const q = search.trim().toLowerCase();
    return !q || n.message.toLowerCase().includes(q) || n.sender.toLowerCase().includes(q);
  }), [notes, filter, search]);

  async function patch(body: any) {
    const res = await fetch(`/api/manage/${token}`, {
      method: "PATCH", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body),
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.error || "Something went wrong.");
    return data;
  }

  async function toggleNote(n: Note) {
    const opening = openId !== n.id;
    setOpenId(opening ? n.id : null);
    if (opening && !n.isRead) {
      setNotes((prev) => prev.map((x) => (x.id === n.id ? { ...x, isRead: true } : x)));
      patch({ action: "read", id: n.id, isRead: true }).catch(() => {});
    }
  }

  async function setRead(n: Note, isRead: boolean) {
    setNotes((prev) => prev.map((x) => (x.id === n.id ? { ...x, isRead } : x)));
    patch({ action: "read", id: n.id, isRead }).catch(() => load());
  }

  async function remove(n: Note) {
    if (!confirm("Delete this note forever?")) return;
    setNotes((prev) => prev.filter((x) => x.id !== n.id));
    await fetch(`/api/manage/${token}`, {
      method: "DELETE", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ id: n.id }),
    }).catch(() => load());
  }

  async function copy(text: string, key: string) {
    await navigator.clipboard.writeText(text).catch(() => {});
    setCopied(key); setTimeout(() => setCopied(""), 1800);
  }

  async function saveSettings(e: React.FormEvent) {
    e.preventDefault(); setSaving(true); setNotice("");
    try {
      await patch({ action: "settings", displayName: name, welcomeMessage: welcome, isEnabled: enabled, incomingEnabled: incoming });
      setPage((p) => (p ? { ...p, displayName: name, welcomeMessage: welcome, isEnabled: enabled, incomingEnabled: incoming } : p));
      setNotice("Saved. Your page is updated.");
    } catch (err: any) { setNotice(err.message); }
    finally { setSaving(false); }
  }

  async function regenerate() {
    if (!confirm("Create a new public link? The old link will stop working immediately.")) return;
    try {
      const data = await patch({ action: "regenerate" });
      setPage((p) => (p ? { ...p, publicId: data.publicId } : p));
      localStorage.setItem(PUBLIC_KEY, data.publicId);
      setNotice("New public link created. The old one no longer works.");
    } catch (err: any) { setNotice(err.message); }
  }

  const origin = typeof window !== "undefined" ? window.location.origin : "";
  const publicUrl = page ? `${origin}/${page.publicId}` : "";
  const manageUrl = `${origin}/manage/${token}`;

  return (
    <main className="relative min-h-screen overflow-hidden">
      <Stars />
      <header className="relative z-10 mx-auto flex w-full max-w-4xl items-center justify-between px-5 py-6 sm:px-8">
        <Link href="/" aria-label="Whispr home"><Logo /></Link>
        {page && (
          <Link href={`/${page.publicId}`} className="text-sm text-dim transition hover:text-lavender">View my page</Link>
        )}
      </header>

      <section className="relative z-10 mx-auto w-full max-w-4xl px-5 pb-24 sm:px-8">
        {state === "loading" && (
          <div className="animate-fade-in py-24 text-center">
            <div className="flex justify-center"><MoonMark size={44} /></div>
            <p className="mt-5 font-serif text-lg italic text-dim">Opening your quiet place…</p>
          </div>
        )}

        {state === "invalid" && (
          <div className="card animate-fade-up mx-auto mt-10 max-w-md p-8 text-center">
            <div className="flex justify-center"><MoonMark size={44} /></div>
            <h1 className="mt-5 font-serif text-3xl font-light text-mist">This key <em className="text-lavender">doesn&apos;t fit.</em></h1>
            <p className="mt-3 text-sm leading-relaxed text-dim">
              This private link is not valid. Check that you copied the whole link,
              or create a new Whispr — it takes seconds.
            </p>
            <Link href="/#create" className="btn-primary mt-6">Create Your Whispr</Link>
          </div>
        )}

        {state === "error" && (
          <div className="card animate-fade-up mx-auto mt-10 max-w-md p-8 text-center">
            <h1 className="font-serif text-2xl font-light text-mist">Something went quiet.</h1>
            <p className="mt-3 text-sm text-dim">We could not load your inbox. Please try again.</p>
            <button onClick={() => { setState("loading"); load(); }} className="btn-ghost mt-6">Try again</button>
          </div>
        )}

        {state === "ready" && page && (
          <div className="animate-fade-up">
            <p className="eyebrow">Your private inbox</p>
            <h1 className="mt-3 font-serif text-4xl font-light tracking-tight text-mist sm:text-5xl">
              Quiet words for <em className="text-lavender">{page.displayName || "you"}</em>
            </h1>

            {/* links */}
            <div className="card mt-8 space-y-3 p-5 sm:p-6">
              {[
                { key: "public", label: "Share this link", url: publicUrl },
                { key: "manage", label: "Your private inbox link — keep it secret", url: manageUrl },
              ].map((row) => (
                <div key={row.key}>
                  <p className="label !mb-1">{row.label}</p>
                  <div className="flex items-center gap-2">
                    <span className="min-w-0 flex-1 truncate text-sm text-mist">{row.url}</span>
                    <button onClick={() => copy(row.url, row.key)}
                      className="shrink-0 rounded-full border border-white/15 px-3.5 py-1.5 text-xs transition hover:border-lavender/60 hover:text-lavender">
                      {copied === row.key ? "Copied" : "Copy"}
                    </button>
                    {row.key === "public" && typeof navigator !== "undefined" && "share" in navigator && (
                      <button onClick={() => navigator.share({ title: "Leave me a quiet note", url: publicUrl }).catch(() => {})}
                        className="shrink-0 rounded-full border border-white/15 px-3.5 py-1.5 text-xs transition hover:border-lavender/60 hover:text-lavender">
                        Share
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>

            {/* stats */}
            <div className="mt-5 grid grid-cols-3 gap-3">
              {[[stats.total, "Notes"], [stats.unread, "Unread"], [stats.read, "Read"]].map(([v, l]) => (
                <div key={l as string} className="card px-4 py-5 text-center">
                  <p className="font-serif text-3xl font-light text-mist">{v}</p>
                  <p className="mt-1 text-[11px] uppercase tracking-[0.2em] text-dim">{l}</p>
                </div>
              ))}
            </div>

            {/* tabs */}
            <div className="mt-8 flex gap-2">
              {(["inbox", "settings"] as const).map((t) => (
                <button key={t} onClick={() => setTab(t)}
                  className={`rounded-full px-5 py-2.5 text-sm capitalize transition duration-300 ${
                    tab === t ? "bg-mist font-medium text-black" : "border border-white/15 text-dim hover:text-mist"}`}>
                  {t}
                </button>
              ))}
            </div>

            {tab === "inbox" ? (
              <div className="mt-6">
                <div className="flex flex-col gap-3 sm:flex-row sm:items-center">
                  <input className="input sm:max-w-xs" value={search} onChange={(e) => setSearch(e.target.value)}
                    placeholder="Search notes…" aria-label="Search notes" />
                  <div className="flex flex-wrap gap-2">
                    {(["all", "unread", "anonymous", "named"] as Filter[]).map((f) => (
                      <button key={f} onClick={() => setFilter(f)}
                        className={`rounded-full px-4 py-2 text-[13px] capitalize transition ${
                          filter === f ? "bg-lavender font-medium text-black" : "border border-white/12 text-dim hover:text-mist"}`}>
                        {f}
                      </button>
                    ))}
                  </div>
                </div>

                <div className="mt-5 space-y-3">
                  {visible.length === 0 && (
                    <div className="card px-6 py-14 text-center">
                      <div className="flex justify-center opacity-70"><MoonMark size={38} /></div>
                      <p className="mt-4 font-serif text-xl italic text-dim">
                        {notes.length === 0 ? "No notes yet. The quiet is waiting." : "Nothing matches that search."}
                      </p>
                      {notes.length === 0 && (
                        <button onClick={() => copy(publicUrl, "public")} className="btn-ghost mt-5">
                          {copied === "public" ? "Link copied" : "Copy your link to share"}
                        </button>
                      )}
                    </div>
                  )}
                  {visible.map((n) => (
                    <article key={n.id}
                      className={`card p-5 transition duration-300 ${n.isRead ? "opacity-75" : "border-lavender/25"}`}>
                      <button onClick={() => toggleNote(n)} className="block w-full text-left">
                        <div className="flex items-center gap-2.5">
                          {!n.isRead && <span className="h-2 w-2 shrink-0 rounded-full bg-lavender shadow-[0_0_10px_rgba(196,181,232,0.9)]" />}
                          <span className="text-sm font-medium text-mist">{n.sender}</span>
                          <span className="text-xs text-dim">{timeAgo(n.createdAt)}</span>
                        </div>
                        <p className={`mt-2 font-serif text-[16px] italic leading-relaxed text-silver ${openId === n.id ? "" : "line-clamp-2"}`}>
                          {n.message}
                        </p>
                      </button>
                      {openId === n.id && (
                        <div className="mt-4 flex flex-wrap gap-2 border-t border-white/[0.06] pt-4">
                          <button onClick={() => setRead(n, !n.isRead)}
                            className="rounded-full border border-white/15 px-4 py-1.5 text-xs transition hover:border-lavender/60 hover:text-lavender">
                            Mark as {n.isRead ? "unread" : "read"}
                          </button>
                          <button onClick={() => remove(n)}
                            className="rounded-full border border-white/15 px-4 py-1.5 text-xs text-red-200/90 transition hover:border-red-300/50">
                            Delete
                          </button>
                        </div>
                      )}
                    </article>
                  ))}
                </div>
              </div>
            ) : (
              <form onSubmit={saveSettings} className="card mt-6 p-6 sm:p-8">
                <h2 className="font-serif text-2xl font-light text-mist">Page <em className="text-lavender">settings</em></h2>
                <div className="mt-6 space-y-5">
                  <div>
                    <label className="label" htmlFor="s-name">Display name</label>
                    <input id="s-name" className="input" value={name} maxLength={60} required onChange={(e) => setName(e.target.value)} />
                  </div>
                  <div>
                    <label className="label" htmlFor="s-welcome">Welcome message</label>
                    <input id="s-welcome" className="input" value={welcome} maxLength={200} onChange={(e) => setWelcome(e.target.value)} />
                  </div>
                  {[
                    { label: "Page is public", hint: "When off, your page shows as resting.", value: enabled, set: setEnabled },
                    { label: "Accepting notes", hint: "When off, visitors can see the page but cannot send.", value: incoming, set: setIncoming },
                  ].map((row) => (
                    <div key={row.label} className="flex items-center justify-between gap-4">
                      <div>
                        <p className="text-sm font-medium text-mist">{row.label}</p>
                        <p className="mt-0.5 text-xs text-dim">{row.hint}</p>
                      </div>
                      <button type="button" role="switch" aria-checked={row.value} aria-label={row.label}
                        onClick={() => row.set(!row.value)}
                        className={`relative h-7 w-12 shrink-0 rounded-full transition duration-300 ${row.value ? "bg-lavender" : "bg-white/12"}`}>
                        <span className={`absolute top-1 h-5 w-5 rounded-full bg-black transition-all duration-300 ${row.value ? "left-6" : "left-1 bg-silver"}`} />
                      </button>
                    </div>
                  ))}
                </div>
                {notice && <p className="mt-5 rounded-xl border border-lavender/25 bg-lavender/[0.07] px-4 py-2.5 text-sm text-lavender">{notice}</p>}
                <div className="mt-7 flex flex-wrap gap-3">
                  <button type="submit" disabled={saving} className="btn-primary">{saving ? "Saving…" : "Save changes"}</button>
                  <button type="button" onClick={regenerate} className="btn-ghost">Regenerate public link</button>
                </div>
                <p className="mt-5 text-xs leading-relaxed text-dim">
                  Regenerating creates a new public link and the old one stops working.
                  Your private inbox link never changes — keep it secret, it is the only key.
                </p>
              </form>
            )}
          </div>
        )}
      </section>
    </main>
  );
}
