import { ServicoCriptografia } from "@cofre/protocol";
import { ArmazemIndexedDb } from "../lib/armazem.indexeddb";
import { gravarEnvioAutomatico, lerEnvioAutomatico, lerPareamento, revogarPareamento } from "../lib/identidade.service";
import type { Estado, Pedido, Resposta } from "../lib/mensagens";
import { PortaChrome } from "../lib/porta.chrome";
import { RelayConvex } from "../lib/relay.convex";
import { ErroSessao, ServicoSessoes } from "../lib/sessao.service";

export default defineBackground(() => {
  const armazem = new ArmazemIndexedDb();
  const porta = new PortaChrome();
  let servico: ServicoSessoes | undefined;
  // O worker é descartável: tudo em `servico` some quando ele é suspenso (ver ADR-028, `sessao_perdida`).
  const obter = () => {
    const url = import.meta.env.WXT_CONVEX_URL as string | undefined;
    if (!url) throw new Error("WXT_CONVEX_URL não definida");
    servico ??= new ServicoSessoes({
      relay: new RelayConvex(url),
      cripto: new ServicoCriptografia(),
      armazem,
      porta,
      relayId: (import.meta.env.WXT_RELAY_ID as string | undefined) ?? "relay-dev",
    });
    return servico;
  };

  async function tratar(p: Pedido): Promise<unknown> {
    switch (p.tipo) {
      case "estado": {
        const pareado = (await lerPareamento(armazem)) !== undefined;
        // página sem permissão (chrome://, loja) só não tem formulário
        const formulario = p.tabId !== undefined && (await porta.temFormulario(p.tabId).catch(() => false));
        return { pareado, formulario, envioAutomatico: await lerEnvioAutomatico(armazem) } satisfies Estado;
      }
      case "parear":
        return obter().iniciarPareamento();
      case "aguardarPareamento":
        return obter().aguardarPareamento(p.sessionId);
      case "confirmarPareamento":
        return obter().confirmarPareamento(p.sessionId);
      case "login": {
        const alvo = await porta.capturar(p.tabId);
        if (!alvo) throw new ErroSessao("alvo");
        return obter().iniciarLogin(alvo, p.campos);
      }
      case "aguardarLogin":
        return obter().aguardarLogin(p.sessionId);
      case "adicionar": {
        // só a origem da aba importa aqui: nada é escrito na página
        const alvo = await porta.capturar(p.tabId);
        if (!alvo) throw new ErroSessao("alvo");
        return obter().iniciarAdicionar(alvo.origin);
      }
      case "aguardarAdicionar":
        return obter().aguardarAdicionar(p.sessionId);
      case "cancelar":
        return obter().cancelar(p.sessionId);
      case "desparear":
        await servico?.cancelarTodas();
        return revogarPareamento(armazem);
      case "envioAutomatico":
        return gravarEnvioAutomatico(armazem, p.ligado);
    }
  }

  browser.runtime.onMessage.addListener((p: Pedido, remetente, sendResponse) => {
    // só as páginas da própria extensão (o popup) comandam o background
    if (remetente.id !== browser.runtime.id || remetente.tab) return false;
    tratar(p).then(
      (dados) => sendResponse({ ok: true, dados } satisfies Resposta),
      (e) => sendResponse({ ok: false, erro: e instanceof ErroSessao ? e.causa : "falha" } satisfies Resposta),
    );
    return true; // resposta assíncrona
  });

  browser.runtime.onSuspend.addListener(() => void servico?.cancelarTodas());
});
