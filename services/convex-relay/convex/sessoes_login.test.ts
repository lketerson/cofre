import { convexTest } from "convex-test";
import { afterEach, beforeEach, describe, expect, test, vi } from "vitest";
import { api } from "./_generated/api";
import { hashDoToken, RETENCAO_APOS_EXPIRAR_MS, TTL_SESSAO_MS } from "./regras_sessao_login";
import schema from "./schema";

const modules = import.meta.glob("./**/*.ts");

// Tudo fictício: ids e tokens fixos de 22/43 caracteres base64url, nunca credenciais reais.
const ID = "sessaoFicticia0000001A";
const LEITURA = "L".repeat(43);
const ESCRITA = "E".repeat(43);
const ENVELOPE = { encapsulatedKey: "K".repeat(43), ciphertext: "C".repeat(60) };

async function novaSessao(id = ID) {
  const t = convexTest(schema, modules);
  const r = await t.mutation(api.sessoes_login.criar, {
    sessionId: id,
    readerTokenHash: await hashDoToken(LEITURA),
    writerTokenHash: await hashDoToken(ESCRITA),
  });
  return { t, r };
}
const consultar = (t: Awaited<ReturnType<typeof novaSessao>>["t"], token: string, papel: "reader" | "writer") =>
  t.query(api.sessoes_login.consultar, { sessionId: ID, token, papel });

beforeEach(() => vi.useFakeTimers({ now: 1_800_000_000_000 }));
afterEach(() => vi.useRealTimers());

describe("criar", () => {
  test("grava só hashes, TTL curto e status pending", async () => {
    const { t, r } = await novaSessao();
    expect(r).toEqual({ ok: true, expiresAtMs: 1_800_000_000_000 + TTL_SESSAO_MS });
    const [linha] = await t.run((ctx) => ctx.db.query("loginSessions").collect());
    expect(linha).toMatchObject({ sessionId: ID, status: "pending", createdAtMs: 1_800_000_000_000 });
    expect(JSON.stringify(linha)).not.toContain(LEITURA);
    expect(JSON.stringify(linha)).not.toContain(ESCRITA);
    expect(linha.encryptedEnvelope).toBeUndefined();
  });

  test("recusa id repetido, hashes iguais ou mal formados", async () => {
    const { t } = await novaSessao();
    const h = await hashDoToken(LEITURA);
    const w = await hashDoToken(ESCRITA);
    expect(
      await t.mutation(api.sessoes_login.criar, { sessionId: ID, readerTokenHash: h, writerTokenHash: w }),
    ).toEqual({
      ok: false,
      codigo: "conflito",
    });
    for (const dados of [
      { sessionId: "curto", readerTokenHash: h, writerTokenHash: w },
      { sessionId: "outraSessaoFicticia001", readerTokenHash: h, writerTokenHash: h },
      { sessionId: "outraSessaoFicticia001", readerTokenHash: "xyz", writerTokenHash: w },
    ])
      expect(await t.mutation(api.sessoes_login.criar, dados)).toEqual({ ok: false, codigo: "dados_invalidos" });
  });
});

describe("consultar (a mesma query que a extensão assina)", () => {
  test("devolve só status e prazo; token errado e sessão inexistente são indistinguíveis", async () => {
    const { t } = await novaSessao();
    expect(await consultar(t, LEITURA, "reader")).toEqual({
      status: "pending",
      expiresAtMs: 1_800_000_000_000 + TTL_SESSAO_MS,
    });
    expect(await consultar(t, ESCRITA, "writer")).toMatchObject({ status: "pending" });
    const errado = await consultar(t, LEITURA, "writer"); // papel trocado
    const inexistente = await t.query(api.sessoes_login.consultar, {
      sessionId: "naoExisteFicticia00001",
      token: LEITURA,
      papel: "reader",
    });
    const malFormado = await consultar(t, "curto", "reader");
    expect([errado, inexistente, malFormado]).toEqual([null, null, null]);
  });

  test("acompanha pending → authorized → consumed sem expor o envelope", async () => {
    const { t } = await novaSessao();
    expect(await consultar(t, LEITURA, "reader")).toMatchObject({ status: "pending" });
    await t.mutation(api.sessoes_login.autorizar, { sessionId: ID, writerToken: ESCRITA, encryptedEnvelope: ENVELOPE });
    const autorizada = await consultar(t, LEITURA, "reader");
    expect(autorizada).toMatchObject({ status: "authorized" });
    expect(Object.keys(autorizada!).sort()).toEqual(["expiresAtMs", "status"]);
    await t.mutation(api.sessoes_login.reivindicar, { sessionId: ID, readerToken: LEITURA });
    expect(await consultar(t, LEITURA, "reader")).toMatchObject({ status: "consumed" });
  });

  test("passa a expired no prazo, mesmo antes do scheduler rodar", async () => {
    const { t } = await novaSessao();
    vi.setSystemTime(1_800_000_000_000 + TTL_SESSAO_MS);
    expect(await consultar(t, LEITURA, "reader")).toMatchObject({ status: "expired" });
  });
});

describe("autorizar e reivindicar", () => {
  test("fluxo feliz: envelope opaco entregue uma vez e apagado do banco", async () => {
    const { t } = await novaSessao();
    expect(
      await t.mutation(api.sessoes_login.autorizar, {
        sessionId: ID,
        writerToken: ESCRITA,
        encryptedEnvelope: ENVELOPE,
      }),
    ).toEqual({ ok: true });
    const [guardada] = await t.run((ctx) => ctx.db.query("loginSessions").collect());
    expect(guardada.encryptedEnvelope).toEqual(ENVELOPE);

    expect(await t.mutation(api.sessoes_login.reivindicar, { sessionId: ID, readerToken: LEITURA })).toEqual({
      ok: true,
      encryptedEnvelope: ENVELOPE,
    });
    const [depois] = await t.run((ctx) => ctx.db.query("loginSessions").collect());
    expect(depois).toMatchObject({ status: "consumed" });
    expect(depois.encryptedEnvelope).toBeUndefined();
    // uso único: sem retry de claim
    expect(await t.mutation(api.sessoes_login.reivindicar, { sessionId: ID, readerToken: LEITURA })).toEqual({
      ok: false,
      codigo: "estado_invalido",
      status: "consumed",
    });
  });

  test("só o writer autoriza e só o reader reivindica", async () => {
    const { t } = await novaSessao();
    expect(
      await t.mutation(api.sessoes_login.autorizar, {
        sessionId: ID,
        writerToken: LEITURA,
        encryptedEnvelope: ENVELOPE,
      }),
    ).toEqual({ ok: false, codigo: "sessao_invalida" });
    await t.mutation(api.sessoes_login.autorizar, { sessionId: ID, writerToken: ESCRITA, encryptedEnvelope: ENVELOPE });
    expect(await t.mutation(api.sessoes_login.reivindicar, { sessionId: ID, readerToken: ESCRITA })).toEqual({
      ok: false,
      codigo: "sessao_invalida",
    });
  });

  test("reivindicar antes de autorizar falha e não consome", async () => {
    const { t } = await novaSessao();
    expect(await t.mutation(api.sessoes_login.reivindicar, { sessionId: ID, readerToken: LEITURA })).toEqual({
      ok: false,
      codigo: "estado_invalido",
      status: "pending",
    });
    expect(await consultar(t, LEITURA, "reader")).toMatchObject({ status: "pending" });
  });

  test("replay: segunda autorização é recusada e não troca o envelope", async () => {
    const { t } = await novaSessao();
    await t.mutation(api.sessoes_login.autorizar, { sessionId: ID, writerToken: ESCRITA, encryptedEnvelope: ENVELOPE });
    const outro = { encapsulatedKey: "Z".repeat(43), ciphertext: "Y".repeat(60) };
    expect(
      await t.mutation(api.sessoes_login.autorizar, { sessionId: ID, writerToken: ESCRITA, encryptedEnvelope: outro }),
    ).toEqual({ ok: false, codigo: "estado_invalido", status: "authorized" });
    expect(await t.mutation(api.sessoes_login.reivindicar, { sessionId: ID, readerToken: LEITURA })).toMatchObject({
      encryptedEnvelope: ENVELOPE,
    });
  });

  test("recusa envelope com tamanho ou alfabeto inválidos", async () => {
    const { t } = await novaSessao();
    for (const ruim of [
      { encapsulatedKey: "K".repeat(42), ciphertext: "C".repeat(60) },
      { encapsulatedKey: "K".repeat(43), ciphertext: "C".repeat(10) },
      { encapsulatedKey: "K".repeat(43), ciphertext: "C".repeat(16385) },
      { encapsulatedKey: "K".repeat(43), ciphertext: "não é base64url!!!!!!!" },
    ])
      expect(
        await t.mutation(api.sessoes_login.autorizar, { sessionId: ID, writerToken: ESCRITA, encryptedEnvelope: ruim }),
      ).toEqual({ ok: false, codigo: "dados_invalidos" });
  });
});

describe("expiração e cancelamento", () => {
  test("autorizar depois do prazo falha, marca expired e não guarda envelope", async () => {
    const { t } = await novaSessao();
    vi.setSystemTime(1_800_000_000_000 + TTL_SESSAO_MS + 1);
    expect(
      await t.mutation(api.sessoes_login.autorizar, {
        sessionId: ID,
        writerToken: ESCRITA,
        encryptedEnvelope: ENVELOPE,
      }),
    ).toEqual({ ok: false, codigo: "estado_invalido", status: "expired" });
    const [linha] = await t.run((ctx) => ctx.db.query("loginSessions").collect());
    expect(linha).toMatchObject({ status: "expired" });
    expect(linha.encryptedEnvelope).toBeUndefined();
  });

  test("reivindicar depois do prazo falha e apaga o envelope", async () => {
    const { t } = await novaSessao();
    await t.mutation(api.sessoes_login.autorizar, { sessionId: ID, writerToken: ESCRITA, encryptedEnvelope: ENVELOPE });
    vi.setSystemTime(1_800_000_000_000 + TTL_SESSAO_MS);
    expect(await t.mutation(api.sessoes_login.reivindicar, { sessionId: ID, readerToken: LEITURA })).toEqual({
      ok: false,
      codigo: "estado_invalido",
      status: "expired",
    });
    const [linha] = await t.run((ctx) => ctx.db.query("loginSessions").collect());
    expect(linha.encryptedEnvelope).toBeUndefined();
  });

  test("o scheduler agendado em criar expira a sessão e apaga o envelope", async () => {
    const { t } = await novaSessao();
    await t.mutation(api.sessoes_login.autorizar, { sessionId: ID, writerToken: ESCRITA, encryptedEnvelope: ENVELOPE });
    vi.setSystemTime(1_800_000_000_000 + TTL_SESSAO_MS);
    await t.finishAllScheduledFunctions(vi.runAllTimers);
    const [linha] = await t.run((ctx) => ctx.db.query("loginSessions").collect());
    expect(linha).toMatchObject({ status: "expired" });
    expect(linha.encryptedEnvelope).toBeUndefined();
  });

  test("cancelar (qualquer papel) é terminal e irreversível", async () => {
    const { t } = await novaSessao();
    expect(await t.mutation(api.sessoes_login.cancelar, { sessionId: ID, token: ESCRITA, papel: "writer" })).toEqual({
      ok: true,
    });
    expect(await consultar(t, LEITURA, "reader")).toMatchObject({ status: "cancelled" });
    expect(
      await t.mutation(api.sessoes_login.autorizar, {
        sessionId: ID,
        writerToken: ESCRITA,
        encryptedEnvelope: ENVELOPE,
      }),
    ).toEqual({ ok: false, codigo: "estado_invalido", status: "cancelled" });
    expect(await t.mutation(api.sessoes_login.cancelar, { sessionId: ID, token: LEITURA, papel: "reader" })).toEqual({
      ok: false,
      codigo: "estado_invalido",
      status: "cancelled",
    });
  });

  test("cancelar depois de authorized apaga o envelope", async () => {
    const { t } = await novaSessao();
    await t.mutation(api.sessoes_login.autorizar, { sessionId: ID, writerToken: ESCRITA, encryptedEnvelope: ENVELOPE });
    await t.mutation(api.sessoes_login.cancelar, { sessionId: ID, token: LEITURA, papel: "reader" });
    const [linha] = await t.run((ctx) => ctx.db.query("loginSessions").collect());
    expect(linha.encryptedEnvelope).toBeUndefined();
  });

  test("limpar apaga só o que venceu há mais que a retenção", async () => {
    const { t } = await novaSessao();
    const { internal } = await import("./_generated/api");
    vi.setSystemTime(1_800_000_000_000 + TTL_SESSAO_MS + RETENCAO_APOS_EXPIRAR_MS - 1);
    await t.mutation(internal.sessoes_login.limpar, {});
    expect(await t.run((ctx) => ctx.db.query("loginSessions").collect())).toHaveLength(1);
    vi.setSystemTime(1_800_000_000_000 + TTL_SESSAO_MS + RETENCAO_APOS_EXPIRAR_MS + 1);
    await t.mutation(internal.sessoes_login.limpar, {});
    expect(await t.run((ctx) => ctx.db.query("loginSessions").collect())).toHaveLength(0);
  });
});

describe("HTTP actions", () => {
  const post = (t: Awaited<ReturnType<typeof novaSessao>>["t"], caminho: string, corpo: unknown) =>
    t.fetch(caminho, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: typeof corpo === "string" ? corpo : JSON.stringify(corpo),
    });

  test("criar → consultar → autorizar pelo HTTP, tudo com tokens no corpo", async () => {
    const t = convexTest(schema, modules);
    const criada = await post(t, "/login/sessions", {
      sessionId: ID,
      readerTokenHash: await hashDoToken(LEITURA),
      writerTokenHash: await hashDoToken(ESCRITA),
    });
    expect(criada.status).toBe(200);
    expect(criada.headers.get("Cache-Control")).toBe("no-store");
    expect(await criada.json()).toEqual({ ok: true, expiresAtMs: 1_800_000_000_000 + TTL_SESSAO_MS });

    const status = await post(t, "/login/sessions/status", { sessionId: ID, token: ESCRITA, role: "writer" });
    expect(status.status).toBe(200);
    expect(await status.json()).toMatchObject({ status: "pending" });

    const autorizada = await post(t, "/login/sessions/authorize", {
      sessionId: ID,
      writerToken: ESCRITA,
      encryptedEnvelope: ENVELOPE,
    });
    expect(autorizada.status).toBe(200);
    const repetida = await post(t, "/login/sessions/authorize", {
      sessionId: ID,
      writerToken: ESCRITA,
      encryptedEnvelope: ENVELOPE,
    });
    expect(repetida.status).toBe(409);
    expect(await repetida.json()).toEqual({ codigo: "estado_invalido", status: "authorized" });
    expect(await t.mutation(api.sessoes_login.reivindicar, { sessionId: ID, readerToken: LEITURA })).toMatchObject({
      ok: true,
    });
  });

  test("erros uniformes: token errado e sessão inexistente dão o mesmo 404", async () => {
    const { t } = await novaSessao();
    const a = await post(t, "/login/sessions/status", { sessionId: ID, token: "X".repeat(43), role: "writer" });
    const b = await post(t, "/login/sessions/status", {
      sessionId: "naoExisteFicticia00001",
      token: ESCRITA,
      role: "writer",
    });
    expect([a.status, b.status]).toEqual([404, 404]);
    expect(await a.json()).toEqual(await b.json());
  });

  test("recusa JSON inválido, corpo não objeto, papel inválido e corpo grande", async () => {
    const { t } = await novaSessao();
    expect((await post(t, "/login/sessions", "{nao json")).status).toBe(400);
    expect((await post(t, "/login/sessions", "[1]")).status).toBe(400);
    expect((await post(t, "/login/sessions/status", { sessionId: ID, token: ESCRITA, role: "admin" })).status).toBe(
      400,
    );
    expect((await post(t, "/login/sessions", JSON.stringify({ lixo: "x".repeat(33 * 1024) }))).status).toBe(413);
    expect((await post(t, "/login/sessions/authorize", { sessionId: ID, writerToken: ESCRITA })).status).toBe(400);
  });

  test("#44.2: o celular recusa (escritor) e o leitor vê cancelled", async () => {
    const { t } = await novaSessao();
    const errado = await post(t, "/login/sessions/cancel", { sessionId: ID, token: LEITURA, papel: "escritor" });
    expect(errado.status).toBe(404);
    expect(await errado.json()).toEqual({ codigo: "sessao_invalida" });
    const r = await post(t, "/login/sessions/cancel", { sessionId: ID, token: ESCRITA, papel: "escritor" });
    expect(r.status).toBe(200);
    expect(r.headers.get("Cache-Control")).toBe("no-store");
    expect(await consultar(t, LEITURA, "reader")).toMatchObject({ status: "cancelled" });
    const repetido = await post(t, "/login/sessions/cancel", { sessionId: ID, token: LEITURA, papel: "leitor" });
    expect(repetido.status).toBe(409);
    expect(await repetido.json()).toEqual({ codigo: "estado_invalido", status: "cancelled" });
  });

  test("cancelar: leitor também cancela; papel fora de escritor/leitor é 400", async () => {
    const { t } = await novaSessao();
    expect((await post(t, "/login/sessions/cancel", { sessionId: ID, token: ESCRITA, papel: "writer" })).status).toBe(
      400,
    );
    expect((await post(t, "/login/sessions/cancel", { sessionId: ID, token: LEITURA, papel: "leitor" })).status).toBe(
      200,
    );
  });

  test("GET não é aceito nas rotas de login (token fora de URL)", async () => {
    const { t } = await novaSessao();
    const r = await t.fetch(`/login/sessions/status?sessionId=${ID}&token=${ESCRITA}`, { method: "GET" });
    expect(r.status).toBe(404);
  });
});
