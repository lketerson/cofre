# Threat model e release gates
Ativos: credenciais, seeds TOTP, chaves mestras/identidade/efêmeras, tokens, metadados e backups. Adversários: relay comprometido, atacante de rede, QR falso, site malicioso, extensão adulterada, aparelho roubado, dependência comprometida, abuso anônimo.

| Ameaça | Controle | Residual |
|---|---|---|
| Vazamento do cofre sincronizado (ADR-035) | cifra no celular, Argon2id, senha de 12+ e lista de senhas conhecidas | teste de senhas fora do ar |
| Relay lê dados | HPKE + chave via QR autenticado | metadados e disponibilidade |
| QR falso | pareamento autenticado e confirmação de origem | usuário pode aprovar receptor malicioso |
| Replay | TTL, requestHash, claim atômico | cliente comprometido |
| Phishing | origem exata e revalidação do documento | site legítimo comprometido |
| Roubo celular | chave protegida por SO, bloqueio, backup | aparelho desbloqueado/root |
| Computador comprometido | não liberar credenciais | senha pode ser capturada no DOM |
| Logs | allowlist, sem payload/headers | provedor deve ser auditado |
| Supply chain | lockfiles, revisão, CI protegido | atualização maliciosa |
| DoS | quotas, limites, rate limit | indisponibilidade |

Não afirmar zero knowledge absoluto, ausência de responsabilidade LGPD ou segurança comprovada. Revisar coleta de IP, tokens, retenção, backups do SO, crash reports, permissões de câmera e lojas. Sem analytics de conteúdo. Proteger previews do app quando suportado; clipboard desabilitado por padrão. Root/jailbreak não é detectável com garantia. Memória gerenciada não permite garantir zeroização. Política de vulnerabilidades, canal de reporte e processo de atualização/revogação. Auditoria independente de protocolo, armazenamento, extensão e backend; corrigir achados críticos/altos antes de release. Sem credenciais reais na POC.
