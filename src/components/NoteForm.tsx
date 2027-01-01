"use client";
import { useState } from "react";
import { MoonMark } from "./Logo";

const MAX = 1000;

export default function NoteForm({ publicId, displayName }: { publicId: string; displayName: string }) {
  const [message, setMessage] = useState("");
  const [anonymous, setAnonymous] = useState(true);
  const [senderName, setSenderName] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [sent, setSent] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true); setError("");
    try {
      const res = await fetch("/api/notes", {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ publicId, message, anonymous, senderName, website: "" }),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error(data.error || "Something went wrong. Please try again.");
      setSent(true);
    } catch (err: any) {
      setError(err.message || "Something went wrong. Please try again.");
    } finally { setBusy(false); }
  }

  if (sent) {
    return (
      <div className="animate-fade-up py-10 text-center">
        <div className="flex justify-center"><MoonMark size={52} /></div>
        <h2 className="mt-6 font-serif text-3xl font-light text-mist">Your note is <em className="text-lavender">on its way.</em></h2>
        <p className="mx-auto mt-3 max-w-xs text-sm leading-relaxed text-dim">
          {displayName} will read it in private. Thank you for saying it quietly.
        </p>
        <button type="button" className="btn-ghost mt-7"
          onClick={() => { setSent(false); setMessage(""); setSenderName(""); }}>
          Write another
        </button>
      </div>
    );
  }

  return (
    <form onSubmit={submit} className="text-left">
      <div className="relative">
        <textarea
          className="input min-h-[168px] resize-none font-serif text-[17px] italic leading-relaxed"
          value={message} maxLength={MAX} required autoFocus
          onChange={(e) => setMessage(e.target.value)}
          placeholder="Write something honest…" aria-label="Your note" />
        <span className={`absolute bottom-3.5 right-4 text-xs ${message.length > MAX - 60 ? "text-lavender" : "text-dim/70"}`}>
          {message.length} / {MAX}
        </span>
      </div>

      <div className="mt-5 grid grid-cols-2 gap-2 rounded-full border border-white/10 bg-white/[0.02] p-1.5" role="tablist" aria-label="Sender identity">
        {([true, false] as const).map((anon) => (
          <button key={String(anon)} type="button" role="tab" aria-selected={anonymous === anon}
            onClick={() => setAnonymous(anon)}
            className={`rounded-full py-2.5 text-sm transition duration-300 ${
              anonymous === anon ? "bg-mist font-medium text-black" : "text-dim hover:text-mist"}`}>
            {anon ? "Anonymous" : "With my name"}
          </button>
        ))}
      </div>

      {!anonymous && (
        <input className="input animate-fade-up mt-4" value={senderName} maxLength={60}
          onChange={(e) => setSenderName(e.target.value)}
          placeholder="Your name" aria-label="Your name" autoComplete="name" />
      )}

      {error && <p className="mt-4 rounded-xl border border-red-400/25 bg-red-400/10 px-4 py-2.5 text-sm text-red-200">{error}</p>}

      <button type="submit" disabled={busy || !message.trim()} className="btn-primary mt-6 w-full">
        {busy ? "Sending quietly…" : "Send note"}
      </button>
      <p className="mt-3.5 text-center text-xs leading-relaxed text-dim">
        {anonymous
          ? "Your name stays hidden. Only the words arrive."
          : `${displayName} will see your name with this note.`}
      </p>
    </form>
  );
}
