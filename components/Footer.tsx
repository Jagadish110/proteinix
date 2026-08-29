import Image from "next/image";

export default function Footer() {
  return (
    <footer className="border-t border-outline pb-8 pt-14">
      <div className="mx-auto max-w-[1180px] px-6">
        <div className="flex flex-wrap items-start justify-between gap-10 border-b border-outline pb-10">
          <div className="max-w-[320px]">
            <a href="/#top" className="mb-2.5 flex items-center gap-2.5 text-[19px] font-extrabold text-white">
              <Image src="/logo.png" alt="Proteinix logo" width={34} height={34} className="rounded-[9px]" />
              Proteinix
            </a>
            <p className="text-[13.5px] leading-relaxed text-on-surface-variant">
              AI-powered fitness and nutrition tracking, built for how people actually eat and log. Rooted
              wellness, read at a glance.
            </p>
          </div>

          <div className="flex flex-wrap gap-16">
            <div>
              <h5 className="mb-4 text-xs font-bold uppercase tracking-wider text-on-surface-variant">Product</h5>
              <a href="/#features" className="mb-3 block text-sm text-on-surface-variant transition-colors hover:text-white">Features</a>
              <a href="/#how-it-works" className="mb-3 block text-sm text-on-surface-variant transition-colors hover:text-white">How it works</a>
              <a href="/#screens" className="mb-3 block text-sm text-on-surface-variant transition-colors hover:text-white">Screens</a>
              <a href="/#waitlist" className="mb-3 block text-sm text-on-surface-variant transition-colors hover:text-white">Waitlist</a>
            </div>
            <div>
              <h5 className="mb-4 text-xs font-bold uppercase tracking-wider text-on-surface-variant">Company</h5>
              <a href="/privacy" className="mb-3 block text-sm text-on-surface-variant transition-colors hover:text-white">Privacy Policy</a>
              <a href="/terms" className="mb-3 block text-sm text-on-surface-variant transition-colors hover:text-white">Terms of Service</a>
            </div>
          </div>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-3 pt-6 text-[12.5px] text-on-surface-variant">
          <span>© 2026 Proteinix. All rights reserved.</span>
          <span>Made for people who&apos;d rather glance than scroll.</span>
        </div>
      </div>
    </footer>
  );
}
