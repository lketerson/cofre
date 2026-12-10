import { describe, expect, it } from "vitest";
import vetores from "../vetores/origem.json";
import { mesmaOrigem, normalizarOrigem } from "../src";

describe("normalizarOrigem", () => {
  it.each(vetores.casos)("$entrada", ({ entrada, esperado }) => {
    expect(normalizarOrigem(entrada)).toBe(esperado);
  });
  it.each(vetores.comparacoes)("$a x $b", ({ a, b, iguais }) => {
    expect(mesmaOrigem(a, b)).toBe(iguais);
  });
});
