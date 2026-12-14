import { writeFileSync } from "node:fs";
import { beforeAll, describe, expect, it } from "vitest";
import {
  assinarAddRequest,
  assinarLoginRequest,
  codificarBase64Url,
  codigoPareamento,
  ErroProtocolo,
  infoAdicionar,
  infoLogin,
  infoLoginAvulso,
  infoPareamento,
  lerAddRequest,
  lerAddResponse,
  lerLoginAvulsoRequest,
  lerLoginRequest,
  lerLoginResponse,
  lerPairingRequest,
  lerPairingResponse,
  lp,
  mensagemAssinada,
  mensagemAssinadaAdicionar,
  montarAddRequest,
  montarAddResponse,
  montarLoginAvulsoRequest,
  montarLoginRequest,
  montarLoginResponse,
  montarPairingRequest,
  montarPairingResponse,
  qrAdicionar,
  qrLogin,
  qrLoginAvulso,
  qrPareamento,
  requestHash,
} from "../src";
import vetores from "../vetores/pareamento-login.json";

const hex = (b: Uint8Array) => Array.from(b, (x) => x.toString(16).padStart(2, "0")).join("");
const bytes = (h: string) => Uint8Array.from(h.match(/../g) ?? [], (b) => parseInt(b, 16));
const b64 = (h: string) => codificarBase64Url(bytes(h));
const txt = (b: Uint8Array) => new TextDecoder().decode(b);
const enc = (s: string) => new TextEncoder().encode(s);

// Entradas fixas de teste, nada real (semente Ed25519 literal).
const SEMENTE = "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f";
const PKCS8 = "302e020100300506032b657004220420";
const ENTRADA = {
  sementeIdentidade: SEMENTE,
  chavePublicaEfemeraPareamento: "a1".repeat(32),
  chavePublicaEfemeraLogin: "b2".repeat(32),
  sessionIdPareamento: "sessao-pareamento-ficticia-0001",
  sessionIdLogin: "sessao-login-ficticia-0001",
  relayId: "relay-dev",
  writerTokenPareamento: "token-escrita-pareamento-ficticio",
  writerTokenLogin: "token-escrita-login-ficticio",
  expiraEmPareamento: 1_800_000_120_000,
  expiraEmLogin: 1_800_000_240_000,
  deviceId: "c3".repeat(16),
  deviceName: "Aparelho fictício",
  nonceMobile: "d4".repeat(32),
  origem: "https://exemplo.test",
  camposPedidos: ["username", "password"],
  camposRespondidos: { username: "usuario.ficticio", password: "senha-ficticia-nao-real" },
  chavePublicaEfemeraAdicionar: "e5".repeat(32),
  sessionIdAdicionar: "sessao-adicionar-ficticia-0001",
  writerTokenAdicionar: "token-escrita-adicionar-ficticio",
  expiraEmAdicionar: 1_800_000_120_000,
  chavePublicaEfemeraAvulso: "f6".repeat(32),
  sessionIdAvulso: "sessao-avulso-ficticia-0001",
  writerTokenAvulso: "token-escrita-avulso-ficticio",
  expiraEmAvulso: 1_800_000_120_000,
};
const AGORA = 1_800_000_000_000;
const RELAYS = ["relay-dev"];

async function identidade() {
  const privada = await crypto.subtle.importKey("pkcs8", bytes(PKCS8 + SEMENTE) as BufferSource, "Ed25519", true, [
    "sign",
  ]);
  const jwk = await crypto.subtle.exportKey("jwk", privada);
  const publica = Uint8Array.from(atob(jwk.x!.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
  return { privada, publica };
}

async function gerar() {
  const e = ENTRADA;
  const { privada, publica } = await identidade();
  const idPub = codificarBase64Url(publica);
  const reqP = montarPairingRequest({
    sessionId: e.sessionIdPareamento,
    relayId: e.relayId,
    extensionPublicKey: b64(e.chavePublicaEfemeraPareamento),
    extensionIdentityKey: idPub,
    writerToken: e.writerTokenPareamento,
    expiresAt: e.expiraEmPareamento,
  });
  const hashP = await requestHash(reqP);
  const respP = montarPairingResponse({
    sessionId: e.sessionIdPareamento,
    requestHash: codificarBase64Url(hashP),
    deviceId: b64(e.deviceId),
    deviceName: e.deviceName,
    nonceMobile: b64(e.nonceMobile),
  });
  const reqL = montarLoginRequest({
    sessionId: e.sessionIdLogin,
    relayId: e.relayId,
    extensionPublicKey: b64(e.chavePublicaEfemeraLogin),
    writerToken: e.writerTokenLogin,
    origin: e.origem,
    requestedFields: e.camposPedidos,
    expiresAt: e.expiraEmLogin,
    deviceId: b64(e.deviceId),
  });
  const assinatura = await assinarLoginRequest(privada, reqL);
  const hashL = await requestHash(reqL);
  const respL = montarLoginResponse({
    sessionId: e.sessionIdLogin,
    requestHash: codificarBase64Url(hashL),
    origin: e.origem,
    fields: e.camposRespondidos,
  });
  const reqA = montarAddRequest({
    sessionId: e.sessionIdAdicionar,
    relayId: e.relayId,
    extensionPublicKey: b64(e.chavePublicaEfemeraAdicionar),
    writerToken: e.writerTokenAdicionar,
    origin: e.origem,
    expiresAt: e.expiraEmAdicionar,
    deviceId: b64(e.deviceId),
  });
  const assinaturaA = await assinarAddRequest(privada, reqA);
  const hashA = await requestHash(reqA);
  const respA = montarAddResponse({
    sessionId: e.sessionIdAdicionar,
    requestHash: codificarBase64Url(hashA),
    origin: e.origem,
  });
  const reqV = montarLoginAvulsoRequest({
    sessionId: e.sessionIdAvulso,
    relayId: e.relayId,
    extensionPublicKey: b64(e.chavePublicaEfemeraAvulso),
    writerToken: e.writerTokenAvulso,
    origin: e.origem,
    requestedFields: e.camposPedidos,
    expiresAt: e.expiraEmAvulso,
  });
  const hashV = await requestHash(reqV);
  const respV = montarLoginResponse({
    sessionId: e.sessionIdAvulso,
    requestHash: codificarBase64Url(hashV),
    origin: e.origem,
    fields: e.camposRespondidos,
  });
  return {
    descricao:
      "Vetores do fio v1 de pareamento, login (ADR-028), adicionar site (ADR-032) e login avulso (ADR-030). Tudo fictício, semente Ed25519 fixa de teste. Hex salvo onde indicado. Regenerar: GERAR_VETORES=1 pnpm --filter @cofre/protocol test.",
    entrada: e,
    identidade: { chavePublica: hex(publica) },
    lp_exemplo: { texto: "abc", hex: hex(lp("abc")) },
    pareamento: {
      request: txt(reqP),
      qr: qrPareamento(reqP),
      requestHash: hex(hashP),
      info: hex(infoPareamento(e.sessionIdPareamento, hashP)),
      codigo: await codigoPareamento(hashP, bytes(e.deviceId), bytes(e.nonceMobile)),
      response: txt(respP),
    },
    login: {
      request: txt(reqL),
      mensagemAssinada: hex(mensagemAssinada(reqL)),
      assinatura: hex(assinatura),
      qr: qrLogin(reqL, assinatura),
      requestHash: hex(hashL),
      info: hex(infoLogin(e.sessionIdLogin, e.origem, hashL)),
      response: txt(respL),
    },
    adicionar: {
      request: txt(reqA),
      mensagemAssinada: hex(mensagemAssinadaAdicionar(reqA)),
      assinatura: hex(assinaturaA),
      qr: qrAdicionar(reqA, assinaturaA),
      requestHash: hex(hashA),
      info: hex(infoAdicionar(e.sessionIdAdicionar, e.origem, hashA)),
      response: txt(respA),
    },
    loginAvulso: {
      request: txt(reqV),
      qr: qrLoginAvulso(reqV),
      requestHash: hex(hashV),
      info: hex(infoLoginAvulso(e.sessionIdAvulso, e.origem, hashV)),
      response: txt(respV),
    },
  };
}

beforeAll(async () => {
  if (process.env.GERAR_VETORES) {
    writeFileSync(
      new URL("../vetores/pareamento-login.json", import.meta.url),
      JSON.stringify(await gerar(), null, 2) + "\n",
    );
  }
});

describe("vetores do fio v1", () => {
  it("o que o TS gera é idêntico ao arquivo (Dart e python leem o mesmo)", async () => {
    expect(JSON.parse(JSON.stringify(await gerar()))).toEqual(vetores);
  });

  it("lp: 2 bytes big-endian e UTF-8", () => {
    expect(hex(lp("abc"))).toBe("0003616263");
    expect(hex(lp("é"))).toBe("0002c3a9");
  });

  it("o código tem 6 dígitos com zeros à esquerda", async () => {
    expect(vetores.pareamento.codigo).toMatch(/^\d{6}$/);
    const codigos = new Set<string>();
    for (let i = 0; i < 50; i++)
      codigos.add(await codigoPareamento(new Uint8Array(32), Uint8Array.of(i), new Uint8Array(32)));
    expect([...codigos].every((c) => /^\d{6}$/.test(c))).toBe(true);
  });
});

describe("pareamento", () => {
  it("lê o QR e confere a resposta; hash vem dos bytes lidos", async () => {
    const { request, hash } = await lerPairingRequest(vetores.pareamento.qr, AGORA, RELAYS);
    expect(hex(hash)).toBe(vetores.pareamento.requestHash);
    const resp = lerPairingResponse(enc(vetores.pareamento.response), { sessionId: request.sessionId, hash });
    expect(resp.deviceName).toBe("Aparelho fictício");
  });

  it("recusa expirado, relay fora da allowlist, versão, tipo, campo extra e JSON não canônico", async () => {
    const q = (o: object) => qrPareamento(enc(JSON.stringify(o)));
    const base = JSON.parse(vetores.pareamento.request);
    await expect(lerPairingRequest(vetores.pareamento.qr, ENTRADA.expiraEmPareamento, RELAYS)).rejects.toThrow(
      ErroProtocolo,
    );
    await expect(lerPairingRequest(vetores.pareamento.qr, AGORA, ["outro"])).rejects.toThrow(ErroProtocolo);
    for (const ruim of [
      { ...base, version: 2 },
      { ...base, type: "login_request" },
      { ...base, extra: 1 },
      { ...base, extensionPublicKey: "curta" },
    ]) {
      await expect(lerPairingRequest(q(ruim), AGORA, RELAYS)).rejects.toThrow(ErroProtocolo);
    }
    // mesmas chaves e valores, com espaço: não canônico
    await expect(lerPairingRequest(qrPareamento(enc(JSON.stringify(base, null, 1))), AGORA, RELAYS)).rejects.toThrow(
      ErroProtocolo,
    );
    await expect(lerPairingRequest("!!", AGORA, RELAYS)).rejects.toThrow(ErroProtocolo);
  });

  it("resposta de outra sessão ou de outro request é recusada", async () => {
    const { hash } = await lerPairingRequest(vetores.pareamento.qr, AGORA, RELAYS);
    const resp = enc(vetores.pareamento.response);
    expect(() => lerPairingResponse(resp, { sessionId: "outra", hash })).toThrow(ErroProtocolo);
    expect(() =>
      lerPairingResponse(resp, { sessionId: ENTRADA.sessionIdPareamento, hash: new Uint8Array(32) }),
    ).toThrow(ErroProtocolo);
  });
});

describe("login assinado", () => {
  const identidades = () =>
    new Map([[b64(ENTRADA.deviceId), codificarBase64Url(bytes(vetores.identidade.chavePublica))]]);
  const ctx = () => ({
    agoraMs: AGORA,
    relaysPermitidos: RELAYS,
    identidades: identidades(),
    origemAba: ENTRADA.origem,
  });

  it("aceita o QR do vetor e confere hash e info", async () => {
    const { request, hash } = await lerLoginRequest(vetores.login.qr, ctx());
    expect(hex(hash)).toBe(vetores.login.requestHash);
    expect(hex(infoLogin(request.sessionId, request.origin, hash))).toBe(vetores.login.info);
    const resp = lerLoginResponse(enc(vetores.login.response), {
      sessionId: request.sessionId,
      hash,
      origin: request.origin,
      requestedFields: request.requestedFields,
    });
    expect(resp.fields.username).toBe("usuario.ficticio");
  });

  it("recusa assinatura inválida, request adulterado, deviceId desconhecido, expirado e origem diferente", async () => {
    const [req, sig] = vetores.login.qr.split(".") as [string, string];
    const adulterada = codificarBase64Url(bytes(vetores.login.assinatura).map((b, i) => (i === 0 ? b ^ 1 : b)));
    await expect(lerLoginRequest(`${req}.${adulterada}`, ctx())).rejects.toMatchObject({ causa: "assinatura" });
    const outroRequest = qrLogin(
      enc(vetores.login.request.replace("exemplo.test", "mal.test")),
      bytes(vetores.login.assinatura),
    );
    await expect(lerLoginRequest(outroRequest, ctx())).rejects.toMatchObject({ causa: "assinatura" });
    await expect(lerLoginRequest(`${req}.${sig}`, { ...ctx(), identidades: new Map() })).rejects.toMatchObject({
      causa: "dispositivo_desconhecido",
    });
    await expect(lerLoginRequest(`${req}.${sig}`, { ...ctx(), agoraMs: ENTRADA.expiraEmLogin })).rejects.toMatchObject({
      causa: "expirado",
    });
    await expect(
      lerLoginRequest(`${req}.${sig}`, { ...ctx(), origemAba: "https://exemplo.test.mal.test" }),
    ).rejects.toMatchObject({ causa: "origem" });
    await expect(lerLoginRequest(req, ctx())).rejects.toMatchObject({ causa: "formato" });
  });

  it("recusa origin não canônica e prazo acima de 10 min", async () => {
    const { privada } = await identidade();
    const base = JSON.parse(vetores.login.request);
    const assinado = async (o: object) => {
      const req = enc(JSON.stringify(o));
      return qrLogin(req, await assinarLoginRequest(privada, req));
    };
    for (const origin of ["https://EXEMPLO.test", "https://exemplo.test/", "http://exemplo.test"]) {
      await expect(lerLoginRequest(await assinado({ ...base, origin }), ctx())).rejects.toMatchObject({
        causa: "origem",
      });
    }
    await expect(
      lerLoginRequest(await assinado({ ...base, expiresAt: AGORA + 10 * 60_000 + 1 }), ctx()),
    ).rejects.toThrow(ErroProtocolo);
    await expect(
      lerLoginRequest(await assinado({ ...base, expiresAt: AGORA + 10 * 60_000 }), ctx()),
    ).resolves.toBeTruthy();
    const pareamento = JSON.parse(vetores.pareamento.request);
    await expect(
      lerPairingRequest(
        qrPareamento(enc(JSON.stringify({ ...pareamento, expiresAt: AGORA + 10 * 60_000 + 1 }))),
        AGORA,
        RELAYS,
      ),
    ).rejects.toThrow(ErroProtocolo);
  });

  it("a resposta recusa origin não canônica", async () => {
    const { hash } = await lerLoginRequest(vetores.login.qr, ctx());
    const origin = "https://EXEMPLO.test";
    const resp = montarLoginResponse({
      sessionId: ENTRADA.sessionIdLogin,
      requestHash: codificarBase64Url(hash),
      origin,
      fields: ENTRADA.camposRespondidos,
    });
    expect(() =>
      lerLoginResponse(resp, {
        sessionId: ENTRADA.sessionIdLogin,
        hash,
        origin,
        requestedFields: ENTRADA.camposPedidos,
      }),
    ).toThrow(expect.objectContaining({ causa: "origem" }));
  });

  it("assinatura de outra identidade é recusada", async () => {
    const outra = await crypto.subtle.generateKey("Ed25519", false, ["sign", "verify"]);
    const sig = await assinarLoginRequest((outra as CryptoKeyPair).privateKey, enc(vetores.login.request));
    await expect(lerLoginRequest(qrLogin(enc(vetores.login.request), sig), ctx())).rejects.toMatchObject({
      causa: "assinatura",
    });
  });

  it("a resposta recusa campo não pedido, outra origem, outra sessão e outro hash", async () => {
    const { hash } = await lerLoginRequest(vetores.login.qr, ctx());
    const esperado = {
      sessionId: ENTRADA.sessionIdLogin,
      hash,
      origin: ENTRADA.origem,
      requestedFields: ENTRADA.camposPedidos,
    };
    const resp = enc(vetores.login.response);
    expect(() => lerLoginResponse(resp, { ...esperado, requestedFields: ["username"] })).toThrow(ErroProtocolo);
    expect(() => lerLoginResponse(resp, { ...esperado, origin: "https://mal.test" })).toThrow(ErroProtocolo);
    expect(() => lerLoginResponse(resp, { ...esperado, sessionId: "outra" })).toThrow(ErroProtocolo);
    expect(() => lerLoginResponse(resp, { ...esperado, hash: new Uint8Array(32) })).toThrow(ErroProtocolo);
  });

  it("fuzz: qualquer entrada só gera ErroProtocolo", async () => {
    let semente = 1;
    const rnd = () => (semente = (semente * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff;
    const alfabeto = 'AZaz09-_.{}":,';
    for (let i = 0; i < 300; i++) {
      const lixo = Array.from(
        { length: Math.floor(rnd() * 80) },
        () => alfabeto[Math.floor(rnd() * alfabeto.length)],
      ).join("");
      for (const f of [() => lerLoginRequest(lixo, ctx()), () => lerPairingRequest(lixo, AGORA, RELAYS)]) {
        await f().then(
          () => expect.unreachable(),
          (e) => expect(e).toBeInstanceOf(ErroProtocolo),
        );
      }
    }
  });
});

describe("adicionar site (ADR-032)", () => {
  const ctx = () => ({
    agoraMs: AGORA,
    relaysPermitidos: RELAYS,
    identidades: new Map([[b64(ENTRADA.deviceId), codificarBase64Url(bytes(vetores.identidade.chavePublica))]]),
  });
  const esperado = async () => {
    const { request, hash } = await lerAddRequest(vetores.adicionar.qr, ctx());
    return { sessionId: request.sessionId, hash, origin: request.origin };
  };

  it("aceita o QR do vetor e confere hash, info e resposta", async () => {
    const { request, hash } = await lerAddRequest(vetores.adicionar.qr, ctx());
    expect(hex(hash)).toBe(vetores.adicionar.requestHash);
    expect(hex(infoAdicionar(request.sessionId, request.origin, hash))).toBe(vetores.adicionar.info);
    expect(lerAddResponse(enc(vetores.adicionar.response), await esperado()).status).toBe("salvo");
  });

  it("info de adicionar difere da de login para os mesmos dados", () => {
    const h = new Uint8Array(32);
    expect(hex(infoAdicionar("s", "https://exemplo.test", h))).not.toBe(hex(infoLogin("s", "https://exemplo.test", h)));
  });

  it("recusa sem assinatura, deviceId desconhecido, expirado e assinatura adulterada", async () => {
    const [req, sig] = vetores.adicionar.qr.split(".") as [string, string];
    await expect(lerAddRequest(req, ctx())).rejects.toMatchObject({ causa: "formato" });
    await expect(lerAddRequest(`${req}.`, ctx())).rejects.toThrow(ErroProtocolo);
    await expect(lerAddRequest(`${req}.${sig}`, { ...ctx(), identidades: new Map() })).rejects.toMatchObject({
      causa: "dispositivo_desconhecido",
    });
    await expect(
      lerAddRequest(`${req}.${sig}`, { ...ctx(), agoraMs: ENTRADA.expiraEmAdicionar }),
    ).rejects.toMatchObject({ causa: "expirado" });
    const adulterada = codificarBase64Url(bytes(vetores.adicionar.assinatura).map((b, i) => (i === 0 ? b ^ 1 : b)));
    await expect(lerAddRequest(`${req}.${adulterada}`, ctx())).rejects.toMatchObject({ causa: "assinatura" });
  });

  it("assinatura de login não vale como pedido de adicionar, nem o contrário", async () => {
    const { privada } = await identidade();
    const reqA = enc(vetores.adicionar.request);
    const comAssinaturaDeLogin = qrAdicionar(reqA, await assinarLoginRequest(privada, reqA));
    await expect(lerAddRequest(comAssinaturaDeLogin, ctx())).rejects.toMatchObject({ causa: "assinatura" });
    // QR de login lido como adicionar: o tipo já recusa
    await expect(lerAddRequest(vetores.login.qr, ctx())).rejects.toMatchObject({ causa: "tipo" });
    await expect(lerLoginRequest(vetores.adicionar.qr, ctx())).rejects.toMatchObject({ causa: "tipo" });
  });

  it("recusa origin não normalizada, http e relay fora da allowlist", async () => {
    const { privada } = await identidade();
    const base = JSON.parse(vetores.adicionar.request);
    const assinado = async (o: object) => {
      const req = enc(JSON.stringify(o));
      return qrAdicionar(req, await assinarAddRequest(privada, req));
    };
    for (const origin of ["https://EXEMPLO.test", "https://exemplo.test/login", "http://exemplo.test"]) {
      await expect(lerAddRequest(await assinado({ ...base, origin }), ctx())).rejects.toMatchObject({
        causa: "origem",
      });
    }
    await expect(lerAddRequest(vetores.adicionar.qr, { ...ctx(), relaysPermitidos: ["outro"] })).rejects.toMatchObject({
      causa: "relay",
    });
    await expect(lerAddRequest(await assinado({ ...base, extra: 1 }), ctx())).rejects.toMatchObject({
      causa: "campos",
    });
  });

  it("a resposta recusa outra sessão, outro hash, outra origem e status diferente", async () => {
    const e = await esperado();
    const resp = enc(vetores.adicionar.response);
    expect(() => lerAddResponse(resp, { ...e, sessionId: "outra" })).toThrow(ErroProtocolo);
    expect(() => lerAddResponse(resp, { ...e, hash: new Uint8Array(32) })).toThrow(ErroProtocolo);
    expect(() => lerAddResponse(resp, { ...e, origin: "https://mal.test" })).toThrow(ErroProtocolo);
    const outroStatus = enc(vetores.adicionar.response.replace('"salvo"', '"recusado"'));
    expect(() => lerAddResponse(outroStatus, e)).toThrow(expect.objectContaining({ causa: "status" }));
    // resposta de login não passa por resposta de adicionar
    expect(() => lerAddResponse(enc(vetores.login.response), e)).toThrow(ErroProtocolo);
  });

  it("nem o request nem a resposta carregam segredo", () => {
    for (const t of [vetores.adicionar.request, vetores.adicionar.response]) {
      expect(t).not.toMatch(/password|senha|fields|username/i);
    }
  });
});

describe("login avulso (ADR-030)", () => {
  const ctx = { agoraMs: AGORA, relaysPermitidos: RELAYS, origemAba: ENTRADA.origem };
  const assinado = () => ({
    agoraMs: AGORA,
    relaysPermitidos: RELAYS,
    identidades: new Map([[b64(ENTRADA.deviceId), codificarBase64Url(bytes(vetores.identidade.chavePublica))]]),
  });

  it("aceita o QR do vetor e confere hash, info e resposta", async () => {
    const { request, hash } = await lerLoginAvulsoRequest(vetores.loginAvulso.qr, ctx);
    expect(hex(hash)).toBe(vetores.loginAvulso.requestHash);
    expect(hex(infoLoginAvulso(request.sessionId, request.origin, hash))).toBe(vetores.loginAvulso.info);
    const resp = lerLoginResponse(enc(vetores.loginAvulso.response), {
      sessionId: request.sessionId,
      hash,
      origin: request.origin,
      requestedFields: request.requestedFields,
    });
    expect(resp.fields.password).toBe("senha-ficticia-nao-real");
  });

  it("info avulso difere da de login assinado e da de adicionar", () => {
    const h = new Uint8Array(32);
    const o = "https://exemplo.test";
    expect(hex(infoLoginAvulso("s", o, h))).not.toBe(hex(infoLogin("s", o, h)));
    expect(hex(infoLoginAvulso("s", o, h))).not.toBe(hex(infoAdicionar("s", o, h)));
  });

  it("o leitor assinado nunca aceita o QR avulso", async () => {
    await expect(lerLoginRequest(vetores.loginAvulso.qr, assinado())).rejects.toMatchObject({ causa: "formato" });
    await expect(lerAddRequest(vetores.loginAvulso.qr, assinado())).rejects.toMatchObject({ causa: "formato" });
    // avulso com uma assinatura válida colada: o tipo não é login_request
    const { privada } = await identidade();
    const req = enc(vetores.loginAvulso.request);
    await expect(lerLoginRequest(qrLogin(req, await assinarLoginRequest(privada, req)), assinado())).rejects.toThrow(
      ErroProtocolo,
    );
  });

  it("login assinado sem a assinatura não passa como avulso", async () => {
    const [req] = vetores.login.qr.split(".") as [string];
    await expect(lerLoginAvulsoRequest(req, ctx)).rejects.toMatchObject({ causa: "tipo" });
    await expect(lerLoginAvulsoRequest(vetores.login.qr, ctx)).rejects.toMatchObject({ causa: "formato" });
    await expect(lerLoginAvulsoRequest(vetores.adicionar.qr, ctx)).rejects.toMatchObject({ causa: "formato" });
    await expect(lerLoginAvulsoRequest(vetores.pareamento.qr, ctx)).rejects.toMatchObject({ causa: "tipo" });
    // tirar o deviceId do assinado também não serve: o tipo continua login_request
    const semDevice = JSON.parse(vetores.login.request);
    delete semDevice.deviceId;
    await expect(lerLoginAvulsoRequest(qrLoginAvulso(enc(JSON.stringify(semDevice))), ctx)).rejects.toMatchObject({
      causa: "tipo",
    });
  });

  it("recusa campo extra (deviceId), expirado, relay fora da allowlist, origem diferente e não canônica", async () => {
    const base = JSON.parse(vetores.loginAvulso.request);
    const q = (o: object) => qrLoginAvulso(enc(JSON.stringify(o)));
    await expect(lerLoginAvulsoRequest(q({ ...base, deviceId: b64(ENTRADA.deviceId) }), ctx)).rejects.toMatchObject({
      causa: "campos",
    });
    await expect(
      lerLoginAvulsoRequest(vetores.loginAvulso.qr, { ...ctx, agoraMs: ENTRADA.expiraEmAvulso }),
    ).rejects.toMatchObject({ causa: "expirado" });
    await expect(
      lerLoginAvulsoRequest(vetores.loginAvulso.qr, { ...ctx, relaysPermitidos: ["outro"] }),
    ).rejects.toMatchObject({ causa: "relay" });
    await expect(
      lerLoginAvulsoRequest(vetores.loginAvulso.qr, { ...ctx, origemAba: "https://mal.test" }),
    ).rejects.toMatchObject({ causa: "origem" });
    await expect(lerLoginAvulsoRequest(q({ ...base, origin: "http://exemplo.test" }), ctx)).rejects.toMatchObject({
      causa: "origem",
    });
    await expect(lerLoginAvulsoRequest(q({ ...base, requestedFields: [] }), ctx)).rejects.toMatchObject({
      causa: "campo",
    });
  });

  it("fuzz: qualquer entrada só gera ErroProtocolo", async () => {
    let semente = 7;
    const rnd = () => (semente = (semente * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff;
    const alfabeto = 'AZaz09-_.{}":,';
    for (let i = 0; i < 300; i++) {
      const lixo = Array.from(
        { length: Math.floor(rnd() * 80) },
        () => alfabeto[Math.floor(rnd() * alfabeto.length)],
      ).join("");
      await lerLoginAvulsoRequest(lixo, ctx).then(
        () => expect.unreachable(),
        (e) => expect(e).toBeInstanceOf(ErroProtocolo),
      );
    }
  });
});
