// Porta de packages/design-system/preview/orb.js (mesma matemática), só as variantes que o popup usa.
export type VarianteOrbe = "idle" | "working" | "background";
type Tamanho = "sm" | "md";
type Ponto = [number, number, number];

const PX: Record<Tamanho, number> = { sm: 16, md: 40 };
const PONTOS: Record<Tamanho, number> = { sm: 46, md: 190 };
const reduz = matchMedia("(prefers-reduced-motion: reduce)");

const esfera = (n: number): Ponto[] => {
  const g = Math.PI * (3 - Math.sqrt(5));
  return Array.from({ length: n }, (_, i) => {
    const y = 1 - (i / (n - 1)) * 2;
    const r = Math.sqrt(1 - y * y);
    return [Math.cos(g * i) * r, y, Math.sin(g * i) * r];
  });
};
const sstep = (a: number, b: number, x: number) => {
  const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
const norm = (v: Ponto): Ponto => {
  const l = Math.hypot(...v) || 1;
  return [v[0] / l, v[1] / l, v[2] / l];
};

/** Cria o orbe; a animação para sozinha quando o elemento sai do documento. */
export function orbe(variante: VarianteOrbe, tamanho: Tamanho = "md"): HTMLSpanElement {
  const el = document.createElement("span");
  el.className = "orb";
  el.setAttribute("aria-hidden", "true");
  const px = PX[tamanho];
  const cv = el.appendChild(document.createElement("canvas"));
  const ctx = cv.getContext("2d")!;
  const dpr = Math.min(devicePixelRatio || 1, 2);
  el.style.width = el.style.height = cv.style.width = cv.style.height = `${px}px`;
  cv.width = cv.height = Math.round(px * dpr);
  const n = variante === "background" ? Math.max(14, Math.round(PONTOS[tamanho] * 0.22)) : PONTOS[tamanho];
  const pts = esfera(n);
  const parado = variante === "idle" || reduz.matches;
  const base = px / (tamanho === "sm" ? 20 : 52);
  const t0 = performance.now();
  let cor = "";

  const desenhar = (agora: number) => {
    if (!cor || !parado) cor = getComputedStyle(cv).color;
    const t = parado ? 0.8 : (agora - t0) / 1000;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, px, px);
    ctx.fillStyle = cor;
    const c = px / 2;
    const rad = (px / 2) * 0.9;
    const giro = t * (variante === "background" ? 0.25 : 0.55);
    const cs = Math.cos(giro),
      sn = Math.sin(giro),
      ct = Math.cos(0.4),
      st = Math.sin(0.4);
    const L =
      variante === "working" ? norm([-0.55 + 0.35 * Math.sin(t * 1.3), 0.6 + 0.2 * Math.cos(t * 0.9), 0.6]) : null;
    pts.forEach((P, i) => {
      const x1 = P[0] * cs + P[2] * sn,
        z1 = -P[0] * sn + P[2] * cs;
      const y2 = P[1] * ct - z1 * st,
        z2 = P[1] * st + z1 * ct;
      if (z2 < -0.2) return;
      const d = (z2 + 1) / 2;
      let hl = 0;
      if (L) hl = sstep(0.5, 0.97, x1 * L[0] + y2 * L[1] + z2 * L[2]);
      else if (variante === "background") hl = 0.5 + 0.5 * Math.sin(t * 2.6 + i * 0.9);
      ctx.globalAlpha = Math.min(1, (variante === "idle" ? 0.05 + 0.3 * d : 0.1 + 0.42 * d) + hl * 0.55);
      const r = base * (0.55 + 0.6 * d) * (1 + 0.55 * hl) * (variante === "background" ? 2.3 : 1);
      ctx.beginPath();
      ctx.arc(c + x1 * rad, c - y2 * rad, Math.max(0.35, r), 0, Math.PI * 2);
      ctx.fill();
    });
    ctx.globalAlpha = 1;
    if (!parado && el.isConnected) requestAnimationFrame(desenhar);
  };
  // desenha depois de entrar no documento, quando a cor herdada já existe
  requestAnimationFrame(desenhar);
  return el;
}
