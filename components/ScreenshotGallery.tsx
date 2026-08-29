"use client";

import Image from "next/image";
import Reveal from "./Reveal";

const screens = [
  { label: "Home", desc: "Every ring that matters, one glance", src: "/screens/home.png" },
  { label: "Nutrition", desc: "Macros, goals and logged meals", src: "/screens/nutrition.png" },
  { label: "AI Food Scan", desc: "Snap a plate, add detail, done", src: "/screens/foodscan.png" },
  { label: "Progress", desc: "Weekly consistency, not just totals", src: "/screens/progress.png" },
  { label: "AI Coach", desc: "A coach that knows your numbers", src: "/screens/aicoach.png" },
];

export default function ScreenshotGallery() {
  return (
    <section id="screens" className="relative overflow-hidden py-24 md:py-32">
      <div className="mx-auto max-w-[1180px] px-6">
        <Reveal className="mx-auto mb-14 max-w-[560px] text-center">
          <span className="eyebrow justify-center">Inside the app</span>
          <h2 className="mt-3.5 text-[28px] font-extrabold tracking-tight sm:text-[38px]">See it before you download it</h2>
          <p className="mt-4 text-[17px] text-on-surface-variant">Real screens, real layout — not a stock mockup.</p>
        </Reveal>
      </div>

      <div className="scrollbar-thin flex snap-x snap-mandatory gap-8 overflow-x-auto px-[max(24px,calc((100vw-1180px)/2))] pb-6">
        {screens.map((s, i) => (
          <Reveal key={s.label} delay={i * 0.08} className="shrink-0 snap-center">
            <div className="flex flex-col items-center gap-5">
              <div className="w-[240px] overflow-hidden rounded-[28px] border border-outline shadow-[0_20px_60px_rgba(0,0,0,0.5)]">
                <Image
                  src={s.src}
                  alt={`${s.label} screen`}
                  width={472}
                  height={1024}
                  className="h-auto w-full"
                />
              </div>
              <div className="text-center">
                <p className="text-base font-extrabold">{s.label}</p>
                <p className="text-[13px] text-on-surface-variant">{s.desc}</p>
              </div>
            </div>
          </Reveal>
        ))}
      </div>
    </section>
  );
}
