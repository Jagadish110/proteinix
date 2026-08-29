import type { Config } from "tailwindcss";

const config: Config = {
  content: ["./app/**/*.{ts,tsx}", "./components/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        // Matches the app's real "Vigor Obsidian" theme exactly
        // (nutiai_flutter/lib/core/theme/app_colors.dart) — dark-only by design.
        bg: "#000000",
        surface: "#131313",
        "surface-low": "#1c1b1b",
        "surface-container": "#201f1f",
        "surface-high": "#2a2a2a",
        "surface-highest": "#353534",
        "on-surface": "#e5e2e1",
        "on-surface-variant": "#a1a1a1",
        outline: "#393939",
        "outline-variant": "#5b4138",

        primary: "#ffb59c",
        "primary-container": "#ff5f1f",
        secondary: "#c4f030",
        "secondary-container": "#a9d300",
        tertiary: "#ffb3b5",
        "tertiary-container": "#ff596c",
        hydration: "#00a2ff",
        fiber: "#00d1b2",
        sleep: "#b388ff",
      },
      fontFamily: {
        sans: ["var(--font-hanken)", "sans-serif"],
      },
      borderRadius: {
        card: "20px",
        panel: "28px",
      },
    },
  },
  plugins: [],
};

export default config;
