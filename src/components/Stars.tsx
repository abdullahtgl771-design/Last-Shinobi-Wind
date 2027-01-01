/* Deterministic star specks + soft lavender glow, pure decoration. */
const STARS = [
  [6, 12, 2, 0], [14, 38, 1.5, 1.2], [22, 8, 1.5, .6], [31, 26, 2, 2.1],
  [42, 14, 1.5, .3], [55, 6, 2, 1.7], [64, 22, 1.5, .9], [73, 10, 2, 2.6],
  [82, 30, 1.5, .4], [90, 16, 2, 1.4], [95, 44, 1.5, 2.9], [10, 62, 1.5, 1.9],
  [88, 66, 1.5, .7], [48, 40, 1.5, 3.1], [68, 52, 1.5, 1.1], [28, 70, 1.5, 2.4],
] as const;

export default function Stars() {
  return (
    <div aria-hidden className="pointer-events-none absolute inset-0 overflow-hidden">
      <div className="absolute left-1/2 top-[-320px] h-[560px] w-[860px] -translate-x-1/2 rounded-full bg-lavender/[0.09] blur-[130px]" />
      <div className="absolute bottom-[-260px] right-[-160px] h-[420px] w-[520px] rounded-full bg-violet/[0.07] blur-[120px]" />
      {STARS.map(([x, y, s, d], i) => (
        <span key={i} className="absolute animate-twinkle rounded-full bg-silver"
          style={{ left: `${x}%`, top: `${y}%`, width: s, height: s, animationDelay: `${d}s` }} />
      ))}
    </div>
  );
}
