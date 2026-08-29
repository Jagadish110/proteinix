"use client";

import { useState } from "react";
import { motion, AnimatePresence } from "framer-motion";
import Reveal from "./Reveal";
import Ring from "./Ring";

export default function Features() {
  const [activeScanItem, setActiveScanItem] = useState(0);
  const [waterAmount, setWaterAmount] = useState(2.2);

  const scanDemos = [
    {
      dish: "Seared Salmon Bowl",
      p: "36g Protein",
      c: "42g Carbs",
      f: "14g Fats",
      cal: "438 kcal",
      accuracy: "99.2%",
      tags: ["Atlantic Salmon", "Quinoa Base", "Avocado", "Sesame Dressing"],
    },
    {
      dish: "Grass-Fed Ribeye & Sweet Potato",
      p: "48g Protein",
      c: "35g Carbs",
      f: "18g Fats",
      cal: "495 kcal",
      accuracy: "98.7%",
      tags: ["220g Ribeye", "Baked Sweet Potato", "Steamed Broccoli"],
    },
    {
      dish: "Berry Protein Oatmeal",
      p: "28g Protein",
      c: "54g Carbs",
      f: "6g Fats",
      cal: "380 kcal",
      accuracy: "99.5%",
      tags: ["Rolled Oats", "Vanilla Isolate", "Blueberries", "Chia Seeds"],
    },
  ];

  return (
    <section id="features" className="relative overflow-hidden py-28 md:py-36">
      {/* Ambient background glow */}
      <div className="pointer-events-none absolute left-1/4 top-1/2 -translate-y-1/2 h-[600px] w-[600px] rounded-full bg-primary/8 blur-[180px]" />
      <div className="pointer-events-none absolute right-1/4 bottom-10 h-[500px] w-[500px] rounded-full bg-secondary/8 blur-[180px]" />

      <div className="mx-auto max-w-[1220px] px-6">
        {/* Section Header */}
        <Reveal className="mx-auto mb-16 max-w-[700px] text-center">
          <span className="eyebrow justify-center">Engineered For Consistency</span>
          <h2 className="mt-4 text-[32px] font-extrabold leading-[1.12] tracking-tight sm:text-[46px]">
            Every tool you need,{" "}
            <span className="gradient-text">read at a single glance</span>
          </h2>
          <p className="mt-4 text-base text-on-surface-variant sm:text-lg">
            Say goodbye to clunky database menus. Proteinix unifies computer vision, dynamic macro rings, passive sleep detection, and conversational AI into one seamless canvas.
          </p>
        </Reveal>

        {/* BENTO FEATURE MATRIX */}
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
          {/* 1. HERO BENTO: AI Multi-Modal Vision Scanner (Spans 8 cols) */}
          <Reveal className="lg:col-span-8">
            <div className="group relative flex h-full flex-col justify-between overflow-hidden rounded-[32px] border border-white/10 bg-gradient-to-b from-white/[0.05] to-white/[0.015] p-7 backdrop-blur-2xl transition-all duration-500 hover:border-primary/40 hover:shadow-[0_0_50px_rgba(255,95,31,0.15)] md:p-9">
              {/* Glow accent */}
              <div className="pointer-events-none absolute -right-20 -top-20 h-64 w-64 rounded-full bg-primary/15 blur-3xl" />

              <div>
                <div className="flex flex-wrap items-center justify-between gap-3">
                  <span className="inline-flex items-center gap-2 rounded-full border border-primary/30 bg-primary/10 px-3.5 py-1 text-xs font-bold text-primary">
                    <span className="h-1.5 w-1.5 rounded-full bg-primary animate-pulse" />
                    Computer Vision 2.0
                  </span>
                  <div className="flex items-center gap-1.5">
                    {scanDemos.map((_, idx) => (
                      <button
                        key={idx}
                        onClick={() => setActiveScanItem(idx)}
                        className={`h-2 rounded-full transition-all duration-300 ${
                          activeScanItem === idx ? "w-6 bg-primary" : "w-2 bg-white/20 hover:bg-white/40"
                        }`}
                        aria-label={`Demo dish ${idx + 1}`}
                      />
                    ))}
                  </div>
                </div>

                <h3 className="mt-6 text-2xl font-extrabold tracking-tight text-white sm:text-3xl">
                  Point, snap, and get exact macros in under a second
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-on-surface-variant max-w-xl">
                  Our custom multi-layer vision engine detects portion sizes, identifies individual ingredients on a mixed plate, and estimates macros with sub-gram accuracy.
                </p>

                {/* Interactive Scanner Viewfinder Simulation */}
                <div className="mt-7 relative overflow-hidden rounded-2xl border border-primary/20 bg-black/60 p-5 shadow-2xl backdrop-blur-xl">
                  {/* Scanning HUD Header */}
                  <div className="flex items-center justify-between border-b border-white/8 pb-3 text-xs">
                    <div className="flex items-center gap-2">
                      <span className="h-2 w-2 rounded-full bg-red-500 animate-ping" />
                      <span className="font-mono text-white/90 uppercase tracking-wider font-semibold">
                        REC • Live Neural Scan
                      </span>
                    </div>
                    <span className="rounded-full bg-secondary/15 px-2.5 py-0.5 font-mono text-[11px] font-extrabold text-secondary">
                      {scanDemos[activeScanItem].accuracy} Confidence
                    </span>
                  </div>

                  {/* Scanned Dish Result */}
                  <div className="mt-4 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                    <div>
                      <span className="text-[11px] font-semibold text-primary uppercase tracking-wider">
                        Detected Meal
                      </span>
                      <h4 className="text-lg font-bold text-white">
                        {scanDemos[activeScanItem].dish}
                      </h4>
                      <div className="mt-2 flex flex-wrap gap-1.5">
                        {scanDemos[activeScanItem].tags.map((tag) => (
                          <span
                            key={tag}
                            className="rounded-lg border border-white/8 bg-white/5 px-2.5 py-1 text-[11px] font-medium text-on-surface"
                          >
                            ✓ {tag}
                          </span>
                        ))}
                      </div>
                    </div>

                    {/* Macro Tally Pills */}
                    <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 shrink-0">
                      <div className="rounded-xl border border-secondary/20 bg-secondary/10 p-2.5 text-center">
                        <span className="block text-[10px] font-bold text-secondary">Protein</span>
                        <span className="font-mono text-xs font-bold text-white">{scanDemos[activeScanItem].p}</span>
                      </div>
                      <div className="rounded-xl border border-primary/20 bg-primary/10 p-2.5 text-center">
                        <span className="block text-[10px] font-bold text-primary">Carbs</span>
                        <span className="font-mono text-xs font-bold text-white">{scanDemos[activeScanItem].c}</span>
                      </div>
                      <div className="rounded-xl border border-amber-500/20 bg-amber-500/10 p-2.5 text-center">
                        <span className="block text-[10px] font-bold text-amber-300">Fats</span>
                        <span className="font-mono text-xs font-bold text-white">{scanDemos[activeScanItem].f}</span>
                      </div>
                      <div className="rounded-xl border border-white/10 bg-white/5 p-2.5 text-center">
                        <span className="block text-[10px] font-bold text-white/70">Calories</span>
                        <span className="font-mono text-xs font-bold text-white">{scanDemos[activeScanItem].cal}</span>
                      </div>
                    </div>
                  </div>
                </div>
              </div>

              <div className="mt-6 flex items-center justify-between text-xs text-on-surface-variant pt-2 border-t border-white/6">
                <span>Click dots to preview different meals</span>
                <span className="text-secondary font-semibold">⚡ Auto-categorizes in 0.8s</span>
              </div>
            </div>
          </Reveal>

          {/* 2. DYNAMIC MACRO RINGS (Spans 4 cols) */}
          <Reveal className="lg:col-span-4" delay={0.1}>
            <div className="group relative flex h-full flex-col justify-between overflow-hidden rounded-[32px] border border-white/10 bg-gradient-to-b from-white/[0.05] to-white/[0.015] p-7 backdrop-blur-2xl transition-all duration-500 hover:border-secondary/40 hover:shadow-[0_0_50px_rgba(196,240,48,0.15)] md:p-8">
              <div className="pointer-events-none absolute -left-20 -bottom-20 h-56 w-56 rounded-full bg-secondary/15 blur-3xl" />

              <div>
                <span className="inline-flex items-center gap-2 rounded-full border border-secondary/30 bg-secondary/10 px-3.5 py-1 text-xs font-bold text-secondary">
                  Live Dashboard
                </span>

                <h3 className="mt-5 text-2xl font-extrabold tracking-tight text-white">
                  Colour-coded macro rings
                </h3>
                <p className="mt-2 text-xs leading-relaxed text-on-surface-variant">
                  One glance tells you your exact balance of Protein, Carbs, Fats, and Fiber throughout the day.
                </p>

                {/* Macro Rings Visualizer */}
                <div className="mt-6 grid grid-cols-2 gap-3.5 rounded-2xl border border-white/8 bg-black/40 p-4">
                  {[
                    { label: "Protein", val: "148 / 160g", pct: 92, color: "#c4f030" },
                    { label: "Carbs", val: "165 / 220g", pct: 75, color: "#ff5f1f" },
                    { label: "Fats", val: "48 / 65g", pct: 74, color: "#ff596c" },
                    { label: "Fiber", val: "28 / 30g", pct: 93, color: "#00d1b2" },
                  ].map((r) => (
                    <div key={r.label} className="flex items-center gap-2.5 rounded-xl bg-white/[0.02] p-2">
                      <div className="relative h-10 w-10 shrink-0">
                        <Ring size={40} stroke={4} pct={r.pct} color={r.color} />
                        <span className="absolute inset-0 grid place-items-center font-mono text-[9px] font-black text-white">
                          {r.pct}%
                        </span>
                      </div>
                      <div className="overflow-hidden">
                        <span className="block text-[10px] font-bold uppercase text-on-surface-variant truncate">{r.label}</span>
                        <span className="font-mono text-[11px] font-bold text-white truncate">{r.val}</span>
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              <div className="mt-6 flex items-center justify-between text-xs text-secondary font-semibold">
                <span>🔥 14-day macro target streak</span>
                <span>✓ Active</span>
              </div>
            </div>
          </Reveal>

          {/* 3. PROACTIVE AI COACH (Spans 4 cols) */}
          <Reveal className="lg:col-span-4" delay={0.2}>
            <div className="group relative flex h-full flex-col justify-between overflow-hidden rounded-[32px] border border-white/10 bg-gradient-to-b from-white/[0.05] to-white/[0.015] p-7 backdrop-blur-2xl transition-all duration-500 hover:border-tertiary/40 hover:shadow-[0_0_50px_rgba(255,179,181,0.15)] md:p-8">
              <div className="pointer-events-none absolute -right-20 -bottom-20 h-56 w-56 rounded-full bg-tertiary/15 blur-3xl" />

              <div>
                <span className="inline-flex items-center gap-2 rounded-full border border-tertiary-container/30 bg-tertiary-container/10 px-3.5 py-1 text-xs font-bold text-tertiary">
                  Conversational AI
                </span>

                <h3 className="mt-5 text-2xl font-extrabold tracking-tight text-white">
                  An AI coach with full context
                </h3>
                <p className="mt-2 text-xs leading-relaxed text-on-surface-variant">
                  Ask in plain English, Hindi, or any language. It knows your real workouts, logs, and targets.
                </p>

                {/* AI Chat Bubble Mockup */}
                <div className="mt-6 space-y-2.5 rounded-2xl border border-white/8 bg-black/40 p-4">
                  <div className="rounded-2xl rounded-tr-sm bg-white/10 p-3 text-xs text-white">
                    &ldquo;What should I eat before my 6 PM leg workout?&rdquo;
                  </div>
                  <div className="rounded-2xl rounded-tl-sm border border-tertiary/30 bg-tertiary-container/20 p-3 text-xs leading-relaxed text-white">
                    <span className="font-bold text-tertiary">Coach:</span> Have 1 banana + 25g whey 45 mins before. You have 42g carbs left in today&apos;s budget.
                  </div>
                </div>
              </div>

              <div className="mt-6 flex items-center justify-between text-xs text-tertiary font-semibold">
                <span>Personalized to your metabolism</span>
                <span>→</span>
              </div>
            </div>
          </Reveal>

          {/* 4. PASSIVE SLEEP CYCLE TRACKING (Spans 4 cols) */}
          <Reveal className="lg:col-span-4" delay={0.25}>
            <div className="group relative flex h-full flex-col justify-between overflow-hidden rounded-[32px] border border-white/10 bg-gradient-to-b from-white/[0.05] to-white/[0.015] p-7 backdrop-blur-2xl transition-all duration-500 hover:border-sleep/40 hover:shadow-[0_0_50px_rgba(179,136,255,0.15)] md:p-8">
              <div className="pointer-events-none absolute -left-20 -top-20 h-56 w-56 rounded-full bg-sleep/15 blur-3xl" />

              <div>
                <span className="inline-flex items-center gap-2 rounded-full border border-sleep/30 bg-sleep/10 px-3.5 py-1 text-xs font-bold text-sleep">
                  Passive Sleep
                </span>

                <h3 className="mt-5 text-2xl font-extrabold tracking-tight text-white">
                  Zero-effort sleep tracking
                </h3>
                <p className="mt-2 text-xs leading-relaxed text-on-surface-variant">
                  Set your schedule once. Proteinix automatically tracks sleep efficiency in the background with zero battery drain.
                </p>

                {/* Sleep Arc Display */}
                <div className="mt-6 flex flex-col items-center justify-center rounded-2xl border border-white/8 bg-black/40 p-5 text-center">
                  <div className="relative h-24 w-24">
                    <Ring size={96} stroke={8} pct={88} color="#b388ff" />
                    <div className="absolute inset-0 grid place-items-center">
                      <div>
                        <span className="font-mono text-base font-extrabold text-white">7h 48m</span>
                        <span className="block text-[8px] font-bold uppercase text-sleep">88% Quality</span>
                      </div>
                    </div>
                  </div>
                  <div className="mt-3 flex items-center gap-3 text-[11px] font-semibold text-on-surface-variant">
                    <span>🌙 In bed: 11:00 PM</span>
                    <span>•</span>
                    <span>☀️ Up: 6:48 AM</span>
                  </div>
                </div>
              </div>

              <div className="mt-6 flex items-center justify-between text-xs text-sleep font-semibold">
                <span>Auto-syncs recovery score</span>
                <span>✓ Verified</span>
              </div>
            </div>
          </Reveal>

          {/* 5. HYDRATION & STEPS (Spans 4 cols) */}
          <Reveal className="lg:col-span-4" delay={0.3}>
            <div className="group relative flex h-full flex-col justify-between overflow-hidden rounded-[32px] border border-white/10 bg-gradient-to-b from-white/[0.05] to-white/[0.015] p-7 backdrop-blur-2xl transition-all duration-500 hover:border-hydration/40 hover:shadow-[0_0_50px_rgba(0,162,255,0.15)] md:p-8">
              <div className="pointer-events-none absolute -right-20 -top-20 h-56 w-56 rounded-full bg-hydration/15 blur-3xl" />

              <div>
                <span className="inline-flex items-center gap-2 rounded-full border border-hydration/30 bg-hydration/10 px-3.5 py-1 text-xs font-bold text-hydration">
                  Health Connect
                </span>

                <h3 className="mt-5 text-2xl font-extrabold tracking-tight text-white">
                  Hydration &amp; Step Sync
                </h3>
                <p className="mt-2 text-xs leading-relaxed text-on-surface-variant">
                  One-tap water logging and background pedometer syncing directly alongside your calorie burn.
                </p>

                {/* Water + Step Widget */}
                <div className="mt-6 space-y-3 rounded-2xl border border-white/8 bg-black/40 p-4">
                  {/* Water Bar */}
                  <div>
                    <div className="flex items-center justify-between text-xs font-semibold text-hydration mb-1.5">
                      <span>💧 Water Goal</span>
                      <span className="font-mono">{waterAmount.toFixed(1)} / 3.0 L</span>
                    </div>
                    <div className="h-2.5 overflow-hidden rounded-full bg-white/10">
                      <div
                        className="h-full rounded-full bg-gradient-to-r from-hydration to-[#00e5ff] transition-all duration-500"
                        style={{ width: `${(waterAmount / 3.0) * 100}%` }}
                      />
                    </div>
                  </div>

                  {/* Step Row */}
                  <div className="flex items-center justify-between rounded-xl bg-white/[0.03] px-3.5 py-2.5">
                    <div className="flex items-center gap-2 text-xs font-bold text-white">
                      <span className="text-primary">👟</span>
                      <span>8,420 Steps</span>
                    </div>
                    <span className="font-mono text-[11px] font-bold text-secondary">
                      +420 kcal burned
                    </span>
                  </div>
                </div>
              </div>

              <div className="mt-6 flex items-center justify-between text-xs text-hydration font-semibold">
                <button
                  onClick={() => setWaterAmount((w) => (w >= 3.0 ? 0.5 : +(w + 0.25).toFixed(2)))}
                  className="rounded-full border border-hydration/40 bg-hydration/10 px-3 py-1 text-[11px] font-bold text-hydration hover:bg-hydration/20 transition-colors"
                >
                  + Log 250ml
                </button>
                <span>Synced via Android</span>
              </div>
            </div>
          </Reveal>
        </div>
      </div>
    </section>
  );
}
