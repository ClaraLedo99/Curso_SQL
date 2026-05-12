/*
Vamos construir uma tabela com o perfil comportamental dos nossos usuários.
1. Quantidade de transações históricas (vida, D7, D14, D28, D56);
2. Dias desde a última transação
3. Idade na base (A quanto tempo a pessoa se cadastrou)
4. Produto mais usado (vida, D7, D14, D28, D56);
5. Saldo de pontos atual;
6. Pontos acumulados positivos (vida, D7, D14, D28, D56);
7. Pontos acumulados negativos (vida, D7, D14, D28, D56);
8. Dias da semana mais ativos (D28)
9. Período do dia mais ativo (D28)
10. Engajamento em D28 versus Vida
*/

CREATE TABLE tb_feature_store_cliente AS

WITH tb_transacoes AS(

SELECT IdTransacao,
        idCliente,
        QtdePontos,

         --Calculando quantidade de transações históricas (vida, D7, D14, D28, D56)
        substr(DtCriacao,1,19) AS dtCriacao,
        julianday ('{date}') - julianday(substr(DtCriacao,1,10)) AS diffDate,

        -- Período do dia mais ativo (D28)
        -- CAST AS INTEGER converte uma string para número inteiro
        CAST( strftime('%H', substr(DtCriacao,1,19)) AS INTEGER) AS dtHora

FROM transacoes
WHERE dtCriacao < '{date}'
),

tb_cliente AS(

SELECT IdCliente,

        --Idade na base
        substr(DtCriacao,1,10) AS dtCriacao,
        julianday ('{date}') - julianday(substr(DtCriacao,1,10)) AS idadeBase,
        
        --Saldo de pontos atual
        QtdePontos

FROM clientes  
),

tb_sumario_transacoes AS(

SELECT idCliente,

        --Quantidade de transações históricas (vida, D7, D14, D28, D56)
        count(IdTransacao) AS qtdeTransVida,
        count(CASE WHEN diffDate <= 7 THEN IdTransacao END) AS qtdeTransD7,
        count(CASE WHEN diffDate <= 14 THEN IdTransacao END) AS qtdeTransD14,
        count(CASE WHEN diffDate <= 28 THEN IdTransacao END) AS qtdeTrans28,
        count(CASE WHEN diffDate <= 56 THEN IdTransacao END) AS qtdeTransD56,
        
        --Dias desde a última transação
        --Tornando o numero de dias inteiro com CAST e ROUND
        CAST(ROUND(min(diffDate)) AS INTEGER) AS diasUltimaInteracao,

        --Pontos acumulados positivos (vida, D7, D14, D28, D56)
        -- shift-alt-I para selecionar todas as linhas e escrever em todas ao mesmo tempo
        sum( CASE WHEN QtdePontos > 0 THEN QtdePontos ELSE 0 END) AS PontosPosVida,
        sum( CASE WHEN QtdePontos > 0 AND diffDate <=  7 THEN QtdePontos ELSE 0 END ) as PontosPos7,
        sum( CASE WHEN QtdePontos > 0 AND diffDate <= 14 THEN QtdePontos ELSE 0 END ) as PontosPos14,
        sum( CASE WHEN QtdePontos > 0 AND diffDate <= 28 THEN QtdePontos ELSE 0 END ) as PontosPos28,
        sum( CASE WHEN QtdePontos > 0 AND diffDate <= 56 THEN QtdePontos ELSE 0 END ) as PontosPos56,

        --Pontos acumulados negativos (vida, D7, D14, D28, D56)
        --shift+alt+clica, segura e arrasta pra baixo
        -- Seleciona POS + CNTRL+D e seta para baixo, seleciona todos e substitui por NEG
        sum( CASE WHEN QtdePontos < 0 THEN QtdePontos ELSE 0 END) AS PontosNegVida,
        sum( CASE WHEN QtdePontos < 0 AND diffDate <=  7 THEN QtdePontos ELSE 0 END ) as PontosNeg7,
        sum( CASE WHEN QtdePontos < 0 AND diffDate <= 14 THEN QtdePontos ELSE 0 END ) as PontosNeg14,
        sum( CASE WHEN QtdePontos < 0 AND diffDate <= 28 THEN QtdePontos ELSE 0 END ) as PontosNeg28,
        sum( CASE WHEN QtdePontos < 0 AND diffDate <= 56 THEN QtdePontos ELSE 0 END ) as PontosNeg56

FROM tb_transacoes

GROUP BY IdCliente
),

--Produto mais usado (vida, D7, D14, D28, D56)
tb_transacao_produto AS (

SELECT t1.*,
        t3.DescNomeProduto,
        t3.DescCategoriaProduto

FROM tb_transacoes AS t1

LEFT JOIN transacao_produto AS t2
ON t1.IdTransacao = t2.IdTransacao

LEFT JOIN produtos as t3
ON t2.IdProduto = t3.IdProduto
),

tb_cliente_produto AS (

SELECT IdCliente,
        DescNomeProduto,

        --Produto mais usado (vida, D7, D14, D28, D56)
        count(*) AS qtdeVida,
        count(CASE WHEN diffDate <= 7 THEN IdTransacao END) as qtde7,
        count(CASE WHEN diffDate <= 14 THEN IdTransacao END) as qtde14,
        count(CASE WHEN diffDate <= 28 THEN IdTransacao END) as qtde28,
        count(CASE WHEN diffDate <= 56 THEN IdTransacao END) as qtde56

FROM tb_transacao_produto 
GROUP BY 1,2
),

--Produto mais usado (vida, D7, D14, D28, D56)
tb_cliente_produto_rn AS (

SELECT *,
        row_number() OVER (PARTITION BY IdCliente ORDER BY qtdeVida DESC) AS rnVida,
        row_number() OVER (PARTITION BY IdCliente ORDER BY qtde7 DESC) AS rn7,
        row_number() OVER (PARTITION BY IdCliente ORDER BY qtde14 DESC) AS rn14,
        row_number() OVER (PARTITION BY IdCliente ORDER BY qtde28 DESC) AS rn28,
        row_number() OVER (PARTITION BY IdCliente ORDER BY qtde56 DESC) AS rn56
        
FROM tb_cliente_produto
),

--Dias da semana mais ativos (D28) 

tb_cliente_dia AS (

SELECT idCliente,
        strftime('%w', DtCriacao) AS dtDia,
        count (*) AS QtdeTransacao

FROM tb_transacoes

WHERE diffDate <=28
GROUP BY 1,2

),

tb_cliente_dia_rn AS (

SELECT *,
        ROW_NUMBER() OVER (PARTITION BY IdCliente ORDER BY QtdeTransacao DESC) AS rnDia

FROM tb_cliente_dia

),

-- Período do dia mais ativo (D28)

tb_cliente_periodo AS(

SELECT IdCliente,

        CASE 
                WHEN dtHora BETWEEN 7 AND 12 THEN 'MANHÃ'
                WHEN dtHora BETWEEN 13 AND 18 THEN 'TARDE'
                WHEN dtHora BETWEEN 19 AND 23 THEN 'NOITE'
                ELSE 'MADRUGADA'
        END AS periodo,
        COUNT(*) AS qtdeTransacao



FROM tb_transacoes

WHERE diffDate <= 28
GROUP BY 1,2
),

tb_cliente_periodo_rn AS (

SELECT *,
        ROW_NUMBER() OVER (PARTITION BY IdCliente ORDER BY QtdeTransacao DESC) AS rnPeriodo

FROM tb_cliente_periodo
),

tb_join AS(
SELECT t1.*,
        cast(ROUND(t2.idadeBase)AS INTEGER) AS idadeBase,

        --Produto mais usado (vida, D7, D14, D28, D56)
        t3.DescNomeProduto AS produtoVida,
        t4.DescNomeProduto AS produto7,
        t5.DescNomeProduto AS produto14,
        t6.DescNomeProduto AS produto28,
        t7.DescNomeProduto AS produto56,
        --COALESCE vai pegar o 1º não nulo (usando porque muitas pessoas não fizeram nenhuma transação no D28)
        COALESCE(t8.dtDia, -1) AS dtDia,
        COALESCE(t9.periodo, 'SEM INFORMACAO') AS Periodo28MaisTrans

FROM tb_sumario_transacoes AS t1

LEFT JOIN tb_cliente AS t2 
ON t1.IdCliente = t2.idCliente

-- Produto mais usado (vida, D7, D14, D28, D56)
LEFT JOIN tb_cliente_produto_rn AS t3
ON t1.idCliente = t3.idCliente
AND t3.rnVida = 1

LEFT JOIN tb_cliente_produto_rn AS t4
ON t1.idCliente = t4.idCliente
AND t4.rn7 = 1

LEFT JOIN tb_cliente_produto_rn AS t5
ON t1.idCliente = t5.idCliente
AND t5.rn14 = 1

LEFT JOIN tb_cliente_produto_rn AS t6
ON t1.idCliente = t6.idCliente
AND t6.rn28 = 1

LEFT JOIN tb_cliente_produto_rn AS t7
ON t1.idCliente = t7.idCliente
AND t7.rn56= 1

--Dias da semana mais ativos (D28) 

LEFT JOIN tb_cliente_dia_rn AS t8
ON t1.idCliente = t8.idCliente
AND t8.rnDia = 1

-- Período do dia mais ativo (D28)

LEFT JOIN tb_cliente_periodo_rn AS t9
ON t1.idCliente = t9.idCliente
AND t9.rnPeriodo = 1

)


--Engajamento em D28 versus Vida 

SELECT *,
        '{date}' AS dtRef,
        --Porcentagem
        Round(1.* qtdeTrans28/ qtdeTransVida, 2) AS Eng28Vida

FROM tb_join


