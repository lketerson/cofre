# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Stack

Três superfícies que dividem um único sistema visual (`tokens.css`): site público em Next.js (web), app em
Flutter (mobile, Android e iOS) e extensão de navegador MV3 em WXT (popup de cerca de 360 px). O preview do design
system em `preview/` é HTML, CSS e JS estáticos, sem build.

## Users

Pessoas que querem entrar em sites no computador sem digitar senha, usando o celular como cofre. Usam o computador
de casa ou do trabalho (vinculado) e, às vezes, um computador de terceiros (avulso, sem vínculo). O dono do produto
avalia e aprova o design system pelo preview local.

## Product Purpose

O Cofre guarda identidades e senhas no celular, que é a fonte da verdade. O computador pede um login pela extensão,
o celular mostra para onde o login vai, a pessoa confirma e o celular envia a credencial cifrada por um relay que
nunca vê segredo em claro. Sucesso é entrar no site certo, sem expor a senha e sem ser enganado por uma página falsa.

## Positioning

O celular decide e confirma cada login, mostrando a origem real do pedido; o relay só repassa envelopes cifrados.

## Operating Context

- Leitura de QR-Code: modo vinculado (computador já pareado) e modo avulso (computador desconhecido, QR lido uma vez).
- Popup da extensão: QR com validade de 2 minutos, espera pela confirmação no celular, preenchimento do formulário.
- Confirmação no celular: origem completa, conta, dispositivo, campos que serão preenchidos e expiração.
- QR avulso não autentica o receptor (issue #42): a pessoa compara um código curto entre computador e celular.

## Capabilities and Constraints

- Nenhuma senha aparece por padrão; revelar é ação explícita.
- Domínio mostrado inteiro, com o domínio registrável destacado; Unicode e imitações visuais são sinalizados.
- Sem promessas de segurança absoluta na interface.
- Termos fixos: "vinculado", "avulso", "código de confirmação", "Preencher e entrar", "Recusar".
- Login automático depois do preenchimento é opcional e fica nas Configurações da extensão (issue #43).

## Brand Commitments

Nome "Cofre". Linguagem visual herdada do Financeiro Orbs: escuro monocromático por padrão, claro opcional, Geist e
Geist Mono, fundo com grade de pontos, cards de superfície com borda de 1 px, e os thinking orbs como único indicador
de carregamento. Texto em PT-BR, direto e sóbrio, sem emoji.

## Evidence on Hand

Sem dados reais de usuários, depoimentos ou métricas. Todo exemplo usa dados fictícios (`exemplo.com`, "Ana"). QR-Codes
dos mockups são ilustrativos e não decodificáveis; nunca usar QR real com segredo.

## Product Principles

1. O celular é a autoridade: toda decisão de login acontece nele, com a origem à vista.
2. Mostrar para onde o login vai antes de pedir confiança.
3. Avisar sem assustar: risco descrito em palavras concretas, com ícone e texto, nunca só cor.
4. Nada de segredo exposto por padrão.
5. Calma operacional: movimento só para indicar espera ou atenção.

## Accessibility & Inclusion

WCAG 2.2 AA: contraste mínimo de 4,5:1 para texto, alvos de 44 px, foco visível de 2 px, estados com ícone e palavra,
respeito a `prefers-reduced-motion` nos orbes.
