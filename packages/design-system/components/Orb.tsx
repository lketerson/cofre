"use client";
import { useEffect, useRef } from "react";

export type OrbVariant = "working" | "searching" | "lighthouse" | "reasoning" | "gyro" | "background";
export interface OrbProps {
  size?: "sm" | "md" | "lg";
  px?: number;
  dots?: number;
  /** Multiplica o raio dos pontos (1 = padrão). */
  dotScale?: number;
  /** Segundos para a rotação sair do repouso até a velocidade normal (curva suave). */
  rampUp?: number;
  variant?: OrbVariant;
  idle?: boolean;
  label?: string;
  className?: string;
  style?: React.CSSProperties;
}

const ORB_PX = { sm: 16, md: 40, lg: 112 };
const ORB_N = { sm: 46, md: 190, lg: 440 };
type V3 = [number, number, number];

function fibSphere(n: number): V3[] {
  const g = Math.PI * (3 - Math.sqrt(5));
  return Array.from({ length: n }, (_, i) => {
    const y = 1 - (i / (n - 1)) * 2,
      r = Math.sqrt(1 - y * y),
      t = g * i;
    return [Math.cos(t) * r, y, Math.sin(t) * r];
  });
}
function gyroSphere(n: number): V3[] {
  const m = n < 80 ? 8 : n < 250 ? 16 : 26,
    per = Math.max(6, Math.round(n / m)),
    pts: V3[] = [];
  for (let k = 0; k < m; k++)
    for (let j = 2; j < per - 1; j++) {
      const lat = -Math.PI / 2 + (Math.PI * j) / per,
        lon = (2 * Math.PI * k) / m + lat * 2.1,
        r = Math.cos(lat);
      pts.push([Math.cos(lon) * r, Math.sin(lat), Math.sin(lon) * r]);
    }
  return pts;
}
const sstep = (a: number, b: number, x: number) => {
  const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
const norm = (v: V3): V3 => {
  const l = Math.hypot(...v) || 1;
  return [v[0] / l, v[1] / l, v[2] / l];
};

/** Esfera de pontos em canvas, na cor de currentColor. Único indicador de carregamento do app. */
export function Orb({
  size = "md",
  px: pxProp,
  dots,
  dotScale = 1,
  rampUp = 0,
  variant: v = "working",
  idle,
  label,
  className,
  style,
}: OrbProps) {
  const ref = useRef<HTMLCanvasElement>(null);
  const variant = idle ? "idle" : v;
  const px = pxProp ?? ORB_PX[size];

  useEffect(() => {
    const cv = ref.current;
    const ctx = cv?.getContext("2d");
    if (!cv || !ctx) return;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    cv.width = cv.height = Math.round(px * dpr);
    let n = dots ?? ORB_N[size];
    if (variant === "background") n = Math.max(14, Math.round(n * 0.22));
    const pts = variant === "gyro" ? gyroSphere(n) : fibSphere(n);
    const still = variant === "idle" || window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const base = (dotScale * px) / (size === "sm" ? 20 : size === "md" ? 52 : 110);
    let raf = 0,
      visible = true,
      frameNo = 0,
      pickAt = -1,
      picks: number[] = [];
    let col = getComputedStyle(cv).color;
    const t0 = performance.now();

    const draw = (now: number) => {
      const t = still ? 0.8 : (now - t0) / 1000;
      if (frameNo++ % 40 === 0) col = getComputedStyle(cv).color;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, px, px);
      ctx.fillStyle = col;
      const c = px / 2,
        rad = (px / 2) * 0.9;
      const u = rampUp > 0 ? Math.min(t / rampUp, 1) : 1; // ângulo = integral de uma velocidade smoothstep: começa parado e acelera
      const tr = rampUp > 0 ? (u < 1 ? rampUp * (u ** 3 - u ** 4 / 2) : t - rampUp / 2) : t;
      const spin = tr * (variant === "background" ? 0.25 : variant === "gyro" ? 0.9 : 0.55);
      const tl = variant === "gyro" ? 0.15 : 0.4;
      const cs = Math.cos(spin),
        sn = Math.sin(spin),
        ct = Math.cos(tl),
        st = Math.sin(tl);
      let L: V3 | null = null;
      if (variant === "working") L = norm([-0.55 + 0.35 * Math.sin(t * 1.3), 0.6 + 0.2 * Math.cos(t * 0.9), 0.6]);
      if (variant === "searching") L = norm([Math.sin(t * 1.7) * 0.95, 0.15 * Math.cos(t * 1.1), 0.45]);
      if (variant === "reasoning" && Math.floor(t / 0.5) !== pickAt) {
        pickAt = Math.floor(t / 0.5);
        picks = Array.from({ length: 8 }, () => Math.floor(Math.random() * pts.length));
      }
      const beam = Math.sin(t * 1.4) * 1.05;
      pts.forEach((P, i) => {
        const x1 = P[0] * cs + P[2] * sn,
          z1 = -P[0] * sn + P[2] * cs;
        const y2 = P[1] * ct - z1 * st,
          z2 = P[1] * st + z1 * ct;
        if (z2 < -0.2 && variant !== "gyro") return;
        const d = (z2 + 1) / 2;
        let hl = 0;
        if (L) hl = sstep(variant === "searching" ? 0.82 : 0.5, 0.97, x1 * L[0] + y2 * L[1] + z2 * L[2]);
        else if (variant === "lighthouse")
          hl = z2 > 0 ? Math.max(0, 1 - Math.abs(x1 * 0.72 + y2 * 0.7 - beam) / 0.34) : 0;
        else if (variant === "reasoning") hl = picks.includes(i) && z2 > 0.25 ? 1.6 : 0;
        else if (variant === "background") hl = 0.5 + 0.5 * Math.sin(t * 2.6 + i * 0.9);
        else if (variant === "gyro") hl = 0.25 * d;
        ctx.globalAlpha = Math.min(1, (variant === "idle" ? 0.05 + 0.3 * d : 0.1 + 0.42 * d) + hl * 0.55);
        const r = base * (0.55 + 0.6 * d) * (1 + 0.55 * hl) * (variant === "background" ? 2.3 : 1);
        ctx.beginPath();
        ctx.arc(c + x1 * rad, c - y2 * rad, Math.max(0.35, r), 0, Math.PI * 2);
        ctx.fill();
      });
      ctx.globalAlpha = 1;
      if (!still && visible) raf = requestAnimationFrame(draw);
    };
    draw(performance.now());

    // pausa fora da tela
    const io = new IntersectionObserver(([e]) => {
      visible = e.isIntersecting;
      if (visible && !still) {
        cancelAnimationFrame(raf);
        raf = requestAnimationFrame(draw);
      }
    });
    io.observe(cv);
    return () => {
      cancelAnimationFrame(raf);
      io.disconnect();
    };
  }, [px, variant, size, dots, dotScale, rampUp]);

  return (
    <span
      className={["inline-block flex-none leading-none align-middle", idle ? "text-text-3" : "text-text", className]
        .filter(Boolean)
        .join(" ")}
      role={label ? "status" : undefined}
      aria-label={label}
      aria-hidden={label ? undefined : true}
      style={{ width: px, height: px, ...style }}
    >
      <canvas ref={ref} className="block" style={{ width: px, height: px }} />
    </span>
  );
}
