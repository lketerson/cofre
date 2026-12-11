// Porta em JS puro de components/Orb.tsx (mesma matemática). Uso: <span class="orb" data-variant="searching" data-size="md"></span>
(() => {
  const ORB_PX = { sm: 16, md: 40, lg: 112 };
  const ORB_N = { sm: 46, md: 190, lg: 440 };
  const reduz = matchMedia("(prefers-reduced-motion: reduce)");

  const fibSphere = (n) => {
    const g = Math.PI * (3 - Math.sqrt(5));
    return Array.from({ length: n }, (_, i) => {
      const y = 1 - (i / (n - 1)) * 2,
        r = Math.sqrt(1 - y * y),
        t = g * i;
      return [Math.cos(t) * r, y, Math.sin(t) * r];
    });
  };
  const gyroSphere = (n) => {
    const m = n < 80 ? 8 : n < 250 ? 16 : 26,
      per = Math.max(6, Math.round(n / m)),
      pts = [];
    for (let k = 0; k < m; k++)
      for (let j = 2; j < per - 1; j++) {
        const lat = -Math.PI / 2 + (Math.PI * j) / per,
          lon = (2 * Math.PI * k) / m + lat * 2.1,
          r = Math.cos(lat);
        pts.push([Math.cos(lon) * r, Math.sin(lat), Math.sin(lon) * r]);
      }
    return pts;
  };
  const sstep = (a, b, x) => {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
  };
  const norm = (v) => {
    const l = Math.hypot(...v) || 1;
    return [v[0] / l, v[1] / l, v[2] / l];
  };

  function montar(el) {
    el._parar?.();
    const size = el.dataset.size || "md";
    const variant = el.dataset.variant || "working";
    const px = Number(el.dataset.px) || ORB_PX[size];
    const cv = el.querySelector("canvas") || el.appendChild(document.createElement("canvas"));
    const ctx = cv.getContext("2d");
    const dpr = Math.min(devicePixelRatio || 1, 2);
    el.style.width = el.style.height = cv.style.width = cv.style.height = px + "px";
    cv.width = cv.height = Math.round(px * dpr);
    if (el.dataset.label) {
      el.setAttribute("role", "status");
      el.setAttribute("aria-label", el.dataset.label);
    } else el.setAttribute("aria-hidden", "true");
    let n = ORB_N[size];
    if (variant === "background") n = Math.max(14, Math.round(n * 0.22));
    const pts = variant === "gyro" ? gyroSphere(n) : fibSphere(n);
    const still = variant === "idle" || reduz.matches;
    const base = px / (size === "sm" ? 20 : size === "md" ? 52 : 110);
    let raf = 0,
      visible = true,
      frame = 0,
      pickAt = -1,
      picks = [],
      col = getComputedStyle(cv).color;
    const t0 = performance.now();

    const draw = (now) => {
      const t = still ? 0.8 : (now - t0) / 1000;
      if (frame++ % 40 === 0) col = getComputedStyle(cv).color;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, px, px);
      ctx.fillStyle = col;
      const c = px / 2,
        rad = (px / 2) * 0.9;
      const spin = t * (variant === "background" ? 0.25 : variant === "gyro" ? 0.9 : 0.55);
      const tl = variant === "gyro" ? 0.15 : 0.4;
      const cs = Math.cos(spin),
        sn = Math.sin(spin),
        ct = Math.cos(tl),
        st = Math.sin(tl);
      let L = null;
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
    el._redesenhar = () => {
      col = getComputedStyle(cv).color;
      if (still) draw(performance.now());
    };
    draw(performance.now());
    const io = new IntersectionObserver(([e]) => {
      visible = e.isIntersecting;
      if (visible && !still) {
        cancelAnimationFrame(raf);
        raf = requestAnimationFrame(draw);
      }
    });
    io.observe(cv);
    el._parar = () => {
      cancelAnimationFrame(raf);
      io.disconnect();
    };
  }

  window.Orbe = {
    montar,
    montarTodos: (raiz = document) => raiz.querySelectorAll(".orb").forEach(montar),
  };
  // tema trocado: orbes parados precisam redesenhar na cor nova
  new MutationObserver(() => document.querySelectorAll(".orb").forEach((o) => o._redesenhar?.())).observe(
    document.documentElement,
    { attributes: true, attributeFilter: ["data-theme"] },
  );
  reduz.addEventListener("change", () => window.Orbe.montarTodos());
})();
