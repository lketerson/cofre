import { Aes256Gcm, CipherSuite, HkdfSha256 } from "@hpke/core";
import { DhkemX25519HkdfSha256 } from "@hpke/dhkem-x25519";
import {
  ExcecaoCriptografia,
  type EnvelopeHpke,
  type ParChavesHpke,
  type ServicoCriptografiaInterface,
} from "./criptografia.service.interface";

/** Implementação sobre @hpke/core (ADR proposto 020). Não monta primitivas: só chama a suíte RFC 9180. */
export class ServicoCriptografia implements ServicoCriptografiaInterface {
  private readonly suite = new CipherSuite({
    kem: new DhkemX25519HkdfSha256(), // kem 0x0020
    kdf: new HkdfSha256(), // kdf 0x0001
    aead: new Aes256Gcm(), // aead 0x0002
  });

  async gerarParChaves(): Promise<ParChavesHpke> {
    try {
      const par = await this.suite.kem.generateKeyPair();
      return {
        chavePublica: new Uint8Array(await this.suite.kem.serializePublicKey(par.publicKey)),
        chavePrivada: new Uint8Array(await this.suite.kem.serializePrivateKey(par.privateKey)),
      };
    } catch {
      throw new ExcecaoCriptografia("chave");
    }
  }

  async selar(
    chavePublicaDestinatario: Uint8Array,
    info: Uint8Array,
    aad: Uint8Array,
    textoPlano: Uint8Array,
  ): Promise<EnvelopeHpke> {
    try {
      const recipientPublicKey = await this.suite.kem.deserializePublicKey(chavePublicaDestinatario);
      const { enc, ct } = await this.suite.seal({ recipientPublicKey, info }, textoPlano, aad);
      return { chaveEncapsulada: new Uint8Array(enc), textoCifrado: new Uint8Array(ct) };
    } catch {
      throw new ExcecaoCriptografia("selar");
    }
  }

  async abrir(
    chavePrivadaDestinatario: Uint8Array,
    envelope: EnvelopeHpke,
    info: Uint8Array,
    aad: Uint8Array,
  ): Promise<Uint8Array> {
    try {
      const recipientKey = await this.suite.kem.deserializePrivateKey(chavePrivadaDestinatario);
      const pt = await this.suite.open(
        { recipientKey, enc: envelope.chaveEncapsulada, info },
        envelope.textoCifrado,
        aad,
      );
      return new Uint8Array(pt);
    } catch {
      throw new ExcecaoCriptografia("abrir");
    }
  }
}
