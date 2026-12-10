# Contratos e wrappers
Exemplos de interfaces, não implementação compilada. Tipos de fornecedor ficam no adapter.
```dart
abstract interface class ClienteHttpInterface {
 Future<RespostaHttp<T>> requisitar<T>(RequisicaoHttp requisicao, {required T Function(Object?) decodificar});
}
abstract interface class RoteadorAppInterface {
 void irPara(RotaApp rota);
 Future<T?> empilhar<T>(RotaApp rota);
 void voltar<T>([T? resultado]);
 bool podeVoltar();
}
abstract interface class ArmazenamentoSeguroInterface {
 Future<Uint8List?> ler(String chave);
 Future<void> gravar(String chave, Uint8List valor);
 Future<void> excluir(String chave);
}
abstract interface class ClienteRelayMobileInterface {
 Future<EstadoSessao> consultarEstado(AcessoSessao acesso);
 Future<void> autorizar(AcessoSessao acesso, EnvelopeCriptografado envelope);
}
```
RequisicaoHttp: metodo enum, caminho relativo, parametros, cabecalhos permitidos, corpo, timeout e cancelamento abstrato quando necessário. RespostaHttp: dados, codigoStatus, cabecalhos permitidos. ClienteHttpDio valida destino HTTPS allowlist, desabilita redirects automáticos sensíveis, limita tamanho e tempo, usa decoder com tratamento de erro. Não enviar tokens em URL. InterceptadorErro normaliza DioException dentro do pipeline; wrapper extrai ExcecaoApp antes de sair. InterceptadorSeguranca valida destino; InterceptadorMetadados inclui versão; retry somente operação idempotente com limite/backoff. Sem LogInterceptor. Erros de decode também normalizados. Convex HTTP actions via Dio no mobile; SDK JS reativo na extensão.

RotaApp tipada: RotaCofre, RotaDetalhesCredencial(id), RotaScanner, RotaTransferencia. AdaptadorGoRouter traduz rotas; configuração e redirects centralizados; nunca passar segredo em URL/extra. Guard de navegação não substitui autorização de use case. Rotas bloqueadas enquanto cofre fechado. Testar deep links e retorno.

Outros contratos: RepositorioCofre (listarMetadados, salvar, excluir, lerCamposAutorizados); ProvedorChaveCofre (desbloquear, bloquear, concederAcesso); ServicoCriptografia (selar/abrir usando biblioteca padrão); ServicoBiometria (autorizar); CodificadorQr/DecodificadorQr; CodificadorFragmentos/DecodificadorFragmentos; ServicoBackup; Relogio; FonteAleatoria (CSPRNG produção, fake só testes). Não criar wrapper genérico para cada função de pacote. Contratos descrevem capacidades e erros, não detalhes de fornecedor.

## Erros
Infra: ExcecaoApp(codigo, causaSegura), ExcecaoRede, ExcecaoTempoLimite, ExcecaoArmazenamento, ExcecaoCriptografia, ExcecaoProtocolo, ExcecaoDecodificacao. Domain: FalhaApp(codigo), FalhaConexao, FalhaCofreBloqueado, FalhaOrigemInvalida, FalhaSessaoExpirada, FalhaAutenticacao, FalhaTransferencia, FalhaDesconhecida. Adapter captura erros esperados, repository mapeia para failure; Cubit emite EstadoErro; UI localiza código. Erros inesperados: falhar fechado, diagnóstico redigido, sem stack/payload sensível em produção. Cancelamento não é erro de negócio. Não capturar e ignorar exceções.

Arquivos dos contratos acima: `cliente.http.interface.dart`, `app.router.interface.dart`, `seguro.storage.interface.dart`, `mobile.relay.interface.dart`. Implementações: `dio.adapter.dart`, `go_router.adapter.dart`, `flutter_secure_storage.adapter.dart`, `convex.relay.dart`. Contratos próprios usam PT-BR; nomes de APIs do fornecedor permanecem originais.
