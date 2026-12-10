import { writeFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { AeadId, CipherSuite, HkdfSha256, KemId, KdfId, Aes256Gcm } from "@hpke/core";
import { DhkemX25519HkdfSha256 } from "@hpke/dhkem-x25519";
import interop from "../vetores/hpke-interop.json";
import interopDart from "../vetores/hpke-interop-dart.json";
import rfc from "../vetores/hpke-rfc9180.json";
import { ExcecaoCriptografia, ServicoCriptografia } from "../src";

const bytes = (h: string) => Uint8Array.from(h.match(/../g) ?? [], (b) => parseInt(b, 16));
const hex = (b: Uint8Array) => Array.from(b, (x) => x.toString(16).padStart(2, "0")).join("");
const texto = (s: string) => new TextEncoder().encode(s);

describe("HPKE RFC 9180 (vetores oficiais CFRG, sentido destinatário)", () => {
  it("a suíte é kem 0x0020 / kdf 0x0001 / aead 0x0002, modo base", () => {
    expect(rfc.suite).toEqual({
      mode: 0,
      kem_id: KemId.DhkemX25519HkdfSha256,
      kdf_id: KdfId.HkdfSha256,
      aead_id: AeadId.Aes256Gcm,
    });
  });

  it("abre enc/ct com skRm conferindo info, aad e pt, em ordem de sequência", async () => {
    const suite = new CipherSuite({ kem: new DhkemX25519HkdfSha256(), kdf: new HkdfSha256(), aead: new Aes256Gcm() });
    const recipientKey = await suite.kem.deserializePrivateKey(bytes(rfc.skRm));
    const ctx = await suite.createRecipientContext({ recipientKey, enc: bytes(rfc.enc), info: bytes(rfc.info) });
    for (const e of rfc.encryptions) {
      expect(hex(new Uint8Array(await ctx.open(bytes(e.ct), bytes(e.aad))))).toBe(e.pt);
    }
  });

  it("recusa ct adulterado", async () => {
    const suite = new CipherSuite({ kem: new DhkemX25519HkdfSha256(), kdf: new HkdfSha256(), aead: new Aes256Gcm() });
    const recipientKey = await suite.kem.deserializePrivateKey(bytes(rfc.skRm));
    const e = rfc.encryptions[0]!;
    const ct = bytes(e.ct);
    ct[0] = ct[0]! ^ 1;
    await expect(
      suite.open({ recipientKey, enc: bytes(rfc.enc), info: bytes(rfc.info) }, ct, bytes(e.aad)),
    ).rejects.toThrow();
  });
});

describe("ServicoCriptografia", () => {
  const servico = new ServicoCriptografia();

  it("sela e abre (ida e volta)", async () => {
    const par = await servico.gerarParChaves();
    expect(par.chavePublica).toHaveLength(32);
    const env = await servico.selar(par.chavePublica, texto("cofre/login/v1"), texto("aad"), texto("dado fictício"));
    expect(env.chaveEncapsulada).toHaveLength(32);
    expect(await servico.abrir(par.chavePrivada, env, texto("cofre/login/v1"), texto("aad"))).toEqual(
      texto("dado fictício"),
    );
  });

  it("não abre com info, aad ou chave diferentes", async () => {
    const par = await servico.gerarParChaves();
    const outra = await servico.gerarParChaves();
    const env = await servico.selar(par.chavePublica, texto("i"), texto("a"), texto("x"));
    await expect(servico.abrir(par.chavePrivada, env, texto("j"), texto("a"))).rejects.toThrow(ExcecaoCriptografia);
    await expect(servico.abrir(par.chavePrivada, env, texto("i"), texto("b"))).rejects.toThrow(ExcecaoCriptografia);
    await expect(servico.abrir(outra.chavePrivada, env, texto("i"), texto("a"))).rejects.toThrow(ExcecaoCriptografia);
  });

  it("cada selagem usa chave efêmera nova", async () => {
    const par = await servico.gerarParChaves();
    const a = await servico.selar(par.chavePublica, texto("i"), texto("a"), texto("x"));
    const b = await servico.selar(par.chavePublica, texto("i"), texto("a"), texto("x"));
    expect(a.chaveEncapsulada).not.toEqual(b.chaveEncapsulada);
  });

  it("a exceção não vaza chave nem payload", async () => {
    const par = await servico.gerarParChaves();
    const erro = await servico
      .abrir(
        par.chavePrivada,
        { chaveEncapsulada: new Uint8Array(32), textoCifrado: new Uint8Array(20) },
        texto("i"),
        texto("a"),
      )
      .catch((e) => e);
    expect(erro).toBeInstanceOf(ExcecaoCriptografia);
    expect(erro.message).toBe("criptografia: falha em abrir");
  });
});

describe("interoperabilidade TS → Dart (hpke-interop.json)", () => {
  it("abre todas as selagens do arquivo", async () => {
    const servico = new ServicoCriptografia();
    expect(interop.casos.length).toBeGreaterThan(0);
    for (const c of interop.casos) {
      const pt = await servico.abrir(
        bytes(c.chavePrivada),
        { chaveEncapsulada: bytes(c.enc), textoCifrado: bytes(c.ct) },
        bytes(c.info),
        bytes(c.aad),
      );
      expect(hex(pt)).toBe(c.pt);
    }
  });

  // Regenera o arquivo (chaves de teste geradas na hora, dados fictícios): GERAR_VETORES=1 pnpm --filter @cofre/protocol test
  it.runIf(process.env.GERAR_VETORES)("gera hpke-interop.json", async () => {
    const servico = new ServicoCriptografia();
    const entradas = [
      {
        nome: "login_response",
        info: "cofre/login/v1",
        aad: "sessao-ficticia-0001",
        pt: '{"fields":{"usuario":"fulano@exemplo.invalid","senha":"senha-ficticia-123"}}',
      },
      { nome: "aad_vazio", info: "cofre/login/v1", aad: "", pt: "dado fictício acentuado: ação" },
      { nome: "pt_vazio", info: "cofre/teste", aad: "x", pt: "" },
    ];
    const casos = [];
    for (const e of entradas) {
      const par = await servico.gerarParChaves();
      const env = await servico.selar(par.chavePublica, texto(e.info), texto(e.aad), texto(e.pt));
      casos.push({
        nome: e.nome,
        chavePrivada: hex(par.chavePrivada),
        chavePublica: hex(par.chavePublica),
        info: hex(texto(e.info)),
        aad: hex(texto(e.aad)),
        pt: hex(texto(e.pt)),
        enc: hex(env.chaveEncapsulada),
        ct: hex(env.textoCifrado),
      });
    }
    const arquivo = {
      descricao:
        "Selagens feitas pelo TS (@hpke/core) para o Dart abrir: RFC 9180 base, kem 0x0020 / kdf 0x0001 / aead 0x0002. Chaves de teste geradas, dados fictícios. Valores em hex; o Dart abre (chavePrivada, enc, ct, info, aad) e confere pt.",
      suite: { mode: 0, kem_id: 32, kdf_id: 1, aead_id: 2 },
      casos,
    };
    writeFileSync(new URL("../vetores/hpke-interop.json", import.meta.url), JSON.stringify(arquivo, null, 2) + "\n");
  });
});

describe("interoperabilidade Dart → TS (hpke-interop-dart.json)", () => {
  it("abre todas as selagens feitas pelo Dart", async () => {
    const servico = new ServicoCriptografia();
    expect(interopDart.suite).toEqual({ mode: 0, kem_id: 32, kdf_id: 1, aead_id: 2 });
    expect(interopDart.casos.length).toBeGreaterThan(0);
    for (const c of interopDart.casos) {
      const pt = await servico.abrir(
        bytes(c.chavePrivada),
        { chaveEncapsulada: bytes(c.enc), textoCifrado: bytes(c.ct) },
        bytes(c.info),
        bytes(c.aad),
      );
      expect(hex(pt), c.nome).toBe(c.pt);
    }
  });
});
