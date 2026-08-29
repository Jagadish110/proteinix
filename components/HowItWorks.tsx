"use client";

import { useEffect, useState } from "react";
import { motion, AnimatePresence } from "framer-motion";
import Reveal from "./Reveal";

/* ── Step 1: Scan — cycles between "photo scan" and "voice" ─────────── */

function ScanVisual() {
  const [mode, setMode] = useState<0 | 1>(0);

  useEffect(() => {
    const id = setInterval(() => setMode((m) => (m === 0 ? 1 : 0)), 3000);
    return () => clearInterval(id);
  }, []);

  return (
    <div className="relative flex h-[190px] items-center justify-center overflow-hidden rounded-2xl bg-white/[0.03]">
      <AnimatePresence mode="wait">
        {mode === 0 ? (
          <motion.div
            key="scan"
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={{ duration: 0.35 }}
            className="flex flex-col items-center gap-3.5"
          >
            <div className="relative h-24 w-24 rounded-2xl border-2 border-dashed border-primary-container/45">
              <span className="absolute -left-1 -top-1 h-5 w-5 rounded-tl-xl border-l-2 border-t-2 border-primary-container" />
              <span className="absolute -right-1 -top-1 h-5 w-5 rounded-tr-xl border-r-2 border-t-2 border-primary-container" />
              <span className="absolute -bottom-1 -left-1 h-5 w-5 rounded-bl-xl border-b-2 border-l-2 border-primary-container" />
              <span className="absolute -bottom-1 -right-1 h-5 w-5 rounded-br-xl border-b-2 border-r-2 border-primary-container" />
              <motion.div
                className="absolute inset-x-2 h-[2px] rounded bg-primary-container shadow-[0_0_10px_2px_rgba(255,95,31,0.55)]"
                animate={{ top: ["10%", "85%", "10%"] }}
                transition={{ duration: 1.7, repeat: Infinity, ease: "easeInOut" }}
              />
              <svg viewBox="0 0 24 24" className="absolute inset-0 m-auto h-9 w-9 text-primary/30" fill="none" stroke="currentColor" strokeWidth="1.6">
                <path d="M4 7V5a2 2 0 0 1 2-2h2M4 17v2a2 2 0 0 0 2 2h2M20 7V5a2 2 0 0 0-2-2h-2M20 17v2a2 2 0 0 1-2 2h-2" />
                <circle cx="12" cy="12" r="3" />
              </svg>
            </div>
            <span className="glass rounded-full px-3 py-1.5 text-[10.5px] font-bold text-secondary">
              ✓ Chicken rice bowl
            </span>
          </motion.div>
        ) : (
          <motion.div
            key="voice"
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={{ duration: 0.35 }}
            className="flex flex-col items-center gap-3.5"
          >
            <div className="relative grid h-20 w-20 place-items-center">
              {[0, 1, 2].map((r) => (
                <motion.span
                  key={r}
                  className="absolute rounded-full border border-primary-container/40"
                  initial={{ width: 40, height: 40, opacity: 0.6 }}
                  animate={{ width: 80, height: 80, opacity: 0 }}
                  transition={{ duration: 1.8, repeat: Infinity, ease: "easeOut", delay: r * 0.5 }}
                />
              ))}
              <div className="grid h-12 w-12 place-items-center rounded-full bg-primary-container text-white shadow-[0_0_18px_4px_rgba(255,95,31,0.4)]">
                <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" strokeWidth="2">
                  <path d="M12 1a3 3 0 0 0-3 3v8a3 3 0 0 0 6 0V4a3 3 0 0 0-3-3z" />
                  <path d="M19 10v2a7 7 0 0 1-14 0v-2" />
                </svg>
              </div>
            </div>
            <span className="glass rounded-full px-3 py-1.5 text-[10.5px] font-bold text-on-surface">
              “Grilled chicken, rice, veggies”
            </span>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}

/* ── Step 2: Track — a live-updating mini dashboard ──────────────────── */

const macroRings = [
  { color: "#c4f030", label: "P" },
  { color: "#ff5f1f", label: "C" },
  { color: "#ff596c", label: "F" },
];

function TrackVisual() {
  return (
    <div className="flex h-[190px] flex-col items-center justify-center gap-4 rounded-2xl bg-white/[0.03] px-5">
      <div className="flex items-center gap-4">
        {macroRings.map((r, i) => (
          <div key={r.label} className="relative h-12 w-12">
            <svg viewBox="0 0 44 44" className="h-12 w-12 -rotate-90">
              <circle cx="22" cy="22" r="18" fill="none" stroke="#353534" strokeWidth="4.5" />
              <motion.circle
                cx="22"
                cy="22"
                r="18"
                fill="none"
                stroke={r.color}
                strokeWidth="4.5"
                strokeLinecap="round"
                strokeDasharray={113}
                animate={{ strokeDashoffset: [113, 30, 113] }}
                transition={{ duration: 3.4, repeat: Infinity, ease: "easeInOut", delay: i * 0.3 }}
              />
            </svg>
            <span className="absolute inset-0 grid place-items-center text-[10px] font-extrabold text-on-surface-variant">
              {r.label}
            </span>
          </div>
        ))}
      </div>

      <div className="flex w-full max-w-[220px] items-center justify-between gap-3">
        <span className="flex items-center gap-1.5 text-[11px] font-bold text-secondary">
          <svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="currentColor" strokeWidth="2">
            <path d="M13 4a2 2 0 1 1-4 0 2 2 0 0 1 4 0zM7 21l2-6 3-2 1-4M17 21l-2-7-4-3" />
          </svg>
          2,090 steps
        </span>
        <div className="relative h-2 flex-1 overflow-hidden rounded-full bg-surface-highest">
          <motion.div
            className="h-full rounded-full bg-gradient-to-r from-[#00a2ff] to-[#00c2ff]"
            animate={{ width: ["20%", "70%", "20%"] }}
            transition={{ duration: 3.4, repeat: Infinity, ease: "easeInOut" }}
          />
        </div>
      </div>
    </div>
  );
}

/* ── Step 3: Improve — typing a question, AI answers ─────────────────── */

const question = "Can I hit my protein goal today?";

function ImproveVisual() {
  const [phase, setPhase] = useState<0 | 1 | 2>(0);

  useEffect(() => {
    let cancelled = false;
    const run = async () => {
      while (!cancelled) {
        setPhase(0);
        await new Promise((r) => setTimeout(r, 1500));
        if (cancelled) break;
        setPhase(1);
        await new Promise((r) => setTimeout(r, 900));
        if (cancelled) break;
        setPhase(2);
        await new Promise((r) => setTimeout(r, 2600));
      }
    };
    run();
    return () => {
      cancelled = true;
    };
  }, []);

  return (
    <div className="flex h-[190px] flex-col justify-center gap-3 rounded-2xl bg-white/[0.03] p-4">
      <div className="glass flex items-center rounded-full px-4 py-2.5">
        <div className="overflow-hidden whitespace-nowrap text-[11.5px] font-semibold text-on-surface">
          <motion.span
            animate={{ width: phase >= 1 ? `${question.length}ch` : "0ch" }}
            transition={{ duration: 1.1, ease: "linear" }}
            style={{ display: "inline-block", overflow: "hidden" }}
          >
            {question}
          </motion.span>
        </div>
        <motion.span
          className="ml-0.5 inline-block h-3.5 w-[1.5px] bg-on-surface"
          animate={{ opacity: [1, 0, 1] }}
          transition={{ duration: 0.8, repeat: Infinity }}
        />
      </div>

      <AnimatePresence>
        {phase === 2 && (
          <motion.div
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.35 }}
            className="glass rounded-2xl rounded-tl-sm px-4 py-2.5 text-[11.5px] leading-relaxed text-on-surface"
          >
            Try paneer or Greek yogurt — either closes the gap in one serving.
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}

const steps = [
  {
    n: "1",
    title: "Scan",
    body: "Snap a photo or just say it out loud — vision and language models identify the food and work out calories and macros for you.",
    Visual: ScanVisual,
  },
  {
    n: "2",
    title: "Track",
    body: "Food, water, steps and sleep, all live on one dashboard — colour-coded rings that turn a day's worth of numbers into a single glance.",
    Visual: TrackVisual,
  },
  {
    n: "3",
    title: "Improve",
    body: "Ask your AI coach anything — it turns the numbers into a next step — one honest nudge built from your actual data, not a generic lecture.",
    Visual: ImproveVisual,
  },
];

export default function HowItWorks() {
  return (
    <section id="how-it-works" className="relative py-24 md:py-32">
      <div className="mx-auto max-w-[1180px] px-6">
        <Reveal className="mx-auto mb-16 max-w-[560px] text-center">
          <span className="eyebrow justify-center">From plate to plan</span>
          <h2 className="mt-3.5 text-[28px] font-extrabold tracking-tight sm:text-[38px]">How Proteinix works</h2>
          <p className="mt-4 text-[17px] text-on-surface-variant">Watch each step play out — this is what actually happens.</p>
        </Reveal>

        <div className="grid grid-cols-1 gap-6 sm:grid-cols-3">
          {steps.map((s, i) => (
            <Reveal key={s.n} delay={i * 0.1}>
              <div className="glass h-full rounded-panel p-6">
                <div className="mb-5 flex items-center gap-2.5">
                  <span className="grid h-7 w-7 place-items-center rounded-full bg-primary-container text-xs font-extrabold text-white">
                    {s.n}
                  </span>
                  <h3 className="text-lg font-bold">{s.title}</h3>
                </div>

                <s.Visual />

                <p className="mt-5 text-[13.5px] leading-relaxed text-on-surface-variant">{s.body}</p>
              </div>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}
