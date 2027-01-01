"use client";
import { useState } from "react";

const MAX = 1000;

export default function NoteForm({ publicId, displayName }: { publicId: string; displayName: string }) {
  const [message, setMessage] = useState("");
  const [anonymous, setAnonymous] = useState(true);
  const [senderName, setSenderName] = useState("");
  const [website, setWebsite] = useState(""); // honeypot
  const [state, setState] = useState<"idle" | "sending" | "sent">("idle");
  const [error, setError] = useState("");

  async function submit(e: React.FormEvent) {
    e.preventDefault(); setError("");
    if (!message.trim()) { setError("Write something first."); return; }
    if (!anonymous && !senderName.trim()) { setError("Enter your name, or send anonymously."); return; }
    setState("sending");
    const res = await fetch("/api/notes", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ publicId, message, anonymous, senderName, website }),
    }).catch(() => null);
    const d = res ? await res.json().catch(() => ({})) : {};
    if (res?.ok) setState("sent");
    else { setState("idle"); setError(d.error || "Could not send. Please try again."); }
  }

  if (state === "sent") {
    return (
      <div className="card animate-fade-up p-8 text-center">
        <svg className="mx-auto" width="52" height="52" viewBox="0 0 52 52" fill="none" aria-hidden>
          <circle cx="26" cy="26" r="24" stroke="#B8A9D9" strokeWidth="2" />
          <path d="M16 27l7 7 13-14" stroke="#F5F5F5" strokeWidth="2.6" strokeLinecap="round" strokeLinejoin="round" />
        </svg>
        <h2 className="mt-5 font-serif text-2xl text-mist">Your note was sent quietly.</h2>
        <p className="mt-2 text-sm text-dim">Only {displayName} can read it.</p>
        <button className="btn-ghost mt-6" onClick={() => { setMessage(""); setState("idle"); }}>
          Send another note
        </button>
      </div>
    );
  }

  return (
    <form onSubmit={submit} className="card animate-fade-up p-6">
      <div className="relative">
        <textarea
          className="input min-h-[160px] resize-none leading-relaxed"
          placeholder="Say it quietly…"
          value={message} maxLength={MAX} rows={6}
          onChange={(e) => setMessage(e.target.value)}
        />
        <span className={`absolute bottom-3 right-4 text-[12px] ${message.length > MAX - 50 ? "text-lavender" : "text-dim"}`}>
          {message.length} / {MAX}
        </span>
      </div>
      {/* Honeypot: hidden from people, filled by bots */}
      <input type="text" name="website" value={website} tabIndex={-1} autoComplete="off"
        onChange={(e) => setWebsite(e.target.value)}
        className="pointer-events-none absolute h-0 w-0 opacity-0" aria-hidden />

      <div className="mt-5 grid grid-cols-2 gap-2" role="radiogroup" aria-label="Sender identity">
        <button type="button" onClick={() => setAnonymous(true)}
          className={`rounded-2xl px-4 py-3 text-sm transition ${anonymous ? "bg-mist font-medium text-black" : "border border-white/12 text-dim hover:text-mist"}`}>
          Send anonymously
        </button>
        <button type="button" onClick={() => setAnonymous(false)}
          className={`rounded-2xl px-4 py-3 text-sm transition ${!anonymous ? "bg-mist font-medium text-black" : "border border-white/12 text-dim hover:text-mist"}`}>
          Send with my name
        </button>
      </div>
      {!anonymous && (
        <input className="input mt-3" placeholder="Your name" maxLength={60}
          value={senderName} onChange={(e) => setSenderName(e.target.value)} />
      )}
      {error && <p className="mt-4 rounded-2xl border border-red-400/25 bg-red-400/10 px-4 py-3 text-sm text-red-200">{error}</p>}
      <button className="btn-primary mt-5 w-full py-3.5 text-base" disabled={state === "sending"}>
        {state === "sending" ? "Sending…" : "Send note"}
      </button>
      <p className="mt-4 text-center text-[12px] leading-relaxed text-dim/80">
        {anonymous
          ? "Your name will not be shown to the recipient."
          : "Your name will be shown with this note."}
      </p>
    </form>
  );
}
