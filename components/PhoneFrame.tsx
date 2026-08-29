import type { ReactNode } from "react";

export default function PhoneFrame({
  children,
  className = "",
  width = 260,
  height = 540,
}: {
  children: ReactNode;
  className?: string;
  width?: number;
  height?: number;
}) {
  return (
    <div
      className={`relative shrink-0 rounded-[40px] border border-outline p-3 shadow-[0_20px_60px_rgba(0,0,0,0.6)] ${className}`}
      style={{ width, height, background: "linear-gradient(160deg, #161616, #050505)" }}
    >
      <div className="relative w-full h-full rounded-[30px] overflow-hidden border border-white/5 bg-black">
        <div className="absolute top-2 left-1/2 -translate-x-1/2 w-20 h-4 bg-[#050505] rounded-full z-10" />
        <div className="absolute inset-0 z-[1]">{children}</div>
      </div>
    </div>
  );
}
