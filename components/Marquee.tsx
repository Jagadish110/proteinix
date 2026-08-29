const words = [
  "Scan any plate",
  "Log meals by voice",
  "Track real sleep",
  "Steps, automatically",
  "Hydration ring",
  "Personal AI coach",
  "Progress charts",
  "Offline-first",
];

export default function Marquee() {
  const loop = [...words, ...words];
  return (
    <div className="overflow-hidden border-y border-outline bg-surface py-5">
      <div className="marquee-track flex w-max gap-14">
        {loop.map((w, i) => (
          <span key={i} className="flex items-center gap-3 whitespace-nowrap text-sm font-bold text-on-surface-variant">
            {w}
            <span className="text-outline-variant">•</span>
          </span>
        ))}
      </div>
    </div>
  );
}
