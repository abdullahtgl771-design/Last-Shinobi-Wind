import type { Config } from "tailwindcss";
const config: Config = {
  content: ["./src/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        ink: "#000000", card: "#111111", panel: "#181818",
        mist: "#F5F5F5", dim: "#929292",
        lavender: "#B8A9D9", silver: "#C9C9D1",
      },
      fontFamily: {
        sans: ["ui-sans-system", "system-ui", "-apple-system", "Segoe UI", "Roboto", "sans-serif"],
        serif: ["Georgia", "Times New Roman", "serif"],
      },
      animation: { "fade-up": "fadeUp .6s ease both", pulse2: "pulse2 2.4s ease-in-out infinite" },
      keyframes: {
        fadeUp: { from: { opacity: "0", transform: "translateY(14px)" }, to: { opacity: "1", transform: "none" } },
        pulse2: { "0%,100%": { opacity: ".45" }, "50%": { opacity: "1" } },
      },
    },
  },
  plugins: [],
};
export default config;
