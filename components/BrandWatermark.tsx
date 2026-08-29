/** Giant brand wordmark fixed to the viewport, centered, sitting behind
 *  every section. Stays in the same spot on screen as the user scrolls,
 *  showing through wherever a section's background is transparent. */
export default function BrandWatermark() {
  return (
    <span
      aria-hidden="true"
      className="gradient-text pointer-events-none fixed inset-x-0 top-1/2 -z-10 -translate-y-1/2 select-none whitespace-nowrap text-center font-extrabold leading-none tracking-tight opacity-[0.16]"
      style={{ fontSize: "clamp(4rem, 15vw, 220px)" }}
    >
      PROTEINIX
    </span>
  );
}
