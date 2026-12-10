# @cofre/design-system

Tokens e componentes do Cofre, herdados do design system "Financeiro Orbs" (mesma linguagem visual).

- `tokens.css`: cores, espaçamentos, raios e tipografia (escuro padrão; claro com `data-theme="light"`).
- `components/`: componentes React reutilizáveis (`Card`, `Orb`).

Regras: só tokens (`var(--…)`), nada de hex solto. O app Flutter espelha estes tokens em `apps/mobile/lib/core/design_system/`.
A spec (`docs/spec/prompts/DESIGN_SYSTEM.md`) prevê uma identidade própria do Cofre; até ela ser aprovada, vale esta.
