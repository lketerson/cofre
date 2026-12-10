# Cofre

Gerenciador de identidades e senhas em que o celular guarda o cofre. A extensão do navegador pede o login ao
celular, que autoriza e envia só o necessário, cifrado de ponta a ponta, por um relay sem acesso ao conteúdo.

> Status: esqueleto de infraestrutura. Nenhuma funcionalidade da spec está implementada ainda.

- Site: https://cofre.lketerson.com (dev: https://dev-cofre.lketerson.com)
- Especificação: [`docs/spec/`](docs/spec/)

## Estrutura

```
apps/website            Next.js (Vercel)
apps/mobile             Flutter (Android/iOS), flavors dev e prod
apps/browser-extension  WXT, Manifest V3
services/convex-relay   Convex
packages/design-system  tokens e componentes
packages/emails         templates de e-mail (React Email)
```

## Rodando localmente

Requisitos: Node 24, pnpm 12, Flutter estável.

```sh
pnpm install
cp .env.example .env.dev.local   # preencha com as URLs do Convex dev
pnpm check
pnpm dev                          # website em http://localhost:3000
```

No VS Code, os perfis **Dev** e **Prod** (Run and Debug) sobem o website, o app e a extensão apontando para o Convex
de cada ambiente. Detalhes em [`AGENTS.md`](AGENTS.md).

## Fluxo de branches

`feat/*` (trabalho) → `sync/<lote>` (agrega o lote) → PR para `dev` → PR de promoção `dev` → `main`.
`dev` é a branch padrão e vai para o ambiente de dev; `main` é produção. O CI só roda nos PRs para `dev` e `main`.
Detalhes em [`AGENTS.md`](AGENTS.md#branches).

## Licença

[PolyForm Noncommercial 1.0.0](LICENSE). Uso comercial não é permitido sem autorização.
