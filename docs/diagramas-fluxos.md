# Diagramas dos Fluxos

Diagramas visuais da automação. As imagens (PNG/SVG) estão em `diagramas/`; os blocos Mermaid abaixo são renderizados automaticamente pelo GitHub/GitLab.

---

## Arquitetura geral

![Arquitetura](diagramas/arquitetura.gif)

```mermaid
flowchart LR
  AlunosDB[(AlunosParaAD - SQL/view)]
  Log[(AutomacaoAD_Log - log único)]
  Excel[Tabela_AD - Excel/SharePoint]
  AD[Active Directory]
  Equipe[Equipe de TI]
  Aluno([Aluno])
  F1[Fluxo 1 - Criação]
  F2[Fluxo 2 - Reconciliação]
  F3[Fluxo 3 - Boas-Vindas]
  AlunosDB -->|lê elegíveis| F1
  Log -->|dedup/retry| F1
  F1 -->|cria conta| AD
  F1 -->|grava resultado| Log
  F1 -->|falhas 3x| Excel
  Excel -->|tratamento manual| Equipe
  Equipe -->|cria na mão| AD
  Excel -->|lê pendências| F2
  F2 -->|verifica| AD
  F2 -->|concilia Status=1| Log
  F2 -->|remove linha| Excel
  Log -->|criados| F3
  AlunosDB -->|e-mail pessoal| F3
  F3 -->|boas-vindas| Aluno
  F3 -->|marca enviado| Log
```

---

## Fluxo 1 — Criação de Usuários

![Fluxo 1](diagramas/fluxo-1.gif)

```mermaid
flowchart LR
  A[Schedule Trigger] --> B[(Microsoft SQL<br/>origem + dedup/retry)]
  B --> C[Edit Fields] --> D{Switch curso} --> E[OU do curso 10 + Merge] --> F[Code Python<br/>limpeza + validação] --> G{Validador is_dirty?}
  G -->|válido| H[LDAP<br/>cria desabilitado 514]
  G -->|inválido| X[Log Falha<br/>Status=0, Tent+1]
  H -->|ok| I[Wait 30s] --> J[Execute PowerShell<br/>senha + ativa] --> K[Interpretar] --> L{PowerShell OK?}
  H -->|erro| X
  L -->|sucesso| S[Log Sucesso Status=1]
  L -->|falha| X
  A -. paralelo .-> M[(Buscar Falhas<br/>Tent>=3)] --> N[Adicionar ao Excel] --> O[Enviar E-mail Equipe] --> P[Marcar Notificado]
```

---

## Fluxo 2 — Reconciliação (Tratamento Manual)

![Fluxo 2](diagramas/fluxo-2.gif)

```mermaid
flowchart LR
  A[Schedule] --> S[Criar Sessão Excel] --> R[Ler Excel] --> I[Indexar Linhas] --> V[Verificar no AD] --> T[Interpretar] --> D{Existe no AD?}
  D -->|existe| U[(Atualizar Banco Status=1)]
  D -->|existe| O[Ordenar índice desc] --> L{Loop 1 por vez} --> X[Excluir Linha Graph] --> W[Wait 5s] --> L
  D -->|não existe| F([permanece na fila])
```

---

## Fluxo 3 — Boas-Vindas

![Fluxo 3](diagramas/fluxo-3.gif)

```mermaid
flowchart LR
  A[Schedule] --> Q[(Buscar Alunos<br/>p/ Boas-Vindas)] --> M[Enviar Boas-Vindas<br/>Outlook] --> K[(Marcar Enviado + data)]
```
