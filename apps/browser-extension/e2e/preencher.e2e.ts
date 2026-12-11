import { expect, test, type Page } from "@playwright/test";
import { preencherNaPagina } from "../lib/preencher.pagina";

// Página HTTPS fictícia servida por route.fulfill: nenhuma rede, nenhum dado real.
const ORIGEM = "https://exemplo.test";
const HTML = `<form><input id="u" type="email"><input id="s" type="password"></form>
  <iframe id="f" srcdoc="<input id='fu' type='email'><input id='fs' type='password'>"></iframe>`;

// #49: sites em duas etapas, primeiro só o e-mail, depois só a senha
const SO_EMAIL = `<form><input id="u" type="email" autocomplete="username"><button>Continuar</button></form>`;
const SENHA_ESCONDIDA = `<form><input id="u" type="email" autocomplete="username"><input id="s" type="password" style="display:none"><button>Continuar</button></form>`;
const SENHA_FORA_DA_TELA = `<form><input id="u" type="email" autocomplete="username"><input id="s" type="password" aria-hidden="true" tabindex="-1" style="position:absolute;left:-9999px"><button>Continuar</button></form>`;
const SO_SENHA = `<form><input id="s" type="password"><button>Entrar</button></form>`;

async function abrir(page: Page, origem = ORIGEM, html = HTML) {
  await page.route("https://**/*", (route) => route.fulfill({ contentType: "text/html", body: html }));
  await page.goto(`${origem}/login`);
}

const TUDO = { username: "usuario@exemplo.test", password: "senha-ficticia" };

const rodar = (page: Page, origem: string, campos: Record<string, string> = TUDO) =>
  page.evaluate(([fonte, o, c]) => new Function(`return (${fonte})`)()(o, c), [
    preencherNaPagina.toString(),
    origem,
    campos,
  ] as const);

test("preenche quando a origem da página é a esperada", async ({ page }) => {
  await abrir(page);
  expect(await rodar(page, ORIGEM)).toBe("completo");
  await expect(page.locator("#u")).toHaveValue("usuario@exemplo.test");
  await expect(page.locator("#s")).toHaveValue("senha-ficticia");
});

test("recusa e não escreve quando a origem é outra", async ({ page }) => {
  await abrir(page);
  expect(await rodar(page, "https://atacante.test")).toBe("nada");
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
  expect(r).toBe("nada");
  await expect(frame.locator("#fs")).toHaveValue("");
});

test("duas etapas: tela só de e-mail recebe o usuário e a próxima só a senha", async ({ page }) => {
  await abrir(page, ORIGEM, SO_EMAIL);
  expect(await rodar(page, ORIGEM)).toBe("so_usuario");
  await expect(page.locator("#u")).toHaveValue("usuario@exemplo.test");
  await page.unroute("https://**/*");
  await abrir(page, ORIGEM, SO_SENHA);
  expect(await rodar(page, ORIGEM, { password: "senha-ficticia" })).toBe("completo");
  await expect(page.locator("#s")).toHaveValue("senha-ficticia");
});

test("duas etapas: senha sozinha não vai para tela sem campo de senha", async ({ page }) => {
  await abrir(page, ORIGEM, SO_EMAIL);
  expect(await rodar(page, ORIGEM, { password: "senha-ficticia" })).toBe("nada");
  await expect(page.locator("#u")).toHaveValue("");
});

for (const [nome, html] of [
  ["display:none", SENHA_ESCONDIDA],
  ["fora da tela", SENHA_FORA_DA_TELA],
] as const) {
  test(`duas etapas: senha escondida (${nome}) não conta como campo de senha`, async ({ page }) => {
    await abrir(page, ORIGEM, html);
    expect(await rodar(page, ORIGEM)).toBe("so_usuario");
    await expect(page.locator("#u")).toHaveValue("usuario@exemplo.test");
    await expect(page.locator("#s")).toHaveValue("");
  });
}

test("duas etapas na mesma página: some o e-mail, aparece a senha", async ({ page }) => {
  await abrir(page, ORIGEM, SENHA_ESCONDIDA);
  expect(await rodar(page, ORIGEM)).toBe("so_usuario");
  await page.evaluate(() => {
    document.getElementById("u")!.style.display = "none";
    document.getElementById("s")!.style.display = "";
  });
  expect(await rodar(page, ORIGEM, { password: "senha-ficticia" })).toBe("completo");
  await expect(page.locator("#s")).toHaveValue("senha-ficticia");
});
