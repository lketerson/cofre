/**
 * Decide se o formulário pode ser enviado depois do preenchimento (ADR-031). Função pura sobre dados já lidos da
 * página, para ser testada sem DOM; a página (`entrypoints/preencher.ts`) só coleta os dados e obedece.
 */
export interface DadosEnvio {
  /** Opção da extensão; desligada, só preenche. */
  ativado: boolean;
  /** Origem fixada no pedido de login. */
  origemFixada: string;
  /** `location.origin` no momento do envio. */
  origemAtual: string;
  /** Frame principal? Envio só no topo, como o preenchimento. */
  topo: boolean;
  /** Todos os campos pedidos foram escritos. */
  preencheu: boolean;
  /** A senha foi escrita. */
  preencheuSenha: boolean;
  /**
   * Primeira etapa de um login em duas etapas (ADR-033): a tela não tinha senha visível e só o usuário foi escrito.
   * Nenhum segredo está na página, então sem `<form>` vale clicar no botão de continuar.
   */
  primeiraEtapa: boolean;
  /** Origem resolvida do `action` do formulário preenchido; `null` se o campo não está num `<form>`. */
  origemAcao: string | null;
  /** Origem resolvida do `formaction` do botão de envio, se ele tiver um. */
  origemFormaction: string | null;
}

export type DecisaoEnvio =
  | "enviar"
  | "avancar"
  | "desativado"
  | "origem"
  | "frame"
  | "campos"
  | "duas_etapas"
  | "sem_formulario"
  | "acao_outra_origem";

export function decidirEnvio(d: DadosEnvio): DecisaoEnvio {
  if (!d.ativado) return "desativado";
  if (d.origemAtual !== d.origemFixada) return "origem";
  if (!d.topo) return "frame";
  if (!d.preencheu) return "campos";
  if (!d.preencheuSenha && !d.primeiraEtapa) return "duas_etapas";
  // sem `<form>`: na primeira etapa só o usuário está na página, então clicar em continuar é seguro; com senha, não
  if (d.origemAcao === null) return d.primeiraEtapa ? "avancar" : "sem_formulario";
  // `javascript:` e `data:` resolvem para a origem "null" e caem aqui também
  if (d.origemAcao !== d.origemFixada) return "acao_outra_origem";
  if (d.origemFormaction !== null && d.origemFormaction !== d.origemFixada) return "acao_outra_origem";
  return "enviar";
}
