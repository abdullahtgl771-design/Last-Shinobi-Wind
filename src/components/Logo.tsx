export function MoonMark({ size = 34 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 48 48" fill="none" aria-hidden>
      <path d="M32.5 6.5a19 19 0 1 0 9 26.2A15.5 15.5 0 0 1 32.5 6.5Z"
        stroke="#C4B5E8" strokeWidth="2.2" strokeLinejoin="round" />
      <path d="M36 8l.9 2.6L39.5 11.5l-2.6.9L36 15l-.9-2.6-2.6-.9 2.6-.9L36 8Z" fill="#C9C9D1" />
      <circle cx="41.5" cy="20" r="1.3" fill="#C4B5E8" />
    </svg>
  );
}

export default function Logo({ size = 30 }: { size?: number }) {
  return (
    <span className="inline-flex items-center gap-2.5">
      <MoonMark size={size} />
      <span className="font-serif text-[22px] font-medium tracking-tight text-mist">Whispr</span>
    </span>
  );
}
