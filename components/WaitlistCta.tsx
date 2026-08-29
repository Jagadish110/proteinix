"use client";

import { useEffect, useRef } from "react";
import { useFormState, useFormStatus } from "react-dom";
import { joinWaitlist } from "@/app/actions/waitlist";
import Reveal from "./Reveal";

const trustChips = [
  {
    label: "Free when we launch",
    icon: (
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
        <circle cx="12" cy="12" r="9" />
        <path d="M8 12h8M12 8v8" />
      </svg>
    ),
  },
  {
    label: "Early access perks",
    icon: (
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
        <path d="M12 2l3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01L12 2z" />
      </svg>
    ),
  },
  {
    label: "Private by design",
    icon: (
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
        <path d="M12 2l8 4v6c0 5-3.5 8-8 10-4.5-2-8-5-8-10V6l8-4z" />
      </svg>
    ),
  },
];

function SubmitButton() {
  const { pending } = useFormStatus();
  return (
    <button
      type="submit"
      disabled={pending}
      className="
        inline-flex items-center justify-center gap-2 rounded-full
        bg-gradient-to-br from-[#ff5f1f] to-[#ff8a3d]
        px-7 py-3.5 text-[15px] font-bold text-[#1a0900]
        shadow-[0_0_40px_rgba(255,95,31,0.35)]
        transition-all hover:-translate-y-0.5 hover:shadow-[0_0_50px_rgba(255,95,31,0.5)]
        disabled:cursor-not-allowed disabled:opacity-60 disabled:hover:translate-y-0
      "
    >
      {pending ? (
        <>
          <svg className="h-4 w-4 animate-spin" viewBox="0 0 24 24" fill="none">
            <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
            <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z" />
          </svg>
          Joining…
        </>
      ) : (
        <>
          Notify Me
          <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2.5">
            <path d="M5 12h14M12 5l7 7-7 7" />
          </svg>
        </>
      )}
    </button>
  );
}

export default function WaitlistCta() {
  const [state, formAction] = useFormState(joinWaitlist, null);
  const formRef = useRef<HTMLFormElement>(null);

  // Reset form on success
  useEffect(() => {
    if (state?.success) {
      formRef.current?.reset();
    }
  }, [state]);

  return (
    <section id="waitlist" className="relative py-24 md:py-32">
      {/* Ambient glow */}
      <div
        className="pointer-events-none absolute inset-0 -z-10"
        style={{
          background:
            "radial-gradient(ellipse 60% 50% at 50% 40%, rgba(255,95,31,0.12), transparent 70%)",
        }}
      />

      <div className="mx-auto max-w-[640px] px-6 text-center">
        <Reveal>
          {/* Badge */}
          <span className="eyebrow justify-center">
            <span className="relative flex h-2 w-2">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-primary opacity-75" />
              <span className="relative inline-flex h-2 w-2 rounded-full bg-primary" />
            </span>
            Launching Soon · Android
          </span>

          <h2 className="mx-auto mt-4 text-[32px] font-extrabold leading-[1.1] tracking-tight sm:text-[44px]">
            Be the first to{" "}
            <span className="gradient-text">track smarter</span>
          </h2>

          <p className="mx-auto mt-4 max-w-md text-base text-on-surface-variant">
            Proteinix is launching soon on Android. Drop your email and we&apos;ll
            notify you the moment it goes live — plus early-bird perks for
            everyone on the list.
          </p>

          {/* Email form */}
          <form
            ref={formRef}
            action={formAction}
            className="mt-9 flex flex-col items-center gap-3"
          >
            <div className="flex w-full max-w-md flex-col gap-2.5 sm:flex-row">
              <input
                type="email"
                name="email"
                required
                placeholder="your@email.com"
                className="
                  flex-1 rounded-full border border-white/10 bg-white/5
                  px-5 py-3.5 text-sm font-medium text-white placeholder-white/30
                  outline-none backdrop-blur-sm transition-all
                  focus:border-primary/60 focus:ring-2 focus:ring-primary/20
                  disabled:opacity-50
                "
              />
              <SubmitButton />
            </div>

            {/* Status message */}
            {state && (
              <p
                className={`text-[13px] font-semibold transition-all ${
                  state.success ? "text-secondary" : "text-red-400"
                }`}
              >
                {state.success ? "✓ " : "✕ "}
                {state.message}
              </p>
            )}

            {!state && (
              <span className="text-[12.5px] text-on-surface-variant">
                No spam, ever. Unsubscribe anytime.
              </span>
            )}
          </form>

          {/* Social proof counter */}
          <div className="mt-8 flex items-center justify-center gap-2">
            <div className="flex -space-x-2">
              {["🧑‍💻", "👩‍🍳", "🏋️"].map((e, i) => (
                <span
                  key={i}
                  className="flex h-7 w-7 items-center justify-center rounded-full border border-white/10 bg-white/10 text-sm backdrop-blur-sm"
                >
                  {e}
                </span>
              ))}
            </div>
            <span className="text-[13px] font-semibold text-on-surface-variant">
              <span className="text-white">500+</span> people already waiting
            </span>
          </div>

          {/* Trust chips */}
          <div className="mt-7 flex flex-wrap justify-center gap-2.5">
            {trustChips.map((c) => (
              <span
                key={c.label}
                className="glass flex items-center gap-1.5 rounded-full px-3.5 py-2 text-[12px] font-semibold text-on-surface-variant"
              >
                <span className="h-3.5 w-3.5 text-secondary">{c.icon}</span>
                {c.label}
              </span>
            ))}
          </div>
        </Reveal>
      </div>
    </section>
  );
}
