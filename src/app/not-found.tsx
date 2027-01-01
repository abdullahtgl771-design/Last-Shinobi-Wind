import Link from "next/link";
import Logo from "@/components/Logo";
export default function NotFound() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center px-5 text-center">
      <Logo size={40} />
      <h1 className="mt-8 font-serif text-3xl text-mist">This page is quiet.</h1>
      <p className="mt-3 max-w-sm text-dim">The link you opened does not exist, or it has been changed by its owner.</p>
      <Link href="/" className="btn-primary mt-8">Go to Whispr</Link>
    </main>
  );
}
