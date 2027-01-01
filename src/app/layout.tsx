import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  metadataBase: new URL(process.env.NEXT_PUBLIC_SITE_URL || "https://whispr-note.vercel.app"),
  title: { default: "Whispr — Some words deserve a quiet place", template: "%s · Whispr" },
  description: "Create your own private note page. Share one quiet link, receive anonymous or named notes, and read them in your private inbox.",
  openGraph: {
    title: "Whispr — Some words deserve a quiet place",
    description: "Your own private note page. One link, quiet words, a private inbox.",
    type: "website",
  },
  robots: { index: true, follow: true },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="min-h-screen bg-ink font-sans">{children}</body>
    </html>
  );
}
