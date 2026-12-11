import "@cofre/design-system/tokens.css";
import "./popup.css";
import qrcode from "qrcode-generator";
import type { Pedido, Resposta } from "../../lib/mensagens";

const $ = <T extends HTMLElement>(id: string) => document.querySelector<T>(`#${id}`)!;
const mensagem = $("mensagem");
const canvas = $<HTMLCanvasElement>("qr");
const codigo = $("codigo");
const acoes = $("acoes");

async function chamar<T>(p: Pedido): Promise<T> {
  const r = (await browser.runtime.sendMessage(p)) as Resposta<T> | undefined;
  if (!r?.ok) throw new Error(r?.erro ?? "falha");
  return r.dados;
}

function desenhar(qr: string) {
  const q = qrcode(0, "L");
  q.addData(qr);
  q.make();
  const n = q.getModuleCount();
  const m = 4; // zona silenciosa
  const px = Math.floor(canvas.width / (n + 2 * m));
  const ctx = canvas.getContext("2d")!;
  ctx.fillStyle = "#fff";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = "#000";
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) if (q.isDark(y, x)) ctx.fillRect((x + m) * px, (y + m) * px, px, px);
  canvas.hidden = false;
}

function botao(texto: string, aoClicar: () => void) {
  const b = document.createElement("button");
  b.textContent = texto;
  b.addEventListener("click", aoClicar);
  acoes.replaceChildren(b);
}

function limpar(texto: string) {
  mensagem.textContent = texto;
  canvas.hidden = true;
  codigo.hidden = true;
  acoes.replaceChildren();
}

const erro = (e: unknown) => limpar(`Não deu certo (${e instanceof Error ? e.message : "falha"}).`);

async function inicio() {
  limpar("carregando…");
  const { pareado } = await chamar<{ pareado: boolean }>({ tipo: "estado" });
  if (!pareado) {
    limpar("Nenhum celular pareado.");
    return botao("Parear celular", () => void parear().catch(erro));
  }
  limpar("Celular pareado.");
  botao("Entrar nesta página", () => void entrar().catch(erro));
}

async function parear() {
  const { sessionId, qr } = await chamar<{ sessionId: string; qr: string }>({ tipo: "parear" });
  limpar("Leia o QR no app do Cofre.");
  desenhar(qr);
  botao("Cancelar", () => void chamar({ tipo: "cancelar", sessionId }).then(inicio, erro));
  const r = await chamar<{ codigo: string; deviceName: string }>({ tipo: "aguardarPareamento", sessionId });
  mensagem.textContent = `${r.deviceName}: digite este código no celular.`;
  canvas.hidden = true;
  codigo.textContent = r.codigo;
  codigo.hidden = false;
  botao("O celular confirmou", () => void chamar({ tipo: "confirmarPareamento", sessionId }).then(inicio, erro));
}

async function entrar() {
  const [aba] = await browser.tabs.query({ active: true, currentWindow: true });
  if (aba?.id === undefined) throw new Error("sem aba");
  const { sessionId, qr } = await chamar<{ sessionId: string; qr: string }>({
    tipo: "login",
    tabId: aba.id,
    campos: ["username", "password"],
  });
  limpar("Leia o QR no app do Cofre para autorizar.");
  desenhar(qr);
  botao("Cancelar", () => void chamar({ tipo: "cancelar", sessionId }).then(inicio, erro));
  await chamar({ tipo: "aguardarLogin", sessionId });
  limpar("Preenchido.");
}

inicio().catch(erro);
