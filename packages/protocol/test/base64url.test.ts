import { describe, expect, it } from "vitest";
import vetores from "../vetores/base64url.json";
import { codificarBase64Url, decodificarBase64Url, ErroDecodificacao } from "../src";

const hex = (h: string) => Uint8Array.from(h.match(/../g) ?? [], (b) => parseInt(b, 16));

describe("base64url", () => {
  it.each(vetores.codificar)("ida e volta $texto", ({ hex: h, texto }) => {
    expect(codificarBase64Url(hex(h))).toBe(texto);
    expect(decodificarBase64Url(texto)).toEqual(hex(h));
  });
  it.each(vetores.recusar)("recusa %j", (texto) => {
    expect(() => decodificarBase64Url(texto)).toThrow(ErroDecodificacao);
  });
  it("recusa acima do limite de tamanho", () => {
    const texto = codificarBase64Url(new Uint8Array(17).fill(1));
    expect(decodificarBase64Url(texto, 17)).toHaveLength(17);
    expect(() => decodificarBase64Url(texto, 16)).toThrow(ErroDecodificacao);
  });
});
