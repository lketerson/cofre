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

Response plaintext: version, type=login_response, sessionId, requestHash, origin, fields (somente solicitados e autorizados). Envelope: sessionId, encapsulatedKey, ciphertext. HPKE em modo base com AAD sempre vazio (a API pública do Tink não aceita AAD; ADR-022). O contexto vai inteiro no info, que entra no key schedule: domínio do protocolo, versão, sessionId, origem e hash canônico do request. Definir os bytes exatos do info e os vetores antes de implementar. Não reutilizar contexto/chave efêmera entre sessões. Mobile valida origem exata e exibe conta e dispositivo, exige confirmação por operação. Extensão valida requestHash, origem, campos, prazo, tab/frame/document e destino. Com o envio automático ligado (ADR-031), a extensão envia o formulário depois de preencher, revalidando origem e destino na mesma chamada. Em sites de duas etapas (ADR-033), avança a tela do usuário e preenche e envia a senha na tela seguinte da mesma origem. Consumo único, sem retry de claim; cancelar em navegação ou perda de chave. TOTP futuro envia código atual, nunca seed para navegador. Login avulso (ADR-030): computador não pareado mostra um QR sem assinatura, tipo `login_avulso_request` (mesmos campos do `login_request` sem `deviceId`), QR = `base64url(request)` sem ponto. O info usa o domínio `cofre/login-avulso/v1` (lp(sessionId), lp(origem), hash), separado do login assinado; a resposta é um `login_response` comum. O leitor assinado nunca aceita esse QR, e o leitor avulso recusa QR com assinatura. O celular só aceita depois de oferta explícita, tela reforçada (computador não pareado, site, conta, usuário) e biometria, sem código. Uso único, nada persistido no computador, sem envio automático; histórico (site, data) fica no cofre cifrado do celular.

## Várias contas para a mesma origem
O cofre pode ter mais de uma Credencial para a mesma origem (ex.: duas contas Google); cada uma tem seu UUID e suas origensPermitidas. Depois de ler o QR e validar a sessão e a origem: (a) se houver mais de uma credencial para a origem, o app abre um popup com a lista de contas para o usuário escolher; (b) se houver só uma, o app abre direto um popup de confirmação daquela conta. A escolha continua seguida de confirmação, e a biometria se mantém em todos os casos. Sem credencial para a origem, o app recusa sem enviar resposta. A lista casa a origem exata (`mesmaOrigem`, sem sufixo ou subdomínio) e mostra só nome e identificador da conta (usuário/e-mail), nunca segredo. A extensão não indica nem sugere a conta: o request não muda e o response leva só os campos da credencial escolhida.

## Domínio parecido com site salvo — proposta (aguarda aprovação)
Sem credencial para a origem exata, o app compara o domínio do pedido com os domínios das credenciais salvas (`DetectorDominioParecido`). Se um imita o outro, por troca de letras que parecem iguais (`rn`/`m`, `vv`/`w`, `cl`/`d`, `0`/`o`, `1`/`l`) ou por uma letra de diferença em nomes com 5+ letras, o app mostra o aviso crítico "Este endereço parece falso" e só oferece recusar. No adicionar, o mesmo aviso aparece acima dos campos e o salvar continua. É só aviso: a recusa sem resposta já vale para qualquer origem sem credencial, e nenhuma regra de envio muda. Limites conhecidos: sem Public Suffix List (só sufixos genéricos de dois níveis, como `com.br`); `exemplo.com.atacante.net` não é pego; punycode (`xn--`) é comparado como texto.

## Adicionar ao cofre pelo navegador
Fluxo irmão do login, decidido no ADR-032: o popup oferece "Adicionar ao cofre"; o QR leva um `add_request` assinado só com a origem da aba (sem campos nem segredo); o celular abre "Nova credencial" com o site travado e o usuário digita ou gera a senha no celular. A volta é um `add_response` selado com `status:"salvo"`, sem nenhum dado da credencial. Só em modo pareado no v1; nunca sobrescreve conta existente da mesma origem.
