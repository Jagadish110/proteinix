"use client";

import { motion } from "framer-motion";
import Reveal from "./Reveal";

export default function Problem() {
  return (
    <section className="relative overflow-hidden py-28 md:py-36">
      {/* Background glowing gradients */}
      <div className="pointer-events-none absolute left-1/2 top-10 h-[500px] w-[700px] -translate-x-1/2 rounded-full bg-primary/8 blur-[160px]" />

      <div className="mx-auto max-w-[1220px] px-6">
        {/* Section Header */}
        <Reveal className="mx-auto mb-16 max-w-[720px] text-center">
          <span className="eyebrow justify-center">The Fundamental Flaw</span>
          <h2 className="mt-4 text-[32px] font-extrabold leading-[1.12] tracking-tight sm:text-[46px]">
            Nutrition tracking wasn&apos;t built for{" "}
            <span className="gradient-text">how people actually eat</span>
          </h2>
          <p className="mt-4 text-base text-on-surface-variant sm:text-lg">
            Most fitness apps were designed in 2012 around packaged barcode scanning and static databases. Here&apos;s why 73% of people quit logging within two weeks.
          </p>
        </Reveal>

        {/* Bento Grid layout */}
        <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
          {/* CARD 1: The Regional & Home-Cooked Food Wall (Col span 7) */}
          <Reveal className="lg:col-span-7">
            <div className="group relative flex h-full flex-col justify-between overflow-hidden rounded-[28px] border border-white/10 bg-gradient-to-b from-white/[0.06] to-white/[0.015] p-7 backdrop-blur-2xl transition-all duration-500 hover:border-primary/40 hover:shadow-[0_0_40px_rgba(255,95,31,0.15)] md:p-8">
              {/* Subtle hover gradient glow */}
              <div className="pointer-events-none absolute -right-20 -top-20 h-60 w-60 rounded-full bg-primary/15 blur-3xl transition-opacity duration-500 group-hover:opacity-100 opacity-60" />

              <div>
                <div className="flex items-center justify-between">
                  <span className="rounded-full border border-primary/30 bg-primary/10 px-3.5 py-1 text-xs font-bold text-primary">
                    01 • Database Blindspot
                  </span>
                  <span className="text-xs font-semibold text-on-surface-variant/60">
                    One-Size-Fits-None
                  </span>
                </div>

                <h3 className="mt-5 text-2xl font-extrabold tracking-tight text-white">
                  Built for pre-packaged meals, not real life
                </h3>
                <p className="mt-2.5 text-sm leading-relaxed text-on-surface-variant">
                  Eat a home-cooked curry, street taco, or regional family recipe, and legacy apps force you to pick a random &quot;mixed dish&quot; entry with fabricated numbers.
                </p>

                {/* Visual Demonstration Widget */}
                <div className="mt-6 space-y-3 rounded-2xl border border-white/8 bg-black/40 p-4">
                  {/* Traditional App Failure */}
                  <div className="flex items-center justify-between rounded-xl border border-red-500/20 bg-red-500/5 px-3.5 py-2.5 text-xs text-on-surface-variant">
                    <div className="flex items-center gap-2.5">
                      <span className="grid h-5 w-5 place-items-center rounded-full bg-red-500/20 text-red-400 font-bold">✕</span>
                      <span className="text-white/80 font-medium">Other Apps: &quot;Homemade Chicken Curry&quot;</span>
                    </div>
                    <span className="rounded-md bg-red-500/20 px-2 py-0.5 text-[10.5px] font-bold text-red-400">
                      Guesswork (~650 kcal?)
                    </span>
                  </div>

                  {/* Proteinix Intelligent Solution */}
                  <div className="flex items-center justify-between rounded-xl border border-secondary/30 bg-secondary/10 px-3.5 py-2.5 text-xs text-white">
                    <div className="flex items-center gap-2.5">
                      <span className="grid h-5 w-5 place-items-center rounded-full bg-secondary text-black font-extrabold">✓</span>
                      <span className="font-semibold text-white">Proteinix Vision &amp; Voice Decomposition</span>
                    </div>
                    <span className="rounded-md bg-secondary px-2 py-0.5 text-[10.5px] font-extrabold text-black shadow-[0_0_10px_rgba(196,240,48,0.4)]">
                      Exact 42g P • 380 kcal
                    </span>
                  </div>
                </div>
              </div>

              <div className="mt-6 flex items-center gap-2 text-xs font-semibold text-primary">
                <span>Recognizes spices, cuts of meat &amp; cooking oils with vision AI</span>
                <span>→</span>
              </div>
            </div>
          </Reveal>

          {/* CARD 2: Typing vs Talking (Col span 5) */}
          <Reveal className="lg:col-span-5" delay={0.1}>
            <div className="group relative flex h-full flex-col justify-between overflow-hidden rounded-[28px] border border-white/10 bg-gradient-to-b from-white/[0.06] to-white/[0.015] p-7 backdrop-blur-2xl transition-all duration-500 hover:border-tertiary-container/40 hover:shadow-[0_0_40px_rgba(255,89,108,0.15)] md:p-8">
              {/* Subtle hover gradient glow */}
              <div className="pointer-events-none absolute -right-20 -top-20 h-60 w-60 rounded-full bg-tertiary-container/15 blur-3xl transition-opacity duration-500 group-hover:opacity-100 opacity-60" />

              <div>
                <div className="flex items-center justify-between">
                  <span className="rounded-full border border-tertiary-container/30 bg-tertiary-container/10 px-3.5 py-1 text-xs font-bold text-tertiary">
                    02 • Input Friction
                  </span>
                  <span className="text-xs font-semibold text-on-surface-variant/60">
                    High Dropout
                  </span>
                </div>

                <h3 className="mt-5 text-2xl font-extrabold tracking-tight text-white">
                  Typing beats talking? We disagree.
                </h3>
                <p className="mt-2.5 text-sm leading-relaxed text-on-surface-variant">
                  Weighing ingredients on a scale and tapping through 5 nested dropdown screens per meal creates mental fatigue that kills consistency.
                </p>

                {/* Visual Metric Widget */}
                <div className="mt-6 grid grid-cols-2 gap-3 rounded-2xl border border-white/8 bg-black/40 p-4 text-center">
                  <div className="rounded-xl border border-white/6 bg-white/[0.02] p-3">
                    <span className="text-[11px] font-semibold text-on-surface-variant">Traditional Logging</span>
                    <p className="mt-1 font-mono text-xl font-bold text-red-400">14+ Taps</p>
                    <span className="text-[10px] text-on-surface-variant/60">3-4 screens per item</span>
                  </div>
                  <div className="rounded-xl border border-tertiary-container/30 bg-tertiary-container/10 p-3">
                    <span className="text-[11px] font-semibold text-tertiary">Proteinix Flow</span>
                    <p className="mt-1 font-mono text-xl font-extrabold text-white">1 Voice Note</p>
                    <span className="text-[10px] text-tertiary">0 typing required</span>
                  </div>
                </div>
              </div>

              <div className="mt-6 flex items-center gap-2 text-xs font-semibold text-tertiary">
                <span>Natural conversational logging in your native phrasing</span>
                <span>→</span>
              </div>
            </div>
          </Reveal>

          {/* CARD 3: Numbers with no next step (Col span 12 / Full Width Spotlight) */}
          <Reveal className="lg:col-span-12" delay={0.2}>
            <div className="group relative flex flex-col justify-between overflow-hidden rounded-[28px] border border-white/10 bg-gradient-to-b from-white/[0.06] to-white/[0.015] p-7 backdrop-blur-2xl transition-all duration-500 hover:border-secondary/40 hover:shadow-[0_0_50px_rgba(196,240,48,0.12)] md:p-8">
              {/* Subtle hover gradient glow */}
              <div className="pointer-events-none absolute -left-20 -bottom-20 h-64 w-64 rounded-full bg-secondary/15 blur-3xl transition-opacity duration-500 group-hover:opacity-100 opacity-60" />

              <div className="grid grid-cols-1 items-center gap-8 lg:grid-cols-[1.1fr_0.9fr]">
                <div>
                  <div className="flex items-center gap-3">
                    <span className="rounded-full border border-secondary/30 bg-secondary/10 px-3.5 py-1 text-xs font-bold text-secondary">
                      03 • The Action Void
                    </span>
                    <span className="text-xs font-semibold text-on-surface-variant/60">
                      Passive vs Active AI
                    </span>
                  </div>

                  <h3 className="mt-5 text-2xl font-extrabold tracking-tight text-white sm:text-3xl">
                    A calorie tally tells you where you ended up, not what to do next
                  </h3>
                  <p className="mt-3 text-sm leading-relaxed text-on-surface-variant sm:text-base">
                    Most trackers are just passive spreadsheets. When you&apos;re 30g short of protein at 8:00 PM, they don&apos;t give you answers. Proteinix pairs your logs with a proactive AI coach that tells you exactly how to close the gap.
                  </p>
                </div>

                {/* Interactive Action Recommendation Mockup */}
                <div className="relative rounded-2xl border border-secondary/25 bg-black/60 p-5 shadow-2xl backdrop-blur-xl">
                  <div className="flex items-center justify-between border-b border-white/8 pb-3">
                    <div className="flex items-center gap-2">
                      <span className="grid h-6 w-6 place-items-center rounded-full bg-secondary text-[11px] font-black text-black">
                        ⚡
                      </span>
                      <span className="text-xs font-bold uppercase tracking-wider text-white">
                        Proteinix Daily Nudge
                      </span>
                    </div>
                    <span className="rounded-full bg-white/10 px-2 py-0.5 text-[10px] font-semibold text-white/70">
                      8:15 PM
                    </span>
                  </div>

                  <p className="mt-3 text-xs leading-relaxed text-on-surface">
                    &ldquo;You&apos;re at <span className="font-bold text-white">1,620 kcal</span> and need <span className="font-bold text-secondary">26g more protein</span> to hit today&apos;s target. Have 200g Greek yogurt or a scoop of isolate with water before bed to hit 100%.&rdquo;
                  </p>

                  <div className="mt-4 flex items-center justify-between rounded-xl border border-white/8 bg-white/[0.03] px-3 py-2 text-[11px]">
                    <span className="text-on-surface-variant">Daily Target: 160g Protein</span>
                    <span className="font-mono font-bold text-secondary">134g / 160g (84%)</span>
                  </div>
                </div>
              </div>
            </div>
          </Reveal>
        </div>
      </div>
    </section>
  );
}
