/**
 * Roda DENTRO da página (injetada por `chrome.scripting.executeScript({ func })`): sem imports nem closures,
 * porque a função é serializada. O preenchimento em si fica em `entrypoints/preencher.ts`.
 */
export function lerSituacaoNaPagina(): { origin: string; top: boolean; formulario: boolean } {
  // senha visível, ou a primeira etapa de um login em duas etapas (campo de e-mail/usuário declarado, ADR-033)
  const formulario = Array.from(
    document.querySelectorAll<HTMLInputElement>(
      "input[type=password], input[type=email], input[autocomplete~=username], input[autocomplete~=email]",
    ),
  ).some((e) => !e.disabled && e.offsetParent !== null);
  return { origin: location.origin, top: window === window.top, formulario };
}

/** Chama o que `entrypoints/preencher.ts` deixou no mundo isolado; também serializada. */
export function chamarPreencherNaPagina(origem: string, campos: Record<string, string>, enviar: boolean) {
  return globalThis.cofrePreencher?.(origem, campos, enviar) ?? { etapa: "nada", enviou: false };
}
