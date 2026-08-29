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
              className="z-[200] flex flex-col gap-[5px] p-2 md:hidden"
            >
              <span className={`h-[2px] w-[22px] rounded bg-white transition-transform ${open ? "translate-y-[7px] rotate-45" : ""}`} />
              <span className={`h-[2px] w-[22px] rounded bg-white transition-opacity ${open ? "opacity-0" : ""}`} />
              <span className={`h-[2px] w-[22px] rounded bg-white transition-transform ${open ? "-translate-y-[7px] -rotate-45" : ""}`} />
            </button>
          </div>
        </div>
      </nav>

      {open && (
        <div className="fixed inset-0 z-[150] flex flex-col items-center justify-center gap-8 bg-black/97 backdrop-blur-2xl md:hidden">
          {links.map((l) => (
            <a key={l.href} href={l.href} onClick={() => setOpen(false)} className="text-2xl font-bold">
              {l.label}
            </a>
          ))}
          <a href="/#waitlist" onClick={() => setOpen(false)} className="rounded-full bg-gradient-to-br from-[#ff5f1f] to-[#ff8a3d] px-8 py-3 text-base font-bold text-[#1a0900]">
            Join Waitlist
          </a>
        </div>
      )}
    </>
  );
}
