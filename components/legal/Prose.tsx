import type { ReactNode } from "react";

/** Wraps every [BRACKETED] placeholder in a highlighted badge so unfinished
 *  fields are impossible to miss before a legal page goes live for real. */
export function T({ children }: { children: string }) {
  const parts = children.split(/(\[[^\]]+\])/g);
  return (
    <>
      {parts.map((part, i) =>
        part.startsWith("[") && part.endsWith("]") ? (
          <mark
            key={i}
            className="rounded-md bg-tertiary-container/15 px-1.5 py-0.5 font-semibold text-tertiary"
          >
            {part}
          </mark>
        ) : (
          <span key={i}>{part}</span>
        )
      )}
    </>
  );
}

export function H2({ children }: { children: ReactNode }) {
  return <h2 className="mb-4 mt-14 text-[22px] font-extrabold tracking-tight first:mt-0">{children}</h2>;
}

export function H3({ children }: { children: ReactNode }) {
  return <h3 className="mb-2 mt-6 text-[15px] font-extrabold">{children}</h3>;
}

export function P({ children }: { children: ReactNode }) {
  return <p className="mb-4 text-[15px] leading-relaxed text-on-surface-variant">{children}</p>;
}

export function UL({ children }: { children: ReactNode }) {
  return <ul className="mb-4 list-disc space-y-1.5 pl-5 text-[15px] leading-relaxed text-on-surface-variant">{children}</ul>;
}

export function Note({ children }: { children: ReactNode }) {
  return <div className="glass mt-6 rounded-panel p-5 text-[13.5px] leading-relaxed text-on-surface-variant">{children}</div>;
}
