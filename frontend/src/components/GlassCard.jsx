export default function GlassCard({
  className = "",
  children,
  padding = "p-6 sm:p-8",
}) {
  return (
    <section
      className={`lg-card-clean overflow-hidden rounded-[28px] text-[var(--text-primary)] ${padding} ${className}`}
    >
      {children}
    </section>
  );
}
