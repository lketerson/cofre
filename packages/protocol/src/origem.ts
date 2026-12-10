/**
 * Normaliza uma URL para a origem `https://host[:porta]` (IDNA via WHATWG URL) e compara origens exatamente.
 * Espelha `NormalizadorOrigem` do mobile; os dois leem os mesmos vetores em `vetores/origem.json`.
 */
export function normalizarOrigem(entrada: string): string | null {
  let url: URL;
  try {
    url = new URL(entrada);
  } catch {
    return null;
  }
  if (url.protocol !== "https:" || url.username || url.password || !url.hostname) return null;
  // URL decodifica %xx no host; recusa host escapado no texto original.
  if (/^[a-z]+:\/\/[^/?#]*%/i.test(entrada)) return null;
  if (url.hostname.endsWith(".")) return null;
  return url.origin;
}

/** Igualdade exata das origens normalizadas; nunca por prefixo ou sufixo. */
export function mesmaOrigem(a: string, b: string): boolean {
  const na = normalizarOrigem(a);
  return na !== null && na === normalizarOrigem(b);
}
