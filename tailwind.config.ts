import type { Config } from "tailwindcss";
const config: Config = {
  content: ["./src/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        ink: "#000000", card: "#0d0d10", panel: "#15151a",
        mist: "#F5F3FA", dim: "#9a97a8",
        lavender: "#C4B5E8", violet: "#8f7cc4", silver: "#C9C9D1",
      },
      fontFamily: {
        sans: ["var(--font-inter)", "ui-sans-system", "system-ui", "sans-serif"],
        serif: ["var(--font-fraunces)", "Georgia", "Times New Roman", "serif"],
      },
      animation: {
        "fade-up": "fadeUp .9s cubic-bezier(.22,1,.36,1) both",
        "fade-in": "fadeIn 1.2s ease both",
        twinkle: "twinkle 3.6s ease-in-out infinite",
        drift: "drift 14s ease-in-out infinite alternate",
      },
      keyframes: {
        fadeUp: { from: { opacity: "0", transform: "translateY(22px)" }, to: { opacity: "1", transform: "none" } },
        fadeIn: { from: { opacity: "0" }, to: { opacity: "1" } },
        twinkle: { "0%,100%": { opacity: ".25" }, "50%": { opacity: ".9" } },
        drift: { from: { transform: "translateY(0)" }, to: { transform: "translateY(-14px)" } },
      },
    },
  },
  plugins: [],
};
export default config;
