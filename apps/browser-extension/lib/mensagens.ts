/** Contrato popup ⇄ background. Nada aqui carrega segredo: só QR, código de 6 dígitos e nome do aparelho. */
export type Pedido =
  | { tipo: "estado" }
  | { tipo: "parear" }
  | { tipo: "aguardarPareamento"; sessionId: string }
  | { tipo: "confirmarPareamento"; sessionId: string }
  | { tipo: "login"; tabId: number; campos: string[] }
  | { tipo: "aguardarLogin"; sessionId: string }
  | { tipo: "adicionar"; tabId: number }
  | { tipo: "aguardarAdicionar"; sessionId: string }
  | { tipo: "cancelar"; sessionId: string }
  | { tipo: "desparear" };

export type Resposta<T = unknown> = { ok: true; dados: T } | { ok: false; erro: string };
