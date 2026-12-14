import {
  ServicoCriptografia,
  codificarBase64Url,
  codigoPareamento,
  decodificarBase64Url,
  infoAdicionar,
  infoLogin,
  infoLoginAvulso,
  infoPareamento,
  lerAddRequest,
  lerLoginAvulsoRequest,
  lerLoginRequest,
  lerPairingRequest,
  montarAddResponse,
  montarLoginResponse,
  montarPairingResponse,
} from "@cofre/protocol";
import { describe, expect, it, vi } from "vitest";
import type { AlvoAba, PortaAbaInterface, ResultadoPreenchimento, SituacaoAba } from "../lib/alvo";
import type { ArmazemInterface } from "../lib/armazem.interface";
import { gravarEnvioAutomatico, lerPareamento, obterIdentidade } from "../lib/identidade.service";
import type { EnvelopeRelay, RelayInterface, StatusSessao } from "../lib/relay.interface";
import { ErroSessao, INTERVALO_SEGUNDA_ETAPA_MS, PRAZO_SEGUNDA_ETAPA_MS, ServicoSessoes } from "../lib/sessao.service";

const RELAY = "relay-teste";
const ORIGEM = "https://exemplo.test";
const cripto = new ServicoCriptografia();
const b64 = codificarBase64Url;

class ArmazemFalso implements ArmazemInterface {
  m = new Map<string, unknown>();
  async ler<T>(c: string) {
    return this.m.get(c) as T | undefined;
  }
  async gravar(c: string, v: unknown) {
    this.m.set(c, v);
  }
  async apagar(c: string) {
    this.m.delete(c);
  }
}

class RelayFalso implements RelayInterface {
  sessoes = new Map<
    string,
    { status: StatusSessao; envelope?: EnvelopeRelay; ouvintes: Set<(s: StatusSessao) => void> }
  >();
  reivindicacoes = 0;
  /** simula outro cliente que reivindicou o envelope antes */
  rival = false;
  canceladas: string[] = [];
  async criar(sessionId: string) {
    this.sessoes.set(sessionId, { status: "pending", ouvintes: new Set() });
    return true;
  }
  observar(sessionId: string, _t: string, aoMudar: (s: StatusSessao | null) => void) {
    const s = this.sessoes.get(sessionId)!;
    s.ouvintes.add(aoMudar);
    queueMicrotask(() => aoMudar(s.status));
    // como o ConvexClient: desinscrever duas vezes lança (removeSubscriber de query que já saiu)
    let ativo = true;
    return () => {
      if (!ativo) throw new TypeError("desinscrição duplicada");
      ativo = false;
      s.ouvintes.delete(aoMudar);
    };
  }
  async reivindicar(sessionId: string) {
    this.reivindicacoes++;
    const s = this.sessoes.get(sessionId);
    if (this.rival || !s?.envelope || s.status !== "authorized") return null;
    const e = s.envelope;
    s.envelope = undefined;
    s.status = "consumed";
    return e;
  }
  async cancelar(sessionId: string) {
    this.canceladas.push(sessionId);
  }
  /** Lado do celular (writer): deposita o envelope e avisa quem observa. */
  autorizar(sessionId: string, envelope: EnvelopeRelay) {
    const s = this.sessoes.get(sessionId)!;
    s.envelope = envelope;
    s.status = "authorized";
    s.ouvintes.forEach((f) => f("authorized"));
  }
  /** #44.2: o celular recusou e cancelou a sessão no relay (writer). */
  recusar(sessionId: string) {
    const s = this.sessoes.get(sessionId)!;
    s.status = "cancelled";
    s.ouvintes.forEach((f) => f("cancelled"));
  }
}

class PortaFalsa implements PortaAbaInterface {
  atual: SituacaoAba | null;
  preenchidos: Record<string, string>[] = [];
  envios: boolean[] = [];
  aceitar = true;
  /** sem campo de senha visível: a página só escreve o usuário (#49) */
  soUsuario = false;
  alvosPreenchidos: AlvoAba[] = [];
  /** O que a página faria ao decidir o envio (decidirEnvio roda na página). */
  enviaria = true;
  constructor(public alvo: AlvoAba) {
    this.atual = { tabId: alvo.tabId, frameId: 0, documentId: alvo.documentId, origin: alvo.origin };
  }
  async situacaoAtual() {
    return this.atual;
  }
  async preencher(a: AlvoAba, campos: Record<string, string>, enviar: boolean): Promise<ResultadoPreenchimento> {
    const nada: ResultadoPreenchimento = { etapa: "nada", enviou: false };
    if (!this.aceitar) return nada;
    if (this.soUsuario && campos.username === undefined) return nada;
    this.preenchidos.push(this.soUsuario ? { username: campos.username! } : campos);
    this.alvosPreenchidos.push(a);
    this.envios.push(enviar);
    return { etapa: this.soUsuario ? "so_usuario" : "completo", enviou: enviar && this.enviaria };
  }
}

const alvo: AlvoAba = { tabId: 7, frameId: 0, documentId: "doc-1", origin: ORIGEM };

function montar(armazem = new ArmazemFalso(), relay = new RelayFalso(), porta = new PortaFalsa(alvo)) {
  let n = 0;
  // aleatório determinístico, só de teste
  const aleatorio = (t: number) => new Uint8Array(t).fill(++n);
  const servico = () => new ServicoSessoes({ relay, cripto, armazem, porta, relayId: RELAY, aleatorio });
  return { armazem, relay, porta, servico, s: servico() };
}

const celular = { deviceId: new Uint8Array(16).fill(9), nonce: new Uint8Array(32).fill(5) };

/** Celular fictício: lê o QR, sela a resposta e a deposita no relay. Devolve o código que ele mostraria. */
async function parearComCelular(ctx: ReturnType<typeof montar>) {
  const { sessionId, qr } = await ctx.s.iniciarPareamento();
  const { request, hash } = await lerPairingRequest(qr, Date.now(), [RELAY]);
  const resposta = montarPairingResponse({
    sessionId,
    requestHash: b64(hash),
    deviceId: b64(celular.deviceId),
    deviceName: "Celular de teste",
    nonceMobile: b64(celular.nonce),
  });
  const env = await cripto.selar(
    decodificarBase64Url(request.extensionPublicKey, 32),
    infoPareamento(sessionId, hash),
    resposta,
  );
  ctx.relay.autorizar(sessionId, { encapsulatedKey: b64(env.chaveEncapsulada), ciphertext: b64(env.textoCifrado) });
  const { codigo, deviceName } = await ctx.s.aguardarPareamento(sessionId);
  expect(deviceName).toBe("Celular de teste");
  expect(codigo).toBe(await codigoPareamento(hash, celular.deviceId, celular.nonce));
  await ctx.s.confirmarPareamento(sessionId);
}

/** Celular fictício respondendo um login: `origem` e `campos` permitem simular uma resposta adulterada. */
async function responderLogin(
  ctx: ReturnType<typeof montar>,
  qr: string,
  sessionId: string,
  o: {
    origemNaResposta?: string;
    origemNoInfo?: string;
    campos?: Record<string, string>;
    sessionIdEnvelope?: string;
  } = {},
) {
  const identidade = await obterIdentidade(ctx.armazem);
  const { request, hash } = await lerLoginRequest(qr, {
    agoraMs: Date.now(),
    relaysPermitidos: [RELAY],
    identidades: new Map([[b64(celular.deviceId), identidade.chavePublica]]),
    origemAba: ORIGEM,
  });
  const resposta = montarLoginResponse({
    sessionId,
    requestHash: b64(hash),
    origin: o.origemNaResposta ?? request.origin,
    fields: o.campos ?? { username: "usuario@exemplo.test", password: "senha-ficticia-123" },
  });
  const env = await cripto.selar(
    decodificarBase64Url(request.extensionPublicKey, 32),
    infoLogin(sessionId, o.origemNoInfo ?? request.origin, hash),
    resposta,
  );
  const e = { encapsulatedKey: b64(env.chaveEncapsulada), ciphertext: b64(env.textoCifrado) };
  ctx.relay.autorizar(o.sessionIdEnvelope ?? sessionId, e);
  return e;
}

const campos = ["username", "password"];

describe("identidade", () => {
  it("a chave privada Ed25519 não é exportável", async () => {
    const id = await obterIdentidade(new ArmazemFalso());
    expect(id.privada.extractable).toBe(false);
    await expect(crypto.subtle.exportKey("pkcs8", id.privada)).rejects.toThrow();
    await expect(crypto.subtle.exportKey("raw", id.privada)).rejects.toThrow();
    expect(decodificarBase64Url(id.chavePublica, 32)).toHaveLength(32);
  });

  it("reaproveita a mesma identidade", async () => {
    const a = new ArmazemFalso();
    expect((await obterIdentidade(a)).chavePublica).toBe((await obterIdentidade(a)).chavePublica);
  });
});

describe("pareamento", () => {
  it("só grava o deviceId depois da confirmação do usuário", async () => {
    const ctx = montar();
    const { sessionId, qr } = await ctx.s.iniciarPareamento();
    const { request, hash } = await lerPairingRequest(qr, Date.now(), [RELAY]);
    const r = montarPairingResponse({
      sessionId,
      requestHash: b64(hash),
      deviceId: b64(celular.deviceId),
      deviceName: "Celular de teste",
      nonceMobile: b64(celular.nonce),
    });
    const env = await cripto.selar(
      decodificarBase64Url(request.extensionPublicKey, 32),
      infoPareamento(sessionId, hash),
      r,
    );
    ctx.relay.autorizar(sessionId, { encapsulatedKey: b64(env.chaveEncapsulada), ciphertext: b64(env.textoCifrado) });
    await ctx.s.aguardarPareamento(sessionId);
    expect(await lerPareamento(ctx.armazem)).toBeUndefined();
    await ctx.s.confirmarPareamento(sessionId);
    expect(await lerPareamento(ctx.armazem)).toEqual({ deviceId: b64(celular.deviceId) });
  });

  it("login sem pareamento é recusado", async () => {
    const ctx = montar();
    await expect(ctx.s.iniciarLogin(alvo, campos)).rejects.toMatchObject({ causa: "nao_pareado" });
  });
});

describe("gate F4: login", () => {
  async function login() {
    const ctx = montar();
    await parearComCelular(ctx);
    const { sessionId, qr } = await ctx.s.iniciarLogin(alvo, campos);
    return { ctx, sessionId, qr };
  }

  it("preenche quando tudo confere", async () => {
    const { ctx, sessionId, qr } = await login();
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderLogin(ctx, qr, sessionId);
    expect(await espera).toEqual({ etapa: "pronto", enviou: true });
    expect(ctx.porta.preenchidos).toEqual([{ username: "usuario@exemplo.test", password: "senha-ficticia-123" }]);
    expect(ctx.porta.envios).toEqual([true]);
  });

  it("ADR-031: com o envio desligado, só preenche", async () => {
    const { ctx, sessionId, qr } = await login();
    await gravarEnvioAutomatico(ctx.armazem, false);
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderLogin(ctx, qr, sessionId);
    expect(await espera).toEqual({ etapa: "pronto", enviou: false });
    expect(ctx.porta.envios).toEqual([false]);
  });

  it("ADR-031: a página que recusa o envio devolve enviou=false", async () => {
    const { ctx, sessionId, qr } = await login();
    ctx.porta.enviaria = false;
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderLogin(ctx, qr, sessionId);
    expect(await espera).toEqual({ etapa: "pronto", enviou: false });
  });

  it("ADR-031: um login novo na mesma aba cancela o anterior", async () => {
    const { ctx, sessionId } = await login();
    const antiga = ctx.s.aguardarLogin(sessionId).catch((e: unknown) => e);
    const nova = await ctx.s.iniciarLogin(alvo, campos);
    expect(nova.sessionId).not.toBe(sessionId);
    expect(ctx.relay.canceladas).toContain(sessionId);
    expect(await antiga).toBeInstanceOf(ErroSessao);
  });

  it("origem: resposta com outra origem não preenche", async () => {
    for (const o of [{ origemNaResposta: "https://atacante.test" }, { origemNoInfo: "https://atacante.test" }]) {
      const { ctx, sessionId, qr } = await login();
      const espera = ctx.s.aguardarLogin(sessionId);
      const rejeitada = expect(espera).rejects.toBeInstanceOf(Error);
      await responderLogin(ctx, qr, sessionId, o);
      await rejeitada;
      expect(ctx.porta.preenchidos).toEqual([]);
    }
  });

  it("origem: aba que navegou para outra origem, outro documento ou sumiu não é preenchida", async () => {
    const situacoes: (SituacaoAba | null)[] = [
      { tabId: 7, frameId: 0, documentId: "doc-1", origin: "https://atacante.test" },
      { tabId: 7, frameId: 0, documentId: "doc-2", origin: ORIGEM },
      { tabId: 8, frameId: 0, documentId: "doc-1", origin: ORIGEM },
      { tabId: 7, frameId: 3, documentId: "doc-1", origin: ORIGEM },
      null,
    ];
    for (const atual of situacoes) {
      const { ctx, sessionId, qr } = await login();
      ctx.porta.atual = atual;
      const espera = ctx.s.aguardarLogin(sessionId);
      const rejeitada = expect(espera).rejects.toMatchObject({ causa: "alvo" });
      await responderLogin(ctx, qr, sessionId);
      await rejeitada;
      expect(ctx.porta.preenchidos).toEqual([]);
    }
  });

  it("origem: a página recusando (origem mudou entre a checagem e a escrita) vira erro", async () => {
    const { ctx, sessionId, qr } = await login();
    ctx.porta.aceitar = false;
    const espera = ctx.s.aguardarLogin(sessionId);
    const rejeitada = expect(espera).rejects.toMatchObject({ causa: "preenchimento" });
    await responderLogin(ctx, qr, sessionId);
    await rejeitada;
  });

  it("campo não pedido na resposta é recusado", async () => {
    const { ctx, sessionId, qr } = await login();
    const espera = ctx.s.aguardarLogin(sessionId);
    const rejeitada = expect(espera).rejects.toBeInstanceOf(Error);
    await responderLogin(ctx, qr, sessionId, { campos: { username: "a", password: "b", cartao: "4111" } });
    await rejeitada;
    expect(ctx.porta.preenchidos).toEqual([]);
  });

  it("replay: envelope de outra sessão não abre", async () => {
    const { ctx, sessionId, qr } = await login();
    const outra = await ctx.s.iniciarLogin(alvo, campos);
    const espera = ctx.s.aguardarLogin(outra.sessionId);
    const rejeitada = expect(espera).rejects.toMatchObject({ causa: "envelope" });
    // resposta legítima da sessão A, copiada para o relay da sessão B
    const eA = await responderLogin(ctx, qr, sessionId);
    ctx.relay.autorizar(outra.sessionId, eA);
    await rejeitada;
    expect(ctx.porta.preenchidos).toEqual([]);
  });

  it("replay: segunda leitura da mesma sessão falha e não preenche de novo", async () => {
    const { ctx, sessionId, qr } = await login();
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderLogin(ctx, qr, sessionId);
    await espera;
    await expect(ctx.s.aguardarLogin(sessionId)).rejects.toMatchObject({ causa: "sessao_perdida" });
    expect(ctx.porta.preenchidos).toHaveLength(1);
  });

  it("claim concorrente: duas esperas na mesma sessão, uma só preenche", async () => {
    const { ctx, sessionId, qr } = await login();
    const antes = ctx.relay.reivindicacoes;
    const a = ctx.s.aguardarLogin(sessionId);
    const b = ctx.s.aguardarLogin(sessionId);
    const rb = expect(b).rejects.toMatchObject({ causa: "ja_reivindicada" });
    await responderLogin(ctx, qr, sessionId);
    await Promise.all([a, rb]);
    expect(ctx.porta.preenchidos).toHaveLength(1);
    expect(ctx.relay.reivindicacoes - antes).toBe(1);
  });

  it("claim concorrente: relay já entregou o envelope a outro leitor", async () => {
    const { ctx, sessionId, qr } = await login();
    const espera = ctx.s.aguardarLogin(sessionId);
    const rejeitada = expect(espera).rejects.toMatchObject({ causa: "ja_reivindicada" });
    ctx.relay.rival = true;
    await responderLogin(ctx, qr, sessionId);
    await rejeitada;
    expect(ctx.porta.preenchidos).toEqual([]);
  });

  it("suspensão do worker: a sessão em memória some e o login recomeça", async () => {
    const { ctx, sessionId, qr } = await login();
    const novo = ctx.servico(); // worker reiniciado: mesmo armazém, nenhuma chave efêmera
    await expect(novo.aguardarLogin(sessionId)).rejects.toMatchObject({ causa: "sessao_perdida" });
    await responderLogin(ctx, qr, sessionId);
    expect(ctx.porta.preenchidos).toEqual([]);
    // o pareamento sobrevive (IndexedDB) e um login novo funciona
    const nova = await novo.iniciarLogin(alvo, campos);
    expect(nova.sessionId).not.toBe(sessionId);
  });

  it("onSuspend cancela as sessões pendentes no relay", async () => {
    const { ctx, sessionId } = await login();
    await ctx.s.cancelarTodas();
    expect(ctx.relay.canceladas).toContain(sessionId);
    await expect(ctx.s.aguardarLogin(sessionId)).rejects.toBeInstanceOf(ErroSessao);
  });

  it("sessão expirada não reivindica", async () => {
    const ctx = montar();
    await parearComCelular(ctx);
    let agora = Date.now();
    const s = new ServicoSessoes({
      relay: ctx.relay,
      cripto,
      armazem: ctx.armazem,
      porta: ctx.porta,
      relayId: RELAY,
      agora: () => agora,
    });
    const { sessionId, qr } = await s.iniciarLogin(alvo, campos);
    const espera = s.aguardarLogin(sessionId);
    const rejeitada = expect(espera).rejects.toMatchObject({ causa: "expirado" });
    agora += 121_000;
    const antes = ctx.relay.reivindicacoes;
    await responderLogin(ctx, qr, sessionId);
    await rejeitada;
    expect(ctx.relay.reivindicacoes).toBe(antes);
  });

  it("timer local: expira mesmo se a subscription nunca entregar 'expired'", async () => {
    vi.useFakeTimers();
    try {
      const ctx = montar();
      await parearComCelular(ctx);
      const { sessionId } = await ctx.s.iniciarLogin(alvo, campos);
      const espera = ctx.s.aguardarLogin(sessionId);
      const rejeitada = expect(espera).rejects.toMatchObject({ causa: "expirado" });
      await vi.advanceTimersByTimeAsync(119_000);
      expect(ctx.relay.canceladas).not.toContain(sessionId);
      await vi.advanceTimersByTimeAsync(2_000);
      await rejeitada;
      expect(ctx.relay.canceladas).toContain(sessionId);
      expect(ctx.porta.preenchidos).toEqual([]);
    } finally {
      vi.useRealTimers();
    }
  });
});

describe("#49: login em duas etapas", () => {
  const descansar = () => new Promise<void>((r) => setTimeout(r, 0));

  /** Serviço com relógio e espera manuais: `passo()` libera uma volta do laço da segunda etapa. */
  async function duasEtapas() {
    const ctx = montar();
    ctx.porta.soUsuario = true;
    let agora = Date.now();
    const fila: (() => void)[] = [];
    ctx.s = new ServicoSessoes({
      relay: ctx.relay,
      cripto,
      armazem: ctx.armazem,
      porta: ctx.porta,
      relayId: RELAY,
      agora: () => agora,
      esperar: (ms) => new Promise((r) => fila.push(() => ((agora += ms), r()))),
    });
    await parearComCelular(ctx);
    const { sessionId, qr } = await ctx.s.iniciarLogin(alvo, campos);
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderLogin(ctx, qr, sessionId);
    const etapa = await espera;
    const passo = async () => {
      await descansar();
      fila.shift()?.();
      await descansar();
    };
    /** a próxima tela, já com o campo de senha */
    const telaDaSenha = (mudar: Partial<SituacaoAba> = {}) => {
      ctx.porta.soUsuario = false;
      ctx.porta.atual = { tabId: alvo.tabId, frameId: 0, documentId: "doc-2", origin: ORIGEM, ...mudar };
    };
    return { ctx, etapa, passo, fila, telaDaSenha };
  }

  it("preenche o usuário, e a senha sozinha na próxima tela da mesma origem", async () => {
    const { ctx, etapa, passo, fila, telaDaSenha } = await duasEtapas();
    expect(etapa).toEqual({ etapa: "senha", enviou: true });
    expect(ctx.porta.preenchidos).toEqual([{ username: "usuario@exemplo.test" }]);
    await passo(); // ainda na tela do usuário: não há campo de senha
    expect(ctx.porta.preenchidos).toHaveLength(1);
    telaDaSenha();
    await passo();
    expect(ctx.porta.preenchidos[1]).toEqual({ password: "senha-ficticia-123" });
    expect(ctx.porta.alvosPreenchidos[1]?.documentId).toBe("doc-2");
    expect(ctx.porta.envios).toEqual([true, true]); // avançou a primeira tela e envia a senha
    await passo();
    expect(fila).toHaveLength(0);
    expect(ctx.porta.preenchidos).toHaveLength(2);
  });

  it("outra origem, outra aba ou subframe encerra sem preencher a senha", async () => {
    for (const mudar of [{ origin: "https://atacante.test" }, { tabId: 99 }, { frameId: 3 }]) {
      const { ctx, passo, fila, telaDaSenha } = await duasEtapas();
      telaDaSenha(mudar);
      await passo();
      telaDaSenha();
      await passo();
      expect(fila).toHaveLength(0);
      expect(ctx.porta.preenchidos).toHaveLength(1);
    }
  });

  it("aba sem acesso continua tentando até o prazo e depois desiste", async () => {
    const { ctx, passo, fila, telaDaSenha } = await duasEtapas();
    ctx.porta.atual = null;
    for (let i = 0; i < PRAZO_SEGUNDA_ETAPA_MS / INTERVALO_SEGUNDA_ETAPA_MS; i++) await passo();
    telaDaSenha();
    await passo();
    expect(fila).toHaveLength(0);
    expect(ctx.porta.preenchidos).toHaveLength(1);
  });

  it("cancelarTodas e um login novo na mesma aba descartam a senha guardada", async () => {
    for (const parar of [
      (ctx: ReturnType<typeof montar>) => ctx.s.cancelarTodas(),
      (ctx: ReturnType<typeof montar>) => ctx.s.iniciarLogin(alvo, campos),
    ]) {
      const { ctx, passo, telaDaSenha } = await duasEtapas();
      await parar(ctx);
      telaDaSenha();
      await passo();
      await passo();
      expect(ctx.porta.preenchidos).toHaveLength(1);
    }
  });

  it("resposta só com usuário termina na primeira tela", async () => {
    const ctx = montar();
    ctx.porta.soUsuario = true;
    await parearComCelular(ctx);
    const { sessionId, qr } = await ctx.s.iniciarLogin(alvo, ["username"]);
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderLogin(ctx, qr, sessionId, { campos: { username: "usuario@exemplo.test" } });
    expect(await espera).toEqual({ etapa: "pronto", enviou: true });
  });
});

/** Celular fictício confirmando que salvou: só sessão, hash e origem, sem segredo. */
async function responderAdicionar(
  ctx: ReturnType<typeof montar>,
  qr: string,
  sessionId: string,
  o: { origemNaResposta?: string; origemNoInfo?: string; hashErrado?: boolean } = {},
) {
  const identidade = await obterIdentidade(ctx.armazem);
  const { request, hash } = await lerAddRequest(qr, {
    agoraMs: Date.now(),
    relaysPermitidos: [RELAY],
    identidades: new Map([[b64(celular.deviceId), identidade.chavePublica]]),
  });
  const h = o.hashErrado ? new Uint8Array(32).fill(1) : hash;
  const resposta = montarAddResponse({ sessionId, requestHash: b64(h), origin: o.origemNaResposta ?? request.origin });
  const env = await cripto.selar(
    decodificarBase64Url(request.extensionPublicKey, 32),
    infoAdicionar(sessionId, o.origemNoInfo ?? request.origin, h),
    resposta,
  );
  const e = { encapsulatedKey: b64(env.chaveEncapsulada), ciphertext: b64(env.textoCifrado) };
  ctx.relay.autorizar(sessionId, e);
  return { e, request };
}

describe("ADR-032: adicionar site", () => {
  async function adicionar() {
    const ctx = montar();
    await parearComCelular(ctx);
    const { sessionId, qr, origem } = await ctx.s.iniciarAdicionar(ORIGEM + "/entrar?x=1");
    return { ctx, sessionId, qr, origem };
  }

  it("confirma quando o celular salvou, e o pedido leva a origem canônica e o deviceId pareado", async () => {
    const { ctx, sessionId, qr, origem } = await adicionar();
    expect(origem).toBe(ORIGEM);
    const espera = ctx.s.aguardarAdicionar(sessionId);
    const { request } = await responderAdicionar(ctx, qr, sessionId);
    await espera;
    expect(request.origin).toBe(ORIGEM);
    expect(request.deviceId).toBe(b64(celular.deviceId));
    expect(ctx.porta.preenchidos).toEqual([]);
  });

  it("sem pareamento é recusado", async () => {
    const ctx = montar();
    await expect(ctx.s.iniciarAdicionar(ORIGEM)).rejects.toMatchObject({ causa: "nao_pareado" });
  });

  it("só https: http e páginas internas são recusados antes de abrir sessão", async () => {
    const ctx = montar();
    await parearComCelular(ctx);
    const antes = ctx.relay.reivindicacoes;
    for (const u of ["http://exemplo.test", "chrome://extensions", "file:///c:/x.html"])
      await expect(ctx.s.iniciarAdicionar(u)).rejects.toMatchObject({ causa: "origem" });
    expect(ctx.relay.reivindicacoes).toBe(antes);
  });

  it("resposta com outra origem ou outro hash é recusada", async () => {
    for (const o of [
      { origemNaResposta: "https://atacante.test" },
      { origemNoInfo: "https://atacante.test" },
      { hashErrado: true },
    ]) {
      const { ctx, sessionId, qr } = await adicionar();
      const espera = ctx.s.aguardarAdicionar(sessionId);
      const rejeitada = expect(espera).rejects.toBeInstanceOf(Error);
      await responderAdicionar(ctx, qr, sessionId, o);
      await rejeitada;
    }
  });

  it("replay: a confirmação vale uma vez só", async () => {
    const { ctx, sessionId, qr } = await adicionar();
    const espera = ctx.s.aguardarAdicionar(sessionId);
    await responderAdicionar(ctx, qr, sessionId);
    await espera;
    await expect(ctx.s.aguardarAdicionar(sessionId)).rejects.toMatchObject({ causa: "sessao_perdida" });
  });

  it("replay: confirmação de outra sessão não abre", async () => {
    const { ctx, sessionId, qr } = await adicionar();
    const outra = await ctx.s.iniciarAdicionar(ORIGEM);
    const espera = ctx.s.aguardarAdicionar(outra.sessionId);
    const rejeitada = expect(espera).rejects.toMatchObject({ causa: "envelope" });
    const { e } = await responderAdicionar(ctx, qr, sessionId);
    ctx.relay.autorizar(outra.sessionId, e);
    await rejeitada;
  });

  it("sessão expirada não reivindica", async () => {
    const ctx = montar();
    await parearComCelular(ctx);
    let agora = Date.now();
    const s = new ServicoSessoes({
      relay: ctx.relay,
      cripto,
      armazem: ctx.armazem,
      porta: ctx.porta,
      relayId: RELAY,
      agora: () => agora,
    });
    const { sessionId, qr } = await s.iniciarAdicionar(ORIGEM);
    const espera = s.aguardarAdicionar(sessionId);
    const rejeitada = expect(espera).rejects.toMatchObject({ causa: "expirado" });
    agora += 121_000;
    const antes = ctx.relay.reivindicacoes;
    await responderAdicionar(ctx, qr, sessionId);
    await rejeitada;
    expect(ctx.relay.reivindicacoes).toBe(antes);
  });
});

describe("#44.2: recusa no celular", () => {
  it("status cancelled vira 'cancelada' na hora (popup mostra recusado), sem esperar o prazo", async () => {
    vi.useFakeTimers();
    try {
      const ctx = montar();
      await parearComCelular(ctx);
      const { sessionId } = await ctx.s.iniciarLogin(alvo, campos);
      const espera = ctx.s.aguardarLogin(sessionId);
      const rejeitada = expect(espera).rejects.toMatchObject({ causa: "cancelada" });
      await vi.advanceTimersByTimeAsync(1_000);
      ctx.relay.recusar(sessionId);
      await vi.advanceTimersByTimeAsync(0);
      await rejeitada;
      expect(ctx.porta.preenchidos).toEqual([]);
    } finally {
      vi.useRealTimers();
    }
  });
});

describe("ADR-030: login avulso", () => {
  /** Celular fictício no modo avulso: lê o QR sem assinatura e sela com `infoLoginAvulso` (ou outro info). */
  async function responderAvulso(
    ctx: ReturnType<typeof montar>,
    qr: string,
    sessionId: string,
    o: { info?: typeof infoLogin; hashErrado?: boolean; origemNoInfo?: string } = {},
  ) {
    const { request, hash } = await lerLoginAvulsoRequest(qr, {
      agoraMs: Date.now(),
      relaysPermitidos: [RELAY],
      origemAba: ORIGEM,
    });
    const h = o.hashErrado ? new Uint8Array(32).fill(3) : hash;
    const resposta = montarLoginResponse({
      sessionId,
      requestHash: b64(h),
      origin: request.origin,
      fields: { username: "usuario@exemplo.test", password: "senha-ficticia-123" },
    });
    const env = await cripto.selar(
      decodificarBase64Url(request.extensionPublicKey, 32),
      (o.info ?? infoLoginAvulso)(sessionId, o.origemNoInfo ?? request.origin, h),
      resposta,
    );
    ctx.relay.autorizar(sessionId, { encapsulatedKey: b64(env.chaveEncapsulada), ciphertext: b64(env.textoCifrado) });
  }

  it("funciona sem pareamento e não persiste nada (nem identidade)", async () => {
    const ctx = montar();
    const { sessionId, qr } = await ctx.s.iniciarLoginAvulso(alvo, campos);
    expect(qr).not.toContain(".");
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderAvulso(ctx, qr, sessionId);
    expect(await espera).toEqual({ etapa: "pronto", enviou: false });
    expect(ctx.porta.preenchidos).toEqual([{ username: "usuario@exemplo.test", password: "senha-ficticia-123" }]);
    expect(ctx.armazem.m.size).toBe(0);
  });

  it("pareado e com envio automático ligado: grava nada novo e não envia", async () => {
    const ctx = montar();
    await parearComCelular(ctx);
    await gravarEnvioAutomatico(ctx.armazem, true);
    const antes = new Map(ctx.armazem.m);
    const { sessionId, qr } = await ctx.s.iniciarLoginAvulso(alvo, campos);
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderAvulso(ctx, qr, sessionId);
    expect(await espera).toEqual({ etapa: "pronto", enviou: false });
    expect(ctx.porta.envios).toEqual([false]);
    expect(ctx.armazem.m).toEqual(antes);
  });

  it("duas etapas: avança o e-mail sozinho, mas não envia a senha", async () => {
    const ctx = montar();
    ctx.porta.soUsuario = true;
    const { sessionId, qr } = await ctx.s.iniciarLoginAvulso(alvo, campos);
    const espera = ctx.s.aguardarLogin(sessionId);
    await responderAvulso(ctx, qr, sessionId);
    expect(await espera).toEqual({ etapa: "senha", enviou: true });
    expect(ctx.porta.envios).toEqual([false, true]);
    expect(ctx.porta.preenchidos).toEqual([{ username: "usuario@exemplo.test" }, { username: "usuario@exemplo.test" }]);
  });

  it("resposta selada com info do login assinado, outra origem ou outro hash é recusada", async () => {
    for (const o of [{ info: infoLogin }, { origemNoInfo: "https://atacante.test" }, { hashErrado: true }]) {
      const ctx = montar();
      const { sessionId, qr } = await ctx.s.iniciarLoginAvulso(alvo, campos);
      const espera = ctx.s.aguardarLogin(sessionId);
      const rejeitada = expect(espera).rejects.toBeInstanceOf(Error);
      await responderAvulso(ctx, qr, sessionId, o);
      await rejeitada;
      expect(ctx.porta.preenchidos).toEqual([]);
      expect(ctx.armazem.m.size).toBe(0);
    }
  });

  it("o login assinado não abre resposta selada como avulso", async () => {
    const ctx = montar();
    await parearComCelular(ctx);
    const { sessionId, qr } = await ctx.s.iniciarLogin(alvo, campos);
    const espera = ctx.s.aguardarLogin(sessionId);
    const rejeitada = expect(espera).rejects.toMatchObject({ causa: "envelope" });
    const identidade = await obterIdentidade(ctx.armazem);
    const { request, hash } = await lerLoginRequest(qr, {
      agoraMs: Date.now(),
      relaysPermitidos: [RELAY],
      identidades: new Map([[b64(celular.deviceId), identidade.chavePublica]]),
      origemAba: ORIGEM,
    });
    const resposta = montarLoginResponse({
      sessionId,
      requestHash: b64(hash),
      origin: request.origin,
      fields: { username: "u" },
    });
    const env = await cripto.selar(
      decodificarBase64Url(request.extensionPublicKey, 32),
      infoLoginAvulso(sessionId, request.origin, hash),
      resposta,
    );
    ctx.relay.autorizar(sessionId, { encapsulatedKey: b64(env.chaveEncapsulada), ciphertext: b64(env.textoCifrado) });
    await rejeitada;
  });

  it("'Adicionar ao cofre' continua só pareado", async () => {
    await expect(montar().s.iniciarAdicionar(ORIGEM)).rejects.toMatchObject({ causa: "nao_pareado" });
  });
});
