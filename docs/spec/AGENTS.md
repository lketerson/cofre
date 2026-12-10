# Instruções para agentes
Leia a constituição e o ADR pertinente antes de alterar código. Trabalhe em uma tarefa pequena por vez. Declare arquivos, contratos, riscos, testes e critérios de aceite antes de implementar. Não invente APIs de pacotes: confira documentação e versões fixadas. Não altere protocolo, criptografia, permissões ou dependências sem ADR e aprovação humana. Nunca use credenciais reais em testes, logs, prompts ou screenshots. Não envie dados do cofre a ferramentas externas. Não implemente primitivas criptográficas. Não execute publicação, migração destrutiva ou deploy sem autorização.

## Definition of done
Código formatado, análise estática, testes unitários e integração pertinentes, revisão de segurança, documentação e ADR atualizados. Relate testes realmente executados e pendências; nunca simule sucesso. Não adicione dependências ou abstrações sem necessidade demonstrada. Preserve mudanças do usuário. Use nomenclaturas próprias em PT-BR e arquivos nome.tipo.extensão ou nome.tipo.interface.extensão; siga docs/architecture/CONVENTIONS.md e ADR-019. Siga o design system quando aprovado; não invente tokens visuais.

## Fluxo SDD
Especificação → critérios de aceite → plano → implementação → testes → revisão humana. Se requisitos conflitarem, pare a alteração afetada e registre a dúvida. Constituição prevalece sobre exemplos; ADR aceito prevalece sobre proposta antiga. Segurança não pode ser relaxada para fazer um teste passar.

## Nomenclatura obrigatória
Leia CONVENTIONS.md antes de criar arquivos. Não gerar nomes próprios em inglês ou arquivos tipo_nome.dart; preservar APIs externas e wire.
