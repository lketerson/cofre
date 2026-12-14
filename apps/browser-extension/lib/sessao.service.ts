import {
  assinarAddRequest,
  assinarLoginRequest,
  codificarBase64Url,
  codigoPareamento,
  decodificarBase64Url,
  infoAdicionar,
  infoLogin,
  infoLoginAvulso,
  infoPareamento,
  lerAddResponse,
  lerLoginResponse,
  lerPairingResponse,
  montarAddRequest,
  montarLoginAvulsoRequest,
  montarLoginRequest,
  montarPairingRequest,
  normalizarOrigem,
  qrAdicionar,
  qrLogin,
  qrLoginAvulso,
  qrPareamento,
  sha256,
  type ServicoCriptografiaInterface,
} from "@cofre/protocol";
import { alvoContinuaValido, type AlvoAba, type PortaAbaInterface, type ResultadoPreenchimento } from "./alvo";
import type { ArmazemInterface } from "./armazem.interface";
import { gravarPareamento, lerEnvioAutomatico, lerPareamento, obterIdentidade } from "./identidade.service";
import type { RelayInterface } from "./relay.interface";

export type CausaSessao =
  | "nao_pareado"
  | "relay"
  | "sessao_perdida"
  | "expirado"
  | "cancelada"
  | "ja_reivindicada"
  | "envelope"
  | "alvo"
  | "aba"
  | "origem"
  | "preenchimento";

export class ErroSessao extends Error {
  constructor(readonly causa: CausaSessao) {
    super(`sessao: ${causa}`);
    this.name = "ErroSessao";
  }
}

export const PRAZO_SESSAO_MS = 120_000; // igual ao TTL do relay
/** Login em duas etapas (#49, ADR-033): quanto tempo a senha espera a próxima tela, e de quanto em quanto olha. */
export const PRAZO_SEGUNDA_ETAPA_MS = 60_000;
export const INTERVALO_SEGUNDA_ETAPA_MS = 500;

/** `pronto`: preencheu tudo. `senha`: preencheu o usuário; a senha entra na próxima tela da mesma origem. */
export type EtapaLogin = "pronto" | "senha";
export type ResultadoLogin = { etapa: EtapaLogin; enviou: boolean };

export interface DependenciasSessao {
  relay: RelayInterface;
  cripto: ServicoCriptografiaInterface;
  armazem: ArmazemInterface;
  porta: PortaAbaInterface;
  relayId: string;
  agora?: () => number;
  aleatorio?: (n: number) => Uint8Array;
  esperar?: (ms: number) => Promise<void>;
}

/**
 * Estado das sessões só em memória: o service worker pode ser suspenso a qualquer momento e leva junto a chave HPKE
 * efêmera. Uma sessão sem chave não tem como ser aberta; quem chama cancela e cria outra (ADR-028).
 */
interface Pendente {
  sessionId: string;
  readerToken: string;
  privada: Uint8Array;
  hash: Uint8Array;
  expiraEm: number;
  aguardando: boolean;
  desinscrever?: () => void;
  /** Rejeita quem espera o envelope; sem isso, uma sessão cancelada só soltaria a espera no prazo. */
  abortar?: () => void;
  alvo?: AlvoAba;
  campos?: string[];
  pareado?: { deviceId: string };
  /** Login avulso (ADR-030): sem assinatura, info próprio; avança o e-mail, mas nunca envia a senha. */
  avulso?: boolean;
  /** Adicionar site (ADR-032): a origem que o celular tem de devolver. */
  origemAdicionar?: string;
}

export class ServicoSessoes {
  private readonly pendentes = new Map<string, Pendente>();
  private readonly agora: () => number;
  private readonly aleatorio: (n: number) => Uint8Array;
  private readonly esperar: (ms: number) => Promise<void>;
  /** Segundas etapas em andamento, por aba: a função para a espera e solta a senha. */
  private readonly segundasEtapas = new Map<number, () => void>();

  constructor(private readonly d: DependenciasSessao) {
    this.agora = d.agora ?? Date.now;
    this.aleatorio = d.aleatorio ?? ((n) => crypto.getRandomValues(new Uint8Array(n)));
    this.esperar = d.esperar ?? ((ms) => new Promise((r) => setTimeout(r, ms)));
  }

  private token = () => codificarBase64Url(this.aleatorio(32));
  private async hashToken(t: string) {
    return Array.from(await sha256(new TextEncoder().encode(t)), (b) => b.toString(16).padStart(2, "0")).join("");
  }

  private async abrirSessao(sessionId: string, readerToken: string, writerToken: string) {
    const ok = await this.d.relay.criar(
      sessionId,
      await this.hashToken(readerToken),
      await this.hashToken(writerToken),
    );
    if (!ok) throw new ErroSessao("relay");
  }

  /** Pareamento: devolve o QR para a tela; o código só aparece depois de `aguardarPareamento`. */
  async iniciarPareamento(): Promise<{ sessionId: string; qr: string }> {
    const identidade = await obterIdentidade(this.d.armazem);
    const par = await this.d.cripto.gerarParChaves();
    const sessionId = codificarBase64Url(this.aleatorio(16));
    const readerToken = this.token();
    const writerToken = this.token();
    const expiraEm = this.agora() + PRAZO_SESSAO_MS;
    const request = montarPairingRequest({
      sessionId,
      relayId: this.d.relayId,
      extensionPublicKey: codificarBase64Url(par.chavePublica),
      extensionIdentityKey: identidade.chavePublica,
      writerToken,
      expiresAt: expiraEm,
    });
    await this.abrirSessao(sessionId, readerToken, writerToken);
    this.pendentes.set(sessionId, {
      sessionId,
      readerToken,
      privada: par.chavePrivada,
      hash: await sha256(request),
      expiraEm,
      aguardando: false,
    });
    return { sessionId, qr: qrPareamento(request) };
  }

  async aguardarPareamento(sessionId: string): Promise<{ codigo: string; deviceName: string }> {
    const p = this.obter(sessionId);
    const texto = await this.esperarEnvelope(p, infoPareamento(sessionId, p.hash));
    try {
      const r = lerPairingResponse(texto, { sessionId, hash: p.hash });
      p.pareado = { deviceId: r.deviceId };
      p.privada.fill(0); // a chave efêmera já cumpriu o papel
      const codigo = await codigoPareamento(
        p.hash,
        decodificarBase64Url(r.deviceId, 16),
        decodificarBase64Url(r.nonceMobile, 32),
      );
      return { codigo, deviceName: r.deviceName };
    } catch (e) {
      this.encerrar(p);
      throw e;
    }
  }

  /** O usuário digitou o código no celular e clicou "o celular confirmou". */
  async confirmarPareamento(sessionId: string): Promise<void> {
    const p = this.obter(sessionId);
    if (!p.pareado) throw new ErroSessao("sessao_perdida");
    await gravarPareamento(this.d.armazem, p.pareado);
    this.encerrar(p);
  }

  rejeitarPareamento(sessionId: string): void {
    const p = this.pendentes.get(sessionId);
    if (p) this.encerrar(p);
  }

  /** Login assinado. `alvo` vem da aba onde o usuário abriu o popup. */
  async iniciarLogin(alvo: AlvoAba, campos: string[]): Promise<{ sessionId: string; qr: string }> {
    const pareamento = await lerPareamento(this.d.armazem);
    if (!pareamento) throw new ErroSessao("nao_pareado");
    await this.liberarAba(alvo);
    const identidade = await obterIdentidade(this.d.armazem);
    const par = await this.d.cripto.gerarParChaves();
    const sessionId = codificarBase64Url(this.aleatorio(16));
    const readerToken = this.token();
    const writerToken = this.token();
    const expiraEm = this.agora() + PRAZO_SESSAO_MS;
    const request = montarLoginRequest({
      sessionId,
      relayId: this.d.relayId,
      extensionPublicKey: codificarBase64Url(par.chavePublica),
      writerToken,
      origin: alvo.origin,
      requestedFields: campos,
      expiresAt: expiraEm,
      deviceId: pareamento.deviceId,
    });
    const assinatura = await assinarLoginRequest(identidade.privada, request);
    await this.abrirSessao(sessionId, readerToken, writerToken);
    this.pendentes.set(sessionId, {
      sessionId,
      readerToken,
      privada: par.chavePrivada,
      hash: await sha256(request),
      expiraEm,
      aguardando: false,
      alvo,
      campos,
    });
    return { sessionId, qr: qrLogin(request, assinatura) };
  }

  /**
   * Login avulso (ADR-030): sem pareamento e sem assinatura. Não lê nem grava nada no armazém (nem a identidade):
   * a chave efêmera e o request vivem só em `pendentes` e somem no `encerrar`.
   */
  async iniciarLoginAvulso(alvo: AlvoAba, campos: string[]): Promise<{ sessionId: string; qr: string }> {
    await this.liberarAba(alvo);
    const par = await this.d.cripto.gerarParChaves();
    const sessionId = codificarBase64Url(this.aleatorio(16));
    const readerToken = this.token();
    const writerToken = this.token();
    const expiraEm = this.agora() + PRAZO_SESSAO_MS;
    const request = montarLoginAvulsoRequest({
      sessionId,
      relayId: this.d.relayId,
      extensionPublicKey: codificarBase64Url(par.chavePublica),
      writerToken,
      origin: alvo.origin,
      requestedFields: campos,
      expiresAt: expiraEm,
    });
    await this.abrirSessao(sessionId, readerToken, writerToken);
    this.pendentes.set(sessionId, {
      sessionId,
      readerToken,
      privada: par.chavePrivada,
      hash: await sha256(request),
      expiraEm,
      aguardando: false,
      alvo,
      campos,
      avulso: true,
    });
    return { sessionId, qr: qrLoginAvulso(request) };
  }

  /** Um login novo na aba substitui a senha que esperava e cancela o pedido anterior (popup reaberto, ADR-031). */
  private async liberarAba(alvo: AlvoAba) {
    this.segundasEtapas.get(alvo.tabId)?.();
    const anteriores = [...this.pendentes.values()].filter((q) => q.alvo?.tabId === alvo.tabId);
    await Promise.all(anteriores.map((q) => this.cancelar(q.sessionId)));
  }

  /**
   * Resolve depois de preencher; qualquer falha (origem, replay, aba trocada) rejeita e nada é escrito.
   * `enviou` diz se o formulário foi enviado ou a primeira etapa avançada (ADR-031/033); quando não, o usuário envia.
   */
  async aguardarLogin(sessionId: string): Promise<ResultadoLogin> {
    const p = this.obter(sessionId);
    const { alvo, campos } = p;
    if (!alvo || !campos) throw new ErroSessao("sessao_perdida");
    const info = (p.avulso ? infoLoginAvulso : infoLogin)(sessionId, alvo.origin, p.hash);
    const texto = await this.esperarEnvelope(p, info);
    try {
      const r = lerLoginResponse(texto, { sessionId, hash: p.hash, origin: alvo.origin, requestedFields: campos });
      if (!(await alvoContinuaValido(this.d.porta, alvo))) throw new ErroSessao("alvo");
      // ADR-030 item 7: no avulso não envia a senha, mesmo com o envio automático ligado
      const enviar = !p.avulso && (await lerEnvioAutomatico(this.d.armazem));
      // tenta tudo de uma vez; se a tela só tem o usuário, preenche, avança e a senha espera a próxima tela
      let feito = await this.d.porta.preencher(alvo, r.fields, enviar);
      if (feito.etapa === "completo") return { etapa: "pronto", enviou: feito.enviou };
      if (feito.etapa !== "so_usuario") throw new ErroSessao("preenchimento");
      // avulso em duas etapas: o "Continuar" do e-mail avança sozinho; só o envio da senha fica com o usuário
      if (p.avulso) feito = await this.d.porta.preencher(alvo, { username: r.fields.username! }, true);
      if (r.fields.password === undefined) return { etapa: "pronto", enviou: feito.enviou };
      this.aguardarSenha(alvo, r.fields.password, enviar);
      return { etapa: "senha", enviou: feito.enviou };
    } finally {
      this.encerrar(p);
    }
  }

  /** Adicionar site (ADR-032): só pareado e só https. O celular salva e devolve `{status:"salvo"}`, sem segredo. */
  async iniciarAdicionar(origemAba: string): Promise<{ sessionId: string; qr: string; origem: string }> {
    const pareamento = await lerPareamento(this.d.armazem);
    if (!pareamento) throw new ErroSessao("nao_pareado");
    const origem = normalizarOrigem(origemAba);
    if (!origem) throw new ErroSessao("origem");
    const identidade = await obterIdentidade(this.d.armazem);
    const par = await this.d.cripto.gerarParChaves();
    const sessionId = codificarBase64Url(this.aleatorio(16));
    const readerToken = this.token();
    const writerToken = this.token();
    const expiraEm = this.agora() + PRAZO_SESSAO_MS;
    const request = montarAddRequest({
      sessionId,
      relayId: this.d.relayId,
      extensionPublicKey: codificarBase64Url(par.chavePublica),
      writerToken,
      origin: origem,
      expiresAt: expiraEm,
      deviceId: pareamento.deviceId,
    });
    const assinatura = await assinarAddRequest(identidade.privada, request);
    await this.abrirSessao(sessionId, readerToken, writerToken);
    this.pendentes.set(sessionId, {
      sessionId,
      readerToken,
      privada: par.chavePrivada,
      hash: await sha256(request),
      expiraEm,
      aguardando: false,
      origemAdicionar: origem,
    });
    return { sessionId, qr: qrAdicionar(request, assinatura), origem };
  }

  /** Resolve quando o celular confirmou que salvou; a resposta é reivindicada uma vez só. */
  async aguardarAdicionar(sessionId: string): Promise<void> {
    const p = this.obter(sessionId);
    const origem = p.origemAdicionar;
    if (!origem) throw new ErroSessao("sessao_perdida");
    const texto = await this.esperarEnvelope(p, infoAdicionar(sessionId, origem, p.hash));
    try {
      lerAddResponse(texto, { sessionId, hash: p.hash, origin: origem });
    } finally {
      this.encerrar(p);
    }
  }

  async cancelar(sessionId: string): Promise<void> {
    const p = this.pendentes.get(sessionId);
    if (!p) return;
    await this.d.relay.cancelar(p.sessionId, p.readerToken).catch(() => undefined);
    p.abortar?.();
    this.encerrar(p);
  }

  /** Chamado no `onSuspend` do worker: cancela o que der; o resto expira no relay em até 2 min. */
  async cancelarTodas(): Promise<void> {
    [...this.segundasEtapas.values()].forEach((parar) => parar());
    await Promise.all([...this.pendentes.keys()].map((id) => this.cancelar(id)));
  }

  /**
   * Segunda etapa (ADR-033): a senha fica só nesta closure, nunca em storage, e só entra no frame principal da
   * mesma aba e da mesma origem; o documento pode ser outro (o site navegou depois do "Continuar"). Para ao
   * preencher, ao sair da origem, no prazo, num login novo na aba ou no `cancelarTodas`.
   */
  private aguardarSenha(alvo: AlvoAba, senhaRecebida: string, enviar: boolean) {
    let senha: string | undefined = senhaRecebida;
    const parar = () => {
      senha = undefined;
      if (this.segundasEtapas.get(alvo.tabId) === parar) this.segundasEtapas.delete(alvo.tabId);
    };
    this.segundasEtapas.set(alvo.tabId, parar);
    const limite = this.agora() + PRAZO_SEGUNDA_ETAPA_MS;
    void (async () => {
      try {
        while (this.agora() < limite) {
          await this.esperar(INTERVALO_SEGUNDA_ETAPA_MS);
          if (senha === undefined) return;
          // null ou erro: página carregando, ou já sem acesso (outra origem); tenta até o prazo
          const atual = await this.d.porta.situacaoAtual(alvo).catch(() => null);
          if (!atual) continue;
          if (atual.tabId !== alvo.tabId || atual.frameId !== 0) return;
          if (normalizarOrigem(atual.origin) !== alvo.origin) return;
          const r = await this.d.porta
            .preencher({ ...alvo, documentId: atual.documentId }, { password: senha }, enviar)
            .catch((): ResultadoPreenchimento => ({ etapa: "nada", enviou: false }));
          if (r.etapa === "completo") return;
        }
      } finally {
        parar();
      }
    })();
  }

  private obter(sessionId: string): Pendente {
    const p = this.pendentes.get(sessionId);
    if (!p) throw new ErroSessao("sessao_perdida");
    return p;
  }

  private encerrar(p: Pendente) {
    p.desinscrever?.();
    p.privada.fill(0);
    this.pendentes.delete(p.sessionId);
  }

  /** Observa a sessão e reivindica o envelope uma única vez; devolve o texto plano aberto com `info`. */
  private esperarEnvelope(p: Pendente, info: Uint8Array): Promise<Uint8Array> {
    if (p.aguardando) return Promise.reject(new ErroSessao("ja_reivindicada"));
    p.aguardando = true;
    return new Promise((resolve, reject) => {
      let reivindicou = false;
      let fim = false;
      const falhar = (causa: CausaSessao) => {
        if (fim) return;
        fim = true;
        p.abortar = undefined;
        if (causa !== "ja_reivindicada") void this.d.relay.cancelar(p.sessionId, p.readerToken).catch(() => undefined);
        this.encerrar(p);
        reject(new ErroSessao(causa));
      };
      const reivindicar = async () => {
        if (this.agora() >= p.expiraEm) return falhar("expirado");
        const env = await this.d.relay.reivindicar(p.sessionId, p.readerToken).catch(() => null);
        if (!env) return falhar("ja_reivindicada");
        try {
          const texto = await this.d.cripto.abrir(
            p.privada,
            {
              chaveEncapsulada: decodificarBase64Url(env.encapsulatedKey, 32),
              textoCifrado: decodificarBase64Url(env.ciphertext),
            },
            info,
          );
          if (fim) return;
          fim = true;
          p.abortar = undefined;
          p.desinscrever?.();
          resolve(texto);
        } catch {
          falhar("envelope");
        }
      };
      p.abortar = () => falhar("cancelada");
      p.desinscrever = this.d.relay.observar(p.sessionId, p.readerToken, (status) => {
        if (fim) return;
        if (status === "authorized") {
          if (reivindicou) return;
          reivindicou = true;
          void reivindicar();
        } else if (status === "expired") falhar("expirado");
        else if (status !== "pending" && !reivindicou) falhar("cancelada");
      });
      // não depende de a subscription entregar 'expired'
      const timer = setTimeout(() => falhar("expirado"), Math.max(0, p.expiraEm - this.agora()));
      const sub = p.desinscrever;
      // idempotente: o sucesso e o `encerrar` chamam; o ConvexClient lança na segunda desinscrição
      p.desinscrever = () => {
        clearTimeout(timer);
        p.desinscrever = undefined;
        sub();
      };
    });
  }
}
