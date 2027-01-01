import Link from "next/link";
import Stars from "@/components/Stars";
import { MoonMark } from "@/components/Logo";
export default function NotFound() {
  return (
    <main className="relative flex min-h-screen flex-col items-center justify-center overflow-hidden px-5 text-center">
      <Stars />
      <div className="relative z-10 animate-fade-up">
        <div className="flex justify-center"><MoonMark size={52} /></div>
        <h1 className="mt-7 font-serif text-4xl font-light text-mist">This page is <em className="text-lavender">quiet.</em></h1>
        <p className="mx-auto mt-3 max-w-sm text-sm leading-relaxed text-dim">
          The link you opened does not exist, or its owner has changed it.
        </p>
        <Link href="/" className="btn-primary mt-8">Go to Whispr</Link>
      </div>
    </main>
  );
}
