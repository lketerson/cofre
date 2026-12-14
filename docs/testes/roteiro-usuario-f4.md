# Roteiro de teste do usuário: F4 lote 1 (pareamento e login, ADR-028)

Telas de dev (ADR-029): existem só no flavor dev e ainda não seguem o design system.

Build: `sync/f4-lote1` @ f46856d. App: APK dev da CI (run 48691686710, artefato `cofre-dev-debug-apk`).
Extensão: build dev (`pnpm --filter browser-extension build:dev`), carregada sem empacotar em `chrome://extensions`.
Use **só dados fictícios**: nada de senha ou conta real em nenhum passo.

## Preparação

1. Celular com biometria forte cadastrada (o S24). Sem biometria forte o app não abre o cofre (ADR-024, esperado).
2. Instale o APK: `adb -s <serial> install -r app-dev-debug.apk`.
3. No Chrome: `chrome://extensions` → Modo do desenvolvedor → Carregar sem compactação →
   `apps/browser-extension/.output/chrome-mv3-dev`. Fixe o ícone do Cofre.

## A. Cofre no celular

| # | Passo | Esperado |
|---|-------|----------|
| A1 | Abra o app "Cofre (dev)" e toque em **Desbloquear** | Pede biometria; após confirmar, abre a lista ("Nenhuma credencial.") |
| A2 | Toque em **+** (Nova credencial fictícia). Nome `Teste`, Origem `https://the-internet.herokuapp.com`, Usuário `tomsmith`, Senha `SuperSecretPassword!` → **Salvar** | A credencial aparece com a origem embaixo |
| A3 | Toque no cadeado (Bloquear) e desbloqueie de novo | Volta a pedir biometria; a credencial continua lá |

(Os dados do A2 são a conta pública de demonstração do site de teste, não uma conta real.)

## B. Parear a extensão com o celular

| # | Passo | Esperado |
|---|-------|----------|
| B0 (negativo) | Faça B1–B3 e digite um código errado 3 vezes no app | Cada erro desconta uma tentativa; na 3ª o app encerra o pareamento e nada é salvo; no popup clique **Cancelar** |
| B1 | No Chrome, abra o popup do Cofre | "Nenhum celular pareado." e o botão **Parear celular** |
| B2 | Clique em **Parear celular** | Aparece um QR e "Leia o QR no app do Cofre." |
| B3 | No app, toque no ícone de link (**Parear / login**) e leia o QR com a câmera | O app pede o código de 6 dígitos |
| B4 | No popup aparece "Celular (dev): digite este código no celular." e um código | Digite esse código no app → **Confirmar código** |
| B5 | Clique em **O celular confirmou** no popup | O popup passa a mostrar "Celular pareado." |

## C. Login com preenchimento

| # | Passo | Esperado |
|---|-------|----------|
| C1 | Abra `https://the-internet.herokuapp.com/login` no Chrome | Formulário de usuário e senha vazio |
| C2 | Abra o popup pelo ícone | O QR aparece sozinho (ADR-031) com "Leia o QR no app do Cofre para autorizar." |
| C3 | No app, **Parear / login** → leia o QR | Mostra "Login em https://the-internet.herokuapp.com" e os campos pedidos |
| C4 | **Confirmar com biometria** | Pede biometria; após confirmar, a página é preenchida e enviada sozinha ("You logged into a secure area!") e o popup mostra "Pronto, você entrou" |
| C4b | Em Configurações, desligue **Entrar sozinho depois de preencher** e repita C2–C4 | Preenche sem enviar; o popup mostra "Login preenchido" e pede para enviar na página |
| C5 | Com duas credenciais para a mesma origem, repita C2–C3 | O app mostra a lista de contas; o botão só habilita depois de escolher uma |
| C6 (negativo) | Repita C2–C3 e toque em **Recusar** | Nada é preenchido; o popup avisa a falha |
| C7 (negativo) | Repita C2 numa página de outra origem sem credencial | O app diz que nenhuma credencial serve para a origem; nada é preenchido |
| C8 (negativo) | Gere o QR (C2) e espere mais de 2 minutos (TTL da sessão) antes de ler | O app recusa o QR expirado |

## D. Câmera lendo QR (issue #12)

| # | Passo | Esperado |
|---|-------|----------|
| D1 | No cofre desbloqueado, toque no ícone de leitor de QR (**Ler QR**) | Pede permissão de câmera na 1ª vez; depois mostra a câmera |
| D2 | Negue a permissão (Configurações do Android → Apps → Cofre (dev) → Permissões) e abra de novo | "Câmera indisponível (permissão?)." sem travar o app |
| D3 | Devolva a permissão e aponte para o QR do popup (passo B2) | O contador "QRs lidos" aumenta; o texto do QR nunca aparece na tela |

## E. Migração óptica em modo avião (F3), ainda não testável pelo usuário

O F3 lote 1 entregou só o protocolo do handshake de migração (ADR-027, ainda "proposto"), coberto por
testes automáticos. O app ainda não tem tela para enviar ou receber o cofre entre dois aparelhos, então não há
passo manual possível. Quando a tela entrar, o teste será:

| # | Passo | Esperado |
|---|-------|----------|
| E1 | Dois celulares em modo avião (Wi-Fi e Bluetooth desligados), cada um com o app dev | Nenhum acesso à rede |
| E2 | No aparelho de origem, iniciar "enviar cofre"; no de destino, "receber" e ler os QRs pela câmera | Os dois mostram o mesmo código de confirmação; o usuário confirma nos dois |
| E3 | Concluir | As credenciais fictícias aparecem no destino, iguais às da origem; a origem não perde nada |
| E4 (negativo) | Interromper no meio (fechar o app de destino) | O destino não fica com cofre parcial (importação transacional) |
| E5 | Medir o tempo da transferência de 100 credenciais fictícias | Registrar para o benchmark do gate F3 |

## F. Login avulso, sem parear (ADR-030, issue #42)

Use um perfil do Chrome **sem** pareamento (ou desfaça o pareamento) e uma credencial fictícia para
`https://the-internet.herokuapp.com`.

| # | Passo | Esperado |
|---|-------|----------|
| F1 | Abra `https://the-internet.herokuapp.com/login` e o popup | Aparece **Entrar sem parear** (também aparece num computador pareado) |
| F2 | Clique em **Entrar sem parear** | QR com "Login avulso: só preenche, e nada fica salvo neste computador." |
| F3 | No app, **Ler QR** e leia o QR | O app não segue no fluxo normal: oferece **Login avulso** |
| F4 | Toque em **Login avulso** | Tela reforçada: "computador não pareado", o site, a conta e o usuário; sem código |
| F5 | **Confirmar com biometria** | Pede biometria; a página é preenchida e **não** é enviada, mesmo com o envio automático ligado |
| F6 | Feche e abra o popup; repita F2 sem ler e confira o armazenamento da extensão (DevTools → Application) | Nada do login avulso ficou salvo |
| F7 | Leia o mesmo QR de F2 de novo | Recusado (uso único) |
| F8 (negativo) | Repita F2–F4 e toque em **Recusar** | O popup mostra "Pedido recusado" na hora |
| F9 (negativo) | Leia no app um QR qualquer que não seja do Cofre | "Este QR-Code não é do Cofre." e a câmera fecha |
| F10 | Exporte um backup e importe em outro aparelho (quando a tela existir) | O histórico (site e data) dos logins avulsos vem junto |

## G. Adicionar ao cofre pelo navegador (ADR-032, issue #46)

Use só dados fictícios (ex.: usuário `teste@exemplo.com`, senha gerada pelo app).

| # | Passo | Esperado |
|---|-------|----------|
| G1 | Com a extensão pareada (B), abra `https://the-internet.herokuapp.com/login` e o popup | Botão **Adicionar ao cofre** abaixo de "Entrar com o celular" |
| G2 | Toque em **Adicionar ao cofre** | O popup mostra o QR |
| G3 | Leia o QR no app | Tela "Nova credencial" com o site travado ("Veio do navegador. Não dá para editar.") |
| G4 | Preencha Nome e Usuário, toque em **Gerar senha** e salve com a biometria | O app salva; o popup mostra "Salvo no cofre" |
| G5 | Repita G2–G3 no mesmo site | O app avisa que já existe 1 conta para o site e que esta será outra |
| G6 | Confira o armazenamento da extensão (DevTools → Application) | Nenhum usuário ou senha salvo no computador |
| G7 (negativo) | Gere o QR (G2) e espere mais de 2 minutos antes de ler | O app recusa o QR expirado |
| G8 (negativo) | Leia o QR de G2 e toque em **Cancelar** sem salvar | Nada é gravado; a sessão expira no popup |

## O que reportar

Para cada linha: OK ou o que aconteceu de diferente (print da tela sem dados reais). Anote o modelo do
celular e a versão do Chrome.
