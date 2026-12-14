import "@cofre/design-system/tokens.css";
import "./popup.css";
import qrcode from "qrcode-generator";
import type { Estado, Pedido, Resposta } from "../../lib/mensagens";
import { orbe } from "./orbe";

// Telas da prancheta "Popup da extensão" (packages/design-system/preview). Texto entra só por textContent.
const PRAZO_S = 120; // igual a PRAZO_SESSAO_MS do background
const topo = document.querySelector<HTMLElement>("#topo")!;
const tela = document.querySelector<HTMLElement>("#tela")!;
let site = "";
let abaId: number | undefined;
let geracao = 0; // cada tela nova invalida as esperas e o relógio da anterior

async function chamar<T>(p: Pedido): Promise<T> {
  const r = (await browser.runtime.sendMessage(p)) as Resposta<T> | undefined;
  if (!r?.ok) throw new Error(r?.erro ?? "falha");
  return r.dados;
}

function el<K extends keyof HTMLElementTagNameMap>(tag: K, cls = "", texto = "") {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (texto) e.textContent = texto;
  return e;
}

function icone(id: string, cls = "ic") {
  const ns = "http://www.w3.org/2000/svg";
  const svg = document.createElementNS(ns, "svg");
  svg.setAttribute("class", cls);
  svg.setAttribute("aria-hidden", "true");
  const use = svg.appendChild(document.createElementNS(ns, "use"));
  use.setAttribute("href", `#${id}`);
  return svg;
}

function botao(texto: string, cls: string, aoClicar: () => void, ic?: string) {
  const b = el("button", `btn ${cls}`);
  b.type = "button";
  if (ic) b.append(icone(ic));
  b.append(texto);
  b.addEventListener("click", aoClicar);
  return b;
}

function cabecalho() {
  const config = el("button", "icone-btn");
  config.type = "button";
  config.setAttribute("aria-label", "Configurações");
  config.append(icone("gear"));
  config.addEventListener("click", () => void configuracoes().catch(falhou));
  const tile = el("span", "tile sm", "C");
  tile.setAttribute("aria-hidden", "true");
  topo.replaceChildren(tile, el("span", "nome", "Cofre"), el("span", "site", site), config);
}

/** Troca a tela inteira; devolve a geração para as esperas saberem se ainda valem. */
function mostrar(corpo: Node[], acoes: HTMLButtonElement[] = [], par = false) {
  const minha = ++geracao;
  const c = el("div", "pp-corpo");
  c.append(...corpo);
  tela.replaceChildren(c);
  if (acoes.length) {
    const a = el("div", par ? "pp-acoes par" : "pp-acoes");
    a.append(...acoes);
    tela.append(a);
  }
  return minha;
}

function estado(tom: "good" | "warn" | "crit", ic: string) {
  const s = el("span", `estado-ic ${tom}`);
  s.append(icone(ic, "ic lg"));
  return s;
}

const mono = (t: string) => el("span", "mono", t);

function paragrafo(...partes: (string | Node)[]) {
  const p = el("p");
  p.append(...partes);
  return p;
}

function blocoQr(qr: string) {
  const q = qrcode(0, "L");
  q.addData(qr);
  q.make();
  const n = q.getModuleCount() + 8; // 4 módulos de zona silenciosa de cada lado
  const lado = 4 * n;
  const cv = el("canvas");
  cv.width = cv.height = lado;
  cv.setAttribute("role", "img");
  cv.setAttribute("aria-label", "QR-Code para ler com o Cofre no celular");
  const ctx = cv.getContext("2d")!;
  const bloco = el("div", "qr-bloco");
  bloco.append(cv);
  // módulos na cor do fundo, sobre a placa clara do CSS
  requestAnimationFrame(() => {
    ctx.fillStyle = getComputedStyle(document.body).backgroundColor;
    for (let y = 0; y < n - 8; y++)
      for (let x = 0; x < n - 8; x++) if (q.isDark(y, x)) ctx.fillRect((x + 4) * 4, (y + 4) * 4, 4, 4);
  });
  return bloco;
}

function contagem(minha: number) {
  const caixa = el("div", "contagem");
  const linha = el("div", "linha");
  const espera = el("span", "espera");
  espera.append(orbe("background", "sm"), "Esperando a leitura");
  const tempo = el("span", "tempo");
  const trilho = el("div", "trilho");
  trilho.setAttribute("aria-hidden", "true");
  const barra = trilho.appendChild(el("i"));
  linha.append(espera, tempo);
  caixa.append(linha, trilho);
  const fim = Date.now() + PRAZO_S * 1000;
  const tique = () => {
    if (minha !== geracao) return clearInterval(id);
    const resta = Math.max(0, Math.ceil((fim - Date.now()) / 1000));
    tempo.textContent = `${Math.floor(resta / 60)}:${String(resta % 60).padStart(2, "0")}`;
    barra.style.transform = `scaleX(${resta / PRAZO_S})`;
    caixa.classList.toggle("acabando", resta <= 20);
  };
  const id = setInterval(tique, 1000);
  tique();
  return caixa;
}

const fechar = () => botao("Fechar", "secundario bloco", () => window.close());

function falhou(e: unknown, deNovo?: () => Promise<void>, minha = geracao) {
  if (minha !== geracao) return; // o usuário já saiu desta tela (cancelou, abriu configurações)
  const causa = e instanceof Error ? e.message : "falha";
  const tentar = () => void (deNovo ?? inicio)().catch((x) => falhou(x, deNovo));
  if (causa === "nao_pareado" || causa === "sessao_perdida") return void inicio().catch((x) => falhou(x));
  if (causa === "expirado")
    return void mostrar(
      [
        estado("warn", "clock"),
        el("h3", "", "O QR-Code expirou"),
        paragrafo("Cada QR-Code vale 2 minutos. Gere um novo e leia com o celular."),
      ],
      [botao("Gerar novo", "primario bloco", tentar, "arrows-clockwise")],
    );
  if (causa === "origem")
    return void mostrar(
      [
        estado("warn", "x"),
        el("h3", "", "Site sem conexão segura"),
        paragrafo("O Cofre só guarda credenciais de sites https."),
      ],
      [fechar()],
    );
  if (causa === "alvo" || causa === "preenchimento")
    return void mostrar(
      [
        estado("warn", "magnifying-glass"),
        el("h3", "", "Formulário não reconhecido"),
        paragrafo("Não achamos campos de login nesta página. Abra a página de entrar do site e tente de novo."),
      ],
      [botao("Tentar de novo", "secundario bloco", tentar)],
    );
  if (causa === "aba")
    return void mostrar(
      [
        estado("warn", "magnifying-glass"),
        el("h3", "", "Não deu para ler esta aba"),
        paragrafo(
          "O navegador só libera a aba em que você clicou no Cofre. Clique no ícone do Cofre na página do site e tente de novo.",
        ),
      ],
      [fechar()],
    );
  if (causa === "cancelada")
    return void mostrar(
      [
        estado("crit", "x"),
        el("h3", "", "Pedido recusado"),
        paragrafo("O pedido foi recusado ou cancelado no celular. Nada foi preenchido."),
      ],
      [botao("Fechar", "secundario", () => window.close()), botao("Tentar de novo", "primario", tentar)],
      true,
    );
  mostrar(
    [
      estado("crit", "x"),
      el("h3", "", "Não deu certo"),
      paragrafo("Algo falhou no caminho até o celular. Tente de novo em instantes."),
    ],
    [botao("Fechar", "secundario", () => window.close()), botao("Tentar de novo", "primario", tentar)],
    true,
  );
}

/** ADR-030: sempre à mostra, inclusive pareado (o vínculo pode ser com o celular de outra pessoa). */
const botaoAvulso = () =>
  botao("Entrar sem parear", "fantasma bloco sm", () => {
    mostrar([orbe("working")]); // nova geração: a recusa do pedido assinado que o avulso cancela não aparece
    void entrarAvulso().catch((e) => falhou(e, entrarAvulso));
  });

/** `automatico`: ao abrir numa página de login já pareada, o QR aparece sem clique (ADR-031). */
async function inicio(automatico = false) {
  cabecalho();
  mostrar([orbe("working")]);
  const { pareado, formulario } = await chamar<Estado>({ tipo: "estado", tabId: abaId });
  if (automatico && pareado && site && formulario) return entrar().catch((e) => falhou(e, entrar));
  if (!pareado)
    return void mostrar(
      [
        orbe("idle"),
        el("h3", "", "Entre com o celular"),
        paragrafo("Vincule este computador para entrar sempre pelo Cofre do seu celular."),
      ],
      [
        botao(
          "Vincular este computador",
          "primario bloco",
          () => void parear().catch((e) => falhou(e, parear)),
          "link",
        ),
        botaoAvulso(),
      ],
    );
  mostrar(
    [
      orbe("idle"),
      el("h3", "", site ? "Entrar neste site" : "Entrar com o celular"),
      site
        ? paragrafo("O celular preenche o login de ", mono(site), ".")
        : paragrafo("Abra a página de entrar de um site."),
    ],
    site
      ? [
          botao(
            "Entrar com o celular",
            "primario bloco",
            () => void entrar().catch((e) => falhou(e, entrar)),
            "sign-in",
          ),
          botao(
            "Adicionar ao cofre",
            "secundario bloco",
            () => void adicionar().catch((e) => falhou(e, adicionar)),
            "plus",
          ),
          botaoAvulso(),
        ]
      : [
          botao(
            "Entrar com o celular",
            "primario bloco",
            () => void entrar().catch((e) => falhou(e, entrar)),
            "sign-in",
          ),
          botaoAvulso(),
        ],
  );
}

/** QR com contagem; Cancelar encerra a sessão e volta ao início. */
function telaQr(qr: string, sessionId: string, avulso = false) {
  const cancelar = botao("Cancelar", "fantasma bloco sm", () => {
    ++geracao;
    void chamar({ tipo: "cancelar", sessionId }).finally(() => void inicio().catch((e) => falhou(e)));
  });
  const corpo: Node[] = [el("h3", "", "Leia com o Cofre no celular"), blocoQr(qr)];
  if (avulso) corpo.push(paragrafo("Login avulso: só preenche, e nada fica salvo neste computador."));
  // no login assinado (que pode ter começado sozinho) o avulso continua a um clique
  const minha = mostrar(corpo, avulso ? [cancelar] : [botaoAvulso(), cancelar]);
  tela.firstElementChild!.append(contagem(minha));
  return minha;
}

async function parear() {
  const { sessionId, qr } = await chamar<{ sessionId: string; qr: string }>({ tipo: "parear" });
  const minha = telaQr(qr, sessionId);
  const r = await chamar<{ codigo: string; deviceName: string }>({ tipo: "aguardarPareamento", sessionId }).catch(
    (e) => {
      falhou(e, parear, minha);
      return undefined;
    },
  );
  if (!r || minha !== geracao) return;
  const caixa = el("div", "codigo-caixa");
  caixa.append(
    el("span", "ct", "Código de confirmação"),
    el("span", "codigo", r.codigo),
    el("span", "nota", "O celular precisa mostrar o mesmo código."),
  );
  const confirmou = botao("O celular confirmou", "primario bloco", () => {
    const agora = ++geracao;
    void chamar({ tipo: "confirmarPareamento", sessionId }).then(
      () => inicio(),
      (e) => falhou(e, parear, agora),
    );
  });
  const cancelar = botao("Cancelar", "fantasma bloco sm", () => {
    ++geracao;
    void chamar({ tipo: "cancelar", sessionId }).finally(() => void inicio().catch((e) => falhou(e)));
  });
  mostrar(
    [
      orbe("working"),
      el("h3", "", "Confirme no celular"),
      paragrafo("Confira se o ", el("b", "", r.deviceName), " mostra este código."),
      caixa,
    ],
    [confirmou, cancelar],
  );
}

const entrarAvulso = (): Promise<void> => entrar(true);

/** `avulso` (ADR-030): QR sem assinatura, sem pareamento e sem envio automático. */
async function entrar(avulso = false): Promise<void> {
  const [aba] = await browser.tabs.query({ active: true, currentWindow: true });
  if (aba?.id === undefined) throw new Error("alvo");
  const { sessionId, qr } = await chamar<{ sessionId: string; qr: string }>({
    tipo: avulso ? "loginAvulso" : "login",
    tabId: aba.id,
    campos: ["username", "password"],
  });
  const minha = telaQr(qr, sessionId, avulso);
  const deNovo = avulso ? entrarAvulso : () => entrar();
  let etapa: "pronto" | "senha";
  let enviou: boolean;
  try {
    ({ etapa, enviou } = await chamar<{ etapa: "pronto" | "senha"; enviou: boolean }>({
      tipo: "aguardarLogin",
      sessionId,
    }));
  } catch (e) {
    return falhou(e, deNovo, minha);
  }
  if (minha !== geracao) return;
  if (etapa === "senha") {
    // #49/ADR-033: site em duas etapas; o background guarda a senha em memória e a preenche na próxima tela
    mostrar(
      [
        estado("good", "check"),
        el("h3", "", "Usuário preenchido"),
        enviou
          ? paragrafo("Avançando no site… o Cofre preenche a senha na próxima tela (até 1 min).")
          : paragrafo("Clique em Continuar no site. O Cofre preenche a senha na próxima tela (até 1 min)."),
      ],
      [fechar()],
    );
    return;
  }
  mostrar(
    [
      estado("good", "check"),
      el("h3", "", enviou ? "Pronto, você entrou" : "Login preenchido"),
      enviou
        ? paragrafo("O Cofre preencheu e enviou o login de ", mono(site), ".")
        : paragrafo("Confira os campos e envie o formulário na página."),
    ],
    [fechar()],
  );
}

/** ADR-032: o celular cria a credencial deste site; a extensão só recebe a confirmação, nunca a senha. */
async function adicionar() {
  const [aba] = await browser.tabs.query({ active: true, currentWindow: true });
  if (aba?.id === undefined) throw new Error("aba");
  const { sessionId, qr } = await chamar<{ sessionId: string; qr: string }>({ tipo: "adicionar", tabId: aba.id });
  const minha = telaQr(qr, sessionId);
  try {
    await chamar({ tipo: "aguardarAdicionar", sessionId });
  } catch (e) {
    return falhou(e, adicionar, minha);
  }
  if (minha !== geracao) return;
  mostrar(
    [
      estado("good", "check"),
      el("h3", "", "Salvo no cofre"),
      paragrafo("A credencial de ", mono(site), " ficou no celular."),
    ],
    [fechar()],
  );
}

async function configuracoes() {
  const voltar = el("button", "voltar");
  voltar.type = "button";
  voltar.append(icone("arrow-left"), "Voltar");
  voltar.addEventListener("click", () => void inicio().catch((e) => falhou(e)));
  topo.replaceChildren(voltar, el("span", "nome", "Configurações"));
  mostrar([orbe("working")]);
  const { pareado, envioAutomatico } = await chamar<Estado>({ tipo: "estado" });
  const pill = el("span", pareado ? "pill good" : "pill");
  pill.append(icone(pareado ? "check" : "link-break"), pareado ? "Vinculado" : "Sem vínculo");
  const dados = el("dl", "dados");
  const linha = el("div");
  const dd = el("dd");
  dd.append(pill);
  linha.append(el("dt", "", "Vínculo"), dd);
  // ADR-031: enviar o formulário depois de preencher; desligado, a pessoa confere e envia
  const envio = el("input");
  envio.type = "checkbox";
  envio.id = "envio";
  envio.checked = envioAutomatico;
  envio.addEventListener("change", () => {
    envio.disabled = true;
    void chamar({ tipo: "envioAutomatico", ligado: envio.checked })
      .catch(() => (envio.checked = !envio.checked))
      .finally(() => (envio.disabled = false));
  });
  const rotulo = el("label", "", "Entrar sozinho depois de preencher");
  rotulo.htmlFor = "envio";
  const linhaEnvio = el("div", "opcao");
  const ddEnvio = el("dd");
  ddEnvio.append(envio, rotulo);
  linhaEnvio.append(el("dt", "", "Envio"), ddEnvio);
  dados.append(linha, linhaEnvio);
  const desvincular = botao(
    "Desvincular este computador",
    "perigo bloco",
    () =>
      void chamar({ tipo: "desparear" })
        .then(() => inicio())
        .catch((e) => falhou(e)),
    "link-break",
  );
  mostrar([dados], pareado ? [desvincular] : []);
  tela.firstElementChild!.classList.add("esq");
}

void (async () => {
  try {
    const [aba] = await browser.tabs.query({ active: true, currentWindow: true });
    site = aba?.url?.startsWith("http") ? new URL(aba.url).hostname : "";
    abaId = aba?.id;
  } catch {
    site = "";
  }
  await inicio(true);
})().catch((e) => falhou(e));
