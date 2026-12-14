import { httpRouter } from "convex/server";
import { api } from "./_generated/api";
import { httpAction } from "./_generated/server";
import { TAMANHO_MAXIMO_CORPO_HTTP } from "./regras_sessao_login";
import { lerStatus } from "./status";

// O app mobile fala com o relay por HTTP actions (docs/spec/docs/architecture/RELAY.md).
// Tokens só no corpo (nunca em URL) e nada é logado: nem corpo, nem cabeçalhos, nem tokens.
const http = httpRouter();
http.route({
  path: "/status",
  method: "GET",
  handler: httpAction(async () => Response.json(lerStatus(), { headers: { "Cache-Control": "no-store" } })),
});

const resposta = (status: number, corpo: unknown) =>
  Response.json(corpo, { status, headers: { "Cache-Control": "no-store" } });

const STATUS_HTTP = { dados_invalidos: 400, sessao_invalida: 404, conflito: 409, estado_invalido: 409 } as const;

/** Corpo JSON objeto com tamanho limitado; `null` + resposta pronta quando inválido. */
async function lerCorpo(req: Request): Promise<{ corpo: Record<string, unknown> } | { erro: Response }> {
  const texto = await req.text();
  if (texto.length > TAMANHO_MAXIMO_CORPO_HTTP) return { erro: resposta(413, { codigo: "dados_invalidos" }) };
  try {
    const corpo: unknown = JSON.parse(texto);
    if (corpo && typeof corpo === "object" && !Array.isArray(corpo)) return { corpo: corpo as Record<string, unknown> };
  } catch {
    // cai no 400 abaixo
  }
  return { erro: resposta(400, { codigo: "dados_invalidos" }) };
}

const texto = (x: unknown) => (typeof x === "string" ? x : "");
const objetoEnvelope = (x: unknown) => {
  const e = (x && typeof x === "object" ? x : {}) as Record<string, unknown>;
  return { encapsulatedKey: texto(e.encapsulatedKey), ciphertext: texto(e.ciphertext) };
};
type Resultado = { ok: true } | { ok: false; codigo: keyof typeof STATUS_HTTP; status?: string };
const responder = (r: Resultado, sucesso: object = {}) =>
  r.ok ? resposta(200, { ...r, ...sucesso }) : resposta(STATUS_HTTP[r.codigo], { codigo: r.codigo, status: r.status });

http.route({
  path: "/login/sessions",
  method: "POST",
  handler: httpAction(async (ctx, req) => {
    const l = await lerCorpo(req);
    if ("erro" in l) return l.erro;
    const { corpo } = l;
    return responder(
      await ctx.runMutation(api.sessoes_login.criar, {
        sessionId: texto(corpo.sessionId),
        readerTokenHash: texto(corpo.readerTokenHash),
        writerTokenHash: texto(corpo.writerTokenHash),
      }),
    );
  }),
});

// POST (não GET) para o token ficar no corpo e fora de URL/logs de acesso.
http.route({
  path: "/login/sessions/status",
  method: "POST",
  handler: httpAction(async (ctx, req) => {
    const l = await lerCorpo(req);
    if ("erro" in l) return l.erro;
    const { corpo } = l;
    if (corpo.role !== "reader" && corpo.role !== "writer") return resposta(400, { codigo: "dados_invalidos" });
    const r = await ctx.runQuery(api.sessoes_login.consultar, {
      sessionId: texto(corpo.sessionId),
      token: texto(corpo.token),
      papel: corpo.role,
    });
    return r ? resposta(200, r) : resposta(404, { codigo: "sessao_invalida" });
  }),
});

http.route({
  path: "/login/sessions/authorize",
  method: "POST",
  handler: httpAction(async (ctx, req) => {
    const l = await lerCorpo(req);
    if ("erro" in l) return l.erro;
    const { corpo } = l;
    return responder(
      await ctx.runMutation(api.sessoes_login.autorizar, {
        sessionId: texto(corpo.sessionId),
        writerToken: texto(corpo.writerToken),
        encryptedEnvelope: objetoEnvelope(corpo.encryptedEnvelope),
      }),
    );
  }),
});

// #44.2: o celular recusa (escritor) e a extensão vê "cancelled" na hora, em vez de esperar o TTL.
const PAPEIS = { escritor: "writer", leitor: "reader" } as const;
http.route({
  path: "/login/sessions/cancel",
  method: "POST",
  handler: httpAction(async (ctx, req) => {
    const l = await lerCorpo(req);
    if ("erro" in l) return l.erro;
    const { corpo } = l;
    if (corpo.papel !== "escritor" && corpo.papel !== "leitor") return resposta(400, { codigo: "dados_invalidos" });
    return responder(
      await ctx.runMutation(api.sessoes_login.cancelar, {
        sessionId: texto(corpo.sessionId),
        token: texto(corpo.token),
        papel: PAPEIS[corpo.papel],
      }),
    );
  }),
});

export default http;
