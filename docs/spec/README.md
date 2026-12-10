# Mobile Identity Vault — especificação v0.4
Nome provisório. Documentação normativa para implementação, não código executável.

## Leitura inicial
1. AGENTS.md e docs/CONSTITUTION.md
2. docs/SYSTEM_DESIGN.md e docs/architecture/FLUTTER.md
3. docs/protocol/LOGIN.md, OFFLINE_TRANSFER.md e BACKUP.md
4. docs/SECURITY.md e docs/TESTING.md
5. docs/IMPLEMENTATION.md e docs/adr/README.md
6. prompts/DESIGN_SYSTEM.md

Decisões solicitadas: Flutter, BLoC, atomicidade, Dio e GoRouter encapsulados, interceptor de erros, cofre local seguro, migração óptica sem rede. Convex é a opção inicial de relay. WXT, SQLCipher, GetIt, HPKE e BC-UR são propostas condicionadas a POC. Nenhuma biblioteca, custo ou segurança foi validada em execução. Não lançar antes de revisão independente.

Fontes de arquitetura: artigos fornecidos por Lucas Keterson, “Atomicidade de estado: por que cada controller deveria ter um dono só” (p. 1–4) e “Gerenciamento de estado no Flutter é uma decisão de time” (p. 1–3). As especificações de segurança e transporte são propostas adicionais, não conteúdo dos artigos.
