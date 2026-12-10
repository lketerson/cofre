# Do / Don't
| Do | Don't |
|---|---|
| Cubit por comportamento independente | Bloc gigante com isSaving/isDeleting |
| Sealed states e fonte única de bloqueio | Flags contraditórias ou duplicar verdade global |
| Callback de sucesso e composição | Filho modifica estado do pai |
| setState para visibilidade local | Cubit para todo detalhe visual |
| Injeção por construtor | GetIt espalhado em features |
| ClienteHttp/RoteadorApp | Dio/GoRouter importados por toda parte |
| Failure seguro e localizado | Mostrar resposta bruta ou stack ao usuário |
| Criptografia padrão e test vectors | Algoritmo próprio ou segredo em logs |
| Consentimento e origem exata | Autofill silencioso ou match por substring |
| QR criptografado e limitado | QR com senha em claro ou upload de migração |
| ADR e teste antes de trocar lib | Abstração especulativa ou dependência sem revisão |
| Tokens do design system | Cores e espaçamentos hardcoded nas features |

- Faça: `salvar_credencial.usecase.dart`, `credencial.repository.interface.dart`.
- Não faça: `save_credential_usecase.dart`, `i_credential_repository.dart`. Não traduzir APIs externas ou alterar wire sem ADR.
