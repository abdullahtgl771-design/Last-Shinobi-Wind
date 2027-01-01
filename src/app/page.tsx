import Nav from "@/components/Nav";
import Stars from "@/components/Stars";
import CreateWhispr from "@/components/CreateWhispr";
import { MoonMark } from "@/components/Logo";

const steps = [
  { n: "01", title: "Create in seconds", body: "Just a display name. No email, no password, no account — your page exists the moment you tap create." },
  { n: "02", title: "Share one quiet link", body: "Put your link in your bio or send it to friends. Anyone can leave a note, anonymously or with their name." },
  { n: "03", title: "Read in private", body: "Notes land in your private inbox, opened only by your secret manage link. Nobody else can see them." },
];

export default function Home() {
  return (
    <main className="relative overflow-hidden">
      <Stars />
      <Nav />

      {/* ---------- hero ---------- */}
      <section className="relative z-10 mx-auto max-w-6xl px-5 pb-20 pt-14 text-center sm:px-8 sm:pt-24">
        <div className="animate-fade-up flex justify-center" style={{ animationDelay: ".05s" }}>
          <span className="animate-drift"><MoonMark size={64} /></span>
        </div>
        <p className="eyebrow animate-fade-up mt-8" style={{ animationDelay: ".15s" }}>Whispr</p>
        <h1 className="animate-fade-up mx-auto mt-5 max-w-3xl font-serif text-[44px] font-light leading-[1.08] tracking-tight text-mist sm:text-7xl"
          style={{ animationDelay: ".25s" }}>
          Some words deserve<br /><em className="text-lavender">a quiet place.</em>
        </h1>
        <p className="animate-fade-up mx-auto mt-6 max-w-xl text-base leading-relaxed text-dim sm:text-lg"
          style={{ animationDelay: ".35s" }}>
          Your own private note page. Share one link, receive anonymous or
          named notes, and read them where no one else can.
        </p>
        <div className="animate-fade-up mt-9 flex flex-wrap justify-center gap-3" style={{ animationDelay: ".45s" }}>
          <a href="#create" className="btn-primary">Create Your Whispr</a>
          <a href="#how" className="btn-ghost">How it works</a>
        </div>
        <p className="animate-fade-up mt-5 text-xs tracking-wide text-dim/80" style={{ animationDelay: ".55s" }}>
          No account &nbsp;·&nbsp; No password &nbsp;·&nbsp; Ready in seconds
        </p>
      </section>

      {/* ---------- previews ---------- */}
      <section className="relative z-10 mx-auto grid max-w-5xl gap-5 px-5 pb-24 sm:px-8 md:grid-cols-2">
        <div className="card animate-fade-up p-7" style={{ animationDelay: ".1s" }}>
          <p className="eyebrow">Your public page</p>
          <div className="mt-6 text-center">
            <div className="flex justify-center"><MoonMark size={40} /></div>
            <p className="mt-4 font-serif text-2xl font-light text-mist">Leave a note for <em className="text-lavender">you</em></p>
            <p className="mt-1.5 text-sm text-dim">Say it quietly. It stays between us.</p>
            <div className="mt-5 rounded-2xl border border-white/10 bg-white/[0.03] px-4 py-4 text-left text-sm text-dim/70">
              Write something honest…
            </div>
            <div className="mt-4 flex items-center justify-between text-xs text-dim">
              <span className="rounded-full border border-lavender/40 px-3 py-1 text-lavender">Anonymous</span>
              <span>0 / 1000</span>
            </div>
            <div className="btn-primary mt-5 w-full !py-3">Send note</div>
          </div>
        </div>

        <div className="card animate-fade-up p-7" style={{ animationDelay: ".2s" }}>
          <p className="eyebrow">Your private inbox</p>
          <div className="mt-6 space-y-3">
            {[
              ["Anonymous", "You have no idea how much your words helped me that day.", true],
              ["Rafi", "Proud of you. Keep going, quietly.", true],
              ["Anonymous", "Some things are easier to say like this.", false],
            ].map(([who, msg, unread], i) => (
              <div key={i} className="rounded-2xl border border-white/[0.07] bg-white/[0.02] px-4 py-3.5">
                <div className="flex items-center gap-2">
                  {unread ? <span className="h-1.5 w-1.5 rounded-full bg-lavender" /> : <span className="h-1.5 w-1.5" />}
                  <span className="text-[13px] font-medium text-mist">{who}</span>
                </div>
                <p className="mt-1 pl-3.5 font-serif text-[15px] italic leading-relaxed text-dim">{msg}</p>
              </div>
            ))}
          </div>
          <p className="mt-5 text-center text-xs text-dim">Only your secret link opens this.</p>
        </div>
      </section>

      {/* ---------- how it works ---------- */}
      <section id="how" className="relative z-10 mx-auto max-w-6xl scroll-mt-10 px-5 pb-24 sm:px-8">
        <p className="eyebrow text-center">How it works</p>
        <h2 className="mt-4 text-center font-serif text-4xl font-light text-mist sm:text-5xl">
          Three quiet <em className="text-lavender">steps</em>
        </h2>
        <div className="mt-12 grid gap-10 sm:grid-cols-3 sm:gap-8">
          {steps.map((s) => (
            <div key={s.n} className="border-t border-white/10 pt-6">
              <span className="font-serif text-lg italic text-lavender">{s.n}</span>
              <h3 className="mt-3 font-serif text-2xl font-light text-mist">{s.title}</h3>
              <p className="mt-2.5 text-sm leading-relaxed text-dim">{s.body}</p>
            </div>
          ))}
        </div>
      </section>

      {/* ---------- create ---------- */}
      <section id="create" className="relative z-10 mx-auto max-w-xl scroll-mt-10 px-5 pb-28 sm:px-8">
        <p className="eyebrow text-center">Begin</p>
        <h2 className="mt-4 text-center font-serif text-4xl font-light leading-tight text-mist">
          Your quiet place,<br /><em className="text-lavender">in seconds.</em>
        </h2>
        <div className="mt-10"><CreateWhispr /></div>
      </section>

      <footer className="relative z-10 border-t border-white/[0.06] px-5 py-10 text-center">
        <div className="flex justify-center"><MoonMark size={26} /></div>
        <p className="mt-3 font-serif text-base italic text-dim">Some words deserve a quiet place.</p>
        <p className="mt-2 text-xs text-dim/60">Whispr — private notes, no accounts.</p>
      </footer>
    </main>
  );
}
