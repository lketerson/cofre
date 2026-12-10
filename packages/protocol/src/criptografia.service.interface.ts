/** Chaves HPKE X25519 em bytes brutos (32 bytes cada). A privada nunca sai do dono. */
export interface ParChavesHpke {
  chavePublica: Uint8Array;
  chavePrivada: Uint8Array;
}

/** Envelope opaco para o relay: `encapsulatedKey` + `ciphertext` do LOGIN.md, já em bytes. */
export interface EnvelopeHpke {
  chaveEncapsulada: Uint8Array;
  textoCifrado: Uint8Array;
}

/** Falha de criptografia sem causa bruta: a mensagem pública não carrega chave nem payload. */
export class ExcecaoCriptografia extends Error {
  constructor(readonly codigo: "selar" | "abrir" | "chave") {
    super(`criptografia: falha em ${codigo}`);
    this.name = "ExcecaoCriptografia";
  }
}

/**
 * HPKE RFC 9180, modo base, DHKEM(X25519, HKDF-SHA256) / HKDF-SHA256 / AES-256-GCM.
 * O aad é sempre vazio (o Tink público do mobile não aceita aad): o contexto (domínio, versão, sessionId,
 * origem, hash do request) vai no `info`, em bytes exatos que quem chama monta.
 */
export interface ServicoCriptografiaInterface {
  gerarParChaves(): Promise<ParChavesHpke>;
  selar(chavePublicaDestinatario: Uint8Array, info: Uint8Array, textoPlano: Uint8Array): Promise<EnvelopeHpke>;
  abrir(chavePrivadaDestinatario: Uint8Array, envelope: EnvelopeHpke, info: Uint8Array): Promise<Uint8Array>;
}
