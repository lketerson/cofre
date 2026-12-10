import { v } from "convex/values";
import type { Doc } from "./_generated/dataModel";
import { internal } from "./_generated/api";
import { internalMutation, mutation, query, type DatabaseReader } from "./_generated/server";
import {
  envelopeValido,
  hashDoToken,
  hashTokenValido,
  idSessaoValido,
  igualConstante,
  RETENCAO_APOS_EXPIRAR_MS,
  statusEfetivo,
  tokenValido,
  TTL_SESSAO_MS,
  type StatusSessao,
} from "./regras_sessao_login";

// Operações do relay (RELAY.md): criar, consultar (= subscription), autorizar, reivindicar, cancelar, expirar, limpar.
// Falhas voltam como valor (não exceção) para o estado gravado (ex.: expirada) não ser desfeito, e nunca ecoam entrada.
// shortcut: sem quota/rate limit por origem nem circuit breaker; obrigatórios antes de publicar (SECURITY.md, DoS).

export type CodigoFalha = "dados_invalidos" | "sessao_invalida" | "conflito" | "estado_invalido";
export type Falha = { ok: false; codigo: CodigoFalha; status?: StatusSessao };

const falha = (codigo: CodigoFalha, status?: StatusSessao): Falha =>
  status ? { ok: false, codigo, status } : { ok: false, codigo };
const papel = v.union(v.literal("reader"), v.literal("writer"));
const envelope = v.object({ encapsulatedKey: v.string(), ciphertext: v.string() });

/** Sessão só se o token confere com o papel; sessão inexistente e token errado são indistinguíveis. */
async function sessaoAutenticada(
  db: DatabaseReader,
  sessionId: string,
  token: string,
  quem: "reader" | "writer",
): Promise<Doc<"loginSessions"> | null> {
  if (!idSessaoValido(sessionId) || !tokenValido(token)) return null;
  const sessao = await db
    .query("loginSessions")
    .withIndex("por_sessao", (q) => q.eq("sessionId", sessionId))
    .unique();
  if (!sessao) return null;
  const esperado = quem === "reader" ? sessao.readerTokenHash : sessao.writerTokenHash;
  return igualConstante(await hashDoToken(token), esperado) ? sessao : null;
}

export const criar = mutation({
  args: { sessionId: v.string(), readerTokenHash: v.string(), writerTokenHash: v.string() },
  handler: async (ctx, a) => {
    if (
      !idSessaoValido(a.sessionId) ||
      !hashTokenValido(a.readerTokenHash) ||
      !hashTokenValido(a.writerTokenHash) ||
      a.readerTokenHash === a.writerTokenHash // tokens independentes
    )
      return falha("dados_invalidos");
    const existente = await ctx.db
      .query("loginSessions")
      .withIndex("por_sessao", (q) => q.eq("sessionId", a.sessionId))
      .unique();
    if (existente) return falha("conflito");
    const createdAtMs = Date.now();
    const expiresAtMs = createdAtMs + TTL_SESSAO_MS;
    await ctx.db.insert("loginSessions", {
      sessionId: a.sessionId,
      readerTokenHash: a.readerTokenHash,
      writerTokenHash: a.writerTokenHash,
      status: "pending",
      createdAtMs,
      expiresAtMs,
    });
    await ctx.scheduler.runAt(expiresAtMs, internal.sessoes_login.expirar, { sessionId: a.sessionId });
    return { ok: true as const, expiresAtMs };
  },
});

/** Só status e prazo; o envelope nunca sai por aqui. A extensão assina esta query com o reader token. */
export const consultar = query({
  args: { sessionId: v.string(), token: v.string(), papel },
  handler: async (ctx, a) => {
    const sessao = await sessaoAutenticada(ctx.db, a.sessionId, a.token, a.papel);
    if (!sessao) return null;
    return { status: statusEfetivo(sessao, Date.now()), expiresAtMs: sessao.expiresAtMs };
  },
});

export const autorizar = mutation({
  args: { sessionId: v.string(), writerToken: v.string(), encryptedEnvelope: envelope },
  handler: async (ctx, a) => {
    if (!envelopeValido(a.encryptedEnvelope)) return falha("dados_invalidos");
    const sessao = await sessaoAutenticada(ctx.db, a.sessionId, a.writerToken, "writer");
    if (!sessao) return falha("sessao_invalida");
    const status = statusEfetivo(sessao, Date.now());
    if (status === "expired" && sessao.status !== "expired")
      await ctx.db.patch(sessao._id, { status: "expired", encryptedEnvelope: undefined });
    if (status !== "pending") return falha("estado_invalido", status);
    await ctx.db.patch(sessao._id, { status: "authorized", encryptedEnvelope: a.encryptedEnvelope });
    return { ok: true as const };
  },
});

/** Uso único: devolve o envelope e o apaga na mesma mutation (at-most-once; resposta perdida exige nova sessão). */
export const reivindicar = mutation({
  args: { sessionId: v.string(), readerToken: v.string() },
  handler: async (ctx, a) => {
    const sessao = await sessaoAutenticada(ctx.db, a.sessionId, a.readerToken, "reader");
    if (!sessao) return falha("sessao_invalida");
    const status = statusEfetivo(sessao, Date.now());
    if (status === "expired" && sessao.status !== "expired")
      await ctx.db.patch(sessao._id, { status: "expired", encryptedEnvelope: undefined });
    if (status !== "authorized" || !sessao.encryptedEnvelope) return falha("estado_invalido", status);
    await ctx.db.patch(sessao._id, { status: "consumed", encryptedEnvelope: undefined });
    return { ok: true as const, encryptedEnvelope: sessao.encryptedEnvelope };
  },
});

export const cancelar = mutation({
  args: { sessionId: v.string(), token: v.string(), papel },
  handler: async (ctx, a) => {
    const sessao = await sessaoAutenticada(ctx.db, a.sessionId, a.token, a.papel);
    if (!sessao) return falha("sessao_invalida");
    const status = statusEfetivo(sessao, Date.now());
    if (status === "expired" && sessao.status !== "expired")
      await ctx.db.patch(sessao._id, { status: "expired", encryptedEnvelope: undefined });
    if (status !== "pending" && status !== "authorized") return falha("estado_invalido", status);
    await ctx.db.patch(sessao._id, { status: "cancelled", encryptedEnvelope: undefined });
    return { ok: true as const };
  },
});

/** Agendada em `criar` para o prazo: faz a subscription ver "expired" e apaga o envelope. */
export const expirar = internalMutation({
  args: { sessionId: v.string() },
  handler: async (ctx, a) => {
    const sessao = await ctx.db
      .query("loginSessions")
      .withIndex("por_sessao", (q) => q.eq("sessionId", a.sessionId))
      .unique();
    if (sessao && statusEfetivo(sessao, Date.now()) === "expired" && sessao.status !== "expired")
      await ctx.db.patch(sessao._id, { status: "expired", encryptedEnvelope: undefined });
  },
});

/** Cron: apaga registros vencidos há mais que a retenção, em lotes pequenos. */
export const limpar = internalMutation({
  args: {},
  handler: async (ctx) => {
    const velhos = await ctx.db
      .query("loginSessions")
      .withIndex("por_expiracao", (q) => q.lt("expiresAtMs", Date.now() - RETENCAO_APOS_EXPIRAR_MS))
      .take(100);
    for (const s of velhos) await ctx.db.delete(s._id);
  },
});
