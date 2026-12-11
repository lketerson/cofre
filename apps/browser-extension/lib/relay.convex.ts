import { ConvexClient } from "convex/browser";
import { makeFunctionReference } from "convex/server";
import type { EnvelopeRelay, RelayInterface, StatusSessao } from "./relay.interface";

type Ok = { ok: true };
type Falha = { ok: false };
const criar = makeFunctionReference<
  "mutation",
  { sessionId: string; readerTokenHash: string; writerTokenHash: string },
  Ok | Falha
>("sessoes_login:criar");
const consultar = makeFunctionReference<
  "query",
  { sessionId: string; token: string; papel: "reader" },
  { status: StatusSessao } | null
>("sessoes_login:consultar");
const reivindicar = makeFunctionReference<
  "mutation",
  { sessionId: string; readerToken: string },
  (Ok & { encryptedEnvelope: EnvelopeRelay }) | Falha
>("sessoes_login:reivindicar");
const cancelar = makeFunctionReference<"mutation", { sessionId: string; token: string; papel: "reader" }, Ok | Falha>(
  "sessoes_login:cancelar",
);

/** Relay real: SDK do Convex (WebSocket para a subscription), sem mudar as funções do relay. */
export class RelayConvex implements RelayInterface {
  private readonly cliente: ConvexClient;
  constructor(url: string) {
    this.cliente = new ConvexClient(url);
  }

  async criar(sessionId: string, readerTokenHash: string, writerTokenHash: string) {
    return (await this.cliente.mutation(criar, { sessionId, readerTokenHash, writerTokenHash })).ok;
  }

  observar(sessionId: string, readerToken: string, aoMudar: (status: StatusSessao | null) => void) {
    return this.cliente.onUpdate(
      consultar,
      { sessionId, token: readerToken, papel: "reader" },
      (r) => aoMudar(r?.status ?? null),
      () => aoMudar(null),
    );
  }

  async reivindicar(sessionId: string, readerToken: string) {
    const r = await this.cliente.mutation(reivindicar, { sessionId, readerToken });
    return r.ok ? r.encryptedEnvelope : null;
  }

  async cancelar(sessionId: string, readerToken: string) {
    await this.cliente.mutation(cancelar, { sessionId, token: readerToken, papel: "reader" });
  }
}
