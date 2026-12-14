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

// #49/ADR-033: sites em duas etapas, primeiro só o e-mail, depois só a senha
const SO_EMAIL = `<form method="post" action="/proximo"><input id="u" type="email" autocomplete="username"><button>Continuar</button></form>`;
const SENHA_ESCONDIDA = `<form><input id="u" type="email" autocomplete="username"><input id="s" type="password" style="display:none"><button>Continuar</button></form>`;
const SENHA_FORA_DA_TELA = `<form><input id="u" type="email" autocomplete="username"><input id="s" type="password" aria-hidden="true" tabindex="-1" style="position:absolute;left:-9999px"><button>Continuar</button></form>`;
const SO_SENHA = `<form method="post" action="/entrar"><input id="s" type="password"><button>Entrar</button></form>`;
// SPA sem <form>: o botão de continuar só marca que foi clicado
const SPA_EMAIL = `<input id="u" type="email" autocomplete="username">
  <button type="button" id="ajuda" onclick="document.body.dataset.clicou='ajuda'">Ajuda</button>
  <button type="button" id="c" onclick="document.body.dataset.clicou='continuar'">Continuar</button>`;

test.beforeAll(() => {
  if (!existsSync(SCRIPT)) throw new Error(`falta ${SCRIPT}: rode \`pnpm build\` antes do e2e`);
});

async function abrir(page: Page, html = HTML) {
  await page.unroute("https://**/*");
  await page.route("https://**/*", (route) => route.fulfill({ contentType: "text/html", body: html }));
  await page.goto(`${ORIGEM}/login`);
}

async function rodar(alvo: Page | Frame, origem: string, enviar: boolean, campos: Record<string, string> = CAMPOS) {
  await alvo.addScriptTag({ path: SCRIPT });
  return alvo.evaluate(
    ([o, c, e]) =>
      (globalThis as unknown as { cofrePreencher: (o: string, c: object, e: boolean) => unknown }).cofrePreencher(
        o,
        c,
        e,
      ),
    [origem, campos, enviar] as const,
  );
}

test("preenche sem enviar quando o envio automático está desligado", async ({ page }) => {
  await abrir(page);
  expect(await rodar(page, ORIGEM, false)).toEqual({ etapa: "completo", enviou: false });
  await expect(page.locator("#u")).toHaveValue(CAMPOS.username);
  await expect(page.locator("#s")).toHaveValue(CAMPOS.password);
});

test("preenche e envia o formulário da mesma origem", async ({ page }) => {
  await abrir(page);
  const pedido = page.waitForRequest((r) => r.method() === "POST" && r.url() === `${ORIGEM}/entrar`);
  expect(await rodar(page, ORIGEM, true)).toEqual({ etapa: "completo", enviou: true });
  await pedido;
});

test("não envia quando o action aponta para outra origem", async ({ page }) => {
  await abrir(page);
  await page.evaluate(() => document.querySelector("form")!.setAttribute("action", "https://atacante.test/x"));
  expect(await rodar(page, ORIGEM, true)).toEqual({ etapa: "completo", enviou: false });
});

test("recusa e não escreve quando a origem é outra", async ({ page }) => {
  await abrir(page);
  expect(await rodar(page, "https://atacante.test", true)).toEqual({ etapa: "nada", enviou: false });
  await expect(page.locator("#u")).toHaveValue("");
  await expect(page.locator("#s")).toHaveValue("");
});

test("recusa dentro de iframe, mesmo com a origem igual", async ({ page }) => {
  await abrir(page);
  const frame = page.frame({ url: /about:srcdoc/ })!;
  expect(await rodar(frame, "about:srcdoc", true)).toEqual({ etapa: "nada", enviou: false });
  await expect(frame.locator("#fs")).toHaveValue("");
});

test("limpa o que já estava nos campos antes de escrever", async ({ page }) => {
  await abrir(page);
  await page.fill("#u", "resto@antigo.test");
  await page.fill("#s", "lixo");
  expect(await rodar(page, ORIGEM, false)).toEqual({ etapa: "completo", enviou: false });
  await expect(page.locator("#u")).toHaveValue(CAMPOS.username);
  await expect(page.locator("#s")).toHaveValue(CAMPOS.password);
});

test("duas etapas: tela só de e-mail recebe o usuário e a próxima só a senha", async ({ page }) => {
  await abrir(page, SO_EMAIL);
  expect(await rodar(page, ORIGEM, false)).toEqual({ etapa: "so_usuario", enviou: false });
  await expect(page.locator("#u")).toHaveValue(CAMPOS.username);
  await abrir(page, SO_SENHA);
  expect(await rodar(page, ORIGEM, false, { password: CAMPOS.password })).toEqual({ etapa: "completo", enviou: false });
  await expect(page.locator("#s")).toHaveValue(CAMPOS.password);
});

test("duas etapas: com envio, a primeira etapa envia o formulário e a segunda envia a senha", async ({ page }) => {
  await abrir(page, SO_EMAIL);
  const proximo = page.waitForRequest((r) => r.method() === "POST" && r.url() === `${ORIGEM}/proximo`);
  expect(await rodar(page, ORIGEM, true)).toEqual({ etapa: "so_usuario", enviou: true });
  await proximo;
  await abrir(page, SO_SENHA);
  const entrar = page.waitForRequest((r) => r.method() === "POST" && r.url() === `${ORIGEM}/entrar`);
  expect(await rodar(page, ORIGEM, true, { password: CAMPOS.password })).toEqual({ etapa: "completo", enviou: true });
  await entrar;
});

// React 19: form com action-função vira `action="javascript:throw ..."`; o JS da página trata o submit
const REACT = (campo: string) =>
  `<form action="javascript:throw new Error('React')">${campo}<button type="submit">Continue with email</button></form>
  <script>document.querySelector("form").addEventListener("submit", (e) => { e.preventDefault(); document.body.dataset.enviou = "sim"; });</script>`;

test("form React (action javascript:) envia nas duas etapas", async ({ page }) => {
  await abrir(page, REACT(`<input id="u" type="email" name="email" autocomplete="username">`));
  expect(await rodar(page, ORIGEM, true)).toEqual({ etapa: "so_usuario", enviou: true });
  await expect(page.locator("body")).toHaveAttribute("data-enviou", "sim");
  await abrir(page, REACT(`<input id="s" type="password">`));
  expect(await rodar(page, ORIGEM, true, { password: CAMPOS.password })).toEqual({ etapa: "completo", enviou: true });
  await expect(page.locator("body")).toHaveAttribute("data-enviou", "sim");
});

test("duas etapas em SPA sem <form>: clica só no botão Continuar", async ({ page }) => {
  await abrir(page, SPA_EMAIL);
  expect(await rodar(page, ORIGEM, true)).toEqual({ etapa: "so_usuario", enviou: true });
  await expect(page.locator("body")).toHaveAttribute("data-clicou", "continuar");
});

test("duas etapas: senha sozinha não vai para tela sem campo de senha", async ({ page }) => {
  await abrir(page, SO_EMAIL);
  expect(await rodar(page, ORIGEM, true, { password: CAMPOS.password })).toEqual({ etapa: "nada", enviou: false });
  await expect(page.locator("#u")).toHaveValue("");
});

for (const [nome, html] of [
  ["display:none", SENHA_ESCONDIDA],
  ["fora da tela", SENHA_FORA_DA_TELA],
] as const) {
  test(`duas etapas: senha escondida (${nome}) não conta como campo de senha`, async ({ page }) => {
    await abrir(page, html);
    expect(await rodar(page, ORIGEM, false)).toEqual({ etapa: "so_usuario", enviou: false });
    await expect(page.locator("#u")).toHaveValue(CAMPOS.username);
    await expect(page.locator("#s")).toHaveValue("");
  });
}

test("duas etapas na mesma página: some o e-mail, aparece a senha", async ({ page }) => {
  await abrir(page, SENHA_ESCONDIDA);
  expect(await rodar(page, ORIGEM, false)).toEqual({ etapa: "so_usuario", enviou: false });
  await page.evaluate(() => {
    document.getElementById("u")!.style.display = "none";
    document.getElementById("s")!.style.display = "";
  });
  expect(await rodar(page, ORIGEM, false, { password: CAMPOS.password })).toEqual({ etapa: "completo", enviou: false });
  await expect(page.locator("#s")).toHaveValue(CAMPOS.password);
});
