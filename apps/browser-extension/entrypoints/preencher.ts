import { decidirEnvio } from "../lib/envio";
import type { ResultadoPreenchimento } from "../lib/alvo";

/**
 * Injetado só no documento do pedido (`executeScript({ files, target: { documentIds } })`), no mundo isolado da
 * extensão: a página não enxerga esta função. Tenta o login numa tela só (usuário e senha visíveis); se a tela só tem
 * o usuário (duas etapas, ADR-033), escreve o usuário e avança. Com `enviar`, envia na mesma chamada (ADR-031).
 */
function preencher(origem: string, campos: Record<string, string>, enviar: boolean): ResultadoPreenchimento {
  const nada: ResultadoPreenchimento = { etapa: "nada", enviou: false };
  if (location.origin !== origem || window !== window.top) return nada;
  // campo escondido (display:none, fora da tela, aria-hidden) não conta: sites de duas etapas deixam a senha no DOM
  const visivel = (e: HTMLElement) => {
    if (e.offsetParent === null || e.closest("[aria-hidden='true']")) return false;
    const r = e.getBoundingClientRect();
    return r.width > 1 && r.height > 1 && r.right > 0 && r.bottom > 0;
  };
  const entradas = Array.from(document.querySelectorAll<HTMLInputElement>("input")).filter(
    (e) => !e.disabled && !e.readOnly && e.type !== "hidden" && visivel(e),
  );
  const deTexto = (e: HTMLInputElement) => ["text", "email", "tel", ""].includes(e.type);
  const escrever = (e: HTMLInputElement | undefined, valor: string | undefined) => {
    if (!e || valor === undefined) return false;
    // setter nativo + eventos para frameworks que observam o input; limpa antes, para o framework ver o campo vazio
    // e o valor final ser só o nosso (sem resto de autocompletar ou do que já estava escrito)
    const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value")!.set!;
    setter.call(e, "");
    e.dispatchEvent(new Event("input", { bubbles: true }));
    setter.call(e, valor);
    e.dispatchEvent(new Event("input", { bubbles: true }));
    e.dispatchEvent(new Event("change", { bubbles: true }));
    return true;
  };

  const senha = entradas.find((e) => e.type === "password");
  let usuario: HTMLInputElement | undefined;
  let etapa: ResultadoPreenchimento["etapa"];
  let preencheuSenha = false;
  if (senha) {
    usuario = entradas.slice(0, entradas.indexOf(senha)).reverse().find(deTexto);
    const preencheuUsuario = campos.username === undefined || escrever(usuario, campos.username);
    preencheuSenha = campos.password !== undefined && escrever(senha, campos.password);
    etapa = preencheuUsuario && (campos.password === undefined || preencheuSenha) ? "completo" : "nada";
  } else {
    // primeira etapa: só um campo que pareça de usuário; na dúvida (busca, vários campos), não escreve
    if (campos.username === undefined) return nada;
    const textos = entradas.filter(deTexto);
    const pareceUsuario = (e: HTMLInputElement) =>
      /username|email/.test(e.autocomplete) ||
      e.type === "email" ||
      /user|email|login|conta/i.test(`${e.name} ${e.id}`);
    usuario = textos.find(pareceUsuario) ?? (textos.length === 1 ? textos[0] : undefined);
    etapa = escrever(usuario, campos.username) ? "so_usuario" : "nada";
  }
  if (etapa === "nada" || !enviar) return { etapa, enviou: false };

  const form = (senha ?? usuario)?.form ?? null;
  const botao = form
    ? Array.from(form.elements).find(
        (e): e is HTMLButtonElement | HTMLInputElement =>
          (e instanceof HTMLButtonElement && e.type === "submit") ||
          (e instanceof HTMLInputElement && (e.type === "submit" || e.type === "image")),
      )
    : undefined;
  const origemDe = (url: string) => {
    try {
      const u = new URL(url, location.href);
      // React 19 põe `action="javascript:throw ..."` em form com action-função: não há envio nativo, quem envia é o JS
      // da própria página (ADR-031). `data:` e o resto continuam caindo em "null".
      return u.protocol === "javascript:" ? location.origin : u.origin;
    } catch {
      return "null";
    }
  };
  const decisao = decidirEnvio({
    ativado: enviar,
    origemFixada: origem,
    origemAtual: location.origin,
    topo: window === window.top,
    preencheu: true,
    preencheuSenha,
    primeiraEtapa: etapa === "so_usuario",
    origemAcao: form ? origemDe(form.action) : null,
    origemFormaction: botao?.hasAttribute("formaction") ? origemDe(botao.formAction) : null,
  });
  try {
    if (decisao === "enviar" && form) {
      form.requestSubmit(botao);
      return { etapa, enviou: true };
    }
    if (decisao === "avancar") {
      // SPA sem <form>: o botão visível de continuar; sem um só candidato claro, o usuário clica
      const rotulo = /^(continuar|pr[óo]ximo|avan[çc]ar|seguinte|next|continue|entrar|sign in|log in)$/i;
      const botoes = Array.from(
        document.querySelectorAll<HTMLElement>("button, [role=button], input[type=submit], input[type=button]"),
      ).filter((b) => visivel(b) && !(b as HTMLButtonElement).disabled);
      const alvo = botoes.find((b) => rotulo.test((b.textContent || (b as HTMLInputElement).value || "").trim()));
      if (alvo) {
        alvo.click();
        return { etapa, enviou: true };
      }
    }
  } catch {
    // envio falhou: os campos continuam preenchidos e o usuário envia
  }
  return { etapa, enviou: false };
}

declare global {
  // eslint-disable-next-line no-var
  var cofrePreencher: typeof preencher | undefined;
}

export default defineUnlistedScript(() => {
  globalThis.cofrePreencher = preencher;
});
