# Padrões, nomenclaturas, utils e helpers

## Regra normativa (ADR-019)
Identificadores próprios em PT-BR, sem acentos: classes PascalCase, métodos e atributos lowerCamelCase, arquivos e diretórios de domínio snake_case. Tipos arquiteturais mantêm sufixos técnicos em inglês para filtragem. Arquivos: `nome.tipo.dart` / `nome.tipo.interface.dart`; aplicar também a TypeScript (`.ts` / `.tsx`). Interfaces terminam em `.interface` imediatamente antes da extensão; não usar prefixo I nem sufixo Impl no arquivo. Classes de contrato podem usar sufixo Interface; implementações identificam responsabilidade ou fornecedor. Exceções: nomes impostos por SDK, framework, linguagem, tooling, arquivos gerados e contratos de protocolo já especificados. Não traduzir APIs externas nem campos wire implicitamente; mapear em DTOs. JSON wire existente mantém camelCase e valores estáveis; timestamps epoch segundos UTC (ms explicitamente nomeados no banco).

| Tipo | Arquivo | Classe exemplo |
|---|---|---|
| Entidade | credencial.entity.dart | Credencial |
| Repository | credencial.repository.interface.dart | RepositorioCredencialInterface |
| Implementação | credencial.repository.dart | RepositorioCredencial |
| Use case | salvar_credencial.usecase.dart | SalvarCredencialUseCase |
| Data source | credencial.datasource.dart | FonteDadosCredencial |
| Data source contrato | credencial.datasource.interface.dart | FonteDadosCredencialInterface |
| Cubit | salvar_credencial.cubit.dart | SalvarCredencialCubit |
| BLoC | sessao_login.bloc.dart | SessaoLoginBloc |
| Estado | sessao_login.state.dart | EstadoSessaoLogin |
| Evento | sessao_login.event.dart | EventoSessaoLogin |
| Página | cofre.page.dart | CofrePage |
| Widget | cartao_credencial.widget.dart | CartaoCredencialWidget |
| Model | credencial.model.dart | CredencialModel |
| Mapper | credencial.mapper.dart | CredencialMapper |
| Serviço | criptografia.service.dart | ServicoCriptografia |
| Contrato serviço | criptografia.service.interface.dart | ServicoCriptografiaInterface |
| HTTP | auth.http.dart | AutenticacaoHttp |
| Contrato HTTP | auth.http.interface.dart | AutenticacaoHttpInterface |
| Interceptor | erro.interceptor.dart | InterceptadorErro |
| Adapter | dio.adapter.dart | ClienteHttpDio |
| Helper | fragmentacao.helper.dart | FragmentacaoHelper |
| Util | base64_url.util.dart | CodecBase64Url |
| Extension | string.extension.dart | StringExtension |
| Enum | tipo_credencial.enum.dart | TipoCredencial |
| Módulo | credenciais.module.dart | ModuloCredenciais |
| Teste Dart | salvar_credencial.usecase_test.dart | — |
| Teste TS | salvar_credencial.usecase.test.ts | — |

Filtros IDE: `*.usecase.dart`, `*.interface.dart`, `*.http.dart`, `*.cubit.dart`, `*.repository.interface.dart`. Para Dart, o sufixo `_test.dart` é exceção necessária à descoberta de testes. A convenção de pontos é deliberada; configurar somente a regra file_names do linter se necessário, sem desativar outras análises. Verificar ferramentas de geração de código antes de adotar; preservar nomes gerados. Pastas estruturais técnicas (core, features, domain, data, presentation) podem permanecer em inglês; nomes das features em PT-BR. Commits conventional commits com descrição em PT-BR.

## Tema e estilo no app Flutter
- Dois temas completos, claro e escuro, em `lib/core/design_system/cofre.theme.dart` (`TemaCofre.claro()` / `TemaCofre.escuro()`); o app segue o modo do sistema. Os valores espelham `packages/design-system/tokens.css`; mudou um token, muda nos dois lugares.
- O tema carrega os estilos dos componentes: `textTheme` (textos), `inputDecorationTheme` (campos), `filledButtonTheme`, `outlinedButtonTheme`, `textButtonTheme` e `elevatedButtonTheme` (botões), `cardTheme`, `dialogTheme`, `bottomSheetTheme` e `listTileTheme` (contêineres), além de `appBarTheme`, `snackBarTheme`, `radioTheme` e `progressIndicatorTheme`.
- Telas acessam estilo só pelo `BuildContext`: `context.cores` (`CoresCofre`), `context.medidas` (`MedidasCofre`: espaçamentos e raios), `context.textos` (`TextTheme`) e `context.decoracaoCartao` / `context.decoracaoRebaixada` (contêineres). Para botão, campo e texto, usar o widget Material sem `style:` local; variação nova entra no tema, não na tela.
- Proibido fora de `lib/core/design_system/`: `Color(0x...)`, `Colors.*`, `EdgeInsets`/`SizedBox`/`BorderRadius.circular` com número literal, `fontSize`, `letterSpacing` e `fontFamily`. O gate `test/architecture/arquitetura_test.dart` falha o CI nesses casos. Exceção: dimensão própria de um componente (ex.: altura do preview da câmera), escrita fora do padrão do gate e comentada.

## Catálogo de utilitários
- NormalizadorOrigem: parser URL padrão, HTTPS, host IDNA ASCII, porta efetiva, rejeita userinfo; compara origem exata; não usa contains/endsWith. Testar Unicode, porta, subdomínio e redirect.
- CodecBase64Url: codificação canônica, rejeita entradas inválidas e limita tamanho.
- CodecProtocolo: valida schema, versão, limites, campos obrigatórios; canonicalização RFC 8785 candidata para hash.
- Relogio: UTC e relógio monotônico para deadlines locais; fake em testes.
- FonteAleatoriaSegura: CSPRNG do SO; nunca Random comum para chaves/tokens.
- RedatorDadosSensiveis: allowlist de campos de diagnóstico; não depender de regex para esconder senha.
- MontadorFragmentos: deduplicação, limite de bytes/frames, timeout, progresso, reset.
- ResolvedorCredencial: regra de domínio em Domain, não helper genérico.
- ValorSecreto: representação redigida, sem serialização implícita; não promete zeroização em Dart/JS.
- MapeadorFalha: mapeamento explícito por adapter; sem mensagens brutas.
- ValidadorEntrada: regras puras por feature; não alterar senha (trim proibido).

Utils são funções puras e pequenas; helpers com dependência recebem contrato; regras de negócio ficam em Domain. Extensions apenas para ergonomia sem I/O. Sem global mutable state, barrel exports indiscriminados, singleton de controller, dynamic desnecessário ou arquivo genérico gigante de utilitários. Comentários explicam porquê, não repetem código. Testes *_test.dart / *.test.ts. Commits conventional commits; PR pequena e ADR quando necessário.
