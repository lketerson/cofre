# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Hipótese inferida do brief: pessoas que administram vários projetos e repetem logins em diferentes sites.

## Product Purpose

O Cofre é um gerenciador de identidades e senhas cuja fonte da verdade é o celular. A proposta nasceu da experiência do autor com logins diferentes para cada projeto.

## Positioning

As credenciais ficam no aparelho e são armazenadas em banco local protegido com SQLCipher. Para o login no navegador, o celular autoriza o preenchimento após confirmação biométrica; a extensão recebe um envelope cifrado por meio de um relay que não vê a senha em claro.

## Operating Context

O uso combina um celular com a extensão do navegador para preencher logins em sites. O relay disponibiliza o transporte do envelope cifrado e seu status deve permanecer acessível no site.

## Capabilities and Constraints

- A experiência pública continua em desenvolvimento; não é beta pública.
- O autenticador TOTP no celular está previsto para o futuro.
- Não há formulário de lista de espera nem coleta de dados nesta landing.
- Não prometer segurança absoluta, auditoria concluída ou proteção contra dispositivos comprometidos.
- O protocolo de login e os riscos residuais devem ser descritos apenas conforme a especificação vigente.

## Brand Commitments

- “Cofre” é um nome provisório e deve ficar isolado em uma única constante de código.
- A landing herda o design system dark monocromático, Geist e orbes do Financeiro Orbs.

## Evidence on Hand

- Especificação do produto e do protocolo em `docs/spec/`.
- Design system e componentes em `packages/design-system/`.
- Não há beta pública, depoimentos, logos de clientes nem selos para apresentar.

## Product Principles

- O celular é a fonte da verdade das credenciais.
- O relay transporta envelopes cifrados, sem receber senhas em claro.
- Cada login depende de confirmação explícita no celular.
- A comunicação pública distingue o que existe do que está previsto.
