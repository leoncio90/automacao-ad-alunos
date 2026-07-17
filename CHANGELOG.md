# Changelog

## Versão atual
- Arquitetura em 3 fluxos: Criação, Reconciliação (Tratamento Manual) e Boas-Vindas.
- Log único com controle de tentativas, notificação e boas-vindas (com data).
- Retentativas (3x), tratamento manual (planilha + e-mail) e reconciliação automática.
- Senha/ativação via PowerShell; atributos padronizados (país, employeeType).
- Comparativo V1 → atual descrito abaixo.

## Versão 1 (inicial)
- Fluxo único de criação direta no AD a partir do LYCEUM, com senha dinâmica via LDAP.
