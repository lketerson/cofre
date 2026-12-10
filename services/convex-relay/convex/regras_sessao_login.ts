// Regras puras do relay de login (sem I/O de banco): limites, validação e estado efetivo.

export type StatusSessao = "pending" | "authorized" | "consumed" | "cancelled" | "expired";

/** TTL curto: a sessão morre sozinha mesmo que o scheduler atrase (toda operação reconfere o prazo). */
export const TTL_SESSAO_MS = 120_000;
/** Quanto tempo o registro terminal fica antes da limpeza (só metadados; o envelope some ao sair de authorized). */
export const RETENCAO_APOS_EXPIRAR_MS = 10 * 60_000;
export const TAMANHO_MAXIMO_CORPO_HTTP = 32 * 1024;

const ID_SESSAO = /^[A-Za-z0-9_-]{22,64}$/; // >= 128 bits em base64url
const HASH_TOKEN = /^[0-9a-f]{64}$/; // SHA-256 em hex minúsculo
const TOKEN = /^[A-Za-z0-9_-]{43}$/; // 256 bits em base64url
const CHAVE_ENCAPSULADA = /^[A-Za-z0-9_-]{43}$/; // X25519: 32 bytes
const TEXTO_CIFRADO = /^[A-Za-z0-9_-]{22,16384}$/; // >= tag GCM de 16 bytes; teto do POC

export const idSessaoValido = (s: unknown): s is string => typeof s === "string" && ID_SESSAO.test(s);
export const hashTokenValido = (s: unknown): s is string => typeof s === "string" && HASH_TOKEN.test(s);
export const tokenValido = (s: unknown): s is string => typeof s === "string" && TOKEN.test(s);
export const envelopeValido = (e: { encapsulatedKey: string; ciphertext: string }): boolean =>
  CHAVE_ENCAPSULADA.test(e.encapsulatedKey) && TEXTO_CIFRADO.test(e.ciphertext);

/** Hash de token no relay e nos clientes: SHA-256 (hex minúsculo) da string base64url do token em UTF-8. */
export async function hashDoToken(token: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

export function igualConstante(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diferenca = 0;
  for (let i = 0; i < a.length; i++) diferenca |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diferenca === 0;
}

/** Status que o cliente enxerga: pending/authorized vencidos já contam como expired. */
export function statusEfetivo(sessao: { status: StatusSessao; expiresAtMs: number }, agoraMs: number): StatusSessao {
  const ativo = sessao.status === "pending" || sessao.status === "authorized";
  return ativo && agoraMs >= sessao.expiresAtMs ? "expired" : sessao.status;
}
