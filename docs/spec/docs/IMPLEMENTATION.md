# Plano de implementação
F0: ADRs, monorepo, contratos, lint/CI, design tokens após aprovação. Gate: arquitetura e testes de dependência.
F1: POC HPKE Dart/TS e QR animado com dados fictícios; validar bibliotecas, câmera, Keystore/Keychain e Convex HTTP/subscriptions. Gate: vetores oficiais e interoperabilidade.
F2: cofre, CRUD, bloqueio, backup. Gate: dados criptografados e recuperação testada.
F3: migração óptica e importação transacional. Gate: modo avião e benchmark.
F4: relay e extensão, pareamento autenticado, detecção e preenchimento. Gate: testes de origem, replay, concorrência e worker.
F5: beta pública após auditoria, política de privacidade, revisão lojas, suporte e incidentes. F6: TOTP, push, WebRTC, self-hosting e passkeys (protocolos próprios).

Pendências: bibliotecas HPKE/BC-UR, handshake de pareamento e migração, parâmetros KDF, SQLCipher, SDK/limites Convex, políticas de lojas e custos. Nenhuma data prometida. Cada fase tem PRs pequenos e critérios verificáveis. Não bloquear POC por design visual; não publicar UI sem design system aprovado.
