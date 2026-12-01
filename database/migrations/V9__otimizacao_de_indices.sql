-- ============================================================
-- MesaSync Database
-- Migracao: V9 - Otimizacao de indices
--
-- Responsabilidade:
-- Complementar os indices existentes para consultas
-- operacionais de estoque, consumo, previsoes e compras.
--
-- Estrategia:
-- Priorizar indices parciais associados aos registros
-- relevantes para cada consulta.
-- ============================================================


-- 1. Movimentacoes utilizadas na consolidacao do consumo.

CREATE INDEX idx_movimentacoes_consumo_diario
    ON mesasync.movimentacoes_estoque (
        produto_id,
        ocorrido_em
    )
    WHERE tipo = 'CONSUMO';


-- 2. Historico de consumo com quantidades conhecidas.
-- Auxilia a consulta de dados candidatos ao treinamento
-- dos modelos de previsao.

CREATE INDEX idx_consumos_historico_conhecido
    ON mesasync.consumos_diarios (
        produto_id,
        data_referencia
    )
    WHERE status_dado IN (
        'REGISTRADO',
        'ZERO_CONFIRMADO'
    );


-- 3. Ofertas comerciais ativas por produto.

CREATE INDEX idx_fornecedor_produtos_ofertas_ativas
    ON mesasync.fornecedor_produtos (
        produto_id,
        fornecedor_id
    )
    WHERE ativo = TRUE;


-- 4. Execucoes de previsao concluidas.
-- Facilita a recuperacao das previsoes mais recentes
-- para cada horizonte.

CREATE INDEX idx_execucoes_concluidas_horizonte
    ON mesasync.execucoes_previsao (
        horizonte_dias,
        data_inicio_previsao DESC,
        finalizado_em DESC
    )
    WHERE status = 'CONCLUIDA';


-- 5. Pedidos de compra com entregas pendentes.

CREATE INDEX idx_compras_entregas_pendentes
    ON mesasync.compras (
        previsao_entrega,
        fornecedor_id
    )
    WHERE status IN (
        'SOLICITADA',
        'CONFIRMADA',
        'RECEBIDA_PARCIAL'
    );
    