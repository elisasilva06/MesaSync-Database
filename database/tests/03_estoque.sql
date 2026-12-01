
-- ============================================================
-- MesaSync Database
-- Teste 03 - Movimentacoes e controle de estoque
--
-- Responsabilidade:
-- Validar entradas, saidas, perdas, saldos e protecao
-- do historico de movimentacoes.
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

    v_movimentacao BIGINT;
    v_perda BIGINT;
    v_saldo NUMERIC;

BEGIN

    -- ========================================================
    -- PREPARACAO DOS REGISTROS TEMPORARIOS
    -- ========================================================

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
        'Usuario teste estoque',
        'estoque@example.invalid',
        'HASH_FICTICIO_TESTE'
    )
    RETURNING id INTO v_usuario;


    INSERT INTO mesasync.categorias (
        nome
    )
    VALUES (
        'CATEGORIA_TESTE_ESTOQUE'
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
        'TESTE_ESTOQUE_01',
        'Arroz teste',
        FALSE
    )
    RETURNING id INTO v_produto;


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote
    )
    VALUES (
        v_produto,
        'LOTE_TESTE_ESTOQUE'
    )
    RETURNING id INTO v_lote;


    -- ========================================================
    -- TESTE 1 - SALDO INICIAL ZERO
    -- ========================================================

    IF mesasync.fn_saldo_lote(v_lote)
        IS DISTINCT FROM 0::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 1 FALHOU: lote novo com saldo diferente de zero.';

    END IF;

    RAISE NOTICE
        'TESTE 1 APROVADO: saldo inicial zero.';


    -- ========================================================
    -- TESTE 2 - REGISTRO DO ESTOQUE INICIAL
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
        100
    )
    RETURNING id INTO v_movimentacao;


    IF mesasync.fn_saldo_lote(v_lote)
        IS DISTINCT FROM 100::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 2 FALHOU: saldo esperado de 100 kg.';

    END IF;

    RAISE NOTICE
        'TESTE 2 APROVADO: estoque inicial de 100 kg.';


    -- ========================================================
    -- TESTE 3 - CONSUMO VALIDO
    -- ========================================================

    PERFORM mesasync.fn_registrar_consumo_fefo(
        v_produto,
        v_usuario,
        30,
        'Consumo temporario de teste'
    );


    IF mesasync.fn_saldo_lote(v_lote)
        IS DISTINCT FROM 70::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 3 FALHOU: saldo esperado de 70 kg.';

    END IF;

    RAISE NOTICE
        'TESTE 3 APROVADO: consumo de 30 kg.';


    -- ========================================================
    -- TESTE 4 - AJUSTE DE ENTRADA
    -- ========================================================

    INSERT INTO mesasync.movimentacoes_estoque (
        produto_id,
        lote_id,
        usuario_id,
        tipo,
        sentido,
        quantidade,
        justificativa
    )
    VALUES (
        v_produto,
        v_lote,
        v_usuario,
        'AJUSTE_ENTRADA',
        'ENTRADA',
        10,
        'Correcao de inventario para teste'
    );


    IF mesasync.fn_saldo_lote(v_lote)
        IS DISTINCT FROM 80::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 4 FALHOU: saldo esperado de 80 kg.';

    END IF;

    RAISE NOTICE
        'TESTE 4 APROVADO: ajuste de entrada de 10 kg.';


    -- ========================================================
    -- TESTE 5 - REGISTRO DE PERDA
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
        'PERDA',
        'SAIDA',
        5
    )
    RETURNING id INTO v_perda;


    INSERT INTO mesasync.perdas (
        movimentacao_id,
        motivo,
        descricao,
        custo_estimado
    )
    VALUES (
        v_perda,
        'AVARIA',
        'Perda temporaria de teste',
        25
    );


    IF mesasync.fn_saldo_lote(v_lote)
        IS DISTINCT FROM 75::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 5 FALHOU: saldo esperado de 75 kg.';

    END IF;

    RAISE NOTICE
        'TESTE 5 APROVADO: perda de 5 kg registrada.';


    -- ========================================================
    -- TESTE 6 - BLOQUEIO DE ESTOQUE NEGATIVO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.movimentacoes_estoque (
            produto_id,
            lote_id,
            usuario_id,
            tipo,
            sentido,
            quantidade,
            justificativa
        )
        VALUES (
            v_produto,
            v_lote,
            v_usuario,
            'AJUSTE_SAIDA',
            'SAIDA',
            100,
            'Tentativa de retirada superior ao saldo'
        );

        RAISE EXCEPTION
            'TESTE 6 FALHOU: estoque negativo permitido.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE 'Saldo insuficiente%' THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 6 APROVADO: estoque negativo bloqueado.';

    END;


    -- ========================================================
    -- TESTE 7 - QUANTIDADE NEGATIVA
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.movimentacoes_estoque (
            produto_id,
            lote_id,
            usuario_id,
            tipo,
            sentido,
            quantidade,
            justificativa
        )
        VALUES (
            v_produto,
            v_lote,
            v_usuario,
            'AJUSTE_ENTRADA',
            'ENTRADA',
            -10,
            'Teste de quantidade negativa'
        );

        RAISE EXCEPTION
            'TESTE 7 FALHOU: quantidade negativa permitida.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'A quantidade da movimentacao deve ser positiva%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 7 APROVADO: quantidade negativa bloqueada.';

    END;


    -- ========================================================
    -- TESTE 8 - QUANTIDADE ZERO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.movimentacoes_estoque (
            produto_id,
            lote_id,
            usuario_id,
            tipo,
            sentido,
            quantidade,
            justificativa
        )
        VALUES (
            v_produto,
            v_lote,
            v_usuario,
            'AJUSTE_ENTRADA',
            'ENTRADA',
            0,
            'Teste de quantidade zero'
        );

        RAISE EXCEPTION
            'TESTE 8 FALHOU: quantidade zero permitida.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'A quantidade da movimentacao deve ser positiva%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 8 APROVADO: quantidade zero bloqueada.';

    END;


    -- ========================================================
    -- TESTE 9 - ESTOQUE INICIAL DUPLICADO
    -- ========================================================

    BEGIN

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

        RAISE EXCEPTION
            'TESTE 9 FALHOU: estoque inicial duplicado.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'O estoque inicial exige%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 9 APROVADO: estoque inicial duplicado bloqueado.';

    END;


    -- ========================================================
    -- TESTE 10 - ALTERACAO DO HISTORICO
    -- ========================================================

    BEGIN

        UPDATE mesasync.movimentacoes_estoque
        SET quantidade = 999
        WHERE id = v_movimentacao;

        RAISE EXCEPTION
            'TESTE 10 FALHOU: historico alterado.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 10 APROVADO: alteracao do historico bloqueada.';

    END;


    -- ========================================================
    -- TESTE 11 - EXCLUSAO DO HISTORICO
    -- ========================================================

    BEGIN

        DELETE FROM mesasync.movimentacoes_estoque
        WHERE id = v_movimentacao;

        RAISE EXCEPTION
            'TESTE 11 FALHOU: historico excluido.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 11 APROVADO: exclusao do historico bloqueada.';

    END;


    -- ========================================================
    -- TESTE 12 - MOVIMENTACAO FUTURA
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.movimentacoes_estoque (
            produto_id,
            lote_id,
            usuario_id,
            tipo,
            sentido,
            quantidade,
            ocorrido_em,
            justificativa
        )
        VALUES (
            v_produto,
            v_lote,
            v_usuario,
            'AJUSTE_ENTRADA',
            'ENTRADA',
            10,
            clock_timestamp() + INTERVAL '1 day',
            'Teste de movimentacao futura'
        );

        RAISE EXCEPTION
            'TESTE 12 FALHOU: movimentacao futura permitida.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'Nao e permitido registrar movimentacoes futuras%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 12 APROVADO: movimentacao futura bloqueada.';

    END;


    -- ========================================================
    -- TESTE 13 - CONSISTENCIA DO SALDO FINAL
    -- ========================================================

    v_saldo :=
        mesasync.fn_saldo_produto(v_produto);


    IF v_saldo IS DISTINCT FROM 75::NUMERIC

       OR mesasync.fn_saldo_lote(v_lote)
           IS DISTINCT FROM 75::NUMERIC

       OR mesasync.fn_saldo_disponivel_produto(v_produto)
           IS DISTINCT FROM 75::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 13 FALHOU: saldo final inconsistente.';

    END IF;


    IF (
        SELECT COUNT(*)
        FROM mesasync.movimentacoes_estoque
        WHERE produto_id = v_produto
    ) <> 4
    THEN

        RAISE EXCEPTION
            'TESTE 13 FALHOU: quantidade de movimentacoes incorreta.';

    END IF;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.perdas
        WHERE movimentacao_id = v_perda
            AND motivo = 'AVARIA'
            AND custo_estimado = 25
    )
    THEN

        RAISE EXCEPTION
            'TESTE 13 FALHOU: registro de perda inconsistente.';

    END IF;


    RAISE NOTICE
        'TESTE 13 APROVADO: saldo final preservado em 75 kg.';


    -- ========================================================
    -- RESULTADO FINAL
    -- ========================================================

    RAISE NOTICE
        'TODOS OS 13 TESTES DE ESTOQUE FORAM APROVADOS.';

END;
$$;

ROLLBACK;
