# 🤖 Automação de Criação de Usuários no Active Directory

Conjunto de fluxos [n8n](https://n8n.io/) que automatiza o ciclo completo de provisionamento de contas institucionais de alunos no **Active Directory (AD)** — da criação à comunicação ao aluno —, com log central, tratamento de falhas, reconciliação e boas-vindas.

> **Ambiente atual:** Homologação (`db_automacao` / `exemplo.local`).
> **Plataformas:** n8n · SQL Server · Active Directory · Microsoft 365 (SharePoint/Excel/Outlook) · PowerShell via SSH.

---

## 🎯 Objetivo

Eliminar o trabalho manual de criação de contas de novos alunos, garantindo que sejam:

- Criados na **OU correta** do curso, com login e e-mail institucional padronizados;
- Provisionados com senha provisória e **troca obrigatória no primeiro acesso**;
- Registrados em um **log único** (evita duplicidade e controla tentativas);
- Encaminhados para **tratamento manual** quando falham após 3 tentativas;
- **Reconciliados** automaticamente após a criação manual;
- **Avisados por e-mail** com seus dados de acesso.

---

## 🧩 Arquitetura — os 3 fluxos

![Arquitetura animada](docs/diagramas/arquitetura.gif)

> 📊 Diagramas visuais (arquitetura + cada fluxo) em [`docs/diagramas-fluxos.md`](docs/diagramas-fluxos.md).


| # | Nome no n8n | Papel |
|---|---|---|
| 1 | **AD Alunos - 1. Criação de Usuários** | Lê os alunos elegíveis, cria as contas no AD (LDAP), define senha/ativa via PowerShell, registra no log e encaminha falhas ao tratamento manual (planilha + e-mail). |
| 2 | **AD Alunos - 2. Reconciliação (Tratamento Manual)** | Verifica no AD quem foi criado manualmente, atualiza o banco (Status=1) e remove as linhas resolvidas da planilha. |
| 3 | **AD Alunos - 3. Boas-Vindas** | Envia a cada aluno criado um e-mail individual com e-mail institucional, senha provisória e aviso de troca no 1º acesso. |

Os fluxos se comunicam por meio do **log central** (`AutomacaoAD_Log`) e da **planilha de tratamento manual** no SharePoint (`Tabela_AD`).

---

## 🗄️ Estruturas de dados (SQL Server)

- **`AlunosParaAD`** — origem dos alunos já filtrados (em produção, uma **VIEW**). Colunas: `MATRICULA`, `NOME_COMPLETO`, `PRIMEIRO_NOME`, `SOBRENOME`, `NOME_CURSO`, `EMAIL_PESSOAL`.
- **`AutomacaoAD_Log`** — log único da automação. Colunas: `Matricula`, `Status`, `Tentativas`, `Mensagem`, `Notificado`, `BoasVindasEnviado`, `DataBoasVindas`, `DataAtualizacao`.
- **`Tabela_AD`** (Excel Online / SharePoint) — fila de tratamento manual.

---

## 📁 Estrutura de arquivos

```
├── Fluxos (n8n)
│   ├── workflows/ad-alunos-1-criacao.json        # AD Alunos - 1. Criação de Usuários
│   ├── workflows/ad-alunos-2-reconciliacao.json           # AD Alunos - 2. Reconciliação (Tratamento Manual)
│   └── workflows/ad-alunos-3-boas-vindas.json                 # AD Alunos - 3. Boas-Vindas
│
├── database/
│   ├── setup-completo-teste.sql                # recria tabelas + dados de teste (colunas atuais)
│   └── ajustes-colunas-boas-vindas.sql         # ALTER para ambientes já existentes
│
└── docs/
    ├── documentacao-automacao-ad.md            # documentação oficial + melhorias
    ├── diagramas-fluxos.md                     # diagramas (Mermaid + PNG/GIF animado)
    └── diagramas/                              # arquitetura e fluxos (SVG/PNG/GIF)
```

---


## 📦 Versões dos fluxos

> Os arquivos em `workflows/` são versões **sanitizadas** para publicação — contêm placeholders (`<SENHA_PROVISORIA>`, `<DRIVE_ID>`, `<ITEM_ID>`, `<LINK_DA_PLANILHA_SHAREPOINT>`, e-mails) que devem ser preenchidos no n8n ao implantar.

## ⚙️ Pré-requisitos e credenciais (n8n)

| Credencial | Uso |
|---|---|
| Microsoft SQL (HOMOLOGAÇÃO) | Leitura da origem e leitura/escrita no log. |
| LDAP (CREDENCIAL_LDAP) | Criar/alterar usuários nas OUs de curso. |
| SSH (Servidor_AD) | Executar PowerShell (senha, ativação, consulta). |
| Microsoft Excel 365 (conta_automacao) | OAuth2 com escrita (`Files.ReadWrite.All`) na planilha. |
| Microsoft Outlook (Credencial_conta_automacao) | OAuth2 para envio de e-mails. |

---

## 🚀 Como implantar

1. **Importar** os três fluxos (`.json`) no n8n e associar as credenciais acima.
2. **Banco:** executar os scripts SQL (`database/setup-completo-teste.sql` recria tudo para teste; em produção, apontar o 1º nó do Fluxo 1 para a VIEW oficial).
3. **SharePoint:** criar o arquivo Excel com a **Tabela** `Tabela_AD` (cabeçalhos: `Matricula`, `Status`, `Tentativas`, `Mensagem`, `DataAtualizacao`) na conta de automação.
4. **Fluxo 2:** no nó HTTP de exclusão, preencher `DRIVE_ID`, `ITEM_ID` e a tabela do arquivo (obtidos via Microsoft Graph).
5. **Agendamento:** definir os intervalos dos gatilhos conforme a operação.

---

## 🧪 Testes

O roteiro de testes cobre preparação do ambiente, caminho feliz, idempotência, retentativas, tratamento manual, reconciliação e boas-vindas — com comandos de verificação e resultados esperados.

---

## 📐 Regras de negócio

- **Deduplicação:** quem está com `Status=1` nunca é recriado.
- **3 tentativas:** falhas reprocessam enquanto `Tentativas < 3`.
- **Tratamento manual:** ao atingir 3 tentativas → planilha + e-mail (uma única vez).
- **Sucesso real:** só marca criado após o PowerShell confirmar senha e ativação.
- **Padronização:** toda conta recebe `employeeType=ESTUDANTE` e país `Brazil/BR/76`.

---

## 🔧 Melhorias futuras

Destaques de prioridade **Alta**: externalizar a senha padrão (credencial/variável) e adicionar saída padrão no roteador de cursos (Switch).

---

## ⚠️ Observações de segurança

- A senha provisória hoje é fixa; recomenda-se movê-la para credencial/variável e gerar senha por usuário.
- A criação da conta é feita desabilitada via LDAP e a senha é definida via PowerShell — o que evita a exigência de LDAPS para gravar `unicodePwd`.

---
> 📝 **Artigo no LinkedIn:** [Como automatizei o provisionamento de contas no Active Directory com n8n, SQL Server e PowerShell](https://www.linkedin.com/pulse/como-automatizei-o-provisionamento-de-contas-active-com-le%C3%B4ncio-k7hge)

## ✍️ Autor

**Jhonata Leôncio** — Analista de Automação de Processos Jr.
