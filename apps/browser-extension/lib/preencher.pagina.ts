/**
 * Roda DENTRO da página (injetada por `chrome.scripting.executeScript({ func })`): sem imports nem closures,
 * porque a função é serializada. O preenchimento em si fica em `entrypoints/preencher.ts`.
 */
export function lerSituacaoNaPagina(): { origin: string; top: boolean; formulario: boolean } {
  const senha = Array.from(document.querySelectorAll<HTMLInputElement>("input[type=password]")).some(
    (e) => !e.disabled && e.offsetParent !== null,
  );
  return { origin: location.origin, top: window === window.top, formulario: senha };
}

/** Chama o que `entrypoints/preencher.ts` deixou no mundo isolado; também serializada. */
export function chamarPreencherNaPagina(origem: string, campos: Record<string, string>, enviar: boolean) {
  return globalThis.cofrePreencher?.(origem, campos, enviar) ?? { preencheu: false, enviou: false };
}
