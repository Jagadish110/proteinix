import Reveal from "./Reveal";

const trustChips = [
  {
    label: "Works offline",
    icon: (
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
        <path d="M1 9l2 2c4-4 10-4 14 0l2-2C12.5 2.5 7.5 2.5 1 9z" />
        <path d="M5 13l2 2c2.5-2.5 5.5-2.5 8 0l2-2c-3.5-3.5-8.5-3.5-12 0z" />
        <circle cx="12" cy="18" r="1.5" fill="currentColor" stroke="none" />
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
  {
    label: "Free to start",
    icon: (
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
        <circle cx="12" cy="12" r="9" />
        <path d="M8 12h8M12 8v8" />
      </svg>
    ),
  },
];

export default function DownloadCta() {
  return (
    <section id="download" className="relative py-24 md:py-32">
      <div
        className="pointer-events-none absolute inset-0 -z-10"
        style={{
          background:
            "radial-gradient(ellipse 60% 50% at 50% 40%, rgba(255,95,31,0.1), transparent 70%)",
        }}
      />

      <div className="mx-auto max-w-[640px] px-6 text-center">
        <Reveal>
          <span className="eyebrow justify-center">Rooted Wellness</span>
          <h2 className="mx-auto mt-4 text-[32px] font-extrabold leading-[1.1] tracking-tight sm:text-[44px]">
            Reconnect with your <span className="gradient-text">natural rhythm</span>
          </h2>
          <p className="mx-auto mt-4 max-w-md text-base text-on-surface-variant">
            Earthy nutrition, mindful progress, and organic AI coaching — tailored for you. Proteinix is built
            for Android, free to start.
          </p>

          <div className="mt-9 flex flex-col items-center gap-3.5">
            <a
              href="#"
              className="inline-flex items-center gap-2.5 rounded-full bg-gradient-to-br from-[#ff5f1f] to-[#ff8a3d] px-8 py-4 text-[15px] font-bold text-[#1a0900] shadow-[0_0_40px_rgba(255,95,31,0.35)] transition-transform hover:-translate-y-0.5"
            >
              <svg viewBox="0 0 24 24" width="18" height="18" fill="currentColor">
                <path d="M3 20.5V3.5C3 2.91 3.34 2.39 3.84 2.15L13.69 12L3.84 21.85C3.34 21.6 3 21.09 3 20.5M16.81 15.12L6.05 21.34L14.54 12.85L16.81 15.12M20.16 10.81C20.5 11.08 20.75 11.5 20.75 12C20.75 12.5 20.53 12.9 20.18 13.18L17.89 14.5L15.39 12L17.89 9.5L20.16 10.81M6.05 2.66L16.81 8.88L14.54 11.15L6.05 2.66Z" />
              </svg>
              Get it on Google Play
            </a>
            <span className="text-[13px] font-semibold text-on-surface-variant">
              Free to download · No credit card
            </span>
          </div>

          <div className="mt-8 flex flex-wrap justify-center gap-2.5">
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
