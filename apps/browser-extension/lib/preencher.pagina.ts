/**
 * Roda DENTRO da página (injetada por `chrome.scripting.executeScript({ func })`): sem imports nem closures,
 * porque a função é serializada. Revalida origem e frame ali mesmo, imediatamente antes de escrever.
 */
export function lerSituacaoNaPagina(): { origin: string; top: boolean } {
  return { origin: location.origin, top: window === window.top };
}

export function preencherNaPagina(origem: string, campos: Record<string, string>): boolean {
  if (location.origin !== origem || window !== window.top) return false;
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
  const preencheuSenha = campos.password === undefined || escrever(senha, campos.password);
  return preencheuUsuario && preencheuSenha;
}
