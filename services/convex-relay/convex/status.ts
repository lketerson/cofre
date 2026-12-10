import { query } from "./_generated/server";

export interface Status {
  ambiente: string;
  versaoProtocolo: number;
}

/** Dado público mínimo para os clientes confirmarem a qual deployment estão ligados. */
export function lerStatus(): Status {
  return { ambiente: process.env.AMBIENTE ?? "desconhecido", versaoProtocolo: 1 };
}

export const obter = query({ args: {}, handler: async (): Promise<Status> => lerStatus() });
