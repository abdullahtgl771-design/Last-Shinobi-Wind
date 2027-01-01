"use client";
import { useEffect, useState } from "react";
import Link from "next/link";
import Logo from "./Logo";

export const MANAGE_KEY = "whispr_manage_token";
export const PUBLIC_KEY = "whispr_public_id";

export default function Nav() {
  const [token, setToken] = useState<string | null>(null);
  useEffect(() => { setToken(localStorage.getItem(MANAGE_KEY)); }, []);
  return (
    <header className="relative z-10 mx-auto flex w-full max-w-6xl items-center justify-between px-5 py-6 sm:px-8">
      <Link href="/" aria-label="Whispr home"><Logo /></Link>
      <nav className="flex items-center gap-2 sm:gap-3">
        {token ? (
          <Link href={`/manage/${token}`} className="btn-primary !px-5 !py-2.5 text-sm">Open my inbox</Link>
        ) : (
          <a href="#create" className="btn-ghost !px-5 !py-2.5">Create yours</a>
        )}
      </nav>
    </header>
  );
}
