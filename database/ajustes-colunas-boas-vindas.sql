/* =====================================================================
   Ajustes de banco para o Fluxo 3 (Boas-vindas)
   ---------------------------------------------------------------------
   1) EMAIL_PESSOAL na origem (AlunosParaAD). Em producao, incluir esta
      coluna na VIEW oficial.
   2) BoasVindasEnviado no log (AutomacaoAD_Log), para nao reenviar.
   ===================================================================== */

/* 1) E-mail pessoal na origem */
IF COL_LENGTH('[db_automacao].[dbo].[AlunosParaAD]', 'EMAIL_PESSOAL') IS NULL
    ALTER TABLE [db_automacao].[dbo].[AlunosParaAD]
        ADD EMAIL_PESSOAL NVARCHAR(200) NULL;
GO

/* 2) Flag de boas-vindas no log */
IF COL_LENGTH('[db_automacao].[dbo].[AutomacaoAD_Log]', 'BoasVindasEnviado') IS NULL
    ALTER TABLE [db_automacao].[dbo].[AutomacaoAD_Log]
        ADD BoasVindasEnviado BIT NOT NULL CONSTRAINT DF_Log_BoasVindas DEFAULT (0);
GO

/* ---------------------------------------------------------------------
   DADOS DE TESTE: preencha o EMAIL_PESSOAL de alguns alunos com uma
   caixa que voce consiga verificar. Ajuste os enderecos abaixo.
   (Use e-mails reais/de teste para receber as mensagens.)
   --------------------------------------------------------------------- */
UPDATE [db_automacao].[dbo].[AlunosParaAD]
SET EMAIL_PESSOAL = 'SEU_EMAIL_DE_TESTE+20240003@gmail.com'
WHERE MATRICULA = '20240003';

UPDATE [db_automacao].[dbo].[AlunosParaAD]
SET EMAIL_PESSOAL = 'SEU_EMAIL_DE_TESTE+20240004@gmail.com'
WHERE MATRICULA = '20240004';
GO

/* Conferencia */
SELECT MATRICULA, NOME_COMPLETO, EMAIL_PESSOAL FROM [db_automacao].[dbo].[AlunosParaAD]
WHERE EMAIL_PESSOAL IS NOT NULL;
GO
