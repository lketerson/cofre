const ALFABETO = /^[A-Za-z0-9_-]*$/;

export class ErroDecodificacao extends Error {}

/** base64url sem padding (RFC 4648 §5). */
export function codificarBase64Url(bytes: Uint8Array): string {
  let binario = "";
  for (const b of bytes) binario += String.fromCharCode(b);
  return btoa(binario).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** Decodifica só a forma canônica (sem padding, sem bits sobrando), até `tamanhoMaximo` bytes. */
export function decodificarBase64Url(texto: string, tamanhoMaximo = 64 * 1024): Uint8Array {
  if (!ALFABETO.test(texto) || texto.length % 4 === 1) throw new ErroDecodificacao("base64url inválido");
  if (Math.floor((texto.length * 3) / 4) > tamanhoMaximo) throw new ErroDecodificacao("acima do limite");
  const binario = atob(texto.replace(/-/g, "+").replace(/_/g, "/"));
  const bytes = Uint8Array.from(binario, (c) => c.charCodeAt(0));
  if (codificarBase64Url(bytes) !== texto) throw new ErroDecodificacao("base64url não canônico");
  return bytes;
}
