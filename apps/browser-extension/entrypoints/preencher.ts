import { decidirEnvio } from "../lib/envio";
import type { ResultadoPreenchimento } from "../lib/alvo";

/**
 * Injetado só no documento do pedido (`executeScript({ files, target: { documentIds } })`), no mundo isolado da
 * extensão: a página não enxerga esta função. Preenche e, se `decidirEnvio` deixar, envia na mesma chamada (ADR-031).
 */
function preencher(origem: string, campos: Record<string, string>, enviar: boolean): ResultadoPreenchimento {
  if (location.origin !== origem || window !== window.top) return { preencheu: false, enviou: false };
  const visivel = (e: HTMLInputElement) => !e.disabled && !e.readOnly && e.type !== "hidden" && e.offsetParent !== null;
  const entradas = Array.from(document.querySelectorAll<HTMLInputElement>("input")).filter(visivel);
  const senha = entradas.find((e) => e.type === "password");
  const usuario = senha
    ? entradas
        .slice(0, entradas.indexOf(senha))
        .reverse()
        .find((e) => ["text", "email", "tel", ""].includes(e.type))
    : undefined;
  const escrever = (e: HTMLInputElement | undefined, valor: string | undefined) => {
    if (!e || valor === undefined) return false;
    // setter nativo + eventos para frameworks que observam o input
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value")!.set!.call(e, valor);
    e.dispatchEvent(new Event("input", { bubbles: true }));
    e.dispatchEvent(new Event("change", { bubbles: true }));
    return true;
  };
  const preencheuUsuario = campos.username === undefined || escrever(usuario, campos.username);
  const preencheuSenha = campos.password !== undefined && escrever(senha, campos.password);
  const preencheu = preencheuUsuario && (campos.password === undefined || preencheuSenha);
  if (!preencheu || !enviar) return { preencheu, enviou: false };

  const form = senha?.form ?? null;
  const botao = form
    ? Array.from(form.elements).find(
        (e): e is HTMLButtonElement | HTMLInputElement =>
          (e instanceof HTMLButtonElement && e.type === "submit") ||
          (e instanceof HTMLInputElement && (e.type === "submit" || e.type === "image")),
      )
    : undefined;
  const origemDe = (url: string) => {
    try {
      return new URL(url, location.href).origin;
    } catch {
      return "null";
    }
  };
  const decisao = decidirEnvio({
    ativado: enviar,
    origemFixada: origem,
    origemAtual: location.origin,
    topo: window === window.top,
    preencheu,
    preencheuSenha,
    origemAcao: form ? origemDe(form.action) : null,
    origemFormaction: botao?.hasAttribute("formaction") ? origemDe(botao.formAction) : null,
  });
  if (decisao !== "enviar" || !form) return { preencheu, enviou: false };
  try {
    form.requestSubmit(botao);
    return { preencheu, enviou: true };
  } catch {
    return { preencheu, enviou: false };
  }
}

declare global {
  // eslint-disable-next-line no-var
  var cofrePreencher: typeof preencher | undefined;
}

export default defineUnlistedScript(() => {
  globalThis.cofrePreencher = preencher;
});
