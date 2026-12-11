# Preview do design system

Site estático (sem build) com os tokens de `../tokens.css`, as telas do leitor de QR, o popup da extensão,
confirmação no celular e os componentes base. Tema escuro por padrão; o botão no topo troca para o claro.

A vista principal é uma prancheta: todas as telas lado a lado, agrupadas por fluxo, reduzidas para caber 5 por linha
em 1440 px. Cada legenda traz o nome e a issue. "Tamanho real" tira a redução. Fundamentos e Componentes ficam abaixo.

## Rodar

```
cd packages/design-system
python -m http.server 4173
```

Abrir http://localhost:4173/preview/

## Arquivos

| Arquivo        | O quê                                                                    |
| -------------- | ------------------------------------------------------------------------ |
| `index.html`   | todas as telas e componentes                                             |
| `preview.css`  | estilos do preview (só usa variáveis de `tokens.css`)                    |
| `preview.js`   | tema, modo do leitor, QR ilustrativo, contagens, amostras, demos         |
| `orb.js`       | orbes animados (único indicador de carregamento)                         |
| `icons.svg`    | sprite Phosphor                                                          |
| `fonts/`       | Geist e Geist Mono (OFL)                                                 |
| `img/`         | fotos opcionais (prompts em `img/PROMPTS.md`)                            |

## Imagens opcionais

Cada elemento com `data-foto="nome"` tenta carregar `img/nome.webp`. Sem o arquivo, fica o desenho vetorial ou o orbe.

| Nome             | Onde                                  | Observação                                   |
| ---------------- | ------------------------------------- | -------------------------------------------- |
| `camera-laptop`  | fundo da câmera do leitor de QR       | usa `camera-laptop-claro.webp` no tema claro |
| `extensao-hero`  | sem uso na prancheta (reservada)      |                                              |
| `vinculo`        | popup de primeiro uso                 |                                              |
| `vazio-cofre`    | estado vazio do cofre                 | só no tema escuro (fundo opaco)              |

## Regras do preview

- Dados fictícios (`exemplo.com`). O QR é desenhado com semente fixa e não é decodificável.
- Senha oculta por padrão; nada de promessas absolutas de segurança.
- Contraste mínimo 4,5:1, alvos de toque de 44px, foco visível, `prefers-reduced-motion` respeitado.
