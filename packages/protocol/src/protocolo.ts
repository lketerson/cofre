import { codificarBase64Url, decodificarBase64Url, ErroDecodificacao } from "./base64url";
import { mesmaOrigem, normalizarOrigem } from "./origem";

/** Fio v1 do pareamento e do login (ADR-028). Binários em base64url; JSON com as chaves na ordem listada, sem espaços. */

export const VERSAO = 1;
const TAMANHO_MAXIMO_REQUEST = 4096;
const enc = new TextEncoder();
const dec = new TextDecoder("utf-8", { fatal: true });

const DOMINIO_PAREAMENTO = "cofre/pareamento/v1";
const DOMINIO_CODIGO = "cofre/pareamento/v1/codigo";
const DOMINIO_LOGIN = "cofre/login/v1";
const DOMINIO_ASSINATURA = "cofre/login/v1/assinatura";
const DOMINIO_ADICIONAR = "cofre/adicionar/v1";
const DOMINIO_ASSINATURA_ADICIONAR = "cofre/adicionar/v1/assinatura";
const DOMINIO_LOGIN_AVULSO = "cofre/login-avulso/v1";

/** Request/response malformado, de outra versão, fora do prazo ou com assinatura inválida. Sem payload na mensagem. */
export class ErroProtocolo extends Error {
  constructor(readonly causa: string) {
    super(`protocolo: ${causa}`);
    this.name = "ErroProtocolo";
  }
}

export interface PairingRequest {
  version: 1;
  type: "pairing_request";
  sessionId: string;
  relayId: string;
  extensionPublicKey: string;
  extensionIdentityKey: string;
  writerToken: string;
  expiresAt: number;
}
export interface PairingResponse {
  version: 1;
  type: "pairing_response";
  sessionId: string;
  requestHash: string;
  deviceId: string;
  deviceName: string;
  nonceMobile: string;
}
export interface LoginRequest {
  version: 1;
  type: "login_request";
  sessionId: string;
  relayId: string;
  extensionPublicKey: string;
  writerToken: string;
  origin: string;
  requestedFields: string[];
  expiresAt: number;
  deviceId: string;
}
/** Login avulso (ADR-030): computador sem pareamento, sem deviceId nem assinatura. */
export interface LoginAvulsoRequest {
  version: 1;
  type: "login_avulso_request";
  sessionId: string;
  relayId: string;
  extensionPublicKey: string;
  writerToken: string;
  origin: string;
  requestedFields: string[];
  expiresAt: number;
}
export interface AddRequest {
  version: 1;
  type: "add_request";
  sessionId: string;
  relayId: string;
  extensionPublicKey: string;
  writerToken: string;
  origin: string;
  expiresAt: number;
  deviceId: string;
}
export interface AddResponse {
  version: 1;
  type: "add_response";
  sessionId: string;
  requestHash: string;
  origin: string;
  status: "salvo";
}
export interface LoginResponse {
  version: 1;
  type: "login_response";
  sessionId: string;
  requestHash: string;
  origin: string;
  fields: Record<string, string>;
}

const concat = (...partes: Uint8Array[]): Uint8Array => {
  const out = new Uint8Array(partes.reduce((n, p) => n + p.length, 0));
  let o = 0;
  for (const p of partes) {
    out.set(p, o);
    o += p.length;
  }
  return out;
};

/** lp(x): comprimento em 2 bytes big-endian seguido dos bytes UTF-8 de x. */
export function lp(x: string): Uint8Array {
  const b = enc.encode(x);
  if (b.length > 0xffff) throw new ErroProtocolo("lp_grande");
  return concat(Uint8Array.of(b.length >> 8, b.length & 0xff), b);
}

export async function sha256(bytes: Uint8Array): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest("SHA-256", bytes as BufferSource));
}

/** SHA-256 dos bytes do request exatamente como lidos do QR, nunca de uma reserialização. */
export const requestHash = sha256;

export const infoPareamento = (sessionId: string, hash: Uint8Array): Uint8Array =>
  concat(enc.encode(DOMINIO_PAREAMENTO), lp(sessionId), hash);

export const infoLogin = (sessionId: string, origin: string, hash: Uint8Array): Uint8Array =>
  concat(enc.encode(DOMINIO_LOGIN), lp(sessionId), lp(origin), hash);

/** Domínio próprio: a resposta selada para um login avulso não abre como login assinado, nem o contrário. */
export const infoLoginAvulso = (sessionId: string, origin: string, hash: Uint8Array): Uint8Array =>
  concat(enc.encode(DOMINIO_LOGIN_AVULSO), lp(sessionId), lp(origin), hash);

export const infoAdicionar = (sessionId: string, origin: string, hash: Uint8Array): Uint8Array =>
  concat(enc.encode(DOMINIO_ADICIONAR), lp(sessionId), lp(origin), hash);

/** Código de 6 dígitos: u32 big-endian dos 4 primeiros bytes de SHA-256(domínio ‖ requestHash ‖ deviceId ‖ nonceMobile) mod 10^6. */
export async function codigoPareamento(
  hash: Uint8Array,
  deviceId: Uint8Array,
  nonceMobile: Uint8Array,
): Promise<string> {
  const h = await sha256(concat(enc.encode(DOMINIO_CODIGO), hash, deviceId, nonceMobile));
  const n = new DataView(h.buffer, h.byteOffset, 4).getUint32(0, false);
  return String(n % 1_000_000).padStart(6, "0");
}

// --- serialização e leitura estritas ---

const ordem = <T extends object>(o: T): Uint8Array => enc.encode(JSON.stringify(o));

function lerJson(bytes: Uint8Array, chaves: string[], tipo: string): Record<string, unknown> {
  if (bytes.length > TAMANHO_MAXIMO_REQUEST) throw new ErroProtocolo("grande");
  let o: unknown;
  try {
    o = JSON.parse(dec.decode(bytes));
  } catch {
    throw new ErroProtocolo("json");
  }
  if (typeof o !== "object" || o === null || Array.isArray(o)) throw new ErroProtocolo("json");
  const r = o as Record<string, unknown>;
  if (r.version !== VERSAO) throw new ErroProtocolo("versao");
  if (r.type !== tipo) throw new ErroProtocolo("tipo");
  if (Object.keys(r).join(",") !== chaves.join(",")) throw new ErroProtocolo("campos");
  // Só aceita a forma canônica: o hash é dos bytes lidos, mas quem lê não reinterpreta outra serialização.
  if (JSON.stringify(r) !== dec.decode(bytes)) throw new ErroProtocolo("nao_canonico");
  return r;
}

const texto = (v: unknown, max = 256): string => {
  if (typeof v !== "string" || v.length === 0 || v.length > max) throw new ErroProtocolo("campo");
  return v;
};
const binario = (v: unknown, tamanho: number): string => {
  const s = texto(v, 128);
  try {
    if (decodificarBase64Url(s, tamanho).length !== tamanho) throw new ErroProtocolo("campo");
  } catch (e) {
    if (e instanceof ErroDecodificacao) throw new ErroProtocolo("campo");
    throw e;
  }
  return s;
};
/** O relay vive 2 min; o teto evita QR com prazo absurdo. */
const PRAZO_MAXIMO_MS = 10 * 60 * 1000;
const origemCanonica = (o: string): string => {
  if (normalizarOrigem(o) !== o) throw new ErroProtocolo("origem");
  return o;
};
const prazo = (v: unknown, agoraMs: number): number => {
  if (typeof v !== "number" || !Number.isSafeInteger(v)) throw new ErroProtocolo("campo");
  if (v <= agoraMs) throw new ErroProtocolo("expirado");
  if (v > agoraMs + PRAZO_MAXIMO_MS) throw new ErroProtocolo("campo");
  return v;
};

const camposPedidos = (v: unknown): string[] => {
  if (!Array.isArray(v) || v.length === 0 || v.length > 8) throw new ErroProtocolo("campo");
  return v.map((c) => texto(c, 32));
};

// --- pairing_request ---

const CHAVES_PAREAMENTO = [
  "version",
  "type",
  "sessionId",
  "relayId",
  "extensionPublicKey",
  "extensionIdentityKey",
  "writerToken",
  "expiresAt",
];

export function montarPairingRequest(d: Omit<PairingRequest, "version" | "type">): Uint8Array {
  return ordem({
    version: VERSAO,
    type: "pairing_request",
    sessionId: d.sessionId,
    relayId: d.relayId,
    extensionPublicKey: d.extensionPublicKey,
    extensionIdentityKey: d.extensionIdentityKey,
    writerToken: d.writerToken,
    expiresAt: d.expiresAt,
  });
}

/** QR de pareamento = base64url(request). `relayId` na allowlist e a origem do relay são do chamador. */
export async function lerPairingRequest(qr: string, agoraMs: number, relaysPermitidos: readonly string[]) {
  const bytes = decodeQr(qr);
  const r = lerJson(bytes, CHAVES_PAREAMENTO, "pairing_request");
  const request: PairingRequest = {
    version: 1,
    type: "pairing_request",
    sessionId: texto(r.sessionId),
    relayId: texto(r.relayId),
    extensionPublicKey: binario(r.extensionPublicKey, 32),
    extensionIdentityKey: binario(r.extensionIdentityKey, 32),
    writerToken: texto(r.writerToken),
    expiresAt: prazo(r.expiresAt, agoraMs),
  };
  if (!relaysPermitidos.includes(request.relayId)) throw new ErroProtocolo("relay");
  return { request, bytes, hash: await requestHash(bytes) };
}

export const qrPareamento = (bytes: Uint8Array): string => codificarBase64Url(bytes);

// --- pairing_response ---

const CHAVES_RESP_PAREAMENTO = ["version", "type", "sessionId", "requestHash", "deviceId", "deviceName", "nonceMobile"];

export function montarPairingResponse(d: Omit<PairingResponse, "version" | "type">): Uint8Array {
  return ordem({
    version: VERSAO,
    type: "pairing_response",
    sessionId: d.sessionId,
    requestHash: d.requestHash,
    deviceId: d.deviceId,
    deviceName: d.deviceName,
    nonceMobile: d.nonceMobile,
  });
}

/** Confere `sessionId` e `requestHash` esperados (a extensão os conhece). */
export function lerPairingResponse(
  bytes: Uint8Array,
  esperado: { sessionId: string; hash: Uint8Array },
): PairingResponse {
  const r = lerJson(bytes, CHAVES_RESP_PAREAMENTO, "pairing_response");
  const resp: PairingResponse = {
    version: 1,
    type: "pairing_response",
    sessionId: texto(r.sessionId),
    requestHash: binario(r.requestHash, 32),
    deviceId: binario(r.deviceId, 16),
    deviceName: texto(r.deviceName, 64),
    nonceMobile: binario(r.nonceMobile, 32),
  };
  if (resp.sessionId !== esperado.sessionId || resp.requestHash !== codificarBase64Url(esperado.hash)) {
    throw new ErroProtocolo("contexto");
  }
  return resp;
}

// --- login_request (assinado) ---

const CHAVES_LOGIN = [
  "version",
  "type",
  "sessionId",
  "relayId",
  "extensionPublicKey",
  "writerToken",
  "origin",
  "requestedFields",
  "expiresAt",
  "deviceId",
];

export function montarLoginRequest(d: Omit<LoginRequest, "version" | "type">): Uint8Array {
  return ordem({
    version: VERSAO,
    type: "login_request",
    sessionId: d.sessionId,
    relayId: d.relayId,
    extensionPublicKey: d.extensionPublicKey,
    writerToken: d.writerToken,
    origin: d.origin,
    requestedFields: d.requestedFields,
    expiresAt: d.expiresAt,
    deviceId: d.deviceId,
  });
}

export const mensagemAssinada = (request: Uint8Array): Uint8Array => concat(enc.encode(DOMINIO_ASSINATURA), request);

/** Assina com a identidade da extensão (CryptoKey Ed25519, pode ser não exportável). */
export async function assinarLoginRequest(chavePrivada: CryptoKey, request: Uint8Array): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.sign("Ed25519", chavePrivada, mensagemAssinada(request) as BufferSource));
}

/** QR de login = base64url(request) "." base64url(assinatura). */
export const qrLogin = (request: Uint8Array, assinatura: Uint8Array): string =>
  `${codificarBase64Url(request)}.${codificarBase64Url(assinatura)}`;

interface ContextoAssinado {
  agoraMs: number;
  relaysPermitidos: readonly string[];
  identidades: ReadonlyMap<string, string>;
  origemAba?: string;
}

/** Formato "req.sig", deviceId conhecido e assinatura no domínio dado. Devolve o JSON cru, já verificado. */
async function lerAssinado(qr: string, ctx: ContextoAssinado, chaves: string[], tipo: string, dominio: string) {
  const partes = qr.split(".");
  if (partes.length !== 2) throw new ErroProtocolo("formato");
  const bytes = decodeQr(partes[0]!);
  const assinatura = decodeCurto(partes[1]!, 64);
  const r = lerJson(bytes, chaves, tipo);
  const deviceId = binario(r.deviceId, 16);
  const identidade = ctx.identidades.get(deviceId);
  if (!identidade) throw new ErroProtocolo("dispositivo_desconhecido");
  const chave = await crypto.subtle.importKey(
    "raw",
    decodificarBase64Url(identidade, 32) as BufferSource,
    "Ed25519",
    false,
    ["verify"],
  );
  const mensagem = concat(enc.encode(dominio), bytes);
  if (!(await crypto.subtle.verify("Ed25519", chave, assinatura as BufferSource, mensagem as BufferSource))) {
    throw new ErroProtocolo("assinatura");
  }
  return { r, bytes, deviceId };
}

/**
 * Lado do celular. `identidades` mapeia deviceId → extensionIdentityKey (base64url) dos pareamentos gravados.
 * Ordem: formato, deviceId conhecido, assinatura, prazo, relay, origem.
 */
export async function lerLoginRequest(qr: string, ctx: ContextoAssinado) {
  const { r, bytes, deviceId } = await lerAssinado(qr, ctx, CHAVES_LOGIN, "login_request", DOMINIO_ASSINATURA);
  const request: LoginRequest = {
    version: 1,
    type: "login_request",
    sessionId: texto(r.sessionId),
    relayId: texto(r.relayId),
    extensionPublicKey: binario(r.extensionPublicKey, 32),
    writerToken: texto(r.writerToken),
    origin: origemCanonica(texto(r.origin, 253)),
    requestedFields: camposPedidos(r.requestedFields),
    expiresAt: prazo(r.expiresAt, ctx.agoraMs),
    deviceId,
  };
  if (!ctx.relaysPermitidos.includes(request.relayId)) throw new ErroProtocolo("relay");
  if (ctx.origemAba !== undefined && !mesmaOrigem(request.origin, ctx.origemAba)) throw new ErroProtocolo("origem");
  return { request, bytes, hash: await requestHash(bytes) };
}

// --- login_avulso_request (sem assinatura, ADR-030) ---

const CHAVES_LOGIN_AVULSO = CHAVES_LOGIN.slice(0, -1);

export function montarLoginAvulsoRequest(d: Omit<LoginAvulsoRequest, "version" | "type">): Uint8Array {
  return ordem({
    version: VERSAO,
    type: "login_avulso_request",
    sessionId: d.sessionId,
    relayId: d.relayId,
    extensionPublicKey: d.extensionPublicKey,
    writerToken: d.writerToken,
    origin: d.origin,
    requestedFields: d.requestedFields,
    expiresAt: d.expiresAt,
  });
}

/** QR avulso = base64url(request), sem ".assinatura". */
export const qrLoginAvulso = (request: Uint8Array): string => codificarBase64Url(request);

/**
 * Lado do celular. Não autentica o computador: quem chama mostra a tela reforçada e pede biometria.
 * Um QR assinado (com ".") nunca passa por aqui, e um request assinado sem a assinatura tem outro `type`.
 */
export async function lerLoginAvulsoRequest(
  qr: string,
  ctx: { agoraMs: number; relaysPermitidos: readonly string[]; origemAba?: string },
) {
  if (qr.includes(".")) throw new ErroProtocolo("formato");
  const bytes = decodeQr(qr);
  const r = lerJson(bytes, CHAVES_LOGIN_AVULSO, "login_avulso_request");
  const request: LoginAvulsoRequest = {
    version: 1,
    type: "login_avulso_request",
    sessionId: texto(r.sessionId),
    relayId: texto(r.relayId),
    extensionPublicKey: binario(r.extensionPublicKey, 32),
    writerToken: texto(r.writerToken),
    origin: origemCanonica(texto(r.origin, 253)),
    requestedFields: camposPedidos(r.requestedFields),
    expiresAt: prazo(r.expiresAt, ctx.agoraMs),
  };
  if (!ctx.relaysPermitidos.includes(request.relayId)) throw new ErroProtocolo("relay");
  if (ctx.origemAba !== undefined && !mesmaOrigem(request.origin, ctx.origemAba)) throw new ErroProtocolo("origem");
  return { request, bytes, hash: await requestHash(bytes) };
}

// --- add_request (assinado, ADR-032) ---

const CHAVES_ADICIONAR = [
  "version",
  "type",
  "sessionId",
  "relayId",
  "extensionPublicKey",
  "writerToken",
  "origin",
  "expiresAt",
  "deviceId",
];

export function montarAddRequest(d: Omit<AddRequest, "version" | "type">): Uint8Array {
  return ordem({
    version: VERSAO,
    type: "add_request",
    sessionId: d.sessionId,
    relayId: d.relayId,
    extensionPublicKey: d.extensionPublicKey,
    writerToken: d.writerToken,
    origin: d.origin,
    expiresAt: d.expiresAt,
    deviceId: d.deviceId,
  });
}

export const mensagemAssinadaAdicionar = (request: Uint8Array): Uint8Array =>
  concat(enc.encode(DOMINIO_ASSINATURA_ADICIONAR), request);

export async function assinarAddRequest(chavePrivada: CryptoKey, request: Uint8Array): Promise<Uint8Array> {
  return new Uint8Array(
    await crypto.subtle.sign("Ed25519", chavePrivada, mensagemAssinadaAdicionar(request) as BufferSource),
  );
}

/** Mesmo formato do QR de login; o domínio da assinatura e o `type` separam os dois. */
export const qrAdicionar = qrLogin;

export async function lerAddRequest(qr: string, ctx: ContextoAssinado) {
  const { r, bytes, deviceId } = await lerAssinado(
    qr,
    ctx,
    CHAVES_ADICIONAR,
    "add_request",
    DOMINIO_ASSINATURA_ADICIONAR,
  );
  const request: AddRequest = {
    version: 1,
    type: "add_request",
    sessionId: texto(r.sessionId),
    relayId: texto(r.relayId),
    extensionPublicKey: binario(r.extensionPublicKey, 32),
    writerToken: texto(r.writerToken),
    origin: origemCanonica(texto(r.origin, 253)),
    expiresAt: prazo(r.expiresAt, ctx.agoraMs),
    deviceId,
  };
  if (!ctx.relaysPermitidos.includes(request.relayId)) throw new ErroProtocolo("relay");
  if (ctx.origemAba !== undefined && !mesmaOrigem(request.origin, ctx.origemAba)) throw new ErroProtocolo("origem");
  return { request, bytes, hash: await requestHash(bytes) };
}

// --- add_response ---

const CHAVES_RESP_ADICIONAR = ["version", "type", "sessionId", "requestHash", "origin", "status"];

export function montarAddResponse(d: Omit<AddResponse, "version" | "type" | "status">): Uint8Array {
  return ordem({
    version: VERSAO,
    type: "add_response",
    sessionId: d.sessionId,
    requestHash: d.requestHash,
    origin: d.origin,
    status: "salvo",
  });
}

/** Lado da extensão: confere sessão, hash, origem e `status`. Não carrega segredo. */
export function lerAddResponse(
  bytes: Uint8Array,
  esperado: { sessionId: string; hash: Uint8Array; origin: string },
): AddResponse {
  const r = lerJson(bytes, CHAVES_RESP_ADICIONAR, "add_response");
  if (r.status !== "salvo") throw new ErroProtocolo("status");
  const resp: AddResponse = {
    version: 1,
    type: "add_response",
    sessionId: texto(r.sessionId),
    requestHash: binario(r.requestHash, 32),
    origin: origemCanonica(texto(r.origin, 253)),
    status: "salvo",
  };
  if (
    resp.sessionId !== esperado.sessionId ||
    resp.requestHash !== codificarBase64Url(esperado.hash) ||
    resp.origin !== esperado.origin
  ) {
    throw new ErroProtocolo("contexto");
  }
  return resp;
}

// --- login_response ---

const CHAVES_RESP_LOGIN = ["version", "type", "sessionId", "requestHash", "origin", "fields"];

export function montarLoginResponse(d: Omit<LoginResponse, "version" | "type">): Uint8Array {
  return ordem({
    version: VERSAO,
    type: "login_response",
    sessionId: d.sessionId,
    requestHash: d.requestHash,
    origin: d.origin,
    fields: d.fields,
  });
}

/** Lado da extensão: confere sessão, hash, origem e que `fields` só traz campos pedidos. */
export function lerLoginResponse(
  bytes: Uint8Array,
  esperado: { sessionId: string; hash: Uint8Array; origin: string; requestedFields: readonly string[] },
): LoginResponse {
  const r = lerJson(bytes, CHAVES_RESP_LOGIN, "login_response");
  const f = r.fields;
  if (typeof f !== "object" || f === null || Array.isArray(f)) throw new ErroProtocolo("campo");
  const fields: Record<string, string> = {};
  for (const [k, v] of Object.entries(f)) {
    if (!esperado.requestedFields.includes(k) || typeof v !== "string" || v.length > 1024)
      throw new ErroProtocolo("campos");
    fields[k] = v;
  }
  const resp: LoginResponse = {
    version: 1,
    type: "login_response",
    sessionId: texto(r.sessionId),
    requestHash: binario(r.requestHash, 32),
    origin: origemCanonica(texto(r.origin, 253)),
    fields,
  };
  if (
    resp.sessionId !== esperado.sessionId ||
    resp.requestHash !== codificarBase64Url(esperado.hash) ||
    resp.origin !== esperado.origin
  ) {
    throw new ErroProtocolo("contexto");
  }
  return resp;
}

function decodeQr(texto: string): Uint8Array {
  return decodeCurto(texto, TAMANHO_MAXIMO_REQUEST);
}
function decodeCurto(t: string, max: number): Uint8Array {
  try {
    return decodificarBase64Url(t, max);
  } catch (e) {
    if (e instanceof ErroDecodificacao) throw new ErroProtocolo("base64url");
    throw e;
  }
}
