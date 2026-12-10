// Validação manual da subscription contra um deployment DEV (não roda no CI).
// Uso: CONVEX_URL=<.convex.cloud> CONVEX_SITE_URL=<.convex.site> node scripts/validar-subscription.script.ts
// Dados e tokens são fictícios (aleatórios); nada é impresso além dos status.
import { createHash, randomBytes } from "node:crypto";
import { ConvexClient } from "convex/browser";
import { anyApi } from "convex/server";

const urlCloud = process.env.CONVEX_URL ?? process.env.WXT_CONVEX_URL;
const urlSite = process.env.CONVEX_SITE_URL;
if (!urlCloud || !urlSite) throw new Error("defina CONVEX_URL (ou WXT_CONVEX_URL) e CONVEX_SITE_URL");
// Só roda contra dev: exige CONVEX_DEPLOYMENT "dev:..." e recusa a URL de produção, se conhecida.
if (!process.env.CONVEX_DEPLOYMENT?.startsWith("dev"))
  throw new Error("recusado: exige CONVEX_DEPLOYMENT começando com dev");
const urlProd = process.env.CONVEX_URL_PROD;
if (urlProd && [urlCloud, urlSite].some((u) => u.replace(/\/$/, "") === urlProd.replace(/\/$/, "")))
  throw new Error("recusado: URL de produção");

const b64 = (n: number) => randomBytes(n).toString("base64url");
const sessionId = b64(22);
const leitura = b64(32);
const escrita = b64(32);
const hash = (t: string) => createHash("sha256").update(t, "utf8").digest("hex");
const envelope = { encapsulatedKey: b64(32), ciphertext: b64(48) };

const post = async (caminho: string, corpo: unknown) => {
  const r = await fetch(`${urlSite}${caminho}`, { method: "POST", body: JSON.stringify(corpo) });
  return { status: r.status, corpo: (await r.json()) as Record<string, unknown> };
};

const vistos: string[] = [];
const esperar = (status: string, ms = 15_000) =>
  new Promise<void>((ok, erro) => {
    const t0 = Date.now();
    const id = setInterval(() => {
      if (vistos.includes(status)) (clearInterval(id), ok());
      else if (Date.now() - t0 > ms)
        (clearInterval(id), erro(new Error(`timeout esperando ${status}; vistos=${vistos}`)));
    }, 50);
  });

const cliente = new ConvexClient(urlCloud);
try {
  const criada = await post("/login/sessions", {
    sessionId,
    readerTokenHash: hash(leitura),
    writerTokenHash: hash(escrita),
  });
  console.log("criar (HTTP):", criada.status, criada.corpo.ok);

  const cancelar = cliente.onUpdate(
    anyApi.sessoes_login.consultar,
    { sessionId, token: leitura, papel: "reader" },
    (v: { status: string } | null) => {
      const s = v?.status ?? "null";
      if (vistos.at(-1) !== s) (vistos.push(s), console.log("onUpdate:", s));
    },
  );
  await esperar("pending");

  const aut = await post("/login/sessions/authorize", { sessionId, writerToken: escrita, encryptedEnvelope: envelope });
  console.log("autorizar (HTTP):", aut.status);
  await esperar("authorized");

  const rei = (await cliente.mutation(anyApi.sessoes_login.reivindicar, { sessionId, readerToken: leitura })) as {
    ok: boolean;
    encryptedEnvelope?: typeof envelope;
  };
  console.log(
    "reivindicar: ok =",
    rei.ok,
    "| envelope igual ao enviado =",
    rei.encryptedEnvelope?.encapsulatedKey === envelope.encapsulatedKey &&
      rei.encryptedEnvelope?.ciphertext === envelope.ciphertext,
  );
  await esperar("consumed");

  const outra = await cliente.mutation(anyApi.sessoes_login.reivindicar, { sessionId, readerToken: leitura });
  console.log("segunda reivindicação:", JSON.stringify(outra));
  cancelar();

  const esperado = ["pending", "authorized", "consumed"];
  const bate = JSON.stringify(vistos) === JSON.stringify(esperado) && rei.ok;
  console.log("sequência vista:", vistos.join(" -> "), bate ? "| OK" : "| FALHOU");
  process.exitCode = bate ? 0 : 1;
} finally {
  await cliente.close();
}
