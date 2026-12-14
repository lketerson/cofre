import { browser } from "wxt/browser";
import type { AlvoAba, PortaAbaInterface, ResultadoPreenchimento, SituacaoAba } from "./alvo";
import { chamarPreencherNaPagina, lerSituacaoNaPagina } from "./preencher.pagina";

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

  /** Há um campo de login (senha ou usuário da primeira etapa) na aba? O popup começa o login sozinho (ADR-031). */
  async temFormulario(tabId: number): Promise<boolean> {
    const [r] = await browser.scripting.executeScript({ target: { tabId, frameIds: [0] }, func: lerSituacaoNaPagina });
    return r?.result?.top === true && r.result.formulario;
  }

  async preencher(alvo: AlvoAba, campos: Record<string, string>, enviar: boolean): Promise<ResultadoPreenchimento> {
    const target = { tabId: alvo.tabId, documentIds: [alvo.documentId] };
    // o script fica no mundo isolado do documento; a segunda injeção só o chama com os argumentos
    await browser.scripting.executeScript({ target, files: ["/preencher.js"] });
    const [r] = await browser.scripting.executeScript({
      target,
      func: chamarPreencherNaPagina,
      args: [alvo.origin, campos, enviar],
    });
    if (r?.documentId !== alvo.documentId || !r.result) return { etapa: "nada", enviou: false };
    const etapa = r.result.etapa === "completo" || r.result.etapa === "so_usuario" ? r.result.etapa : "nada";
    return { etapa, enviou: r.result.enviou === true };
  }
}
