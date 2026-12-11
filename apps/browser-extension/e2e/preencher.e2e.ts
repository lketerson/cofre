import { existsSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { expect, test, type Frame, type Page } from "@playwright/test";

// O script injetado de verdade (`entrypoints/preencher.ts`, empacotado pelo WXT). Rode `pnpm build` antes.
const SCRIPT = fileURLToPath(new URL("../.output/chrome-mv3-prod/preencher.js", import.meta.url));

// Página HTTPS fictícia servida por route.fulfill: nenhuma rede, nenhum dado real.
const ORIGEM = "https://exemplo.test";
const HTML = `<form method="post" action="/entrar"><input id="u" type="email"><input id="s" type="password">
  <button type="submit">Entrar</button></form>
  <iframe id="f" srcdoc="<input id='fu' type='email'><input id='fs' type='password'>"></iframe>`;
const CAMPOS = { username: "usuario@exemplo.test", password: "senha-ficticia" };

test.beforeAll(() => {
  if (!existsSync(SCRIPT)) throw new Error(`falta ${SCRIPT}: rode \`pnpm build\` antes do e2e`);
});

async function abrir(page: Page) {
  await page.route("https://**/*", (route) => route.fulfill({ contentType: "text/html", body: HTML }));
  await page.goto(`${ORIGEM}/login`);
}

async function rodar(alvo: Page | Frame, origem: string, enviar: boolean) {
  await alvo.addScriptTag({ path: SCRIPT });
  return alvo.evaluate(
    ([o, c, e]) =>
      (globalThis as unknown as { cofrePreencher: (o: string, c: object, e: boolean) => unknown }).cofrePreencher(
        o,
        c,
        e,
      ),
    [origem, CAMPOS, enviar] as const,
  );
}

test("preenche sem enviar quando o envio automático está desligado", async ({ page }) => {
  await abrir(page);
  expect(await rodar(page, ORIGEM, false)).toEqual({ preencheu: true, enviou: false });
  await expect(page.locator("#u")).toHaveValue(CAMPOS.username);
  await expect(page.locator("#s")).toHaveValue(CAMPOS.password);
});

test("preenche e envia o formulário da mesma origem", async ({ page }) => {
  await abrir(page);
  const pedido = page.waitForRequest((r) => r.method() === "POST" && r.url() === `${ORIGEM}/entrar`);
  expect(await rodar(page, ORIGEM, true)).toEqual({ preencheu: true, enviou: true });
  await pedido;
});

test("não envia quando o action aponta para outra origem", async ({ page }) => {
  await abrir(page);
  await page.evaluate(() => document.querySelector("form")!.setAttribute("action", "https://atacante.test/x"));
  expect(await rodar(page, ORIGEM, true)).toEqual({ preencheu: true, enviou: false });
});

test("recusa e não escreve quando a origem é outra", async ({ page }) => {
  await abrir(page);
  expect(await rodar(page, "https://atacante.test", true)).toEqual({ preencheu: false, enviou: false });
  await expect(page.locator("#u")).toHaveValue("");
  await expect(page.locator("#s")).toHaveValue("");
});

test("recusa dentro de iframe, mesmo com a origem igual", async ({ page }) => {
  await abrir(page);
  const frame = page.frame({ url: /about:srcdoc/ })!;
  expect(await rodar(frame, "about:srcdoc", true)).toEqual({ preencheu: false, enviou: false });
  await expect(frame.locator("#fs")).toHaveValue("");
});
