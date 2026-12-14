import { describe, expect, it } from "vitest";
import { type DadosEnvio, decidirEnvio } from "../lib/envio";

const ORIGEM = "https://exemplo.test";
const ok: DadosEnvio = {
  ativado: true,
  origemFixada: ORIGEM,
  origemAtual: ORIGEM,
  topo: true,
  preencheu: true,
  preencheuSenha: true,
  primeiraEtapa: false,
  origemAcao: ORIGEM,
  origemFormaction: null,
};

describe("decidirEnvio (ADR-031)", () => {
  it("envia quando tudo confere", () => {
    expect(decidirEnvio(ok)).toBe("enviar");
    expect(decidirEnvio({ ...ok, origemFormaction: ORIGEM })).toBe("enviar");
  });

  it.each<[string, Partial<DadosEnvio>, string]>([
    ["opção desligada", { ativado: false }, "desativado"],
    ["origem mudou", { origemAtual: "https://outro.test" }, "origem"],
    ["iframe", { topo: false }, "frame"],
    ["campo faltando", { preencheu: false }, "campos"],
    ["sem senha e fora da primeira etapa", { preencheuSenha: false }, "duas_etapas"],
    ["senha fora de <form>", { origemAcao: null }, "sem_formulario"],
    ["action para outra origem", { origemAcao: "https://coletor.test" }, "acao_outra_origem"],
    ["action javascript:", { origemAcao: "null" }, "acao_outra_origem"],
    ["formaction para outra origem", { origemFormaction: "https://coletor.test" }, "acao_outra_origem"],
    ["http na mesma máquina não é a mesma origem", { origemAcao: "http://exemplo.test" }, "acao_outra_origem"],
    [
      "primeira etapa com action para outra origem",
      { preencheuSenha: false, primeiraEtapa: true, origemAcao: "https://coletor.test" },
      "acao_outra_origem",
    ],
  ])("não envia: %s", (_nome, mudanca, motivo) => {
    expect(decidirEnvio({ ...ok, ...mudanca })).toBe(motivo);
  });

  it("ADR-033: primeira etapa envia o formulário do usuário ou clica em continuar", () => {
    const etapa1 = { ...ok, preencheuSenha: false, primeiraEtapa: true };
    expect(decidirEnvio(etapa1)).toBe("enviar");
    expect(decidirEnvio({ ...etapa1, origemAcao: null })).toBe("avancar");
    expect(decidirEnvio({ ...etapa1, ativado: false })).toBe("desativado");
  });
});
