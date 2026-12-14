# Índice ADR
Aceito = requisito explícito ou princípio dos artigos; proposto = necessita validação. Não editar histórico aceito: criar ADR substituto.
- [001 — Local-first](001.md) — aceito
- [002 — Flutter](002.md) — aceito
- [003 — Atomicidade](003.md) — aceito
- [004 — BLoC](004.md) — aceito
- [005 — HTTP](005.md) — aceito
- [006 — Navegação](006.md) — aceito
- [007 — Erros](007.md) — aceito
- [008 — Relay](008.md) — proposto
- [009 — Storage](009.md) — proposto
- [010 — Criptografia](010.md) — proposto
- [011 — Migração](011.md) — aceito para requisito; codec proposto
- [012 — Backup](012.md) — proposto
- [013 — Extensão](013.md) — proposto
- [014 — Pareamento](014.md) — proposto — gate de segurança
- [015 — DI](015.md) — proposto
- [016 — Monorepo](016.md) — proposto
- [017 — Design system](017.md) — aceito
- [018 — Release](018.md) — proposto — gate de segurança

- [019 — Nomenclatura PT-BR](019.md) — aceito
- [020 — HPKE no TypeScript](020.md) — aceito

- [021 — Contrato do POC do relay de login](021.md) — aceito
- [022 — HPKE no app: nativo (Tink/CryptoKit)](022.md) — proposto
- [023 — QR animado: qr_flutter](023.md) — aceito
- [024 — Armazenamento local criptografado: sqlite3 + SQLCipher](024.md) — aceito
- [025 — Backup criptografado: Argon2id + XChaCha20-Poly1305 (sodium)](025.md) — aceito
- [026 — Codec do QR animado: fragmentos numerados CQ1 no v1](026.md) — aceito
- [027 — Handshake da migração óptica](027.md) — proposto, implementado em caráter provisório (ADR-029)
- [028 — Pareamento autenticado e fio do login v1](028.md) — proposto, implementado em caráter provisório (ADR-029)
- [029 — Telas provisórias só no flavor dev](029.md) — proposto
- [030 — Login avulso: entrar sem parear o computador](030.md) — aceito
- [031 — Login automático: popup inicia a sessão e a extensão envia o formulário](031.md) — aceito
- [032 — Adicionar ao cofre pelo navegador](032.md) — proposto
- [033 — Login em duas etapas: a senha vai para a próxima tela da mesma origem](033.md) — aceito
- [034 — Autenticador (TOTP) e código num segundo pedido](034.md) — aceito
- [035 — Sincronizar: cofre cifrado no celular e guardado no backend](035.md) — aceito

ADRs anteriores preservam nomes históricos de contratos; ADR-019 prevalece na nomenclatura atual.
