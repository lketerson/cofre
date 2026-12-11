/**
 * Roda DENTRO da página (injetada por `chrome.scripting.executeScript({ func })`): sem imports nem closures,
 * porque a função é serializada. Revalida origem e frame ali mesmo, imediatamente antes de escrever.
 */
export function lerSituacaoNaPagina(): { origin: string; top: boolean } {
  return { origin: location.origin, top: window === window.top };
}

/**
 * `completo`: escreveu tudo o que foi pedido. `so_usuario`: página sem campo de senha (login em duas etapas,
 * #49); escreveu só o usuário e a senha fica para a próxima tela. `nada`: não escreveu.
 */
export type ResultadoPreenchimento = "completo" | "so_usuario" | "nada";

export function preencherNaPagina(origem: string, campos: Record<string, string>): ResultadoPreenchimento {
  if (location.origin !== origem || window !== window.top) return "nada";
  // campo escondido (display:none, fora da tela, aria-hidden) não conta: sites de duas etapas deixam a senha no DOM
  const visivel = (e: HTMLInputElement) => {
    if (e.disabled || e.readOnly || e.type === "hidden" || e.offsetParent === null) return false;
    if (e.closest("[aria-hidden='true']")) return false;
    const r = e.getBoundingClientRect();
    return r.width > 1 && r.height > 1 && r.right > 0 && r.bottom > 0;
  };
  const entradas = Array.from(document.querySelectorAll<HTMLInputElement>("input")).filter(visivel);
  const deTexto = (e: HTMLInputElement) => ["text", "email", "tel", ""].includes(e.type);
  const escrever = (e: HTMLInputElement | undefined, valor: string | undefined) => {
    if (!e || valor === undefined) return false;
    // setter nativo + eventos para frameworks que observam o input
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value")!.set!.call(e, valor);
    e.dispatchEvent(new Event("input", { bubbles: true }));
    e.dispatchEvent(new Event("change", { bubbles: true }));
    return true;
  };
  const senha = entradas.find((e) => e.type === "password");
  if (!senha) {
    // primeira etapa: só um campo que pareça de usuário; na dúvida (busca, vários campos), não escreve
    if (campos.username === undefined) return "nada";
    const textos = entradas.filter(deTexto);
    const pareceUsuario = (e: HTMLInputElement) =>
      /username|email/.test(e.autocomplete) ||
      e.type === "email" ||
      /user|email|login|conta/i.test(`${e.name} ${e.id}`);
    const usuario = textos.find(pareceUsuario) ?? (textos.length === 1 ? textos[0] : undefined);
    return escrever(usuario, campos.username) ? "so_usuario" : "nada";
  }
  const usuario = entradas.slice(0, entradas.indexOf(senha)).reverse().find(deTexto);
  const preencheuUsuario = campos.username === undefined || escrever(usuario, campos.username);
  const preencheuSenha = campos.password === undefined || escrever(senha, campos.password);
  return preencheuUsuario && preencheuSenha ? "completo" : "nada";
}
