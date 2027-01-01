"use client";
import Link from "next/link";
import { useEffect, useState } from "react";
import Logo from "./Logo";

export default function Nav() {
  const [user, setUser] = useState<any>(undefined);
  useEffect(() => {
    fetch("/api/me").then((r) => r.json()).then((d) => setUser(d.user)).catch(() => setUser(null));
  }, []);
  async function logout() {
    await fetch("/api/auth/logout", { method: "POST" });
    location.href = "/";
  }
  return (
    <header className="mx-auto flex w-full max-w-5xl items-center justify-between px-5 py-5">
      <Link href="/"><Logo /></Link>
      <nav className="flex items-center gap-2 text-sm">
        {user ? (
          <>
            <Link href="/dashboard" className="rounded-full px-4 py-2 text-dim transition hover:text-mist">Inbox</Link>
            <Link href="/settings" className="rounded-full px-4 py-2 text-dim transition hover:text-mist">Settings</Link>
            <button onClick={logout} className="rounded-full border border-white/15 px-4 py-2 text-mist transition hover:border-lavender/60">Log out</button>
          </>
        ) : user === null ? (
          <>
            <Link href="/login" className="rounded-full px-4 py-2 text-dim transition hover:text-mist">Log in</Link>
            <Link href="/signup" className="rounded-full bg-mist px-4 py-2 font-medium text-black transition hover:bg-lavender">Create Your Whispr</Link>
          </>
        ) : <span className="h-9 w-32 animate-pulse2 rounded-full bg-panel" />}
      </nav>
    </header>
  );
}
