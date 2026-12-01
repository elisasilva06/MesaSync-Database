
-- ============================================================
-- MesaSync Database
-- Teste 06 - Consumo diario e qualidade dos dados
--
-- Responsabilidade:
-- Validar a consolidacao do consumo, a qualidade dos
-- registros e a elegibilidade dos dados para treinamento.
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
    v_lote BIGINT;

    v_hoje DATE;
    v_ontem DATE;

    v_quantidade NUMERIC;

BEGIN

    -- ========================================================
    -- PREPARACAO DOS REGISTROS TEMPORARIOS
    -- ========================================================

    v_hoje := (
        clock_timestamp()
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;

    v_ontem := v_hoje - 1;


    SELECT id
    INTO STRICT v_perfil
    FROM mesasync.perfis
    WHERE nome = 'GESTOR';


    SELECT id
    INTO STRICT v_unidade
    FROM mesasync.unidades_medida
    WHERE sigla = 'kg';


    INSERT INTO mesasync.usuarios (
        perfil_id,
        nome,
        email,
        senha_hash
    )
    VALUES (
        v_perfil,
        'Usuario teste consumo',
        'consumo@example.invalid',
        'HASH_FICTICIO_TESTE'
    )
    RETURNING id INTO v_usuario;


    INSERT INTO mesasync.categorias (
        nome
    )
    VALUES (
        'CATEGORIA_TESTE_CONSUMO'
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
        'TESTE_CONSUMO_01',
        'Arroz teste consumo',
        FALSE
    )
    RETURNING id INTO v_produto;


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote
    )
    VALUES (
        v_produto,
        'LOTE_TESTE_CONSUMO'
    )
    RETURNING id INTO v_lote;


    -- Configura temporariamente o calendario operacional.
    -- As alteracoes serao desfeitas pelo ROLLBACK.

    INSERT INTO mesasync.calendario_operacional (
        data_referencia,
        situacao,
        atualizado_por
    )
    VALUES
    (
        v_ontem,
        'ABERTO',
        v_usuario
    ),
    (
        v_hoje,
        'ABERTO',
        v_usuario
    )

    ON CONFLICT (data_referencia)

    DO UPDATE SET

        situacao = EXCLUDED.situacao,

        atualizado_por = EXCLUDED.atualizado_por;


    -- ========================================================
    -- TESTE 1 - DADO AUSENTE
    -- ========================================================

    PERFORM mesasync.fn_consolidar_consumo_diario(
        v_produto,
        v_ontem,
        FALSE
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.consumos_diarios

        WHERE produto_id = v_produto

            AND data_referencia = v_ontem

            AND status_dado = 'AUSENTE'

            AND quantidade_consumida IS NULL

            AND origem = 'PENDENTE'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 1 FALHOU: dado ausente incorretamente registrado.';

    END IF;


    RAISE NOTICE
        'TESTE 1 APROVADO: ausencia de consumo mantida como dado ausente.';


    -- ========================================================
    -- TESTE 2 - INTEGRIDADE DO DADO AUSENTE
    -- ========================================================

    BEGIN

        UPDATE mesasync.consumos_diarios

        SET quantidade_consumida = 0

        WHERE produto_id = v_produto

            AND data_referencia = v_ontem;


        RAISE EXCEPTION
            'TESTE 2 FALHOU: dado ausente aceitou quantidade zero.';


    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 2 APROVADO: dado ausente nao aceita quantidade zero.';

    END;


    -- ========================================================
    -- TESTE 3 - CONSUMO ZERO CONFIRMADO
    -- ========================================================

    PERFORM mesasync.fn_consolidar_consumo_diario(
        v_produto,
        v_ontem,
        TRUE
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.consumos_diarios

        WHERE produto_id = v_produto

            AND data_referencia = v_ontem

            AND quantidade_consumida = 0

            AND status_dado = 'ZERO_CONFIRMADO'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 3 FALHOU: consumo zero nao confirmado.';

    END IF;


    RAISE NOTICE
        'TESTE 3 APROVADO: consumo zero confirmado explicitamente.';


    -- ========================================================
    -- TESTE 4 - VALIDACAO DO CONSUMO ZERO
    -- ========================================================

    PERFORM mesasync.fn_validar_consumo_diario(
        v_produto,
        v_ontem,
        v_usuario
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.consumos_diarios

        WHERE produto_id = v_produto

            AND data_referencia = v_ontem

            AND validado_por = v_usuario

            AND validado_em IS NOT NULL

    )
    THEN

        RAISE EXCEPTION
            'TESTE 4 FALHOU: validacao nao registrada.';

    END IF;


    RAISE NOTICE
        'TESTE 4 APROVADO: consumo zero validado pelo gestor.';


    -- ========================================================
    -- TESTE 5 - ESTOQUE INICIAL NAO E CONSUMO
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
        v_lote,
        v_usuario,
        'ESTOQUE_INICIAL',
        'ENTRADA',
        50
    );


    PERFORM mesasync.fn_consolidar_consumo_diario(
        v_produto,
        v_hoje,
        FALSE
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.consumos_diarios

        WHERE produto_id = v_produto

            AND data_referencia = v_hoje

            AND status_dado = 'AUSENTE'

            AND quantidade_consumida IS NULL

    )
    THEN

        RAISE EXCEPTION
            'TESTE 5 FALHOU: entrada de estoque contabilizada como consumo.';

    END IF;


    RAISE NOTICE
        'TESTE 5 APROVADO: estoque inicial nao contabilizado como consumo.';


    -- ========================================================
    -- TESTE 6 - REGISTRO DAS MOVIMENTACOES DE CONSUMO
    -- ========================================================

    PERFORM mesasync.fn_registrar_consumo_fefo(
        v_produto,
        v_usuario,
        5,
        'Primeiro consumo de teste'
    );


    PERFORM mesasync.fn_registrar_consumo_fefo(
        v_produto,
        v_usuario,
        12,
        'Segundo consumo de teste'
    );


    SELECT SUM(quantidade)

    INTO v_quantidade

    FROM mesasync.movimentacoes_estoque

    WHERE produto_id = v_produto

        AND tipo = 'CONSUMO'

        AND (
            ocorrido_em
            AT TIME ZONE 'America/Fortaleza'
        )::DATE = v_hoje;


    IF v_quantidade IS DISTINCT FROM 17::NUMERIC

       OR mesasync.fn_saldo_produto(
           v_produto
       ) IS DISTINCT FROM 33::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 6 FALHOU: movimentacoes de consumo incorretas.';

    END IF;


    RAISE NOTICE
        'TESTE 6 APROVADO: consumo acumulado de 17 kg.';


    -- ========================================================
    -- TESTE 7 - CONSOLIDACAO DO CONSUMO DIARIO
    -- ========================================================

    PERFORM mesasync.fn_consolidar_consumo_diario(
        v_produto,
        v_hoje,
        FALSE
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.consumos_diarios

        WHERE produto_id = v_produto

            AND data_referencia = v_hoje

            AND quantidade_consumida = 17

            AND status_dado = 'REGISTRADO'

            AND origem = 'MOVIMENTACOES'

            AND consolidado_em IS NOT NULL

    )
    THEN

        RAISE EXCEPTION
            'TESTE 7 FALHOU: consolidacao incorreta.';

    END IF;


    RAISE NOTICE
        'TESTE 7 APROVADO: consumo diario consolidado em 17 kg.';


    -- ========================================================
    -- TESTE 8 - INVALIDACAO APOS NOVO CONSUMO
    -- ========================================================

    PERFORM mesasync.fn_registrar_consumo_fefo(
        v_produto,
        v_usuario,
        3,
        'Consumo posterior a consolidacao'
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.consumos_diarios

        WHERE produto_id = v_produto

            AND data_referencia = v_hoje

            AND status_dado = 'INCONSISTENTE'

            AND validado_em IS NULL

            AND validado_por IS NULL

    )
    THEN

        RAISE EXCEPTION
            'TESTE 8 FALHOU: consolidacao anterior nao invalidada.';

    END IF;


    RAISE NOTICE
        'TESTE 8 APROVADO: nova movimentacao invalidou a consolidacao.';


    -- ========================================================
    -- TESTE 9 - RECONSOLIDACAO DO CONSUMO
    -- ========================================================

    PERFORM mesasync.fn_consolidar_consumo_diario(
        v_produto,
        v_hoje,
        FALSE
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.consumos_diarios

        WHERE produto_id = v_produto

            AND data_referencia = v_hoje

            AND quantidade_consumida = 20

            AND status_dado = 'REGISTRADO'

            AND origem = 'MOVIMENTACOES'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 9 FALHOU: reconsolidacao incorreta.';

    END IF;


    IF mesasync.fn_saldo_produto(
        v_produto
    ) IS DISTINCT FROM 30::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 9 FALHOU: saldo final incorreto.';

    END IF;


    RAISE NOTICE
        'TESTE 9 APROVADO: consumo atualizado para 20 kg.';


    -- ========================================================
    -- TESTE 10 - VALIDACAO PREMATURA
    -- ========================================================

    BEGIN

        PERFORM mesasync.fn_validar_consumo_diario(
            v_produto,
            v_hoje,
            v_usuario
        );


        RAISE EXCEPTION
            'TESTE 10 FALHOU: dia em andamento validado.';


    EXCEPTION

        WHEN check_violation OR SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 10 APROVADO: validacao prematura bloqueada.';

    END;


    -- ========================================================
    -- TESTE 11 - EXCLUSAO DE DADOS INCONSISTENTES
    -- ========================================================

    INSERT INTO mesasync.calendario_operacional (
        data_referencia,
        situacao,
        atualizado_por
    )
    VALUES (
        v_hoje - 2,
        'ABERTO',
        v_usuario
    )

    ON CONFLICT (data_referencia)

    DO UPDATE SET

        situacao = EXCLUDED.situacao,

        atualizado_por = EXCLUDED.atualizado_por;


    INSERT INTO mesasync.consumos_diarios (
        produto_id,
        data_referencia,
        quantidade_consumida,
        status_dado,
        origem,
        observacoes
    )
    VALUES (
        v_produto,
        v_hoje - 2,
        999,
        'INCONSISTENTE',
        'MANUAL',
        'Quantidade aguardando revisao'
    );


    IF EXISTS (

        SELECT 1

        FROM mesasync.vw_dados_treinamento

        WHERE produto_id = v_produto

            AND data_referencia = v_hoje - 2

    )
    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: dado inconsistente elegivel para treinamento.';

    END IF;


    RAISE NOTICE
        'TESTE 11 APROVADO: dado inconsistente excluido do treinamento.';


    -- ========================================================
    -- TESTE 12 - CONSISTENCIA DOS DADOS DE TREINAMENTO
    -- ========================================================

    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.vw_dados_treinamento

        WHERE produto_id = v_produto

            AND data_referencia = v_ontem

            AND quantidade_consumida = 0

            AND funcionamento = 'ABERTO'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 12 FALHOU: consumo zero validado ausente do treinamento.';

    END IF;


    IF EXISTS (

        SELECT 1

        FROM mesasync.vw_dados_treinamento

        WHERE produto_id = v_produto

            AND data_referencia = v_hoje

    )
    THEN

        RAISE EXCEPTION
            'TESTE 12 FALHOU: dia em andamento incluido no treinamento.';

    END IF;


    IF (

        SELECT COUNT(*)

        FROM mesasync.vw_dados_treinamento

        WHERE produto_id = v_produto

    ) <> 1

    THEN

        RAISE EXCEPTION
            'TESTE 12 FALHOU: quantidade de registros elegiveis incorreta.';

    END IF;


    IF (

        SELECT COUNT(*)

        FROM mesasync.vw_consumo_historico

        WHERE produto_id = v_produto

    ) <> 3

    THEN

        RAISE EXCEPTION
            'TESTE 12 FALHOU: historico de consumo incompleto.';

    END IF;


    RAISE NOTICE
        'TESTE 12 APROVADO: dados de treinamento consistentes.';


    -- ========================================================
    -- RESULTADO FINAL
    -- ========================================================

    RAISE NOTICE
        'TODOS OS 12 TESTES DE CONSUMO FORAM APROVADOS.';

END;
$$;

ROLLBACK;
