
-- ============================================================
-- MesaSync Database
-- Teste 09 - Views operacionais e analiticas
--
-- Responsabilidade:
-- Verificar a exatidao das consultas disponibilizadas
-- ao backend, frontend e Machine Learning.
-- ============================================================

\set ON_ERROR_STOP on

BEGIN;

DO $$
DECLARE
    v_perfil BIGINT;
    v_usuario BIGINT;
    v_categoria BIGINT;
    v_unidade BIGINT;
    v_produto BIGINT;

    v_lote_valido BIGINT;
    v_lote_vencido BIGINT;
    v_movimentacao BIGINT;

    v_metodo BIGINT;
    v_execucao BIGINT;

    v_lista BIGINT;
    v_item BIGINT;
    v_decisao BIGINT;

    v_fornecedor BIGINT;
    v_conversao BIGINT;
    v_oferta BIGINT;
    v_compra BIGINT;

    v_hoje DATE;

    v_dashboard_antes RECORD;
    v_dashboard_depois RECORD;

BEGIN

    -- ========================================================
    -- PREPARACAO DOS REGISTROS TEMPORARIOS
    -- ========================================================

    v_hoje := (
        CURRENT_TIMESTAMP
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;


    SELECT id
    INTO STRICT v_perfil
    FROM mesasync.perfis
    WHERE nome = 'GESTOR';


    SELECT id
    INTO STRICT v_unidade
    FROM mesasync.unidades_medida
    WHERE sigla = 'kg';


    -- Isola os produtos utilizados na previsao.
    -- As alteracoes serao desfeitas pelo ROLLBACK.

    UPDATE mesasync.produtos
    SET ativo = FALSE
    WHERE ativo = TRUE;


    -- Captura os indicadores antes dos novos registros.

    SELECT *
    INTO STRICT v_dashboard_antes
    FROM mesasync.vw_dashboard_operacional;


    INSERT INTO mesasync.usuarios (
        perfil_id,
        nome,
        email,
        senha_hash
    )
    VALUES (
        v_perfil,
        'Usuario teste views',
        'views@example.invalid',
        'HASH_FICTICIO_TESTE'
    )
    RETURNING id INTO v_usuario;


    INSERT INTO mesasync.categorias (
        nome
    )
    VALUES (
        'CATEGORIA_TESTE_VIEWS'
    )
    RETURNING id INTO v_categoria;


    INSERT INTO mesasync.produtos (
        categoria_id,
        unidade_base_id,
        codigo,
        nome,
        controla_validade
    )
    VALUES (
        v_categoria,
        v_unidade,
        'TESTE_VIEWS_01',
        'Produto teste views',
        TRUE
    )
    RETURNING id INTO v_produto;


    INSERT INTO mesasync.parametros_compra (
        produto_id,
        estoque_seguranca,
        multiplo_compra,
        antecedencia_dias,
        atualizado_por
    )
    VALUES (
        v_produto,
        10,
        10,
        3,
        v_usuario
    );


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote,
        data_fabricacao,
        data_validade
    )
    VALUES (
        v_produto,
        'LOTE_VALIDO_VIEWS',
        v_hoje - 10,
        v_hoje + 5
    )
    RETURNING id INTO v_lote_valido;


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote,
        data_fabricacao,
        data_validade
    )
    VALUES (
        v_produto,
        'LOTE_VENCIDO_VIEWS',
        v_hoje - 10,
        v_hoje - 1
    )
    RETURNING id INTO v_lote_vencido;


    INSERT INTO mesasync.movimentacoes_estoque (
        produto_id,
        lote_id,
        usuario_id,
        tipo,
        sentido,
        quantidade
    )
    VALUES
    (
        v_produto,
        v_lote_valido,
        v_usuario,
        'ESTOQUE_INICIAL',
        'ENTRADA',
        40
    ),
    (
        v_produto,
        v_lote_vencido,
        v_usuario,
        'ESTOQUE_INICIAL',
        'ENTRADA',
        5
    );


    -- ========================================================
    -- TESTE 1 - VIEW DE ESTOQUE POR LOTE
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_estoque_lotes
        WHERE lote_id = v_lote_valido
            AND saldo_contabil = 40
            AND saldo_disponivel = 40
            AND unidade_medida = 'kg'
            AND situacao_lote = 'PROXIMO_VENCIMENTO'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 1 FALHOU: saldo do lote valido incorreto.';
    END IF;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_estoque_lotes
        WHERE lote_id = v_lote_vencido
            AND saldo_contabil = 5
            AND saldo_disponivel = 0
            AND situacao_lote = 'VENCIDO'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 1 FALHOU: saldo do lote vencido incorreto.';
    END IF;


    RAISE NOTICE
        'TESTE 1 APROVADO: estoque por lote consistente.';


    -- ========================================================
    -- TESTE 2 - VIEW DE ESTOQUE POR PRODUTO
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_estoque_produtos
        WHERE produto_id = v_produto
            AND saldo_contabil = 45
            AND saldo_disponivel = 40
            AND saldo_vencido = 5
            AND estoque_seguranca = 10
            AND multiplo_compra = 10
            AND situacao_estoque = 'ADEQUADO'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 2 FALHOU: estoque consolidado incorreto.';
    END IF;


    RAISE NOTICE
        'TESTE 2 APROVADO: estoque contabil de 45 kg e disponivel de 40 kg.';


    -- ========================================================
    -- TESTE 3 - VIEW DE VENCIMENTOS
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_lotes_vencimento
        WHERE lote_id = v_lote_valido
            AND dias_restantes = 5
            AND situacao_lote = 'PROXIMO_VENCIMENTO'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 3 FALHOU: alerta de vencimento ausente.';
    END IF;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_lotes_vencimento
        WHERE lote_id = v_lote_vencido
            AND dias_restantes = -1
            AND situacao_lote = 'VENCIDO'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 3 FALHOU: lote vencido ausente.';
    END IF;


    RAISE NOTICE
        'TESTE 3 APROVADO: alertas de vencimento consistentes.';


    -- ========================================================
    -- PREPARACAO DO HISTORICO DE CONSUMO
    -- ========================================================

    INSERT INTO mesasync.calendario_operacional (
        data_referencia,
        situacao,
        atualizado_por
    )
    VALUES
    (
        v_hoje - 1,
        'ABERTO',
        v_usuario
    ),
    (
        v_hoje - 2,
        'ABERTO',
        v_usuario
    ),
    (
        v_hoje - 3,
        'ABERTO',
        v_usuario
    )
    ON CONFLICT (data_referencia)
    DO UPDATE SET
        situacao = EXCLUDED.situacao,
        atualizado_por = EXCLUDED.atualizado_por;


    -- Historico importado, independente do inventario atual.

    INSERT INTO mesasync.consumos_diarios (
        produto_id,
        data_referencia,
        quantidade_consumida,
        status_dado,
        origem
    )
    VALUES
    (
        v_produto,
        v_hoje - 1,
        15,
        'REGISTRADO',
        'IMPORTACAO'
    ),
    (
        v_produto,
        v_hoje - 2,
        0,
        'ZERO_CONFIRMADO',
        'MANUAL'
    ),
    (
        v_produto,
        v_hoje - 3,
        NULL,
        'AUSENTE',
        'PENDENTE'
    );


    PERFORM mesasync.fn_validar_consumo_diario(
        v_produto,
        v_hoje - 1,
        v_usuario
    );


    PERFORM mesasync.fn_validar_consumo_diario(
        v_produto,
        v_hoje - 2,
        v_usuario
    );


    -- ========================================================
    -- TESTE 4 - VIEW DE HISTORICO DE CONSUMO
    -- ========================================================

    IF (
        SELECT COUNT(*)
        FROM mesasync.vw_consumo_historico
        WHERE produto_id = v_produto
    ) <> 3
    THEN
        RAISE EXCEPTION
            'TESTE 4 FALHOU: historico incompleto.';
    END IF;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_consumo_historico
        WHERE produto_id = v_produto
            AND data_referencia = v_hoje - 1
            AND quantidade_consumida = 15
            AND status_dado = 'REGISTRADO'
            AND validado = TRUE
    )
    THEN
        RAISE EXCEPTION
            'TESTE 4 FALHOU: consumo registrado incorretamente.';
    END IF;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_consumo_historico
        WHERE produto_id = v_produto
            AND data_referencia = v_hoje - 3
            AND status_dado = 'AUSENTE'
            AND quantidade_consumida IS NULL
    )
    THEN
        RAISE EXCEPTION
            'TESTE 4 FALHOU: dado ausente nao preservado.';
    END IF;


    RAISE NOTICE
        'TESTE 4 APROVADO: historico de consumo consistente.';


    -- ========================================================
    -- TESTE 5 - VIEW DE DADOS DE TREINAMENTO
    -- ========================================================

    IF (
        SELECT COUNT(*)
        FROM mesasync.vw_dados_treinamento
        WHERE produto_id = v_produto
    ) <> 2
    THEN
        RAISE EXCEPTION
            'TESTE 5 FALHOU: quantidade de registros elegiveis incorreta.';
    END IF;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_dados_treinamento
        WHERE produto_id = v_produto
            AND data_referencia = v_hoje - 1
            AND quantidade_consumida = 15
    )
    OR NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_dados_treinamento
        WHERE produto_id = v_produto
            AND data_referencia = v_hoje - 2
            AND quantidade_consumida = 0
    )
    THEN
        RAISE EXCEPTION
            'TESTE 5 FALHOU: registros validos ausentes.';
    END IF;


    IF EXISTS (
        SELECT 1
        FROM mesasync.vw_dados_treinamento
        WHERE produto_id = v_produto
            AND data_referencia = v_hoje - 3
    )
    THEN
        RAISE EXCEPTION
            'TESTE 5 FALHOU: dado ausente incluido no treinamento.';
    END IF;


    RAISE NOTICE
        'TESTE 5 APROVADO: somente dois registros elegiveis para ML.';


    -- ========================================================
    -- PREPARACAO DA PREVISAO DE DEMANDA
    -- ========================================================

    INSERT INTO mesasync.metodos_previsao (
        nome,
        versao
    )
    VALUES (
        'METODO_TESTE_VIEWS',
        '1.0'
    )
    RETURNING id INTO v_metodo;


    INSERT INTO mesasync.execucoes_previsao (
        metodo_id,
        solicitado_por,
        horizonte_dias,
        data_inicio_historico,
        data_fim_historico,
        data_inicio_previsao
    )
    VALUES (
        v_metodo,
        v_usuario,
        7,
        v_hoje - 30,
        v_hoje - 1,
        v_hoje
    )
    RETURNING id INTO v_execucao;


    PERFORM mesasync.fn_iniciar_execucao_previsao(
        v_execucao
    );


    INSERT INTO mesasync.previsoes_demanda (
        execucao_id,
        produto_id,
        horizonte_dias,
        dia_horizonte,
        quantidade_prevista
    )
    SELECT
        v_execucao,
        v_produto,
        7,
        dia,
        15
    FROM generate_series(1, 7) AS dia;


    PERFORM mesasync.fn_concluir_execucao_previsao(
        v_execucao
    );


    -- ========================================================
    -- TESTE 6 - VIEW DE PREVISOES DIARIAS
    -- ========================================================

    IF (
        SELECT COUNT(*)
        FROM mesasync.vw_previsoes_diarias
        WHERE execucao_id = v_execucao
            AND produto_id = v_produto
    ) <> 7
    THEN
        RAISE EXCEPTION
            'TESTE 6 FALHOU: quantidade de previsoes incorreta.';
    END IF;


    IF EXISTS (
        SELECT 1
        FROM mesasync.vw_previsoes_diarias
        WHERE execucao_id = v_execucao
            AND (
                quantidade_prevista IS DISTINCT FROM 15::NUMERIC
                OR data_prevista IS DISTINCT FROM
                    v_hoje + (dia_horizonte::INTEGER - 1)
            )
    )
    THEN
        RAISE EXCEPTION
            'TESTE 6 FALHOU: valores ou datas incorretos.';
    END IF;


    RAISE NOTICE
        'TESTE 6 APROVADO: sete previsoes diarias de 15 kg.';


    -- ========================================================
    -- TESTE 7 - VIEW DE PREVISOES CONSOLIDADAS
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_previsoes_consolidadas
        WHERE execucao_id = v_execucao
            AND produto_id = v_produto
            AND dias_previstos = 7
            AND horizonte_dias = 7
            AND demanda_total_prevista = 105
            AND demanda_media_diaria = 15
            AND data_inicio_previsao = v_hoje
            AND data_fim_previsao = v_hoje + 6
    )
    THEN
        RAISE EXCEPTION
            'TESTE 7 FALHOU: consolidacao da previsao incorreta.';
    END IF;


    RAISE NOTICE
        'TESTE 7 APROVADO: demanda total de 105 kg e media de 15 kg.';


    -- ========================================================
    -- TESTE 8 - VIEW DE SUGESTOES DE COMPRA
    -- ========================================================

    v_lista := mesasync.fn_gerar_lista_compras(
        v_execucao,
        v_usuario
    );


    SELECT id
    INTO STRICT v_item
    FROM mesasync.lista_compra_itens
    WHERE lista_compra_id = v_lista
        AND produto_id = v_produto;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_sugestoes_compras
        WHERE lista_compra_item_id = v_item
            AND demanda_prevista = 105
            AND estoque_disponivel = 40
            AND necessidade_liquida = 75
            AND quantidade_sugerida = 80
            AND status_decisao = 'PENDENTE'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 8 FALHOU: sugestao inicial incorreta.';
    END IF;


    v_decisao :=
        mesasync.fn_registrar_decisao_compra(
            v_item,
            v_usuario,
            'APROVADA'
        );


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_sugestoes_compras
        WHERE lista_compra_item_id = v_item
            AND quantidade_sugerida = 80
            AND quantidade_aprovada = 80
            AND status_decisao = 'APROVADA'
            AND decisao_id = v_decisao
    )
    THEN
        RAISE EXCEPTION
            'TESTE 8 FALHOU: decisao vigente incorreta.';
    END IF;


    RAISE NOTICE
        'TESTE 8 APROVADO: sugestao e aprovacao de 80 kg.';


    -- ========================================================
    -- PREPARACAO DO PEDIDO DE COMPRA
    -- ========================================================

    INSERT INTO mesasync.fornecedores (
        nome
    )
    VALUES (
        'FORNECEDOR_TESTE_VIEWS'
    )
    RETURNING id INTO v_fornecedor;


    INSERT INTO mesasync.conversoes_produto (
        produto_id,
        unidade_origem_id,
        fator_conversao,
        descricao
    )
    VALUES (
        v_produto,
        v_unidade,
        1,
        'Conversao direta'
    )
    RETURNING id INTO v_conversao;


    INSERT INTO mesasync.fornecedor_produtos (
        fornecedor_id,
        produto_id,
        conversao_produto_id,
        multiplo_embalagens,
        preco_embalagem
    )
    VALUES (
        v_fornecedor,
        v_produto,
        v_conversao,
        1,
        5
    )
    RETURNING id INTO v_oferta;


    INSERT INTO mesasync.compras (
        fornecedor_id,
        registrado_por,
        numero_pedido,
        data_pedido,
        previsao_entrega
    )
    VALUES (
        v_fornecedor,
        v_usuario,
        'PEDIDO-TESTE-VIEWS',
        v_hoje - 2,
        v_hoje - 1
    )
    RETURNING id INTO v_compra;


    INSERT INTO mesasync.compra_itens (
        compra_id,
        fornecedor_id,
        lista_compra_item_id,
        decisao_compra_id,
        tipo_decisao,
        produto_id,
        fornecedor_produto_id,
        conversao_produto_id,
        quantidade_embalagens,
        fator_conversao_aplicado,
        preco_embalagem
    )
    VALUES (
        v_compra,
        v_fornecedor,
        v_item,
        v_decisao,
        'APROVADA',
        v_produto,
        v_oferta,
        v_conversao,
        20,
        1,
        5
    );


    UPDATE mesasync.compras
    SET status = 'SOLICITADA'
    WHERE id = v_compra;


    UPDATE mesasync.compras
    SET status = 'CONFIRMADA'
    WHERE id = v_compra;


    -- ========================================================
    -- TESTE 9 - VIEW DE COMPRAS PENDENTES
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_compras_pendentes
        WHERE compra_id = v_compra
            AND produto_id = v_produto
            AND quantidade_comprada = 20
            AND quantidade_recebida = 0
            AND quantidade_pendente = 20
            AND situacao_entrega = 'ATRASADA'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 9 FALHOU: compra pendente incorreta.';
    END IF;


    RAISE NOTICE
        'TESTE 9 APROVADO: entrega atrasada de 20 kg identificada.';


    -- ========================================================
    -- TESTE 10 - VIEW DE PERDAS
    -- ========================================================

    INSERT INTO mesasync.movimentacoes_estoque (
        produto_id,
        lote_id,
        usuario_id,
        tipo,
        sentido,
        quantidade
    )
    VALUES (
        v_produto,
        v_lote_vencido,
        v_usuario,
        'PERDA',
        'SAIDA',
        2
    )
    RETURNING id INTO v_movimentacao;


    INSERT INTO mesasync.perdas (
        movimentacao_id,
        motivo,
        descricao,
        custo_estimado
    )
    VALUES (
        v_movimentacao,
        'VENCIMENTO',
        'Perda temporaria para teste',
        10
    );


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_perdas_estoque
        WHERE movimentacao_id = v_movimentacao
            AND produto_id = v_produto
            AND quantidade_perdida = 2
            AND custo_estimado = 10
            AND motivo = 'VENCIMENTO'
            AND data_referencia = v_hoje
    )
    THEN
        RAISE EXCEPTION
            'TESTE 10 FALHOU: historico de perdas incorreto.';
    END IF;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_estoque_produtos
        WHERE produto_id = v_produto
            AND saldo_contabil = 43
            AND saldo_disponivel = 40
            AND saldo_vencido = 3
    )
    THEN
        RAISE EXCEPTION
            'TESTE 10 FALHOU: estoque nao atualizado apos perda.';
    END IF;


    RAISE NOTICE
        'TESTE 10 APROVADO: perda de 2 kg e custo de R$ 10.';


    -- ========================================================
    -- TESTE 11 - VIEW DO DASHBOARD OPERACIONAL
    -- ========================================================

    -- Compara os indicadores antes e depois dos registros.
    -- Evita depender de um banco completamente vazio.

    SELECT *
    INTO STRICT v_dashboard_depois
    FROM mesasync.vw_dashboard_operacional;


    IF v_dashboard_depois.total_produtos_ativos
        IS DISTINCT FROM
            v_dashboard_antes.total_produtos_ativos + 1

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: total de produtos ativos incorreto.';
    END IF;


    IF v_dashboard_depois.total_fornecedores_ativos
        IS DISTINCT FROM
            v_dashboard_antes.total_fornecedores_ativos + 1

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: total de fornecedores incorreto.';
    END IF;


    IF v_dashboard_depois.lotes_vencidos
        IS DISTINCT FROM
            v_dashboard_antes.lotes_vencidos + 1

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: quantidade de lotes vencidos incorreta.';
    END IF;


    IF v_dashboard_depois.lotes_proximos_vencimento
        IS DISTINCT FROM
            v_dashboard_antes.lotes_proximos_vencimento + 1

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: alertas de validade incorretos.';
    END IF;


    IF v_dashboard_depois.compras_pendentes
        IS DISTINCT FROM
            v_dashboard_antes.compras_pendentes + 1

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: compras pendentes incorretas.';
    END IF;


    IF v_dashboard_depois.compras_atrasadas
        IS DISTINCT FROM
            v_dashboard_antes.compras_atrasadas + 1

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: compras atrasadas incorretas.';
    END IF;


    IF v_dashboard_depois.registros_consumo_ausentes
        IS DISTINCT FROM
            v_dashboard_antes.registros_consumo_ausentes + 1

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: indicador de dados ausentes incorreto.';
    END IF;


    IF v_dashboard_depois.perdas_registradas_mes
        IS DISTINCT FROM
            v_dashboard_antes.perdas_registradas_mes + 1

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: total mensal de perdas incorreto.';
    END IF;


    IF v_dashboard_depois.custo_estimado_perdas_mes
        IS DISTINCT FROM
            v_dashboard_antes.custo_estimado_perdas_mes + 10

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: custo mensal de perdas incorreto.';
    END IF;


    IF v_dashboard_depois.produtos_sem_estoque
        IS DISTINCT FROM
            v_dashboard_antes.produtos_sem_estoque

    OR v_dashboard_depois.produtos_abaixo_seguranca
        IS DISTINCT FROM
            v_dashboard_antes.produtos_abaixo_seguranca

    OR v_dashboard_depois.sugestoes_aguardando_decisao
        IS DISTINCT FROM
            v_dashboard_antes.sugestoes_aguardando_decisao

    OR v_dashboard_depois.registros_consumo_inconsistentes
        IS DISTINCT FROM
            v_dashboard_antes.registros_consumo_inconsistentes

    THEN
        RAISE EXCEPTION
            'TESTE 11 FALHOU: indicadores nao relacionados foram alterados.';
    END IF;


    RAISE NOTICE
        'TESTE 11 APROVADO: indicadores do dashboard consistentes.';


    -- ========================================================
    -- RESULTADO FINAL
    -- ========================================================

    RAISE NOTICE
        'TODOS OS 11 TESTES DAS VIEWS FORAM APROVADOS.';

END;
$$;

ROLLBACK;
