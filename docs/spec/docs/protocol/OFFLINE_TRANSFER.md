# Migração óptica v1 — proposta
Nenhum HTTP, Bluetooth, Wi-Fi, NFC ou relay. Testar modo avião com rede desligada. Suspender telemetria e jobs de rede durante fluxo. Origem mantém cofre; importação é cópia, exclusão manual separada.

1. Receptor cria transferId aleatório e chave efêmera; QR request contém versão, tipo, chave pública, formatos, prazo.
2. Emissor escaneia e gera contexto de criptografia; ambos verificam código curto derivado de transcript autenticado (handshake bidirecional por QR, detalhes e análise pendentes). Confirmar fisicamente os aparelhos; não confiar só em chave pública.
3. Emissor exige biometria, seleciona registros, serializa formato versionado e criptografa para receptor. Não exportar chave mestra, identidade de dispositivo ou pareamentos. TOTP seed somente se usuário selecionar explicitamente.
4. Fragmentar envelope já criptografado; QR estático para pequeno payload, animado para maior. BC-UR/Fountain Codes candidato; fallback fragmentos numerados. Não misturar formatos sem versionamento.
5. Receptor deduplica, aceita fora de ordem, limita bytes e frames antes de alocar, valida integridade AEAD e schema completo, confirma conflitos e importa em transação local. Novas chaves locais. QR de recibo autenticado opcional; não apagar origem automaticamente.

Request fields: version, type=vault_transfer_request, transferId, receiverPublicKey, supportedFormats, expiresAt. Envelope vincula requestHash, transferId e versão. Chunk fallback: version, type, transferId, sequence (0-based), total, payload. Limites candidatos: 1 MiB envelope, 4096 frames, 5 min, 500 bytes úteis/frame; calibrar. Rejeitar duplicatas conflitantes, totais inconsistentes, versões desconhecidas, excesso de tamanho, sessão expirada. Não descompactar sem limite; compressão opcional antes da criptografia. Sem persistir plaintext temporário. Cancelamento limpa buffers e chaves na medida possível. Conflitos: manter ambos ou substituir após confirmação; nunca sobrescrever silenciosamente.

Aceite: transferência de 1, 100 e 1000 credenciais fictícias; perda/ordem/duplicação de frames; QR adulterado; chave errada; cancelamento; rollback; modo avião; benchmark em aparelhos reais. Backup por arquivo para cofres grandes.
