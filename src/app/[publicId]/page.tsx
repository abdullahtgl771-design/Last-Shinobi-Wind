import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { sql, ensureSchema, hasDb, RESERVED } from "@/lib/db";
import Logo from "@/components/Logo";
import NoteForm from "@/components/NoteForm";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

async function getPage(publicId: string) {
  if (RESERVED.has(publicId.toLowerCase()) || !/^[A-Za-z0-9]{8,24}$/.test(publicId)) return null;
  if (!hasDb()) return "no-db" as const;
  await ensureSchema();
  const rows = await sql()`
    SELECT u.display_name, p.welcome_message, p.is_enabled, p.incoming_enabled
    FROM personal_pages p JOIN users u ON u.id = p.user_id
    WHERE p.public_id = ${publicId}`;
  return rows[0] || null;
}

export async function generateMetadata({ params }: { params: { publicId: string } }): Promise<Metadata> {
  const page = await getPage(params.publicId).catch(() => null);
  if (!page || page === "no-db") return { title: "Whispr", robots: { index: false } };
  return {
    title: `Leave a note for ${page.display_name}`,
    description: page.welcome_message || "Some words deserve a quiet place.",
    robots: { index: false, follow: false },
  };
}

export default async function PublicPage({ params }: { params: { publicId: string } }) {
  const page = await getPage(params.publicId).catch(() => null);
  if (page === "no-db") {
    return (
      <Shell>
        <div className="card p-8 text-center">
          <h1 className="font-serif text-2xl text-mist">Almost ready</h1>
          <p className="mt-3 text-sm leading-relaxed text-dim">
            Whispr is still being set up. The database connection
            (<code className="text-lavender">DATABASE_URL</code>) has not been configured yet.
          </p>
        </div>
      </Shell>
    );
  }
  if (!page) notFound();

  const accepting = page.is_enabled && page.incoming_enabled;
  return (
    <Shell>
      <div className="mb-7 text-center">
        <p className="text-[12px] uppercase tracking-[0.3em] text-lavender">A quiet note for</p>
        <h1 className="mt-3 font-serif text-4xl text-mist">{page.display_name}</h1>
        {page.welcome_message && (
          <p className="mx-auto mt-3 max-w-md leading-relaxed text-dim">{page.welcome_message}</p>
        )}
      </div>
      {accepting ? (
        <NoteForm publicId={params.publicId} displayName={page.display_name} />
      ) : (
        <div className="card p-8 text-center">
          <p className="font-serif text-xl text-mist">This page is resting.</p>
          <p className="mt-2 text-sm text-dim">{page.display_name} is not accepting notes right now.</p>
        </div>
      )}
      <p className="mt-8 text-center text-sm text-dim">
        Want your own quiet page?{" "}
        <Link href="/signup" className="text-lavender hover:underline">Create Your Whispr</Link>
      </p>
    </Shell>
  );
}

function Shell({ children }: { children: React.ReactNode }) {
  return (
    <main className="mx-auto flex min-h-screen w-full max-w-xl flex-col px-5 py-8">
      <div className="flex justify-center"><Link href="/"><Logo /></Link></div>
      <div className="flex flex-1 flex-col justify-center py-10">{children}</div>
      <p className="text-center text-[12px] text-dim/70">Some words deserve a quiet place.</p>
    </main>
  );
}
