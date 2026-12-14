# AGENTS.md — regras para agentes de código (e pessoas)

## Contexto

Cofre: gerenciador de identidades e senhas em que o celular é a fonte da verdade. A especificação completa está em
`docs/spec/` — leia `docs/spec/AGENTS.md`, `docs/spec/docs/CONSTITUTION.md` e `docs/spec/docs/SECURITY.md` antes de
qualquer mudança. Em conflito, a spec vence este arquivo.

## Mapa do monorepo

| Pasta                    | O quê                              | Stack                                                          |
| ------------------------ | ---------------------------------- | -------------------------------------------------------------- |
| `apps/website`           | site público (cofre.lketerson.com) | Next.js 15 + Tailwind v4, deploy na Vercel                     |
| `apps/mobile`            | app (fonte da verdade do cofre)    | Flutter, BLoC/Cubit, GoRouter, Dio (atrás de interfaces PT-BR) |
| `apps/browser-extension` | extensão MV3                       | WXT + TypeScript                                               |
| `services/convex-relay`  | relay sem segredo em claro         | Convex (queries/mutations + HTTP actions)                      |
| `packages/design-system` | tokens e componentes React         | herdado do "Financeiro Orbs"                                   |
| `packages/emails`        | templates de e-mail                | React Email                                                    |

O workspace pnpm cobre só o TypeScript. O Flutter fica fora dele (`apps/mobile`, comandos `flutter`).

## Ambientes

- Branch `main` → produção (cofre.lketerson.com, Convex prod). Branch `dev` → dev (dev-cofre.lketerson.com, Convex dev).
- Local: `.env.dev.local` e `.env.prod.local` na raiz (modelo em `.env.example`). Perfis "Dev"/"Prod" no VS Code.

## Branches

- `dev` é permanente e é a branch padrão: todo trabalho de dev chega nela. `main` só recebe promoção `dev` → `main`.
- Cada entrega nasce numa branch de trabalho (ex.: `feat/login`) saída de `dev`.
- As entregas prontas são agregadas numa branch `sync/<lote>` (ex.: `sync/2026-12-lote1`), e abre-se **um** PR
  `sync/*` → `dev` por lote. Não abrir PR de branch de trabalho direto para `dev`.
- Promoção para produção: PR `dev` → `main` (merge commit; não apagar `dev`).
- CI (GitHub Actions) roda só em PR com base `dev` ou `main`; push em branch de trabalho ou `sync/*` não roda CI.
  O deploy do Convex roda no push em `dev`/`main` que mexe em `services/convex-relay/`.
- A Vercel só faz deploy de `dev` (Preview, dev-cofre) e `main` (Production); outras branches não geram deploy
  (`git.deploymentEnabled` em `apps/website/vercel.json`).

## Regras invioláveis

- Nunca usar credenciais reais em testes, logs, prompts, screenshots ou fixtures.
- Não implementar primitivas criptográficas; usar bibliotecas padrão revisadas.
- Segredo nunca em state, `toString`, Equatable `props`, URL ou `extra` de rota.
- Identificadores próprios em PT-BR; arquivos `nome.tipo.ext` (ADR-019, `docs/spec/docs/architecture/CONVENTIONS.md`).
- Dart: Dio e GoRouter só dentro de `dio.adapter.dart` / `go_router.adapter.dart`; o resto usa as interfaces.
- Flutter: dois temas, claro e escuro (`TemaCofre` em `lib/core/design_system/cofre.theme.dart`, espelho de
  `packages/design-system/tokens.css`). Telas leem cor, medida, tipografia e decoração só pelo `context`
  (`context.cores`, `context.medidas`, `context.textos`, `context.decoracaoCartao`) e usam os widgets Material, que
  já vêm estilizados pelo tema (botões, campos, cartões, textos). Valores fixos só no `design_system`;
  `test/architecture/arquitetura_test.dart` barra o resto.
- Nada de `.env*.local`, chaves ou tokens no git.
- Commits em conventional commits com descrição em PT-BR; PR pequena; ADR quando mudar decisão.

## Comandos

```
pnpm install
pnpm check                         # typecheck + lint + test (TS)
pnpm build                         # website, extensão
pnpm dev                           # website (usa NEXT_PUBLIC_CONVEX_URL do ambiente)
pnpm dev:convex                    # convex dev em services/convex-relay
pnpm --filter @cofre/emails preview  # pré-visualização dos e-mails em localhost:3001
cd apps/mobile && flutter analyze && flutter test
flutter run --flavor dev --dart-define-from-file=../../.env.dev.local
```
