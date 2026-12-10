// Espelho do tema claro de packages/design-system/tokens.css: clientes de e-mail não leem var(--…).
// Ao mudar tokens.css, atualize aqui.
export const cor = {
  fundo: "#f3f4f6",
  superficie: "#ffffff",
  borda: "#e7e8eb",
  texto: "#111214",
  texto2: "#5f636b",
  texto3: "#656a73",
  destaque: "#111214",
  sobreDestaque: "#ffffff",
} as const;
export const fonte = {
  sans: '"Geist","Inter",system-ui,-apple-system,"Segoe UI",sans-serif',
  mono: '"Geist Mono",ui-monospace,"SF Mono",Menlo,monospace',
} as const;
export const espaco = { 2: "8px", 3: "12px", 4: "16px", 6: "24px", 8: "32px", 12: "48px" } as const;
export const raio = { md: "12px", lg: "18px", pill: "999px" } as const;
