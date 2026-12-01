
-- ============================================================
-- MesaSync Database
-- Migracao: V11 - Views operacionais e analiticas
--
-- Responsabilidade:
-- Disponibilizar consultas padronizadas para o backend,
-- dashboard e servico de Machine Learning.
-- ============================================================


-- ============================================================
-- 1. ESTOQUE POR LOTE
-- ============================================================

CREATE VIEW mesasync.vw_estoque_lotes AS

WITH saldos AS (

    SELECT

        lote_id,

        SUM(
            CASE
                WHEN sentido = 'ENTRADA'
                    THEN quantidade
                ELSE -quantidade
            END
        ) AS saldo

    FROM mesasync.movimentacoes_estoque

    GROUP BY lote_id

)

SELECT

    l.id AS lote_id,
    p.id AS produto_id,
    p.codigo AS codigo_produto,
    p.nome AS nome_produto,
    p.ativo AS produto_ativo,

    u.sigla AS unidade_medida,

    l.codigo_lote,
    l.data_fabricacao,
    l.data_validade,

    COALESCE(s.saldo, 0) AS saldo_contabil,

    CASE

        WHEN p.ativo = FALSE
            THEN 0

        WHEN l.data_validade <
            (CURRENT_TIMESTAMP AT TIME ZONE
                'America/Fortaleza')::DATE
            THEN 0

        WHEN p.controla_validade = TRUE
            AND l.data_validade IS NULL
            THEN 0

        ELSE GREATEST(
            COALESCE(s.saldo, 0),
            0
        )

    END AS saldo_disponivel,

    CASE

        WHEN COALESCE(s.saldo, 0) < 0
            THEN 'INCONSISTENTE'

        WHEN COALESCE(s.saldo, 0) = 0
            THEN 'SEM_ESTOQUE'

        WHEN p.controla_validade = TRUE
            AND l.data_validade IS NULL
            THEN 'VALIDADE_AUSENTE'

        WHEN l.data_validade IS NULL
            THEN 'SEM_VENCIMENTO'

        WHEN l.data_validade <
            (CURRENT_TIMESTAMP AT TIME ZONE
                'America/Fortaleza')::DATE
            THEN 'VENCIDO'

        WHEN l.data_validade <=
            (CURRENT_TIMESTAMP AT TIME ZONE
                'America/Fortaleza')::DATE + 7
            THEN 'PROXIMO_VENCIMENTO'

        ELSE 'VALIDO'

    END AS situacao_lote

FROM mesasync.lotes AS l

JOIN mesasync.produtos AS p
    ON p.id = l.produto_id

JOIN mesasync.unidades_medida AS u
    ON u.id = p.unidade_base_id

LEFT JOIN saldos AS s
    ON s.lote_id = l.id;


-- ============================================================
-- 2. ESTOQUE CONSOLIDADO POR PRODUTO
-- ============================================================

CREATE VIEW mesasync.vw_estoque_produtos AS

WITH saldos AS (

    SELECT

        produto_id,

        SUM(saldo_contabil)
            AS saldo_contabil,

        SUM(saldo_disponivel)
            AS saldo_disponivel,

        SUM(saldo_contabil) FILTER (
            WHERE situacao_lote = 'VENCIDO'
        ) AS saldo_vencido

    FROM mesasync.vw_estoque_lotes

    GROUP BY produto_id

)

SELECT

    p.id AS produto_id,
    p.codigo,
    p.nome AS nome_produto,

    c.nome AS categoria,
    u.sigla AS unidade_medida,

    p.ativo,
    p.controla_validade,

    COALESCE(s.saldo_contabil, 0)
        AS saldo_contabil,

    COALESCE(s.saldo_disponivel, 0)
        AS saldo_disponivel,

    COALESCE(s.saldo_vencido, 0)
        AS saldo_vencido,

    pc.estoque_seguranca,
    pc.multiplo_compra,
    pc.antecedencia_dias,

    CASE

        WHEN p.ativo = FALSE
            THEN 'INATIVO'

        WHEN COALESCE(s.saldo_contabil, 0) < 0
            THEN 'INCONSISTENTE'

        WHEN COALESCE(s.saldo_disponivel, 0) = 0
            THEN 'SEM_ESTOQUE'

        WHEN pc.produto_id IS NULL
            THEN 'SEM_PARAMETROS'

        WHEN COALESCE(s.saldo_disponivel, 0)
            < pc.estoque_seguranca
            THEN 'ABAIXO_SEGURANCA'

        ELSE 'ADEQUADO'

    END AS situacao_estoque

FROM mesasync.produtos AS p

JOIN mesasync.categorias AS c
    ON c.id = p.categoria_id

JOIN mesasync.unidades_medida AS u
    ON u.id = p.unidade_base_id

LEFT JOIN mesasync.parametros_compra AS pc
    ON pc.produto_id = p.id

LEFT JOIN saldos AS s
    ON s.produto_id = p.id;


-- ============================================================
-- 3. MONITORAMENTO DE VENCIMENTOS
-- ============================================================

CREATE VIEW mesasync.vw_lotes_vencimento AS

SELECT

    lote_id,
    produto_id,
    nome_produto,
    codigo_lote,
    unidade_medida,

    data_validade,

    data_validade -
        (CURRENT_TIMESTAMP AT TIME ZONE
            'America/Fortaleza')::DATE
        AS dias_restantes,

    saldo_contabil,
    saldo_disponivel,
    situacao_lote

FROM mesasync.vw_estoque_lotes

WHERE data_validade IS NOT NULL

    AND saldo_contabil > 0

    AND situacao_lote IN (
        'VENCIDO',
        'PROXIMO_VENCIMENTO'
    );


-- ============================================================
-- 4. HISTORICO DE CONSUMO
-- ============================================================

CREATE VIEW mesasync.vw_consumo_historico AS

SELECT

    cd.id AS consumo_id,
    cd.produto_id,

    p.codigo AS codigo_produto,
    p.nome AS nome_produto,

    u.sigla AS unidade_medida,

    cd.data_referencia,

    co.situacao AS funcionamento,

    co.evento_especial,

    EXTRACT(
        ISODOW FROM cd.data_referencia
    )::INTEGER AS dia_semana,

    EXTRACT(
        MONTH FROM cd.data_referencia
    )::INTEGER AS mes,

    EXTRACT(
        YEAR FROM cd.data_referencia
    )::INTEGER AS ano,

    cd.quantidade_consumida,
    cd.status_dado,
    cd.origem,

    cd.validado_em IS NOT NULL
        AS validado,

    cd.consolidado_em,
    cd.validado_em,
    cd.observacoes

FROM mesasync.consumos_diarios AS cd

JOIN mesasync.produtos AS p
    ON p.id = cd.produto_id

JOIN mesasync.unidades_medida AS u
    ON u.id = p.unidade_base_id

JOIN mesasync.calendario_operacional AS co
    ON co.data_referencia = cd.data_referencia;


-- ============================================================
-- 5. DADOS CANDIDATOS AO TREINAMENTO DO ML
-- ============================================================

CREATE VIEW mesasync.vw_dados_treinamento AS

SELECT

    produto_id,
    codigo_produto,
    unidade_medida,

    data_referencia,
    dia_semana,
    mes,
    ano,

    funcionamento,
    evento_especial,

    quantidade_consumida,
    origem

FROM mesasync.vw_consumo_historico

WHERE validado = TRUE

    AND quantidade_consumida IS NOT NULL

    AND data_referencia <
        (CURRENT_TIMESTAMP AT TIME ZONE
            'America/Fortaleza')::DATE

    AND (

        (
            status_dado = 'REGISTRADO'
            AND funcionamento = 'ABERTO'
        )

        OR

        (
            status_dado = 'ZERO_CONFIRMADO'
            AND funcionamento IN (
                'ABERTO',
                'FECHADO'
            )
        )

    );


-- ============================================================
-- 6. PREVISOES DIARIAS CONCLUIDAS
-- ============================================================

CREATE VIEW mesasync.vw_previsoes_diarias AS

SELECT

    pd.id AS previsao_id,
    ep.id AS execucao_id,

    mp.nome AS metodo,
    mp.versao AS versao_metodo,

    p.id AS produto_id,
    p.nome AS nome_produto,
    u.sigla AS unidade_medida,

    ep.horizonte_dias,

    pd.dia_horizonte,

    ep.data_inicio_previsao
        + (pd.dia_horizonte::INTEGER - 1)
        AS data_prevista,

    pd.quantidade_prevista,

    pd.limite_inferior,
    pd.limite_superior,
    pd.nivel_confianca,

    ep.finalizado_em

FROM mesasync.previsoes_demanda AS pd

JOIN mesasync.execucoes_previsao AS ep
    ON ep.id = pd.execucao_id

JOIN mesasync.metodos_previsao AS mp
    ON mp.id = ep.metodo_id

JOIN mesasync.produtos AS p
    ON p.id = pd.produto_id

JOIN mesasync.unidades_medida AS u
    ON u.id = p.unidade_base_id

WHERE ep.status = 'CONCLUIDA';


-- ============================================================
-- 7. PREVISOES CONSOLIDADAS POR HORIZONTE
-- ============================================================

CREATE VIEW mesasync.vw_previsoes_consolidadas AS

SELECT

    execucao_id,

    metodo,
    versao_metodo,

    produto_id,
    nome_produto,
    unidade_medida,

    horizonte_dias,

    MIN(data_prevista)
        AS data_inicio_previsao,

    MAX(data_prevista)
        AS data_fim_previsao,

    COUNT(*)
        AS dias_previstos,

    SUM(quantidade_prevista)
        AS demanda_total_prevista,

    ROUND(
        AVG(quantidade_prevista),
        6
    ) AS demanda_media_diaria,

    finalizado_em

FROM mesasync.vw_previsoes_diarias

GROUP BY

    execucao_id,
    metodo,
    versao_metodo,
    produto_id,
    nome_produto,
    unidade_medida,
    horizonte_dias,
    finalizado_em;


-- ============================================================
-- 8. SUGESTOES E DECISOES DE COMPRA
-- ============================================================

CREATE VIEW mesasync.vw_sugestoes_compras AS

SELECT

    lc.id AS lista_compra_id,

    li.id AS lista_compra_item_id,

    lc.execucao_previsao_id,
    lc.horizonte_dias,
    lc.status AS status_lista,

    p.id AS produto_id,
    p.nome AS nome_produto,

    u.sigla AS unidade_medida,

    mc.demanda_prevista,
    mc.estoque_disponivel,
    mc.estoque_seguranca,
    mc.entradas_pendentes,
    mc.multiplo_compra,
    mc.necessidade_liquida,

    li.quantidade_sugerida,
    li.risco_ruptura,
    li.data_estimada_ruptura,
    li.prioridade,

    li.justificativa AS justificativa_sugestao,

    dc.id AS decisao_id,

    COALESCE(
        dc.tipo_decisao,
        'PENDENTE'
    ) AS status_decisao,

    dc.quantidade_aprovada,

    dc.justificativa AS justificativa_decisao,

    dc.decidido_em,

    mc.versao_regra,
    mc.detalhes_calculo,

    lc.gerado_em

FROM mesasync.lista_compra_itens AS li

JOIN mesasync.listas_compras AS lc
    ON lc.id = li.lista_compra_id

JOIN mesasync.produtos AS p
    ON p.id = li.produto_id

JOIN mesasync.unidades_medida AS u
    ON u.id = p.unidade_base_id

LEFT JOIN mesasync.memorias_calculo_compra AS mc
    ON mc.lista_compra_item_id = li.id

LEFT JOIN LATERAL (

    SELECT

        id,
        tipo_decisao,
        quantidade_aprovada,
        justificativa,
        decidido_em

    FROM mesasync.decisoes_compra

    WHERE lista_compra_item_id = li.id

    ORDER BY id DESC

    LIMIT 1

) AS dc ON TRUE;


-- ============================================================
-- 9. COMPRAS PENDENTES DE RECEBIMENTO
-- ============================================================

CREATE VIEW mesasync.vw_compras_pendentes AS

WITH recebidos AS (

    SELECT

        ri.compra_item_id,

        SUM(ri.quantidade_base)
            AS quantidade_recebida

    FROM mesasync.recebimento_itens AS ri

    JOIN mesasync.recebimentos AS r
        ON r.id = ri.recebimento_id

    WHERE r.status = 'CONFIRMADO'

        AND ri.compra_item_id IS NOT NULL

    GROUP BY ri.compra_item_id

)

SELECT

    c.id AS compra_id,
    ci.id AS compra_item_id,

    c.numero_pedido,

    f.id AS fornecedor_id,
    f.nome AS fornecedor,

    p.id AS produto_id,
    p.nome AS nome_produto,

    u.sigla AS unidade_medida,

    ci.quantidade_base
        AS quantidade_comprada,

    COALESCE(
        r.quantidade_recebida,
        0
    ) AS quantidade_recebida,

    GREATEST(
        ci.quantidade_base
        - COALESCE(r.quantidade_recebida, 0),
        0
    ) AS quantidade_pendente,

    c.data_pedido,
    c.previsao_entrega,

    c.status,

    CASE

        WHEN c.previsao_entrega IS NULL
            THEN 'SEM_PREVISAO'

        WHEN c.previsao_entrega <
            (CURRENT_TIMESTAMP AT TIME ZONE
                'America/Fortaleza')::DATE
            THEN 'ATRASADA'

        WHEN c.previsao_entrega =
            (CURRENT_TIMESTAMP AT TIME ZONE
                'America/Fortaleza')::DATE
            THEN 'PREVISTA_HOJE'

        ELSE 'NO_PRAZO'

    END AS situacao_entrega

FROM mesasync.compra_itens AS ci

JOIN mesasync.compras AS c
    ON c.id = ci.compra_id

JOIN mesasync.fornecedores AS f
    ON f.id = c.fornecedor_id

JOIN mesasync.produtos AS p
    ON p.id = ci.produto_id

JOIN mesasync.unidades_medida AS u
    ON u.id = p.unidade_base_id

LEFT JOIN recebidos AS r
    ON r.compra_item_id = ci.id

WHERE c.status IN (

    'SOLICITADA',
    'CONFIRMADA',
    'RECEBIDA_PARCIAL'

)

AND ci.quantidade_base >
    COALESCE(r.quantidade_recebida, 0);


-- ============================================================
-- 10. HISTORICO DE PERDAS DE ESTOQUE
-- ============================================================

CREATE VIEW mesasync.vw_perdas_estoque AS

SELECT

    pe.id AS perda_id,

    me.id AS movimentacao_id,

    p.id AS produto_id,
    p.nome AS nome_produto,

    l.id AS lote_id,
    l.codigo_lote,
    l.data_validade,

    u.sigla AS unidade_medida,

    me.quantidade AS quantidade_perdida,

    pe.motivo,
    pe.descricao,

    pe.custo_estimado,

    me.ocorrido_em,

    (
        me.ocorrido_em
        AT TIME ZONE 'America/Fortaleza'
    )::DATE AS data_referencia,

    us.id AS usuario_id,
    us.nome AS responsavel

FROM mesasync.perdas AS pe

JOIN mesasync.movimentacoes_estoque AS me
    ON me.id = pe.movimentacao_id

JOIN mesasync.produtos AS p
    ON p.id = me.produto_id

JOIN mesasync.lotes AS l
    ON l.id = me.lote_id

JOIN mesasync.unidades_medida AS u
    ON u.id = p.unidade_base_id

JOIN mesasync.usuarios AS us
    ON us.id = me.usuario_id;


-- ============================================================
-- 11. DASHBOARD OPERACIONAL
-- ============================================================

CREATE VIEW mesasync.vw_dashboard_operacional AS

SELECT

    (
        CURRENT_TIMESTAMP
        AT TIME ZONE 'America/Fortaleza'
    )::DATE AS data_referencia,


    (
        SELECT COUNT(*)
        FROM mesasync.produtos
        WHERE ativo = TRUE

    ) AS total_produtos_ativos,


    (
        SELECT COUNT(*)
        FROM mesasync.fornecedores
        WHERE ativo = TRUE

    ) AS total_fornecedores_ativos,


    (
        SELECT COUNT(*)
        FROM mesasync.vw_estoque_produtos
        WHERE ativo = TRUE
            AND situacao_estoque = 'SEM_ESTOQUE'

    ) AS produtos_sem_estoque,


    (
        SELECT COUNT(*)
        FROM mesasync.vw_estoque_produtos
        WHERE ativo = TRUE
            AND situacao_estoque = 'ABAIXO_SEGURANCA'

    ) AS produtos_abaixo_seguranca,


    (
        SELECT COUNT(*)
        FROM mesasync.vw_lotes_vencimento
        WHERE situacao_lote = 'VENCIDO'

    ) AS lotes_vencidos,


    (
        SELECT COUNT(*)
        FROM mesasync.vw_lotes_vencimento
        WHERE situacao_lote = 'PROXIMO_VENCIMENTO'

    ) AS lotes_proximos_vencimento,


    (
        SELECT COUNT(DISTINCT compra_id)
        FROM mesasync.vw_compras_pendentes

    ) AS compras_pendentes,


    (
        SELECT COUNT(DISTINCT compra_id)
        FROM mesasync.vw_compras_pendentes
        WHERE situacao_entrega = 'ATRASADA'

    ) AS compras_atrasadas,


    (
        SELECT COUNT(*)
        FROM mesasync.vw_sugestoes_compras
        WHERE status_decisao = 'PENDENTE'
            AND status_lista = 'EM_ANALISE'

    ) AS sugestoes_aguardando_decisao,


    (
        SELECT COUNT(*)
        FROM mesasync.consumos_diarios
        WHERE status_dado = 'AUSENTE'

    ) AS registros_consumo_ausentes,


    (
        SELECT COUNT(*)
        FROM mesasync.consumos_diarios
        WHERE status_dado = 'INCONSISTENTE'

    ) AS registros_consumo_inconsistentes,


    (
        SELECT COUNT(*)
        FROM mesasync.vw_perdas_estoque

        WHERE data_referencia >=

            DATE_TRUNC(
                'month',
                CURRENT_TIMESTAMP
                    AT TIME ZONE 'America/Fortaleza'
            )::DATE

            AND data_referencia <=

                (
                    CURRENT_TIMESTAMP
                    AT TIME ZONE 'America/Fortaleza'
                )::DATE

    ) AS perdas_registradas_mes,


    (
        SELECT COALESCE(
            SUM(custo_estimado),
            0
        )

        FROM mesasync.vw_perdas_estoque

        WHERE data_referencia >=

            DATE_TRUNC(
                'month',
                CURRENT_TIMESTAMP
                    AT TIME ZONE 'America/Fortaleza'
            )::DATE

            AND data_referencia <=

                (
                    CURRENT_TIMESTAMP
                    AT TIME ZONE 'America/Fortaleza'
                )::DATE

    ) AS custo_estimado_perdas_mes;


-- ============================================================
-- 12. DOCUMENTACAO DAS VIEWS
-- ============================================================

COMMENT ON VIEW mesasync.vw_estoque_lotes
IS 'Saldo contabil, disponibilidade e validade por lote.';

COMMENT ON VIEW mesasync.vw_estoque_produtos
IS 'Estoque consolidado por produto e parametros de reposicao.';

COMMENT ON VIEW mesasync.vw_lotes_vencimento
IS 'Lotes vencidos ou proximos do vencimento com saldo positivo.';

COMMENT ON VIEW mesasync.vw_consumo_historico
IS 'Historico diario de consumo e qualidade dos dados.';

COMMENT ON VIEW mesasync.vw_dados_treinamento
IS 'Registros de consumo validados candidatos ao treinamento de modelos.';

COMMENT ON VIEW mesasync.vw_previsoes_diarias
IS 'Resultados diarios das execucoes de previsao concluidas.';

COMMENT ON VIEW mesasync.vw_previsoes_consolidadas
IS 'Demanda prevista consolidada por produto e horizonte.';

COMMENT ON VIEW mesasync.vw_sugestoes_compras
IS 'Sugestoes de reposicao, memoria de calculo e decisao vigente.';

COMMENT ON VIEW mesasync.vw_compras_pendentes
IS 'Itens comprados com quantidades pendentes de recebimento.';

COMMENT ON VIEW mesasync.vw_perdas_estoque
IS 'Historico detalhado das perdas de estoque.';

COMMENT ON VIEW mesasync.vw_dashboard_operacional
IS 'Indicadores gerais para o dashboard operacional do MesaSync.';
