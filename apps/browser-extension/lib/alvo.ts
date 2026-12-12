import { normalizarOrigem } from "@cofre/protocol";

/** Onde o login vai preencher: só o frame principal de uma aba, num documento e origem exatos. */
export interface AlvoAba {
  tabId: number;
  frameId: 0;
  documentId: string;
  origin: string;
}

export type SituacaoAba = { tabId: number; frameId: number; documentId: string; origin: string };

/**
 * `etapa`: `completo` escreveu tudo o que foi pedido; `so_usuario` a tela não tem senha visível (login em duas
 * etapas, ADR-033) e só o usuário foi escrito; `nada` não escreveu. `enviou`: o formulário foi enviado (ADR-031) ou,
 * na primeira etapa, o botão de continuar foi acionado.
 */
export type ResultadoPreenchimento = { etapa: "completo" | "so_usuario" | "nada"; enviou: boolean };

export interface PortaAbaInterface {
  /** Estado atual do frame principal; `null` se a aba sumiu, navegou para fora ou a permissão foi revogada. */
  situacaoAtual(alvo: AlvoAba): Promise<SituacaoAba | null>;
  /** Preenche na página e, com `enviar`, envia o formulário; a página revalida origem e frame antes de cada passo. */
  preencher(alvo: AlvoAba, campos: Record<string, string>, enviar: boolean): Promise<ResultadoPreenchimento>;
}

/** Revalida aba, frame, documento e origem imediatamente antes de preencher. */
export async function alvoContinuaValido(porta: PortaAbaInterface, alvo: AlvoAba): Promise<boolean> {
  const atual = await porta.situacaoAtual(alvo).catch(() => null);
  return (
    atual !== null &&
    atual.tabId === alvo.tabId &&
    atual.frameId === 0 &&
    atual.documentId === alvo.documentId &&
    normalizarOrigem(atual.origin) === alvo.origin
  );
}
