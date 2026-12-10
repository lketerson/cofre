export interface CardProps extends Omit<React.HTMLAttributes<HTMLElement>, "title"> {
  title?: React.ReactNode;
  subtitle?: React.ReactNode;
  actions?: React.ReactNode;
  flush?: boolean;
}

export function Card({ title, subtitle, actions, flush, className, children, ...rest }: CardProps) {
  return (
    <section
      {...rest}
      className={[
        "min-w-0 rounded-[var(--radius-lg)] border border-border bg-surface",
        flush ? "p-0" : "p-[var(--card-pad)]",
        className,
      ]
        .filter(Boolean)
        .join(" ")}
    >
      {(title || actions) && (
        <header className="mb-4 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-2">
          <div>
            {title && <h3 className="m-0 text-[15px] leading-5 font-medium tracking-[-0.01em]">{title}</h3>}
            {subtitle && <div className="text-xs leading-4 text-text-3">{subtitle}</div>}
          </div>
          {actions}
        </header>
      )}
      {children}
    </section>
  );
}
