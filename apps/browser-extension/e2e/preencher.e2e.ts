import { expect, test, type Page } from "@playwright/test";
import { preencherNaPagina } from "../lib/preencher.pagina";

// Página HTTPS fictícia servida por route.fulfill: nenhuma rede, nenhum dado real.
const ORIGEM = "https://exemplo.test";
const HTML = `<form><input id="u" type="email"><input id="s" type="password"></form>
  <iframe id="f" srcdoc="<input id='fu' type='email'><input id='fs' type='password'>"></iframe>`;

async function abrir(page: Page, origem = ORIGEM) {
  await page.route("https://**/*", (route) => route.fulfill({ contentType: "text/html", body: HTML }));
  await page.goto(`${origem}/login`);
}

const rodar = (page: Page, origem: string) =>
  page.evaluate(
    ([fonte, o]) =>
      new Function(`return (${fonte})`)()(o, { username: "usuario@exemplo.test", password: "senha-ficticia" }),
    [preencherNaPagina.toString(), origem] as const,
  );

test("preenche quando a origem da página é a esperada", async ({ page }) => {
  await abrir(page);
  expect(await rodar(page, ORIGEM)).toBe(true);
  await expect(page.locator("#u")).toHaveValue("usuario@exemplo.test");
  await expect(page.locator("#s")).toHaveValue("senha-ficticia");
});

test("recusa e não escreve quando a origem é outra", async ({ page }) => {
  await abrir(page);
  expect(await rodar(page, "https://atacante.test")).toBe(false);
  await expect(page.locator("#u")).toHaveValue("");
  await expect(page.locator("#s")).toHaveValue("");
});

test("recusa dentro de iframe, mesmo com a origem igual", async ({ page }) => {
  await abrir(page);
  const frame = page.frame({ url: /about:srcdoc/ })!;
  const r = await frame.evaluate(
    ([fonte, o]) => new Function(`return (${fonte})`)()(o, { username: "x", password: "y" }),
    [preencherNaPagina.toString(), "about:srcdoc"] as const,
  );
  expect(r).toBe(false);
  await expect(frame.locator("#fs")).toHaveValue("");
});
