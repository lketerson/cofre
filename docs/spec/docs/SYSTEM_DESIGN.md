# System design
## Escopo
MVP: cadastro/edição/exclusão e busca local, bloqueio biométrico, login QR em sites HTTPS convencionais, mapeamento manual, transferência óptica e backup criptografado. Sem conta obrigatória. Não promete login universal, renovação de senha expirada, SSO, CAPTCHA ou passkeys. Pareamento autenticado é requisito de liberação de senhas reais na versão pública; QR avulso apenas POC com dados fictícios até revisão.

```mermaid
flowchart LR
 M[Flutter: cofre local] -->|HTTPS envelope E2E| R[Convex relay]
 R -->|Subscription| E[Extensão WXT MV3]
 E -->|Autofill autorizado| S[Site HTTPS]
 E -. QR: chave e contexto .-> M
 M -. QR animado offline .-> N[Novo celular]
```
## Fronteiras
Mobile é fonte de verdade. Relay é não confiável para confidencialidade; observa IP, horários, tamanhos e identificadores. Convex pode persistir ciphertext em históricos/backups; não prometer ausência absoluta de dados no servidor. Extensão recebe segredo temporariamente; site e computador comprometidos podem capturá-lo. Não é passwordless.
## Monorepo
apps/mobile, apps/browser-extension, apps/website; services/convex-relay; packages/protocol (schemas e vetores), packages/crypto-dart, packages/crypto-ts; tests/e2e; docs; prompts. Não compartilhar código de runtime entre linguagens; compartilhar especificação e fixtures.
## Requisitos não funcionais
Falhar fechado; acessibilidade; funcionamento do cofre offline; compatibilidade Android/iOS e Chrome inicialmente; versionamento de protocolo; mínimo de permissões. Metas propostas: sessão 90s, payload até 16 KiB, p95 de entrega <2s em rede saudável (medir); limites revisáveis. Sem anexos no MVP.
## Capacidade
Sessões/dia = instalações × fração ativa × logins/dia. Exemplo 10 mil × 30% × 5 = 15 mil/dia. Medir queries, mutations, conexões, picos, armazenamento e custos antes de escolher plano. Não estimar preço sem tabela vigente.
