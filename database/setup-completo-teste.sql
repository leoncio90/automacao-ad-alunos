/* =====================================================================
   SETUP COMPLETO DE TESTE — Fluxos 1, 2 e 3
   ---------------------------------------------------------------------
   Recria as duas tabelas (com as colunas novas), insere os dados
   ficticios e preenche os e-mails pessoais. Rode este script inteiro
   no SSMS para zerar e preparar o ambiente de teste.
   ===================================================================== */

/* ========== 1) LOG (com BoasVindasEnviado e DataBoasVindas) ========== */
IF OBJECT_ID('[db_automacao].[dbo].[AutomacaoAD_Log]', 'U') IS NOT NULL
    DROP TABLE [db_automacao].[dbo].[AutomacaoAD_Log];
GO
CREATE TABLE [db_automacao].[dbo].[AutomacaoAD_Log] (
    Matricula          VARCHAR(50)   NOT NULL PRIMARY KEY,
    Status             BIT           NOT NULL DEFAULT (0),   -- 1 = criado, 0 = nao criado
    Tentativas         INT           NOT NULL DEFAULT (0),
    Mensagem           NVARCHAR(500) NULL,
    Notificado         BIT           NOT NULL DEFAULT (0),   -- 1 = equipe avisada (tratamento manual)
    BoasVindasEnviado  BIT           NOT NULL DEFAULT (0),   -- 1 = e-mail de boas-vindas enviado
    DataBoasVindas     DATETIME      NULL,                   -- quando o e-mail de boas-vindas foi enviado
    DataAtualizacao    DATETIME      NOT NULL DEFAULT (GETDATE())
);
GO

/* ========== 2) ALUNOS (com EMAIL_PESSOAL) ========== */
IF OBJECT_ID('[db_automacao].[dbo].[AlunosParaAD]', 'U') IS NOT NULL
    DROP TABLE [db_automacao].[dbo].[AlunosParaAD];
GO
CREATE TABLE [db_automacao].[dbo].[AlunosParaAD] (
    MATRICULA      VARCHAR(50)   NOT NULL,
    NOME_COMPLETO  NVARCHAR(200) NOT NULL,
    PRIMEIRO_NOME  NVARCHAR(100) NULL,
    SOBRENOME      NVARCHAR(100) NULL,
    NOME_CURSO     NVARCHAR(150) NOT NULL,
    EMAIL_PESSOAL  NVARCHAR(200) NULL
);
GO

/* ========== 3) 20 alunos validos (2 por curso) ========== */
INSERT INTO [db_automacao].[dbo].[AlunosParaAD]
    (MATRICULA, NOME_COMPLETO, PRIMEIRO_NOME, SOBRENOME, NOME_CURSO)
VALUES
    ('20240001', N'João Pedro Almeida',      N'João',    N'Almeida',    N'Educação Física'),
    ('20240002', N'Maria Fernanda Souza',     N'Maria',   N'Souza',      N'Educação Física'),
    ('20240003', N'Carlos Eduardo Nogueira',  N'Carlos',  N'Nogueira',   N'Medicina'),
    ('20240004', N'Ana Beatriz Conceição',    N'Ana',     N'Conceição',  N'Medicina'),
    ('20240005', N'Luana Ribeiro França',     N'Luana',   N'França',     N'Psicologia'),
    ('20240006', N'Rafael dos Santos Lima',   N'Rafael',  N'Lima',       N'Psicologia'),
    ('20240007', N'Juliana Martins Rocha',    N'Juliana', N'Rocha',      N'Terapia Ocupacional'),
    ('20240008', N'Bruno Henrique Cardoso',   N'Bruno',   N'Cardoso',    N'Terapia Ocupacional'),
    ('20240009', N'Larissa Gonçalves',        N'Larissa', N'Gonçalves',  N'Odontologia'),
    ('20240010', N'Thiago Oliveira Pinto',    N'Thiago',  N'Pinto',      N'Odontologia'),
    ('20240011', N'Patrícia Andrade',         N'Patrícia',N'Andrade',    N'Enfermagem'),
    ('20240012', N'Marcos Vinícius Teixeira', N'Marcos',  N'Teixeira',   N'Enfermagem'),
    ('20240013', N'Camila Duarte',            N'Camila',  N'Duarte',     N'Nutrição'),
    ('20240014', N'Gustavo Henrique Barros',  N'Gustavo', N'Barros',     N'Nutrição'),
    ('20240015', N'Isabela Cristina Moraes',  N'Isabela', N'Moraes',     N'Farmácia'),
    ('20240016', N'Felipe Augusto Ramos',     N'Felipe',  N'Ramos',      N'Farmácia'),
    ('20240017', N'Letícia Nunes',            N'Letícia', N'Nunes',      N'Empreendedorismo em Saúde Digital'),
    ('20240018', N'Vinícius de Araújo',       N'Vinícius',N'Araújo',     N'Empreendedorismo em Saúde Digital'),
    ('20240019', N'Amanda Carvalho',          N'Amanda',  N'Carvalho',   N'Fisioterapia'),
    ('20240020', N'Rodrigo Ferreira Mendes',  N'Rodrigo', N'Mendes',     N'Fisioterapia');
GO

/* ========== 4) 3 invalidos (nome vazio) + 5 validos p/ retentativa ========== */
INSERT INTO [db_automacao].[dbo].[AlunosParaAD]
    (MATRICULA, NOME_COMPLETO, PRIMEIRO_NOME, SOBRENOME, NOME_CURSO)
VALUES
    ('20240031', N'', N'', N'', N'Medicina'),
    ('20240032', N'', N'', N'', N'Enfermagem'),
    ('20240033', N'', N'', N'', N'Fisioterapia'),
    ('20240041', N'Beatriz Lopes Farias',  N'Beatriz', N'Farias',     N'Medicina'),
    ('20240042', N'Diego Nascimento',      N'Diego',   N'Nascimento', N'Psicologia'),
    ('20240043', N'Renata Alves Pimentel', N'Renata',  N'Pimentel',   N'Odontologia'),
    ('20240044', N'Otávio Bezerra',        N'Otávio',  N'Bezerra',    N'Farmácia'),
    ('20240045', N'Sônia Maria Ferreira',  N'Sônia',   N'Ferreira',   N'Nutrição');
GO

/* Log pre-carregado (falhas simuladas p/ passarem na 2a/3a tentativa) */
INSERT INTO [db_automacao].[dbo].[AutomacaoAD_Log]
    (Matricula, Status, Tentativas, Mensagem)
VALUES
    ('20240041', 0, 1, N'Falha simulada para teste (passa na 2a).'),
    ('20240042', 0, 1, N'Falha simulada para teste (passa na 2a).'),
    ('20240043', 0, 2, N'Falha simulada para teste (passa na 3a).'),
    ('20240044', 0, 2, N'Falha simulada para teste (passa na 3a).'),
    ('20240045', 0, 2, N'Falha simulada para teste (passa na 3a).');
GO

/* ========== 5) E-MAILS PESSOAIS FICTICIOS (todos) ========== */
UPDATE [db_automacao].[dbo].[AlunosParaAD]
SET EMAIL_PESSOAL = 'pessoal.' + MATRICULA + '@exemplo.com';
GO

/* ========== 6) E-MAILS DE TESTE REAIS =================================
   Para receber de verdade os e-mails de boas-vindas, troque os enderecos
   abaixo por uma caixa que voce controle (pode usar +alias para separar).
   ==================================================================== */
UPDATE [db_automacao].[dbo].[AlunosParaAD]
SET EMAIL_PESSOAL = 'SEU_EMAIL_DE_TESTE+20240003@gmail.com' WHERE MATRICULA = '20240003';
UPDATE [db_automacao].[dbo].[AlunosParaAD]
SET EMAIL_PESSOAL = 'SEU_EMAIL_DE_TESTE+20240004@gmail.com' WHERE MATRICULA = '20240004';
GO

/* ========== CONFERENCIA ========== */
SELECT COUNT(*) AS total_alunos FROM [db_automacao].[dbo].[AlunosParaAD];
SELECT MATRICULA, NOME_COMPLETO, NOME_CURSO, EMAIL_PESSOAL
FROM [db_automacao].[dbo].[AlunosParaAD] ORDER BY MATRICULA;
SELECT Matricula, Status, Tentativas, Notificado, BoasVindasEnviado, DataBoasVindas
FROM [db_automacao].[dbo].[AutomacaoAD_Log] ORDER BY Matricula;
GO
