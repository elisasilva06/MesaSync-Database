
-- ============================================================
-- MesaSync Database
-- Teste 07 - Previsoes de demanda
--
-- Responsabilidade:
-- Validar o ciclo de vida das execucoes, a integridade
-- dos resultados e a disponibilizacao das previsoes.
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

    v_metodo BIGINT;
    v_execucao BIGINT;
    v_execucao_falha BIGINT;
    v_previsao BIGINT;

    v_hoje DATE;
    v_demanda NUMERIC;
    v_media NUMERIC;

BEGIN

    -- ========================================================
    -- PREPARACAO DOS REGISTROS TEMPORARIOS
    -- ========================================================

    v_hoje := (
        clock_timestamp()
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


    INSERT INTO mesasync.usuarios (
        perfil_id,
        nome,
        email,
        senha_hash
    )
    VALUES (
        v_perfil,
        'Usuario teste previsoes',
        'previsoes@example.invalid',
        'HASH_FICTICIO_TESTE'
    )
    RETURNING id INTO v_usuario;


    INSERT INTO mesasync.categorias (nome)

    VALUES ('CATEGORIA_TESTE_PREVISOES')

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
        'TESTE_PREVISAO_01',
        'Arroz teste previsao',
        FALSE
    )
    RETURNING id INTO v_produto;


    -- Isola o produto utilizado na previsao.
    -- As alteracoes serao desfeitas pelo ROLLBACK.

    UPDATE mesasync.produtos

    SET ativo = FALSE

    WHERE id <> v_produto

        AND ativo = TRUE;


    -- ========================================================
    -- TESTE 1 - CADASTRO DO METODO
    -- ========================================================

    INSERT INTO mesasync.metodos_previsao (
        nome,
        versao,
        descricao
    )
    VALUES (
        'METODO_TESTE_PREVISOES',
        '1.0',
        'Metodo ficticio para validacao do banco'
    )
    RETURNING id INTO v_metodo;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.metodos_previsao

        WHERE id = v_metodo

            AND ativo = TRUE

            AND versao = '1.0'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 1 FALHOU: metodo nao cadastrado.';

    END IF;


    RAISE NOTICE
        'TESTE 1 APROVADO: metodo de previsao cadastrado.';


    -- ========================================================
    -- TESTE 2 - HORIZONTE INVALIDO
    -- ========================================================

    BEGIN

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
            10,
            v_hoje - 30,
            v_hoje - 1,
            v_hoje
        );


        RAISE EXCEPTION
            'TESTE 2 FALHOU: horizonte invalido permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 2 APROVADO: horizonte de 10 dias bloqueado.';

    END;


    -- ========================================================
    -- TESTE 3 - CRIACAO DA EXECUCAO
    -- ========================================================

    INSERT INTO mesasync.execucoes_previsao (
        metodo_id,
        solicitado_por,
        horizonte_dias,
        data_inicio_historico,
        data_fim_historico,
        data_inicio_previsao,
        parametros
    )
    VALUES (
        v_metodo,
        v_usuario,
        7,
        v_hoje - 30,
        v_hoje - 1,
        v_hoje,
        '{"ambiente": "teste"}'::JSONB
    )
    RETURNING id INTO v_execucao;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.execucoes_previsao

        WHERE id = v_execucao

            AND status = 'PENDENTE'

            AND iniciado_em IS NULL

            AND finalizado_em IS NULL

            AND data_fim_previsao = v_hoje + 6

    )
    THEN

        RAISE EXCEPTION
            'TESTE 3 FALHOU: execucao inicial incorreta.';

    END IF;


    RAISE NOTICE
        'TESTE 3 APROVADO: execucao criada como PENDENTE.';


    -- ========================================================
    -- TESTE 4 - RESULTADOS ANTES DO PROCESSAMENTO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.previsoes_demanda (
            execucao_id,
            produto_id,
            horizonte_dias,
            dia_horizonte,
            quantidade_prevista
        )
        VALUES (
            v_execucao,
            v_produto,
            7,
            1,
            12
        );


        RAISE EXCEPTION
            'TESTE 4 FALHOU: resultado inserido antes do processamento.';

    EXCEPTION

        WHEN SQLSTATE '55000' OR check_violation THEN

            RAISE NOTICE
                'TESTE 4 APROVADO: resultado prematuro bloqueado.';

    END;


    -- ========================================================
    -- TESTE 5 - INICIO DO PROCESSAMENTO
    -- ========================================================

    PERFORM mesasync.fn_iniciar_execucao_previsao(
        v_execucao
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.execucoes_previsao

        WHERE id = v_execucao

            AND status = 'PROCESSANDO'

            AND iniciado_em IS NOT NULL

            AND produtos_esperados = ARRAY[v_produto]

    )
    THEN

        RAISE EXCEPTION
            'TESTE 5 FALHOU: processamento nao iniciado corretamente.';

    END IF;


    RAISE NOTICE
        'TESTE 5 APROVADO: execucao em PROCESSANDO.';


    -- ========================================================
    -- TESTE 6 - PREVISAO NEGATIVA
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.previsoes_demanda (
            execucao_id,
            produto_id,
            horizonte_dias,
            dia_horizonte,
            quantidade_prevista
        )
        VALUES (
            v_execucao,
            v_produto,
            7,
            1,
            -10
        );


        RAISE EXCEPTION
            'TESTE 6 FALHOU: previsao negativa permitida.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 6 APROVADO: previsao negativa bloqueada.';

    END;


    -- ========================================================
    -- TESTE 7 - DIA FORA DO HORIZONTE
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.previsoes_demanda (
            execucao_id,
            produto_id,
            horizonte_dias,
            dia_horizonte,
            quantidade_prevista
        )
        VALUES (
            v_execucao,
            v_produto,
            7,
            8,
            15
        );


        RAISE EXCEPTION
            'TESTE 7 FALHOU: dia fora do horizonte permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 7 APROVADO: oitavo dia bloqueado.';

    END;


    -- Registra a primeira previsao valida.

    INSERT INTO mesasync.previsoes_demanda (
        execucao_id,
        produto_id,
        horizonte_dias,
        dia_horizonte,
        quantidade_prevista,
        limite_inferior,
        limite_superior,
        nivel_confianca
    )
    VALUES (
        v_execucao,
        v_produto,
        7,
        1,
        12,
        10,
        14,
        0.95
    )
    RETURNING id INTO v_previsao;


    -- ========================================================
    -- TESTE 8 - PREVISAO DUPLICADA
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.previsoes_demanda (
            execucao_id,
            produto_id,
            horizonte_dias,
            dia_horizonte,
            quantidade_prevista
        )
        VALUES (
            v_execucao,
            v_produto,
            7,
            1,
            20
        );


        RAISE EXCEPTION
            'TESTE 8 FALHOU: previsao diaria duplicada.';

    EXCEPTION

        WHEN unique_violation THEN

            RAISE NOTICE
                'TESTE 8 APROVADO: previsao duplicada bloqueada.';

    END;


    -- ========================================================
    -- TESTE 9 - INTERVALO DE CONFIANCA INVALIDO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.previsoes_demanda (
            execucao_id,
            produto_id,
            horizonte_dias,
            dia_horizonte,
            quantidade_prevista,
            limite_inferior,
            limite_superior,
            nivel_confianca
        )
        VALUES (
            v_execucao,
            v_produto,
            7,
            2,
            15,
            20,
            25,
            0.95
        );


        RAISE EXCEPTION
            'TESTE 9 FALHOU: intervalo de confianca invalido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 9 APROVADO: intervalo inconsistente bloqueado.';

    END;


    -- ========================================================
    -- TESTE 10 - CONCLUSAO INCOMPLETA
    -- ========================================================

    BEGIN

        PERFORM mesasync.fn_concluir_execucao_previsao(
            v_execucao
        );


        RAISE EXCEPTION
            'TESTE 10 FALHOU: execucao incompleta concluida.';

    EXCEPTION

        WHEN check_violation OR SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 10 APROVADO: conclusao incompleta bloqueada.';

    END;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.execucoes_previsao

        WHERE id = v_execucao

            AND status = 'PROCESSANDO'

            AND finalizado_em IS NULL

    )
    THEN

        RAISE EXCEPTION
            'TESTE 10 FALHOU: status alterado apos erro.';

    END IF;


    -- ========================================================
    -- TESTE 11 - REGISTRO COMPLETO DAS PREVISOES
    -- ========================================================

    INSERT INTO mesasync.previsoes_demanda (
        execucao_id,
        produto_id,
        horizonte_dias,
        dia_horizonte,
        quantidade_prevista,
        limite_inferior,
        limite_superior,
        nivel_confianca
    )

    SELECT

        v_execucao,

        v_produto,

        7,

        dados.dia,

        dados.quantidade,

        dados.quantidade - 2,

        dados.quantidade + 2,

        0.95

    FROM (

        VALUES

            (2, 15),
            (3, 14),
            (4, 18),
            (5, 16),
            (6, 20),
            (7, 17)

    ) AS dados(dia, quantidade);


    IF (

        SELECT COUNT(*)

        FROM mesasync.previsoes_demanda

        WHERE execucao_id = v_execucao

            AND produto_id = v_produto

    ) <> 7

    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: quantidade de previsoes incorreta.';

    END IF;


    IF EXISTS (

        SELECT 1

        FROM mesasync.vw_previsoes_diarias

        WHERE execucao_id = v_execucao

    )
    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: previsao nao concluida exposta na view.';

    END IF;


    RAISE NOTICE
        'TESTE 11 APROVADO: sete previsoes registradas.';


    -- ========================================================
    -- TESTE 12 - CONCLUSAO DA EXECUCAO
    -- ========================================================

    PERFORM mesasync.fn_concluir_execucao_previsao(
        v_execucao,
        '{"mae": 1.5, "rmse": 2.1, "simulado": true}'::JSONB
    );


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.execucoes_previsao

        WHERE id = v_execucao

            AND status = 'CONCLUIDA'

            AND finalizado_em IS NOT NULL

            AND metricas ->> 'mae' = '1.5'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 12 FALHOU: conclusao incorreta.';

    END IF;


    RAISE NOTICE
        'TESTE 12 APROVADO: execucao concluida.';


    -- ========================================================
    -- TESTE 13 - ALTERACAO DE RESULTADO CONCLUIDO
    -- ========================================================

    BEGIN

        UPDATE mesasync.previsoes_demanda

        SET quantidade_prevista = 13

        WHERE id = v_previsao;


        RAISE EXCEPTION
            'TESTE 13 FALHOU: previsao concluida alterada.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 13 APROVADO: alteracao bloqueada.';

    END;


    -- ========================================================
    -- TESTE 14 - EXCLUSAO DE RESULTADO CONCLUIDO
    -- ========================================================

    BEGIN

        DELETE FROM mesasync.previsoes_demanda

        WHERE id = v_previsao;


        RAISE EXCEPTION
            'TESTE 14 FALHOU: previsao concluida excluida.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 14 APROVADO: exclusao bloqueada.';

    END;


    -- ========================================================
    -- TESTE 15 - CONSISTENCIA DAS VIEWS DE PREVISAO
    -- ========================================================

    SELECT

        demanda_total_prevista,

        demanda_media_diaria

    INTO STRICT

        v_demanda,

        v_media

    FROM mesasync.vw_previsoes_consolidadas

    WHERE execucao_id = v_execucao

        AND produto_id = v_produto;


    IF v_demanda IS DISTINCT FROM 112::NUMERIC

       OR v_media IS DISTINCT FROM 16::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 15 FALHOU: demanda consolidada incorreta.';

    END IF;


    IF (

        SELECT COUNT(*)

        FROM mesasync.vw_previsoes_diarias

        WHERE execucao_id = v_execucao

            AND produto_id = v_produto

    ) <> 7

    THEN

        RAISE EXCEPTION
            'TESTE 15 FALHOU: previsoes diarias incompletas.';

    END IF;


    IF EXISTS (

        SELECT 1

        FROM mesasync.vw_previsoes_diarias

        WHERE execucao_id = v_execucao

            AND data_prevista IS DISTINCT FROM
                v_hoje + (dia_horizonte::INTEGER - 1)

    )
    THEN

        RAISE EXCEPTION
            'TESTE 15 FALHOU: datas previstas incorretas.';

    END IF;


    RAISE NOTICE
        'TESTE 15 APROVADO: demanda total de 112 kg e media de 16 kg.';


    -- ========================================================
    -- TESTE 16 - EXECUCAO COM FALHA
    -- ========================================================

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
    RETURNING id INTO v_execucao_falha;


    PERFORM mesasync.fn_iniciar_execucao_previsao(
        v_execucao_falha
    );


    -- Simula um resultado parcial antes da falha.

    INSERT INTO mesasync.previsoes_demanda (
        execucao_id,
        produto_id,
        horizonte_dias,
        dia_horizonte,
        quantidade_prevista
    )
    VALUES (
        v_execucao_falha,
        v_produto,
        7,
        1,
        10
    );


    UPDATE mesasync.execucoes_previsao

    SET

        status = 'FALHA',

        mensagem_erro = 'Falha simulada durante o processamento'

    WHERE id = v_execucao_falha;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.execucoes_previsao

        WHERE id = v_execucao_falha

            AND status = 'FALHA'

            AND mensagem_erro IS NOT NULL

            AND finalizado_em IS NOT NULL

    )
    THEN

        RAISE EXCEPTION
            'TESTE 16 FALHOU: falha nao registrada corretamente.';

    END IF;


    IF EXISTS (

        SELECT 1

        FROM mesasync.vw_previsoes_diarias

        WHERE execucao_id = v_execucao_falha

    )

    OR EXISTS (

        SELECT 1

        FROM mesasync.vw_previsoes_consolidadas

        WHERE execucao_id = v_execucao_falha

    )
    THEN

        RAISE EXCEPTION
            'TESTE 16 FALHOU: execucao com falha exposta nas views.';

    END IF;


    RAISE NOTICE
        'TESTE 16 APROVADO: execucao com falha excluida das views.';


    -- ========================================================
    -- RESULTADO FINAL
    -- ========================================================

    RAISE NOTICE
        'TODOS OS 16 TESTES DE PREVISOES FORAM APROVADOS.';

END;
$$;

ROLLBACK;
