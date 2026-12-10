# Flutter
Clean Architecture Modular, Feature First, BLoC/Cubit na apresentação.
```
lib/app/{bootstrap,dependency_injection,configuration,router}/
lib/core/{state,http,navigation,errors,storage,cryptography,biometrics,relay,protocol,qr_transport,design_system}/
lib/features/{onboarding,autenticacao,cofre,credenciais,sessao_login,leitor_qr,transferencia_cofre,backup,dispositivos_confiaveis,atividade,configuracoes}/
```
Cada feature: presentation/{pages,widgets,controllers,states}, domain/{entities,repositories,usecases,services}, data/{models,mappers,repositories,datasources}, nome.module.dart. Crie diretórios somente quando necessários. Domain contém contratos e regras; Data implementa contratos; Presentation chama use cases ou repository quando não há regra adicional; app compõe. Sem imports de implementação entre features. Exponha API pública pequena. Core não depende de features.

## Donos de comportamento
ServicoAcessoCofre é autoridade única do bloqueio e revogação de leases. ListarCofreCubit lista; SalvarCredencialCubit salva; ExcluirCredencialCubit exclui; busca local simples pode ficar no widget, busca assíncrona tem controller. SessaoLoginBloc controla transições correlacionadas, incluindo a escolha da conta quando há várias credenciais para a origem (lista em popup; com uma só, popup de confirmação direto; sempre confirmação e biometria; LOGIN.md). O estado da escolha guarda só UUID, nome e identificador de cada conta, sem segredo; os campos só são lidos depois da biometria; ExportarCofreCubit e ImportarCofreCubit independentes. Não dividir uma máquina de estados coerente em flags. Filho informa pai por callback; pai pode atualizar lista; não chamar outro Cubit diretamente. BLoC para eventos concorrentes, Cubit para comandos simples. Cancelar subscriptions no close; impedir emissão tardia; invalidar operações ao bloquear cofre.

```dart
sealed class EstadoBase<T> { const EstadoBase(); }
final class EstadoInicial<T> extends EstadoBase<T> { const EstadoInicial(); }
final class EstadoCarregando<T> extends EstadoBase<T> { const EstadoCarregando(); }
final class EstadoSucesso<T> extends EstadoBase<T> { const EstadoSucesso(this.dados); final T dados; }
final class EstadoErro<T> extends EstadoBase<T> { const EstadoErro(this.falha); final FalhaApp falha; }
```
Estados específicos para sessão/transferência; classes Dart puras. Não incluir senha em state, Equatable props ou toString. Sucesso de salvar retorna ID, não entidade secreta. Campos de edição ficam no escopo mínimo; limpar controllers ao sair. Use BlocListener para navegação e efeitos; BlocBuilder para render. DI por construtor, GetIt apenas composition root (proposta); Cubits factory, adapters sem estado singleton, material criptográfico com escopo explícito.

## Dados
Credencial: UUID, nome, origensPermitidas (origens HTTPS exatas), campos, criadoEm, atualizadoEm. CampoCredencial: id, tipo (usuario,email,senha,totp,pin,personalizado), rotulo, segredo. DispositivoConfiavel: id, nome, chavePublicaIdentidade, pareadoEm, revogadoEm. Atividade: evento, timestamp, resultado, referência opcional; sem segredo. SQLCipher candidato; Secure Storage protege chave aleatória de 256 bits, não é banco de busca. Configurar exclusão de backup automático do SO; verificar política de acessibilidade Keychain/Keystore. Biometria deve condicionar uso da chave, não só UI. Bloquear ao background e após inatividade (30s proposto); invalidar operações pendentes. Sem cópia de chave mestra na migração.
