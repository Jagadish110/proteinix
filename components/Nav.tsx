"use client";

import Image from "next/image";
import { useEffect, useState } from "react";

const links = [
  { href: "/#features", label: "Features" },
  { href: "/#how-it-works", label: "How it works" },
  { href: "/#screens", label: "Screens" },
  { href: "/#waitlist", label: "Waitlist" },
  { href: "/privacy", label: "Privacy" },
];

export default function Nav() {
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 12);
    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => window.removeEventListener("scroll", onScroll);
  }, []);

  useEffect(() => {
    document.body.style.overflow = open ? "hidden" : "";
  }, [open]);

  return (
    <>
      <nav
        className={`fixed inset-x-0 top-0 z-[100] border-b border-white/10 bg-[#141210]/90 backdrop-blur-xl transition-all duration-300 ${
          scrolled ? "py-3 shadow-[0_8px_30px_rgba(0,0,0,0.15)]" : "py-5"
        }`}
      >
        <div className="mx-auto flex max-w-[1180px] items-center justify-between px-6">
          <a href="/#top" aria-label="Proteinix home" className="flex items-center">
            <Image src="/logo.png" alt="Proteinix logo" width={42} height={42} className="rounded-[11px]" />
          </a>
          <ul className="hidden items-center gap-9 md:flex">
            {links.map((l) => (
              <li key={l.href}>
                <a href={l.href} className="text-sm font-semibold text-white/65 transition-colors hover:text-white">
                  {l.label}
                </a>
              </li>
            ))}
          </ul>
          <div className="flex items-center gap-4">
            <a
              href="/#waitlist"
              className="hidden rounded-full bg-gradient-to-br from-[#ff5f1f] to-[#ff8a3d] px-6 py-3 text-sm font-bold text-[#1a0900] shadow-[0_0_24px_rgba(255,95,31,0.35)] transition-transform hover:-translate-y-0.5 md:inline-block"
            >
              Join Waitlist
            </a>
            <button
              aria-label="Toggle menu"
              onClick={() => setOpen((v) => !v)}
              className="flex flex-col gap-[5px] p-2 md:hidden"
            >
              <span className={`h-[2px] w-[22px] rounded bg-white transition-transform ${open ? "translate-y-[7px] rotate-45" : ""}`} />
              <span className={`h-[2px] w-[22px] rounded bg-white transition-opacity ${open ? "opacity-0" : ""}`} />
              <span className={`h-[2px] w-[22px] rounded bg-white transition-transform ${open ? "-translate-y-[7px] -rotate-45" : ""}`} />
            </button>
          </div>
        </div>
      </nav>

      {/* FULLSCREEN MOBILE OVERLAY */}
      {open && (
        <div className="fixed inset-0 z-[200] flex flex-col items-center justify-center gap-8 bg-[#0c0a09]/98 backdrop-blur-3xl md:hidden px-6">
          {/* Dedicated Close Button */}
          <button
            aria-label="Close menu"
            onClick={() => setOpen(false)}
            className="absolute right-6 top-6 grid h-11 w-11 place-items-center rounded-full border border-white/15 bg-white/10 text-white backdrop-blur-md transition-all active:scale-95"
          >
            <svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" strokeWidth="2.5">
              <path d="M18 6L6 18M6 6l12 12" />
            </svg>
          </button>

          {/* Navigation Links */}
          {links.map((l) => (
            <a
              key={l.href}
              href={l.href}
              onClick={() => setOpen(false)}
              className="text-2xl font-extrabold text-white transition-colors hover:text-primary"
            >
              {l.label}
            </a>
          ))}

          {/* CTA Button */}
          <a
            href="/#waitlist"
            onClick={() => setOpen(false)}
            className="mt-4 rounded-full bg-gradient-to-br from-[#ff5f1f] to-[#ff8a3d] px-8 py-3.5 text-base font-bold text-[#1a0900] shadow-[0_0_30px_rgba(255,95,31,0.4)]"
          >
            Join Waitlist
          </a>
        </div>
      )}
    </>
  );
}
