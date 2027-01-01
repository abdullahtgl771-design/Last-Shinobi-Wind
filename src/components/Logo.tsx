export default function Logo({ size = 30 }: { size?: number }) {
  return (
    <span className="inline-flex items-center gap-2.5">
      <svg width={size} height={size} viewBox="0 0 48 48" fill="none" aria-hidden>
        <rect x="2" y="2" width="44" height="44" rx="13" fill="#181818" stroke="#2c2c34" />
        <path d="M14 15c3.5 2.2 6.8 3.2 10 3.2S30.5 17.2 34 15v18c-3.5 2.2-6.8 3.2-10 3.2S17.5 35.2 14 33V15Z"
          stroke="#B8A9D9" strokeWidth="2.4" strokeLinejoin="round" />
        <path d="M24 18.2v18" stroke="#C9C9D1" strokeWidth="2" strokeLinecap="round" />
        <circle cx="34.5" cy="12.5" r="2.4" fill="#B8A9D9" />
      </svg>
      <span className="text-lg font-semibold tracking-tight text-mist">Whispr</span>
    </span>
  );
}
