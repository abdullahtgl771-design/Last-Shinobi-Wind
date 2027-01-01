import Link from "next/link";
import Nav from "@/components/Nav";
import Logo from "@/components/Logo";

const steps = [
  { n: "01", t: "Create your page", d: "Sign up in seconds. Your personal Whispr link is created automatically — random, private, only yours." },
  { n: "02", t: "Share one quiet link", d: "Put it in your bio, story or chat. Anyone can leave a note — no account needed for them." },
  { n: "03", t: "Read in private", d: "Notes arrive in your own inbox. Anonymous or named, only you can ever see them." },
];

export default function Home() {
  return (
    <main>
      <Nav />
      {/* Hero */}
      <section className="mx-auto max-w-5xl px-5 pb-16 pt-10 text-center sm:pt-16">
        <p className="animate-fade-up text-[13px] uppercase tracking-[0.3em] text-lavender">Whispr</p>
        <h1 className="mx-auto mt-5 max-w-2xl animate-fade-up font-serif text-4xl leading-tight text-mist sm:text-6xl">
          Some words deserve<br />a quiet place.
        </h1>
        <p className="mx-auto mt-6 max-w-xl animate-fade-up text-base leading-relaxed text-dim sm:text-lg">
          Create your own private note page. Share one link, and let people
          leave you anonymous or named notes — read them only in your inbox.
        </p>
        <div className="mt-9 flex animate-fade-up flex-wrap items-center justify-center gap-3">
          <Link href="/signup" className="btn-primary px-8 py-3.5 text-base">Create Your Whispr</Link>
          <Link href="/login" className="btn-ghost px-7 py-3.5 text-base">Log in</Link>
        </div>
        <p className="mt-4 text-[13px] text-dim/80">Free · Your link looks like whispr-note.vercel.app/FhakYJahdayY</p>
      </section>

      {/* Previews */}
      <section className="mx-auto grid max-w-5xl gap-5 px-5 pb-20 sm:grid-cols-2">
        <div className="card p-6">
          <p className="text-[12px] uppercase tracking-[0.2em] text-dim">Your public page</p>
          <div className="mt-5 rounded-2xl bg-panel p-5">
            <p className="font-serif text-xl text-mist">Leave a note for Ayesha</p>
            <p className="mt-1 text-sm text-dim">Say it quietly. I will read it alone.</p>
            <div className="mt-4 rounded-2xl border border-white/10 bg-black/60 p-4 text-sm text-dim">
              You never said it out loud, but…
            </div>
            <div className="mt-3 flex items-center justify-between text-[13px] text-dim">
              <span>Anonymous</span><span>36 / 1000</span>
            </div>
            <div className="mt-4 rounded-full bg-mist py-2.5 text-center text-sm font-medium text-black">Send note</div>
          </div>
        </div>
        <div className="card p-6">
          <p className="text-[12px] uppercase tracking-[0.2em] text-dim">Your private inbox</p>
          <div className="mt-5 space-y-3">
            {[
              ["Anonymous", "Your smile made my whole week.", true],
              ["Rafi", "Proud of you. Keep going.", false],
              ["Anonymous", "Some words deserve a quiet place.", false],
            ].map(([from, text, unread], i) => (
              <div key={i} className="flex items-start gap-3 rounded-2xl bg-panel p-4">
                <span className={`mt-1.5 h-2 w-2 shrink-0 rounded-full ${unread ? "bg-lavender" : "bg-white/15"}`} />
                <div className="min-w-0">
                  <p className="text-sm font-medium text-mist">{from}</p>
                  <p className="truncate text-sm text-dim">{text}</p>
                </div>
              </div>
            ))}
          </div>
          <p className="mt-4 text-[13px] text-dim">Only you can open this inbox. Nobody else — ever.</p>
        </div>
      </section>

      {/* How it works */}
      <section className="mx-auto max-w-5xl px-5 pb-20">
        <h2 className="text-center font-serif text-3xl text-mist">How it works</h2>
        <div className="mt-10 grid gap-5 sm:grid-cols-3">
          {steps.map((s) => (
            <div key={s.n} className="card p-6">
              <p className="font-serif text-lavender">{s.n}</p>
              <h3 className="mt-3 text-lg font-medium text-mist">{s.t}</h3>
              <p className="mt-2 text-sm leading-relaxed text-dim">{s.d}</p>
            </div>
          ))}
        </div>
        <div className="mt-12 text-center">
          <Link href="/signup" className="btn-primary px-8 py-3.5 text-base">Create Your Whispr</Link>
        </div>
      </section>

      <footer className="border-t border-white/[0.06]">
        <div className="mx-auto flex max-w-5xl flex-wrap items-center justify-between gap-3 px-5 py-7 text-sm text-dim">
          <Logo size={24} />
          <p>Some words deserve a quiet place.</p>
          <p>© {new Date().getFullYear()} Whispr</p>
        </div>
      </footer>
    </main>
  );
}
