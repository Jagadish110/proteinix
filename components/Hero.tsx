"use client";

import Image from "next/image";
import { motion } from "framer-motion";
import PhoneFrame from "./PhoneFrame";

const rise = {
  hidden: { opacity: 0, y: 22 },
  show: (delay: number) => ({
    opacity: 1,
    y: 0,
    transition: { duration: 0.8, delay, ease: [0.16, 1, 0.3, 1] },
  }),
};

export default function Hero() {
  return (
    <header id="top" className="relative overflow-hidden pb-24 pt-40 md:pb-28 md:pt-44">
      <div className="relative z-10 mx-auto grid max-w-[1180px] grid-cols-1 items-center gap-10 px-6 lg:grid-cols-[1.05fr_0.95fr]">
        <div className="text-center lg:text-left">
          <motion.span variants={rise} initial="hidden" animate="show" custom={0} className="eyebrow justify-center lg:justify-start">
            <span className="relative flex h-2 w-2">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-primary opacity-75" />
              <span className="relative inline-flex h-2 w-2 rounded-full bg-primary" />
            </span>
            Coming Soon · Join the Waitlist
          </motion.span>

          <motion.h1
            variants={rise}
            initial="hidden"
            animate="show"
            custom={0.1}
            className="mt-4 text-[38px] font-extrabold leading-[1.08] tracking-tight sm:text-[50px] lg:text-[60px]"
          >
            Proteinix
            <br />
            <span className="gradient-text">rooted wellness, read at a glance.</span>
          </motion.h1>

          <motion.p
            variants={rise}
            initial="hidden"
            animate="show"
            custom={0.22}
            className="mx-auto mt-5 max-w-[520px] text-lg text-on-surface-variant lg:mx-0"
          >
            Proteinix turns a photo, a voice note, or a single tap into a full nutrition log — then an AI coach that
            actually knows your day tells you what to do next.
          </motion.p>

          <motion.div
            variants={rise}
            initial="hidden"
            animate="show"
            custom={0.34}
            className="mt-9 flex flex-wrap justify-center gap-4 lg:justify-start"
          >
            <a
              href="#waitlist"
              className="inline-flex items-center gap-2.5 rounded-full bg-gradient-to-br from-[#ff5f1f] to-[#ff8a3d] px-8 py-4 text-[15px] font-bold text-[#1a0900] shadow-[0_0_40px_rgba(255,95,31,0.35)] transition-transform hover:-translate-y-0.5"
            >
              <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2.5">
                <path d="M5 12h14M12 5l7 7-7 7" />
              </svg>
              Join the Waitlist
            </a>
            <a
              href="#how-it-works"
              className="glass inline-flex items-center rounded-full px-8 py-4 text-[15px] font-bold transition-transform hover:-translate-y-0.5"
            >
              See how it works
            </a>
          </motion.div>

          <motion.ul
            variants={rise}
            initial="hidden"
            animate="show"
            custom={0.46}
            className="mt-10 flex flex-wrap justify-center gap-6 lg:justify-start"
          >
            {["Free when we launch", "Early access perks", "Private by design"].map((t) => (
              <li key={t} className="flex items-center gap-2 text-[13px] font-semibold text-on-surface-variant">
                <span className="grid h-[18px] w-[18px] place-items-center rounded-full bg-secondary-container">
                  <svg viewBox="0 0 24 24" width="11" height="11" fill="none" stroke="#1a1f00" strokeWidth="3.2">
                    <path d="M20 6 9 17l-5-5" />
                  </svg>
                </span>
                {t}
              </li>
            ))}
          </motion.ul>
        </div>

        <div className="relative mx-auto flex justify-center [perspective:1400px]">
          <motion.div
            initial={{ opacity: 0, y: 30 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.9, delay: 0.3, ease: [0.16, 1, 0.3, 1] }}
            className="floaty [transform:rotateY(-10deg)_rotateX(4deg)]"
          >
            <PhoneFrame>
              <Image
                src="/screens/home.png"
                alt="Proteinix home dashboard"
                fill
                priority
                className="object-cover"
                sizes="260px"
              />
            </PhoneFrame>
          </motion.div>

          <motion.div
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.8, delay: 0.9, ease: [0.16, 1, 0.3, 1] }}
            className="glass absolute left-[-6%] top-[10%] hidden items-center gap-2 rounded-full px-3.5 py-2.5 text-xs font-bold text-secondary sm:flex"
          >
            <svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" strokeWidth="2">
              <path d="M4 7V5a2 2 0 0 1 2-2h2M4 17v2a2 2 0 0 0 2 2h2M20 7V5a2 2 0 0 0-2-2h-2M20 17v2a2 2 0 0 1-2 2h-2" />
              <circle cx="12" cy="12" r="3" />
            </svg>
            Scanned in 2s
          </motion.div>

          <motion.div
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.8, delay: 1.05, ease: [0.16, 1, 0.3, 1] }}
            className="glass absolute bottom-[14%] right-[-8%] hidden items-center gap-2 rounded-full px-3.5 py-2.5 text-xs font-bold text-tertiary sm:flex"
          >
            <svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" strokeWidth="2">
              <path d="M21 11.5a8.38 8.38 0 0 1-.9 3.8 8.5 8.5 0 0 1-7.6 4.7 8.38 8.38 0 0 1-3.8-.9L3 21l1.9-5.7a8.38 8.38 0 0 1-.9-3.8 8.5 8.5 0 0 1 4.7-7.6 8.38 8.38 0 0 1 3.8-.9h.5a8.48 8.48 0 0 1 8 8v.5z" />
            </svg>
            +32g protein today
          </motion.div>
        </div>
      </div>
    </header>
  );
}
