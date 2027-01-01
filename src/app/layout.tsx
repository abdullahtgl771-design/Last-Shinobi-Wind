import type { Metadata } from "next";
import { Fraunces, Inter } from "next/font/google";
import "./globals.css";

const fraunces = Fraunces({
  subsets: ["latin"], variable: "--font-fraunces",
  weight: ["300", "400", "500", "600"], style: ["normal", "italic"],
});
const inter = Inter({ subsets: ["latin"], variable: "--font-inter" });

export const metadata: Metadata = {
  metadataBase: new URL(process.env.NEXT_PUBLIC_SITE_URL || "https://whispr-note.vercel.app"),
  title: { default: "Whispr — Some words deserve a quiet place", template: "%s · Whispr" },
  description: "Create your own private note page in seconds — no account needed. Share one quiet link, receive anonymous or named notes, and read them in your private inbox.",
  openGraph: {
    title: "Whispr — Some words deserve a quiet place",
    description: "Your own private note page. One link, quiet words, a private inbox. No account needed.",
    type: "website",
  },
  robots: { index: true, follow: true },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${fraunces.variable} ${inter.variable}`}>
      <body className="grain min-h-screen bg-ink font-sans">{children}</body>
    </html>
  );
}
