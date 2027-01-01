"use client";
import { useEffect, useMemo, useState } from "react";
import Nav from "@/components/Nav";

type Note = { id: number; sender: string; isAnonymous: boolean; message: string; isRead: boolean; createdAt: string };
type Filter = "all" | "unread" | "anonymous" | "named";

export default function Dashboard() {
  const [data, setData] = useState<any>(null);
  const [error, setError] = useState("");
  const [filter, setFilter] = useState<Filter>("all");
  const [search, setSearch] = useState("");
  const [openId, setOpenId] = useState<number | null>(null);
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    fetch("/api/dashboard").then(async (r) => {
      const d = await r.json().catch(() => ({}));
      if (r.status === 401) { location.href = "/login"; return; }
      if (!r.ok) { setError(d.error || "Could not load your inbox."); return; }
      setData(d);
    }).catch(() => setError("Network error. Please refresh."));
  }, []);

  const link = data ? `${location.origin}/${data.page.publicId}` : "";
  const notes: Note[] = useMemo(() => {
    if (!data) return [];
    return data.notes.filter((n: Note) => {
      if (filter === "unread" && n.isRead) return false;
      if (filter === "anonymous" && !n.isAnonymous) return false;
      if (filter === "named" && n.isAnonymous) return false;
      if (search && !(n.message + " " + n.sender).toLowerCase().includes(search.toLowerCase())) return false;
      return true;
    });
  }, [data, filter, search]);

  function patchNote(id: number, changes: Partial<Note>) {
    setData((d: any) => {
      const next = d.notes.map((n: Note) => (n.id === id ? { ...n, ...changes } : n));
      return { ...d, notes: next, stats: {
        total: next.length,
        unread: next.filter((n: Note) => !n.isRead).length,
        read: next.filter((n: Note) => n.isRead).length,
      }};
    });
  }
  async function setRead(note: Note, isRead: boolean) {
    patchNote(note.id, { isRead });
    await fetch("/api/dashboard", { method: "PATCH", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ id: note.id, isRead }) }).catch(() => {});
  }
  async function remove(note: Note) {
    if (!confirm("Delete this note forever?")) return;
    setData((d: any) => ({ ...d, notes: d.notes.filter((n: Note) => n.id !== note.id) }));
    await fetch("/api/dashboard", { method: "DELETE", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ id: note.id }) }).catch(() => {});
  }
  async function copyLink() {
    try { await navigator.clipboard.writeText(link); setCopied(true); setTimeout(() => setCopied(false), 2000); } catch {}
  }
  async function shareLink() {
    if (navigator.share) { try { await navigator.share({ title: "Whispr", text: "Leave me a quiet note", url: link }); } catch {} }
    else copyLink();
  }

  return (
    <main>
      <Nav />
      <section className="mx-auto w-full max-w-3xl px-5 pb-20">
        <h1 className="font-serif text-3xl text-mist">Your quiet inbox</h1>
        {error && <p className="mt-6 rounded-2xl border border-red-400/25 bg-red-400/10 px-4 py-3 text-sm text-red-200">{error}</p>}
        {!data && !error && (
          <div className="mt-8 space-y-3">
            {[0, 1, 2].map((i) => <div key={i} className="h-24 animate-pulse2 rounded-3xl bg-card" />)}
          </div>
        )}
        {data && (
          <>
            <div className="card mt-6 p-5">
              <p className="text-[13px] text-dim">Your Whispr link — share it anywhere</p>
              <p className="mt-1.5 break-all text-[15px] font-medium text-lavender">{link}</p>
              <div className="mt-4 flex flex-wrap gap-2">
                <button onClick={copyLink} className="btn-primary px-5 py-2.5 text-sm">{copied ? "Copied" : "Copy link"}</button>
                <button onClick={shareLink} className="btn-ghost">Share</button>
                <a href={`/${data.page.publicId}`} target="_blank" rel="noreferrer" className="btn-ghost">View page</a>
              </div>
            </div>

            <div className="mt-5 grid grid-cols-3 gap-3 text-center">
              {[["Total", data.stats.total], ["Unread", data.stats.unread], ["Read", data.stats.read]].map(([label, v]) => (
                <div key={label as string} className="card p-4">
                  <p className="font-serif text-2xl text-mist">{v as number}</p>
                  <p className="mt-0.5 text-[13px] text-dim">{label as string}</p>
                </div>
              ))}
            </div>

            <div className="mt-6 flex flex-wrap items-center gap-2">
              {(["all", "unread", "anonymous", "named"] as Filter[]).map((f) => (
                <button key={f} onClick={() => setFilter(f)}
                  className={`rounded-full px-4 py-2 text-sm capitalize transition ${filter === f ? "bg-mist font-medium text-black" : "border border-white/12 text-dim hover:text-mist"}`}>
                  {f}
                </button>
              ))}
              <input className="input ml-auto w-full max-w-[220px] rounded-full py-2" placeholder="Search notes…"
                value={search} onChange={(e) => setSearch(e.target.value)} />
            </div>

            <div className="mt-5 space-y-3">
              {notes.length === 0 && (
                <div className="card p-10 text-center">
                  <p className="font-serif text-xl text-mist">It is quiet here.</p>
                  <p className="mx-auto mt-2 max-w-sm text-sm text-dim">
                    {data.notes.length === 0
                      ? "Share your link and the first quiet words will arrive here."
                      : "No notes match this filter."}
                  </p>
                </div>
              )}
              {notes.map((note) => {
                const open = openId === note.id;
                return (
                  <article key={note.id} className="card animate-fade-up p-5">
                    <button className="flex w-full items-start gap-3 text-left"
                      onClick={() => { setOpenId(open ? null : note.id); if (!open && !note.isRead) setRead(note, true); }}>
                      <span className={`mt-2 h-2 w-2 shrink-0 rounded-full ${note.isRead ? "bg-white/15" : "bg-lavender"}`} />
                      <span className="min-w-0 flex-1">
                        <span className="flex flex-wrap items-baseline justify-between gap-2">
                          <span className="font-medium text-mist">{note.sender}</span>
                          <span className="text-[12px] text-dim">
                            {new Date(note.createdAt).toLocaleString(undefined, { dateStyle: "medium", timeStyle: "short" })}
                          </span>
                        </span>
                        <span className={`mt-1 block text-[15px] leading-relaxed text-silver ${open ? "whitespace-pre-wrap" : "truncate"}`}>
                          {note.message}
                        </span>
                      </span>
                    </button>
                    {open && (
                      <div className="mt-4 flex flex-wrap gap-2 border-t border-white/[0.06] pt-4">
                        <button className="btn-ghost px-4 py-2 text-[13px]" onClick={() => setRead(note, !note.isRead)}>
                          Mark as {note.isRead ? "unread" : "read"}
                        </button>
                        <button className="btn-ghost px-4 py-2 text-[13px] text-red-300 hover:border-red-400/50" onClick={() => remove(note)}>
                          Delete
                        </button>
                      </div>
                    )}
                  </article>
                );
              })}
            </div>
          </>
        )}
      </section>
    </main>
  );
}
