# Login protocol v1 — proposta
Não implementar com credenciais reais até POC e revisão. HPKE RFC 9180 candidato: X25519/HKDF-SHA256/AES-256-GCM, biblioteca auditável e vetores oficiais. Não construir HPKE manualmente. TLS adicional obrigatório.

```mermaid
sequenceDiagram
 participant E as Extension
 participant R as Relay
 participant M as Mobile
 E->>R: create session (token hashes)
 E-->>M: QR request + ephemeral public key + writer token
 M->>R: validate pending session
 M->>M: verify paired identity, origin, consent, biometric
 M->>R: authorize encrypted envelope
 R-->>E: authorized status
 E->>R: atomic claim
 R-->>E: ciphertext
 E->>E: decrypt, verify context, revalidate document, fill
```
Request: version=1, type=login_request, sessionId, relayId (allowlist), extensionPublicKey, writerToken, origin, requestedFields, expiresAt, deviceId, signature (paired mode). QR gerado em UI confiável. Reader token nunca no QR. Assinatura cobre contexto canônico incluindo chave efêmera, origem, campos, sessão, prazo e hash do token. Não registrar QR. Pareamento inicial troca chaves públicas de identidade por canal óptico com confirmação humana de código curto derivado do transcript; especificação criptográfica final pendente. Identidade do receptor não prova integridade do computador. Revogação local impede novas autorizações.

Response plaintext: version, type=login_response, sessionId, requestHash, origin, fields (somente solicitados e autorizados). Envelope: sessionId, encapsulatedKey, ciphertext. HPKE em modo base com AAD sempre vazio (a API pública do Tink não aceita AAD; ADR-022). O contexto vai inteiro no info, que entra no key schedule: domínio do protocolo, versão, sessionId, origem e hash canônico do request. Definir os bytes exatos do info e os vetores antes de implementar. Não reutilizar contexto/chave efêmera entre sessões. Mobile valida origem exata e exibe conta e dispositivo, exige confirmação por operação. Extensão valida requestHash, origem, campos, prazo, tab/frame/document e destino. Consumo único, sem retry de claim; cancelar em navegação ou perda de chave. TOTP futuro envia código atual, nunca seed para navegador. QR avulso não autentica receptor: restringir a POC até decisão de segurança.

## Várias contas para a mesma origem
O cofre pode ter mais de uma Credencial para a mesma origem (ex.: duas contas Google); cada uma tem seu UUID e suas origensPermitidas. Depois de ler o QR e validar a sessão e a origem: (a) se houver mais de uma credencial para a origem, o app abre um popup com a lista de contas para o usuário escolher; (b) se houver só uma, o app abre direto um popup de confirmação daquela conta. A escolha continua seguida de confirmação, e a biometria se mantém em todos os casos. Sem credencial para a origem, o app recusa sem enviar resposta. A lista casa a origem exata (`mesmaOrigem`, sem sufixo ou subdomínio) e mostra só nome e identificador da conta (usuário/e-mail), nunca segredo. A extensão não indica nem sugere a conta: o request não muda e o response leva só os campos da credencial escolhida.

## Adicionar ao cofre pelo navegador
Fluxo irmão do login, decidido no ADR-032: o popup oferece "Adicionar ao cofre"; o QR leva um `add_request` assinado só com a origem da aba (sem campos nem segredo); o celular abre "Nova credencial" com o site travado e o usuário digita ou gera a senha no celular. A volta é um `add_response` selado com `status:"salvo"`, sem nenhum dado da credencial. Só em modo pareado no v1; nunca sobrescreve conta existente da mesma origem.
