# Constituição
- MUST: cofre local; o backend só guarda o cofre cifrado no celular, quando o usuário liga Sincronizar (ADR-035); nenhuma senha em texto puro persistida fora do cofre.
- MUST: transferência entre celulares exclusivamente óptica, inclusive handshake e confirmação; sem telemetria ou chamadas de rede nesse fluxo.
- MUST: uma unidade de comportamento por controller; estados completos e mutuamente exclusivos em Dart puro. Estado visual trivial fica no widget. Pai fornece contexto; filho comunica resultado por callback. Verdades globais têm fonte única.
- MUST: Domain independente de Flutter, BLoC, Dio, GoRouter, Convex e banco. Dependências por construtor; composição no bootstrap.
- MUST: wrappers para HTTP, navegação, armazenamento, relay, câmera e criptografia. Não expor tipos de fornecedor nos contratos.
- MUST: normalizar erros nas fronteiras; mensagens públicas localizadas e sem segredos.
- MUST: consentimento explícito por login, validação exata da origem, expiração, proteção contra replay, chaves efêmeras e revisão independente antes de lançamento.
- MUST NOT: confiar em QR como prova de identidade, preencher em computador desconhecido, usar criptografia caseira, registrar payloads ou tokens, compartilhar estado mutável entre controllers.
- SHOULD: tecnologia familiar, módulos pequenos, testes de contrato, ADR curto com contexto, consequências e gatilhos de revisão.

## Nomenclatura
PT-BR para identificadores próprios; arquivos nome.tipo.extensão e nome.tipo.interface.extensão. Exceções e exemplos em CONVENTIONS.md e ADR-019.
