export type StatusSessao = "pending" | "authorized" | "consumed" | "cancelled" | "expired";

export interface EnvelopeRelay {
  encapsulatedKey: string;
  ciphertext: string;
}

/** Canal opaco do relay (RELAY.md). Falhas viram `false`/`null`: nada de eco de entrada ou token. */
export interface RelayInterface {
  criar(sessionId: string, readerTokenHash: string, writerTokenHash: string): Promise<boolean>;
  /** Chama `aoMudar` a cada status do reader (`null` = sessão inexistente). Devolve o cancelamento da inscrição. */
  observar(sessionId: string, readerToken: string, aoMudar: (status: StatusSessao | null) => void): () => void;
  /** Uso único. `null` quando não há envelope (já reivindicado, expirado, token errado). */
  reivindicar(sessionId: string, readerToken: string): Promise<EnvelopeRelay | null>;
  cancelar(sessionId: string, readerToken: string): Promise<void>;
}
