import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { sql, ensureSchema, hasDb, RESERVED } from "@/lib/db";
import NoteForm from "@/components/NoteForm";
import Stars from "@/components/Stars";
import Logo, { MoonMark } from "@/components/Logo";

export const dynamic = "force-dynamic";

async function getPage(publicId: string) {
  if (!hasDb() || RESERVED.has(publicId.toLowerCase())) return null;
  await ensureSchema();
  const rows = await sql()`
    SELECT public_id, display_name, welcome_message, is_enabled, incoming_enabled
    FROM personal_pages WHERE public_id = ${publicId}`;
  return rows[0] || null;
}

export async function generateMetadata({ params }: { params: { publicId: string } }): Promise<Metadata> {
  const page = await getPage(params.publicId).catch(() => null);
  const name = page?.display_name || "someone";
  return {
    title: `Leave a note for ${name}`,
    description: "Some words deserve a quiet place. Leave a private note — anonymous or with your name.",
    robots: { index: false, follow: false },
  };
}

export default async function PublicPage({ params }: { params: { publicId: string } }) {
  if (RESERVED.has(params.publicId.toLowerCase())) notFound();

  if (!hasDb()) {
    return (
      <main className="relative flex min-h-screen items-center justify-center overflow-hidden px-5">
        <Stars />
        <div className="card relative z-10 max-w-md p-8 text-center">
          <div className="flex justify-center"><MoonMark size={44} /></div>
          <h1 className="mt-5 font-serif text-2xl font-light text-mist">Almost <em className="text-lavender">ready.</em></h1>
          <p className="mt-3 text-sm leading-relaxed text-dim">
            The database is not connected yet. Once <code className="text-silver">DATABASE_URL</code> is
            set in Vercel, this page will wake up.
          </p>
        </div>
      </main>
    );
  }

  const page = await getPage(params.publicId);
  if (!page) notFound();
  const name = page.display_name || "Someone";
  const resting = !page.is_enabled || !page.incoming_enabled;

  return (
    <main className="relative flex min-h-screen flex-col overflow-hidden">
      <Stars />
      <header className="relative z-10 mx-auto flex w-full max-w-6xl items-center justify-between px-5 py-6 sm:px-8">
        <Link href="/" aria-label="Whispr home"><Logo /></Link>
        <Link href="/#create" className="text-sm text-dim transition hover:text-lavender">Create yours</Link>
      </header>

      <section className="relative z-10 mx-auto flex w-full max-w-xl flex-1 flex-col justify-center px-5 pb-20 pt-6 sm:px-8">
        <div className="animate-fade-up text-center">
          <div className="flex justify-center"><span className="animate-drift"><MoonMark size={56} /></span></div>
          <p className="eyebrow mt-7">A quiet note for</p>
          <h1 className="mt-3 font-serif text-5xl font-light tracking-tight text-mist sm:text-6xl">
            <em className="text-lavender">{name}</em>
          </h1>
          <p className="mx-auto mt-4 max-w-sm font-serif text-lg italic leading-relaxed text-dim">
            {page.welcome_message || "Leave me a quiet note."}
          </p>
        </div>

        <div className="card animate-fade-up mt-10 p-6 sm:p-8" style={{ animationDelay: ".15s" }}>
          {resting ? (
            <div className="py-8 text-center">
              <h2 className="font-serif text-2xl font-light text-mist">This page is <em className="text-lavender">resting.</em></h2>
              <p className="mx-auto mt-3 max-w-xs text-sm leading-relaxed text-dim">
                {name} is not accepting notes right now. Come back a little later.
              </p>
            </div>
          ) : (
            <NoteForm publicId={page.public_id} displayName={name} />
          )}
        </div>

        <p className="animate-fade-up mt-8 text-center text-xs text-dim/70" style={{ animationDelay: ".25s" }}>
          Want your own quiet place?{" "}
          <Link href="/#create" className="text-lavender hover:underline">Create your Whispr</Link>
          {" "}— no account needed.
        </p>
      </section>
    </main>
  );
}
