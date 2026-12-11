import { browser } from "wxt/browser";
import type { AlvoAba, PortaAbaInterface, SituacaoAba } from "./alvo";
import { lerSituacaoNaPagina, preencherNaPagina, type ResultadoPreenchimento } from "./preencher.pagina";

/** Só `activeTab` + `scripting`: a permissão vale para a aba onde o usuário abriu o popup e
 * cai ao navegar para outra origem (na mesma origem continua, o que a segunda etapa do login usa, ADR-033). */
export class PortaChrome implements PortaAbaInterface {
  /** Captura o alvo da aba ativa (frame principal) para um login novo. */
  async capturar(tabId: number): Promise<AlvoAba | null> {
    const [r] = await browser.scripting.executeScript({
      target: { tabId, frameIds: [0] },
      func: lerSituacaoNaPagina,
    });
    if (!r?.documentId || !r.result?.top) return null;
    return { tabId, frameId: 0, documentId: r.documentId, origin: r.result.origin };
  }

  async situacaoAtual(alvo: AlvoAba): Promise<SituacaoAba | null> {
    const [r] = await browser.scripting.executeScript({
      target: { tabId: alvo.tabId, frameIds: [0] },
      func: lerSituacaoNaPagina,
    });
    if (!r?.documentId || !r.result?.top) return null;
    return { tabId: alvo.tabId, frameId: r.frameId, documentId: r.documentId, origin: r.result.origin };
  }

  async preencher(alvo: AlvoAba, campos: Record<string, string>): Promise<ResultadoPreenchimento> {
    const [r] = await browser.scripting.executeScript({
      target: { tabId: alvo.tabId, documentIds: [alvo.documentId] },
      func: preencherNaPagina,
      args: [alvo.origin, campos],
    });
    return r?.documentId === alvo.documentId && r.result ? r.result : "nada";
  }
}
