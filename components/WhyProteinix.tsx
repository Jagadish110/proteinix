"use client";

import { useState, useEffect } from "react";
import { motion, AnimatePresence } from "framer-motion";
import Reveal from "./Reveal";

type Scenario = {
  id: string;
  tabLabel: string;
  icon: string;
  transcript: string;
  timeOld: string;
  timeNew: string;
  timeSaved: string;
  macros: { p: number; c: number; f: number; cal: number };
  items: { name: string; detail: string; p: string }[];
  oldSteps: { title: string; subtitle: string }[];
};

const scenarios: Scenario[] = [
  {
    id: "voice",
    tabLabel: "Voice Note",
    icon: "🎙️",
    transcript: "“Grilled chicken breast 180g with jasmine rice and olive oil”",
    timeOld: "2m 45s",
    timeNew: "1.8s",
    timeSaved: "93%",
    macros: { p: 44, c: 46, f: 9, cal: 445 },
    items: [
      { name: "Chicken Breast", detail: "180g grilled", p: "38g protein" },
      { name: "Jasmine Rice", detail: "1 cup cooked", p: "4g protein" },
      { name: "Olive Oil", detail: "1 tsp drizzle", p: "2g protein" },
    ],
    oldSteps: [
      { title: "Manual Search", subtitle: "Typed 'chicken breast' — scrolled past 40 generic entries" },
      { title: "Unit Conversion", subtitle: "Converted grams to oz on a separate calculator" },
      { title: "Multiple Entries", subtitle: "Re-searched 2 more times for rice & cooking oil" },
    ],
  },
  {
    id: "snap",
    tabLabel: "Photo Snap",
    icon: "📸",
    transcript: "📸 1 Photo: 2 Poached Eggs on Sourdough Avocado Toast & Yogurt",
    timeOld: "3m 10s",
    timeNew: "2.1s",
    timeSaved: "95%",
    macros: { p: 32, c: 38, f: 18, cal: 440 },
    items: [
      { name: "2 Poached Eggs", detail: "Large organic", p: "14g protein" },
      { name: "Sourdough & Avocado", detail: "1 thick slice + 1/2 avo", p: "6g protein" },
      { name: "Greek Yogurt", detail: "150g whole milk", p: "12g protein" },
    ],
    oldSteps: [
      { title: "Generic Guesswork", subtitle: "Selected 'Avocado toast cafe style' with inaccurate macros" },
      { title: "Recipe Breakdown", subtitle: "Had to manually log egg, toast, oil, and yogurt separately" },
      { title: "Frustration Drop-off", subtitle: "Gave up logging the yogurt portion out of fatigue" },
    ],
  },
  {
    id: "snack",
    tabLabel: "Quick Combo",
    icon: "⚡",
    transcript: "“Whey protein shake with oat milk and a banana”",
    timeOld: "2m 15s",
    timeNew: "1.4s",
    timeSaved: "94%",
    macros: { p: 28, c: 35, f: 4, cal: 290 },
    items: [
      { name: "Whey Isolate", detail: "1 scoop vanilla", p: "25g protein" },
      { name: "Oat Milk", detail: "250ml unsweetened", p: "2g protein" },
      { name: "Banana", detail: "1 medium ripe", p: "1g protein" },
    ],
    oldSteps: [
      { title: "Barcode Scanner Failed", subtitle: "Shaker bottle had no barcode to scan" },
      { title: "Slider Fiddling", subtitle: "Adjusted serving size slider 5 times to match scoops" },
      { title: "Multiple Screens", subtitle: "Tapped through 4 separate confirmation dialogs" },
    ],
  },
];

export default function WhyProteinix() {
  const [selected, setSelected] = useState<Scenario>(scenarios[0]);

  return (
    <section className="relative overflow-hidden py-28 md:py-36">
      {/* Background Glow */}
      <div className="pointer-events-none absolute left-1/2 top-1/3 -translate-x-1/2 -translate-y-1/2 h-[550px] w-[850px] rounded-full bg-primary/8 blur-[170px]" />

      <div className="mx-auto max-w-[1180px] px-6">
        {/* Header */}
        <Reveal className="mx-auto mb-12 max-w-[660px] text-center">
          <span className="eyebrow justify-center">Side-by-Side Comparison</span>
          <h2 className="mt-4 text-[32px] font-extrabold leading-[1.12] tracking-tight sm:text-[44px]">
            Same meal. <span className="gradient-text">Zero friction.</span>
          </h2>
          <p className="mt-4 text-base text-on-surface-variant sm:text-lg">
            See the exact difference between entering data manually and letting AI log for you in real-time.
          </p>
        </Reveal>

        {/* Interactive Scenario Selector */}
        <div className="mb-10 flex flex-wrap items-center justify-center gap-2.5">
          {scenarios.map((sc) => {
            const isSelected = selected.id === sc.id;
            return (
              <button
                key={sc.id}
                onClick={() => setSelected(sc)}
                className={`
                  relative flex items-center gap-2 rounded-full px-5 py-2.5 text-sm font-semibold transition-all duration-300
                  ${
                    isSelected
                      ? "bg-gradient-to-r from-primary-container to-[#ff8a3d] text-[#1a0900] shadow-[0_0_30px_rgba(255,95,31,0.35)] font-bold scale-[1.02]"
                      : "border border-white/10 bg-white/5 text-on-surface-variant hover:border-white/25 hover:bg-white/10 hover:text-white"
                  }
                `}
              >
                <span>{sc.icon}</span>
                <span>{sc.tabLabel}</span>
              </button>
            );
          })}
        </div>

        {/* UNIFIED COMPARISON ARENA */}
        <div className="relative overflow-hidden rounded-[32px] border border-white/10 bg-[#12100e]/80 shadow-[0_20px_70px_rgba(0,0,0,0.6)] backdrop-blur-2xl">
          {/* Header Bar */}
          <div className="grid grid-cols-1 border-b border-white/10 md:grid-cols-2">
            {/* Left Header */}
            <div className="flex items-center justify-between px-7 py-5 bg-white/[0.01]">
              <div className="flex items-center gap-3">
                <span className="grid h-7 w-7 place-items-center rounded-full bg-red-500/15 text-xs text-red-400 font-bold">
                  ✕
                </span>
                <span className="text-sm font-bold tracking-wide uppercase text-on-surface-variant">
                  Traditional Apps
                </span>
              </div>
              <span className="rounded-full border border-red-500/30 bg-red-500/10 px-3 py-1 font-mono text-xs font-bold text-red-400">
                ⏱️ {selected.timeOld}
              </span>
            </div>

            {/* Right Header */}
            <div className="flex items-center justify-between border-t border-white/10 px-7 py-5 bg-primary/5 md:border-l md:border-t-0">
              <div className="flex items-center gap-3">
                <span className="grid h-7 w-7 place-items-center rounded-full bg-secondary text-xs text-black font-extrabold shadow-[0_0_12px_#c4f030]">
                  ⚡
                </span>
                <span className="text-sm font-bold tracking-wide uppercase text-white">
                  Proteinix AI Flow
                </span>
              </div>
              <span className="rounded-full bg-secondary px-3.5 py-1 font-mono text-xs font-extrabold text-black shadow-[0_0_15px_rgba(196,240,48,0.4)]">
                ⚡ {selected.timeNew} ({selected.timeSaved} faster)
              </span>
            </div>
          </div>

          {/* Main Body Grid */}
          <div className="grid grid-cols-1 md:grid-cols-2">
            {/* LEFT COLUMN: The Clunky Process */}
            <div className="flex flex-col justify-between p-5 sm:p-7 md:p-9 border-b border-white/10 md:border-b-0">
              <div>
                <span className="text-xs font-bold uppercase tracking-wider text-red-400/80">
                  Step-by-step frustration
                </span>

                <div className="mt-6 space-y-6">
                  {selected.oldSteps.map((step, idx) => (
                    <div key={idx} className="flex items-start gap-4">
                      <span className="mt-0.5 grid h-6 w-6 shrink-0 place-items-center rounded-full border border-red-500/30 bg-red-500/10 text-xs font-mono font-bold text-red-400">
                        {idx + 1}
                      </span>
                      <div>
                        <h4 className="text-sm font-bold text-white/90">{step.title}</h4>
                        <p className="mt-1 text-xs leading-relaxed text-on-surface-variant">
                          {step.subtitle}
                        </p>
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              {/* Left Result Bar */}
              <div className="mt-8 flex items-center justify-between rounded-2xl border border-white/8 bg-black/40 p-4">
                <span className="text-xs font-semibold text-on-surface-variant">
                  Logging Effort
                </span>
                <span className="rounded-full bg-red-500/10 px-3 py-1 text-xs font-bold text-red-400">
                  😫 14+ taps • High drop-off
                </span>
              </div>
            </div>

            {/* RIGHT COLUMN: The Seamless Proteinix Flow */}
            <div className="flex flex-col justify-between p-5 sm:p-7 md:p-9 bg-gradient-to-b from-primary/[0.04] to-transparent md:border-l border-white/10">
              <div>
                {/* Voice / Photo Input Bubble */}
                <div className="rounded-2xl border border-primary/30 bg-black/60 p-4 shadow-lg backdrop-blur-md">
                  <div className="flex items-center justify-between gap-3">
                    <div className="flex items-center gap-3">
                      <div className="grid h-9 w-9 shrink-0 place-items-center rounded-xl bg-gradient-to-br from-primary-container to-secondary text-black font-bold shadow-[0_0_15px_rgba(255,95,31,0.3)]">
                        {selected.icon}
                      </div>
                      <div>
                        <span className="text-[10px] font-bold uppercase tracking-wider text-secondary">
                          Natural Input Captured
                        </span>
                        <p className="text-xs font-semibold text-white">
                          {selected.transcript}
                        </p>
                      </div>
                    </div>

                    {/* Audio Waveform Graphic */}
                    <div className="hidden sm:flex items-center gap-1">
                      {[14, 26, 18, 32, 20, 28, 12].map((h, i) => (
                        <motion.span
                          key={i}
                          animate={{ height: [8, h, 10, h + 4, 8] }}
                          transition={{
                            repeat: Infinity,
                            duration: 1.2,
                            delay: i * 0.12,
                            ease: "easeInOut",
                          }}
                          className="w-1 rounded-full bg-gradient-to-t from-primary-container to-secondary"
                          style={{ height: `${h}px` }}
                        />
                      ))}
                    </div>
                  </div>
                </div>

                {/* Instant Macro Extraction Pills */}
                <div className="mt-5 grid grid-cols-2 sm:grid-cols-4 gap-2">
                  <div className="rounded-xl border border-secondary/20 bg-secondary/10 p-3 text-center">
                    <span className="block text-[10px] font-bold uppercase text-secondary">Protein</span>
                    <span className="font-mono text-base font-extrabold text-white">{selected.macros.p}g</span>
                  </div>
                  <div className="rounded-xl border border-primary/20 bg-primary/10 p-3 text-center">
                    <span className="block text-[10px] font-bold uppercase text-primary">Carbs</span>
                    <span className="font-mono text-base font-extrabold text-white">{selected.macros.c}g</span>
                  </div>
                  <div className="rounded-xl border border-amber-500/20 bg-amber-500/10 p-3 text-center">
                    <span className="block text-[10px] font-bold uppercase text-amber-300">Fats</span>
                    <span className="font-mono text-base font-extrabold text-white">{selected.macros.f}g</span>
                  </div>
                  <div className="rounded-xl border border-white/10 bg-white/5 p-3 text-center">
                    <span className="block text-[10px] font-bold uppercase text-on-surface-variant">Calories</span>
                    <span className="font-mono text-base font-extrabold text-white">{selected.macros.cal}</span>
                  </div>
                </div>

                {/* Detected Food Items Breakdown */}
                <div className="mt-4 space-y-2">
                  {selected.items.map((item, i) => (
                    <div
                      key={i}
                      className="flex items-center justify-between rounded-xl border border-white/6 bg-white/[0.02] px-4 py-2.5 text-xs"
                    >
                      <div className="flex items-center gap-2.5">
                        <span className="text-secondary font-bold">✓</span>
                        <span className="font-semibold text-white">{item.name}</span>
                        <span className="text-on-surface-variant/70 text-[11px]">({item.detail})</span>
                      </div>
                      <span className="font-mono font-bold text-secondary text-[11px]">
                        {item.p}
                      </span>
                    </div>
                  ))}
                </div>
              </div>

              {/* Right Result Bar */}
              <div className="mt-8 flex items-center justify-between rounded-2xl border border-secondary/30 bg-gradient-to-r from-secondary/15 to-transparent p-4">
                <span className="text-xs font-semibold text-white">
                  Instant Output
                </span>
                <span className="flex items-center gap-1.5 font-bold text-xs text-secondary">
                  <span className="h-2 w-2 rounded-full bg-secondary animate-ping" />
                  Logged in {selected.timeNew} • Zero typing
                </span>
              </div>
            </div>
          </div>
        </div>

        {/* Bottom Callout */}
        <Reveal className="mt-12 text-center">
          <div className="glass-strong inline-flex flex-wrap items-center justify-center gap-6 rounded-full px-8 py-4">
            <span className="text-sm font-semibold text-white">
              🔥 Ready to stop manual food typing forever?
            </span>
            <a
              href="#waitlist"
              className="inline-flex items-center gap-2 rounded-full bg-gradient-to-br from-[#ff5f1f] to-[#ff8a3d] px-6 py-2.5 text-xs font-bold text-[#1a0900] shadow-[0_0_20px_rgba(255,95,31,0.35)] transition-transform hover:-translate-y-0.5"
            >
              Join the Waitlist
              <svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" strokeWidth="2.5">
                <path d="M5 12h14M12 5l7 7-7 7" />
              </svg>
            </a>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
