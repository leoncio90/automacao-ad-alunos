# Documentação Técnica — Automação de Criação de Usuários no Active Directory

**Fluxos n8n:** *AD Alunos - 1. Criação de Usuários* · *AD Alunos - 2. Reconciliação (Tratamento Manual)* · *AD Alunos - 3. Boas-Vindas*
**Ambiente:** Homologação (`db_automacao` / `exemplo.local`)
**Plataformas:** n8n · SQL Server · Active Directory · Microsoft 365 (SharePoint/Excel/Outlook) · PowerShell via SSH

> Documento de referência operacional — descreve cada fluxo, etapa e nó, e reúne os pontos de melhoria da solução.

---

## 1. Visão geral

> **Nomes oficiais dos fluxos no n8n:** *AD Alunos - 1. Criação de Usuários*, *AD Alunos - 2. Reconciliação (Tratamento Manual)* e *AD Alunos - 3. Boas-Vindas*. Ao longo do documento, também referidos como Fluxo 1, Fluxo 2 e Fluxo 3.

Esta automação cria automaticamente as contas institucionais de alunos no Active Directory (AD) a partir dos dados acadêmicos, elimina retrabalho manual e mantém um registro auditável de cada tentativa. É composta por três fluxos no n8n que se comunicam por meio de uma tabela de log central e de uma planilha no SharePoint.

- **AD Alunos - 1. Criação de Usuários (Fluxo 1):** lê os alunos elegíveis, cria as contas no AD, define senha e ativa; registra o resultado. Após três tentativas sem sucesso, encaminha para tratamento manual (planilha + e-mail à equipe).
- **AD Alunos - 2. Reconciliação (Fluxo 2):** verifica no AD quais contas encaminhadas ao tratamento manual já foram criadas, atualiza o banco e remove da planilha as resolvidas.
- **AD Alunos - 3. Boas-Vindas (Fluxo 3):** envia a cada aluno criado um e-mail individual com o e-mail institucional, a senha provisória e o aviso de troca no primeiro acesso.

### 1.1. Componentes e responsabilidades

- **n8n** — orquestra os três fluxos (agendamento, lógica, integrações).
- **SQL Server (`db_automacao`)** — origem dos alunos (`AlunosParaAD`, uma view em produção) e log da automação (`AutomacaoAD_Log`).
- **Active Directory (`exemplo.local`)** — destino das contas; criação via LDAP e administração via PowerShell.
- **PowerShell via SSH** — define senha, ativa a conta e força a troca no primeiro login; no Fluxo 2, consulta a existência do usuário.
- **Microsoft 365** — SharePoint/Excel (planilha de tratamento manual) e Outlook (e-mails de aviso e de boas-vindas).

---

## 2. Estruturas de dados

### 2.1. Origem — `AlunosParaAD`
Tabela (em produção, uma **VIEW**) que entrega os alunos já filtrados para criação no AD.

| Coluna | Descrição / finalidade |
|---|---|
| `MATRICULA` | Matrícula do aluno. Chave de deduplicação; vira o login e a base do e-mail institucional. |
| `NOME_COMPLETO` | Nome completo; usado no `displayName`. |
| `PRIMEIRO_NOME` | Primeiro nome; usado no `givenName`. |
| `SOBRENOME` | Sobrenome; usado no `sn`. |
| `NOME_CURSO` | Nome do curso; roteia o aluno para a OU correta. |
| `EMAIL_PESSOAL` | E-mail pessoal; destino das boas-vindas (Fluxo 3). Pode ser nulo. |

### 2.2. Log central — `AutomacaoAD_Log`
Registro único de tudo que a automação processa — sucessos e falhas.

| Coluna | Descrição / finalidade |
|---|---|
| `Matricula` | Chave (PK). |
| `Status` | BIT. 1 = criado; 0 = não criado. |
| `Tentativas` | Contador de tentativas. Base da regra de 3 tentativas. |
| `Mensagem` | Motivo/observação (ex.: erro), útil no tratamento manual. |
| `Notificado` | BIT. 1 = equipe já avisada (tratamento manual). |
| `BoasVindasEnviado` | BIT. 1 = e-mail de boas-vindas enviado. |
| `DataBoasVindas` | Data/hora do envio das boas-vindas (NULL se não enviado). |
| `DataAtualizacao` | Data/hora da última atualização. |

### 2.3. Planilha de tratamento manual — `Tabela_AD` (Excel Online)
Planilha no SharePoint (conta de automação) usada como fila de tratamento manual. O Fluxo 1 abastece; o Fluxo 2 consome e limpa. Cabeçalhos: `Matricula`, `Status`, `Tentativas`, `Mensagem`, `DataAtualizacao`.

---

## 3. AD Alunos - 1. Criação de Usuários

Ramo principal (criação) e ramo paralelo (tratamento manual), ambos disparados pelo mesmo agendamento.

### 3.1. Ramo principal — criação

| Nó | O que faz | Por que faz |
|---|---|---|
| **Schedule Trigger** | Dispara o fluxo em intervalo definido. | Executa a automação periodicamente. |
| **Microsoft SQL** | Lê `AlunosParaAD` e faz LEFT JOIN com o log; traz quem não está no log OU está com `Status=0` e `Tentativas<3`. | Seleciona só quem precisa ser criado, sem repetir criados e reprocessando falhas com tentativas disponíveis. |
| **Edit Fields** | Mapeia as colunas para os campos internos (NomeCompleto, PrimeiroNome, Sobrenome, Matricula, Curso, LoginAD, EmailAD). | Padroniza os nomes e monta login e e-mail. |
| **Switch** | Avalia o curso e direciona para uma das 10 saídas. | Cada curso tem uma OU diferente no AD. |
| **OU (10 nós Set)** | Define `CaminhoAD` com o caminho da OU do curso. | Fornece o destino exato no AD. |
| **Merge** | Reúne as 10 saídas em um fluxo único. | Consolida para o processamento comum. |
| **Code in Python** | Limpa dados (acentos/ç/símbolos) e valida; marca `is_dirty` e o motivo quando algo essencial falta. | O AD não aceita certos caracteres; a validação separa registros inconsistentes. |
| **Validador** | IF: válidos seguem para criação; inválidos vão ao Log Falha. | Impede dados inválidos no AD e registra a falha. |
| **LDAP** | Cria a conta (objectClass, sAMAccountName, UPN, cn, givenName, sn, displayName, mail, `userAccountControl=514`, `employeeType=ESTUDANTE`, `co=Brazil`, `c=BR`, `countryCode=76`). Em erro, segue pela saída de erro. | Cria o usuário. Nasce desabilitada (514) porque a senha ainda não foi definida; atributos padronizam país e vínculo. |
| **Wait** | Aguarda 30 s. | Dá tempo à replicação do AD antes de definir a senha. |
| **Execute a command** | Via SSH/PowerShell, define a senha, ativa a conta e força a troca no 1º login; retorna status success/error. | Completa a criação (a conta precisa de senha para ser habilitada). |
| **Interpretar PowerShell** | Lê o retorno JSON e define `ps_ok`. | Traduz o resultado do comando remoto. |
| **PowerShell OK?** | IF: sucesso → Log Sucesso; falha → Log Falha. | Só marca criado quem teve senha/ativação confirmadas. |
| **Log Sucesso** | MERGE no log: `Status=1`. | Registra sucesso e evita reprocessamento. |
| **Log Falha** | MERGE no log: `Status=0`, `Tentativas+1`. Recebe do Validador, do erro do LDAP e da falha do PowerShell. | Centraliza falhas, conta tentativas e guarda o motivo. |

### 3.2. Ramo paralelo — tratamento manual

| Nó | O que faz | Por que faz |
|---|---|---|
| **Buscar Falhas Definitivas** | Consulta `Status=0 AND Tentativas>=3 AND Notificado=0`. | Seleciona quem falhou definitivamente e ainda não foi encaminhado. |
| **Adicionar ao Excel (SharePoint)** | Acrescenta esses alunos na `Tabela_AD`. | Monta a fila de tratamento manual. |
| **Enviar E-mail (Equipe)** | Via Outlook, avisa a equipe com o link da planilha. | Notifica que há contas para criar manualmente. |
| **Marcar Notificado** | UPDATE: `Notificado=1`. | Evita reenvio e reescrita nas próximas execuções. |

---

## 4. AD Alunos - 2. Reconciliação (Tratamento Manual)

| Nó | O que faz | Por que faz |
|---|---|---|
| **Schedule Trigger** | Dispara periodicamente. | Reconciliação recorrente. |
| **Criar Sessão Excel** | Cria sessão de workbook persistente (Graph) e obtém o `session-id`. | Mantém o arquivo consistente entre várias exclusões na mesma execução. |
| **Ler Excel (SharePoint)** | Lê todas as linhas da `Tabela_AD`. | Obtém a lista a reconciliar. |
| **Indexar Linhas** | Marca o índice (rowIndex) de cada linha. | Necessário para excluir a linha depois via API. |
| **Verificar no AD** | Via PowerShell (`Get-ADUser`), verifica existência de cada matrícula. | Descobre quem já foi criado manualmente. |
| **Interpretar Resultado** | Monta `{existe, matricula, rowIndex}`. | Correlaciona resultado com matrícula e posição. |
| **Existe no AD?** | IF: separa existentes dos não existentes. | Só age sobre quem já existe. |
| **Atualizar Banco** | UPDATE: `Status=1` e mensagem de conciliação. | Sincroniza o banco com o AD. |
| **Ordenar (índice desc)** | Ordena por rowIndex decrescente. | Excluir de baixo para cima evita deslocar índices. |
| **Loop Exclusões** | Processa uma linha por vez. | Serializa as exclusões (o Excel Online rejeita chamadas simultâneas). |
| **Excluir Linha (Graph)** | DELETE `.../rows/$/itemAt(index=...)` com `workbook-session-id`. | Remove da fila os já conciliados. |
| **Wait 5s** | Aguarda 5 s e volta ao loop. | Dá tempo de o Excel assentar cada exclusão. |

---

## 5. AD Alunos - 3. Boas-Vindas

| Nó | O que faz | Por que faz |
|---|---|---|
| **Schedule Trigger** | Dispara periodicamente. | Envia boas-vindas de forma recorrente. |
| **Buscar Alunos p/ Boas-Vindas** | Consulta criados pela automação (Status=1, mensagem automática, `BoasVindasEnviado=0`, e-mail pessoal presente). | Seleciona quem foi criado pela automação, ainda não avisado e com destino. Exclui criados manualmente (senha definida pela equipe). |
| **Enviar Boas-Vindas** | Via Outlook, envia e-mail individual com e-mail institucional, senha provisória e aviso de troca no 1º acesso. | Comunica os dados de acesso de forma personalizada. |
| **Marcar Boas-Vindas Enviado** | UPDATE: `BoasVindasEnviado=1`, `DataBoasVindas=agora`. | Evita reenvio e registra quando foi enviado. |

---

## 6. Regras de negócio essenciais

- **Deduplicação:** quem já está com `Status=1` nunca é recriado.
- **Três tentativas:** cada falha incrementa `Tentativas`; enquanto `Tentativas<3` e `Status=0`, o aluno é reprocessado.
- **Tratamento manual:** ao atingir `Tentativas>=3`, o aluno vai à planilha e a equipe é avisada uma única vez (`Notificado`).
- **Sucesso real:** só marca `Status=1` após o PowerShell confirmar senha e ativação.
- **Reconciliação:** o Fluxo 2 detecta o que a equipe criou manualmente, marca no banco e limpa a planilha.
- **Padronização:** toda conta recebe `employeeType=ESTUDANTE` e país `Brazil/BR/76`.
- **Boas-vindas:** cada aluno criado recebe e-mail individual; envio único e registrado com data.

---

## 7. Credenciais e permissões

| Credencial | Uso |
|---|---|
| Microsoft SQL (HOMOLOGAÇÃO) | Leitura da origem e leitura/escrita no log. |
| LDAP (CREDENCIAL_LDAP) | Criar/alterar usuários nas OUs de curso. |
| SSH (Servidor_AD) | Executar PowerShell (senha, ativação, consulta). |
| Microsoft Excel 365 (conta_automacao) | OAuth2 com escrita (`Files.ReadWrite.All`) na planilha. |
| Microsoft Outlook (Credencial_conta_automacao) | OAuth2 para envio de e-mails (equipe e boas-vindas). |

---

# Pontos de Melhoria

Oportunidades identificadas, incluindo o que foi observado nos testes. Prioridade sugerida: **Alta**, **Média**, **Baixa**. A automação está funcional e validada; os itens visam robustez, segurança e governança para produção.

## Segurança
- **[Alta] Senha padrão fixa em texto puro.** *Situação:* a senha está no nó PowerShell, igual para todos e visível no JSON. *Recomendação:* mover para credencial/variável e gerar senha aleatória por usuário (mantendo a troca no 1º login).
- **[Média] Comandos por concatenação (PowerShell e SQL).** *Situação:* valores interpolados nas strings; hoje protegido só pela limpeza. *Recomendação:* parâmetros nomeados no PowerShell e consultas parametrizadas no SQL.
- **[Média] Transporte e privilégios.** *Recomendação:* usar LDAPS; menor privilégio nas contas de serviço; rotação de segredos.

## Confiabilidade
- **[Média] Espera fixa de 30 s.** *Recomendação:* apontar LDAP e PowerShell ao mesmo DC ou usar verificação com repetição, no lugar da pausa fixa.
- **[Média] Defasagem de uma execução no encaminhamento ao Excel.** *Situação:* a execução que leva à 3ª tentativa só escreve na planilha na execução seguinte. *Recomendação:* rodar a busca de falhas ao final do processamento (ou em fluxo separado).
- **[Média] Conta já existente sem registro no log.** *Recomendação:* verificar existência antes de criar; se existir, conciliar direto.
- **[Baixa] Exclusão no Excel em lotes grandes.** *Situação:* estabilizada com laço + espera de 5 s; lenta em lotes grandes. *Recomendação:* avaliar requisições em lote do Graph ou reconstruir a planilha.

## Manutenibilidade
- **[Alta] Switch sem saída padrão.** *Situação:* curso fora dos 10 mapeados é descartado silenciosamente. *Recomendação:* adicionar saída padrão que registre/alerte.
- **[Média] Estrutura repetitiva (Switch + 10 OUs + Merge).** *Recomendação:* substituir por um dicionário curso → OU.
- **[Média] Comparação de curso exata/sensível a acentos.** *Recomendação:* normalizar antes de comparar, ou usar código de curso.

## Observabilidade
- **[Média] Sem alerta em falha de execução.** *Recomendação:* configurar um Error Workflow no n8n e monitorar o agendamento.
- **[Baixa] Auditoria do log.** *Recomendação:* campos adicionais (data de criação, DC usado, id de execução).

## Processo e governança
- **[Média] Atributos só na criação automática.** *Situação:* criados manualmente não recebem employeeType/país automaticamente. *Recomendação:* aplicar na reconciliação ou em passo periódico.
- **[Baixa] Origem e arquivo em produção.** *Recomendação:* ler de uma VIEW oficial e hospedar a planilha em site do SharePoint.
- **[Baixa] Link somente-leitura e destinatário do e-mail.** *Recomendação:* link view-only via Graph e envio para a lista da equipe.

## Resumo priorizado
1. (Alta) Externalizar a senha padrão.
2. (Alta) Saída padrão no Switch.
3. (Média) Parametrizar PowerShell e SQL.
4. (Média) LDAPS e menor privilégio.
5. (Média) Substituir espera fixa por verificação com retry.
6. (Média) Encaminhar ao Excel na mesma execução.
7. (Média) Verificar existência no AD antes de criar.
8. (Média) Dicionário curso→OU.
9. (Média) Normalizar comparação de curso.
10. (Média) Error Workflow / alerta de falha.
11. (Média) Padronizar atributos nas criações manuais.
12. (Baixa) Exclusão no Excel mais eficiente.
13. (Baixa) Enriquecer auditoria do log.
14. (Baixa) View oficial + planilha em site do SharePoint.
15. (Baixa) Link somente-leitura e e-mail para lista.

---

*Jhonata Leôncio — Analista de Automação de Processos Jr.*
