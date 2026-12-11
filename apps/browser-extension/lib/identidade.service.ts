import { codificarBase64Url } from "@cofre/protocol";
import type { ArmazemInterface } from "./armazem.interface";

export interface Identidade {
  /** Ed25519 não exportável: só assina, nunca sai do IndexedDB. */
  privada: CryptoKey;
  /** 32 bytes brutos, base64url (vai no `extensionIdentityKey`). */
  chavePublica: string;
}

export interface Pareamento {
  deviceId: string;
}

const CHAVE_IDENTIDADE = "identidade";
const CHAVE_PAREAMENTO = "pareamento";

export async function obterIdentidade(armazem: ArmazemInterface): Promise<Identidade> {
  let par = await armazem.ler<CryptoKeyPair>(CHAVE_IDENTIDADE);
  if (!par) {
    par = (await crypto.subtle.generateKey("Ed25519", false, ["sign", "verify"])) as CryptoKeyPair;
    await armazem.gravar(CHAVE_IDENTIDADE, par);
  }
  // A chave pública é sempre exportável, mesmo no par criado com extractable=false.
  const bruta = new Uint8Array(await crypto.subtle.exportKey("raw", par.publicKey));
  return { privada: par.privateKey, chavePublica: codificarBase64Url(bruta) };
}

export const lerPareamento = (armazem: ArmazemInterface) => armazem.ler<Pareamento>(CHAVE_PAREAMENTO);
export const gravarPareamento = (armazem: ArmazemInterface, p: Pareamento) => armazem.gravar(CHAVE_PAREAMENTO, p);
export const revogarPareamento = (armazem: ArmazemInterface) => armazem.apagar(CHAVE_PAREAMENTO);

const CHAVE_ENVIO_AUTOMATICO = "envioAutomatico";

/** Enviar o formulário depois de preencher (ADR-031). Ligado por padrão; desligado, só preenche. */
export const lerEnvioAutomatico = async (armazem: ArmazemInterface) =>
  (await armazem.ler<boolean>(CHAVE_ENVIO_AUTOMATICO)) !== false;
export const gravarEnvioAutomatico = (armazem: ArmazemInterface, ligado: boolean) =>
  armazem.gravar(CHAVE_ENVIO_AUTOMATICO, ligado);
