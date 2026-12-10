import { fetchQuery } from "convex/nextjs";
import { makeFunctionReference } from "convex/server";

export interface StatusRelay {
  ambiente: string;
  versaoProtocolo: number;
}

// Referência por nome: o website não importa o código gerado de services/convex-relay.
const obterStatus = makeFunctionReference<"query", Record<string, never>, StatusRelay>("status:obter");

/** Lê o status do relay; devolve null se o Convex não responder, para a página não quebrar. */
export async function lerStatusRelay(): Promise<StatusRelay | null> {
  try {
    return await fetchQuery(obterStatus, {});
  } catch {
    return null;
  }
}
