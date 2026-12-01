
-- ============================================================
-- MesaSync Database
-- Teste 05 - Validade e estrategia FEFO
--
-- Responsabilidade:
-- Validar o controle de vencimentos, a disponibilidade
-- dos lotes e a prioridade de consumo por validade.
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

    v_lote_a BIGINT;
    v_lote_b BIGINT;
    v_lote_c BIGINT;

    v_movimentacao_perda BIGINT;
    v_ordem BIGINT[];

    v_hoje DATE;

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
        'Usuario teste FEFO',
        'fefo@example.invalid',
        'HASH_FICTICIO_TESTE'
    )
    RETURNING id INTO v_usuario;


    INSERT INTO mesasync.categorias (nome)
    VALUES ('CATEGORIA_TESTE_FEFO')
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
        'TESTE_FEFO_01',
        'Produto perecivel teste',
        TRUE
    )
    RETURNING id INTO v_produto;


    -- ========================================================
    -- TESTE 1 - VALIDADE OBRIGATORIA
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.lotes (
            produto_id,
            codigo_lote
        )
        VALUES (
            v_produto,
            'LOTE_SEM_VALIDADE'
        );


        RAISE EXCEPTION
            'TESTE 1 FALHOU: lote perecivel sem validade permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 1 APROVADO: validade obrigatoria.';

    END;


    -- ========================================================
    -- TESTE 2 - CADASTRO DOS LOTES
    -- ========================================================

    -- Lote B cadastrado primeiro para demonstrar que
    -- a ordem FEFO depende da validade, nao do cadastro.

    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote,
        data_fabricacao,
        data_validade
    )
    VALUES (
        v_produto,
        'LOTE_B_TESTE',
        v_hoje - 5,
        v_hoje + 5
    )
    RETURNING id INTO v_lote_b;


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote,
        data_fabricacao,
        data_validade
    )
    VALUES (
        v_produto,
        'LOTE_A_TESTE',
        v_hoje - 5,
        v_hoje + 2
    )
    RETURNING id INTO v_lote_a;


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote,
        data_fabricacao,
        data_validade
    )
    VALUES (
        v_produto,
        'LOTE_C_TESTE',
        v_hoje - 10,
        v_hoje - 1
    )
    RETURNING id INTO v_lote_c;


    -- Registra o inventario inicial dos tres lotes.
    -- O lote vencido representa estoque fisico existente
    -- que precisa ser identificado e descartado.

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
        v_lote_a,
        v_usuario,
        'ESTOQUE_INICIAL',
        'ENTRADA',
        10
    ),
    (
        v_produto,
        v_lote_b,
        v_usuario,
        'ESTOQUE_INICIAL',
        'ENTRADA',
        15
    ),
    (
        v_produto,
        v_lote_c,
        v_usuario,
        'ESTOQUE_INICIAL',
        'ENTRADA',
        5
    );


    IF (
        SELECT COUNT(*)
        FROM mesasync.lotes
        WHERE produto_id = v_produto
    ) <> 3
    THEN

        RAISE EXCEPTION
            'TESTE 2 FALHOU: quantidade de lotes incorreta.';

    END IF;


    RAISE NOTICE
        'TESTE 2 APROVADO: tres lotes cadastrados.';


    -- ========================================================
    -- TESTE 3 - ESTOQUE CONTABIL E DISPONIVEL
    -- ========================================================

    IF mesasync.fn_saldo_produto(
        v_produto
    ) IS DISTINCT FROM 30::NUMERIC

       OR mesasync.fn_saldo_disponivel_produto(
           v_produto,
           v_hoje
       ) IS DISTINCT FROM 25::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 3 FALHOU: estoque contabil ou disponivel incorreto.';

    END IF;


    RAISE NOTICE
        'TESTE 3 APROVADO: 30 kg contabilizados e 25 kg disponiveis.';


    -- ========================================================
    -- TESTE 4 - ORDENACAO FEFO
    -- ========================================================

    SELECT ARRAY_AGG(f.lote_id ORDER BY f.posicao)

    INTO v_ordem

    FROM mesasync.fn_lotes_fefo(
        v_produto,
        v_hoje
    ) WITH ORDINALITY AS f (
        lote_id,
        codigo_lote,
        data_validade,
        saldo_disponivel,
        posicao
    );


    IF v_ordem IS DISTINCT FROM
        ARRAY[v_lote_a, v_lote_b]
    THEN

        RAISE EXCEPTION
            'TESTE 4 FALHOU: ordem FEFO incorreta.';

    END IF;


    RAISE NOTICE
        'TESTE 4 APROVADO: lote A antes do lote B.';


    -- ========================================================
    -- TESTE 5 - CONSUMO DE LOTE VENCIDO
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
            v_lote_c,
            v_usuario,
            'CONSUMO',
            'SAIDA',
            2
        );


        RAISE EXCEPTION
            'TESTE 5 FALHOU: consumo de lote vencido permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 5 APROVADO: consumo de lote vencido bloqueado.';

    END;


    -- ========================================================
    -- TESTE 6 - CONSUMO FORA DA ORDEM FEFO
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
            v_lote_b,
            v_usuario,
            'CONSUMO',
            'SAIDA',
            2
        );


        RAISE EXCEPTION
            'TESTE 6 FALHOU: consumo fora da ordem FEFO permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 6 APROVADO: prioridade FEFO preservada.';

    END;


    -- ========================================================
    -- TESTE 7 - CONSUMO AUTOMATICO DISTRIBUIDO
    -- ========================================================

    PERFORM mesasync.fn_registrar_consumo_fefo(
        v_produto,
        v_usuario,
        18,
        'Consumo distribuido para teste'
    );


    IF mesasync.fn_saldo_lote(
        v_lote_a
    ) IS DISTINCT FROM 0::NUMERIC

       OR mesasync.fn_saldo_lote(
           v_lote_b
       ) IS DISTINCT FROM 7::NUMERIC

       OR mesasync.fn_saldo_lote(
           v_lote_c
       ) IS DISTINCT FROM 5::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 7 FALHOU: distribuicao do consumo incorreta.';

    END IF;


    IF NOT EXISTS (

        SELECT 1
        FROM mesasync.movimentacoes_estoque

        WHERE produto_id = v_produto
            AND lote_id = v_lote_a
            AND tipo = 'CONSUMO'
            AND quantidade = 10

    )
    OR NOT EXISTS (

        SELECT 1
        FROM mesasync.movimentacoes_estoque

        WHERE produto_id = v_produto
            AND lote_id = v_lote_b
            AND tipo = 'CONSUMO'
            AND quantidade = 8

    )
    THEN

        RAISE EXCEPTION
            'TESTE 7 FALHOU: movimentacoes FEFO incorretas.';

    END IF;


    RAISE NOTICE
        'TESTE 7 APROVADO: consumo de 10 kg do lote A e 8 kg do lote B.';


    -- ========================================================
    -- TESTE 8 - CONSUMO SUPERIOR AO DISPONIVEL
    -- ========================================================

    BEGIN

        PERFORM mesasync.fn_registrar_consumo_fefo(
            v_produto,
            v_usuario,
            10,
            'Tentativa de consumo acima do disponivel'
        );


        RAISE EXCEPTION
            'TESTE 8 FALHOU: consumo superior ao disponivel permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 8 APROVADO: consumo superior ao disponivel bloqueado.';

    END;


    IF mesasync.fn_saldo_disponivel_produto(
        v_produto,
        v_hoje
    ) IS DISTINCT FROM 7::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 8 FALHOU: saldo alterado apos operacao invalida.';

    END IF;


    -- ========================================================
    -- TESTE 9 - ALTERACAO DA VALIDADE
    -- ========================================================

    BEGIN

        UPDATE mesasync.lotes

        SET data_validade = v_hoje + 30

        WHERE id = v_lote_c;


        RAISE EXCEPTION
            'TESTE 9 FALHOU: validade historica alterada.';

    EXCEPTION

        WHEN SQLSTATE '55000' OR check_violation THEN

            RAISE NOTICE
                'TESTE 9 APROVADO: validade historica protegida.';

    END;


    IF NOT EXISTS (

        SELECT 1
        FROM mesasync.lotes

        WHERE id = v_lote_c
            AND data_validade = v_hoje - 1

    )
    THEN

        RAISE EXCEPTION
            'TESTE 9 FALHOU: validade original nao preservada.';

    END IF;


    -- ========================================================
    -- TESTE 10 - MONITORAMENTO DE VENCIMENTOS
    -- ========================================================

    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.vw_lotes_vencimento

        WHERE lote_id = v_lote_b

            AND dias_restantes = 5

            AND saldo_contabil = 7

            AND situacao_lote = 'PROXIMO_VENCIMENTO'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 10 FALHOU: lote proximo do vencimento ausente.';

    END IF;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.vw_lotes_vencimento

        WHERE lote_id = v_lote_c

            AND dias_restantes = -1

            AND saldo_contabil = 5

            AND saldo_disponivel = 0

            AND situacao_lote = 'VENCIDO'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 10 FALHOU: lote vencido nao identificado.';

    END IF;


    IF EXISTS (

        SELECT 1

        FROM mesasync.vw_lotes_vencimento

        WHERE lote_id = v_lote_a

    )
    THEN

        RAISE EXCEPTION
            'TESTE 10 FALHOU: lote vazio listado no alerta.';

    END IF;


    RAISE NOTICE
        'TESTE 10 APROVADO: alertas de validade consistentes.';


    -- ========================================================
    -- TESTE 11 - PERDA POR VENCIMENTO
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
        v_lote_c,
        v_usuario,
        'PERDA',
        'SAIDA',
        5
    )
    RETURNING id INTO v_movimentacao_perda;


    INSERT INTO mesasync.perdas (
        movimentacao_id,
        motivo,
        descricao,
        custo_estimado
    )
    VALUES (
        v_movimentacao_perda,
        'VENCIMENTO',
        'Descarte de produto vencido',
        30
    );


    IF mesasync.fn_saldo_lote(
        v_lote_c
    ) IS DISTINCT FROM 0::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: descarte nao atualizado no estoque.';

    END IF;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.perdas

        WHERE movimentacao_id = v_movimentacao_perda
            AND motivo = 'VENCIMENTO'

    )
    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: registro da perda ausente.';

    END IF;


    RAISE NOTICE
        'TESTE 11 APROVADO: descarte de 5 kg vencidos registrado.';


    -- ========================================================
    -- TESTE 12 - CONSISTENCIA FINAL
    -- ========================================================

    IF mesasync.fn_saldo_produto(
        v_produto
    ) IS DISTINCT FROM 7::NUMERIC

       OR mesasync.fn_saldo_disponivel_produto(
           v_produto,
           v_hoje
       ) IS DISTINCT FROM 7::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 12 FALHOU: saldo final incorreto.';

    END IF;


    IF (
        SELECT COUNT(*)
        FROM mesasync.movimentacoes_estoque
        WHERE produto_id = v_produto
    ) <> 6
    THEN

        RAISE EXCEPTION
            'TESTE 12 FALHOU: quantidade de movimentacoes incorreta.';

    END IF;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.vw_estoque_produtos

        WHERE produto_id = v_produto

            AND saldo_contabil = 7

            AND saldo_disponivel = 7

            AND saldo_vencido = 0

    )
    THEN

        RAISE EXCEPTION
            'TESTE 12 FALHOU: view de estoque inconsistente.';

    END IF;


    RAISE NOTICE
        'TESTE 12 APROVADO: saldo final de 7 kg.';


    -- ========================================================
    -- RESULTADO FINAL
    -- ========================================================

    RAISE NOTICE
        'TODOS OS 12 TESTES DE VALIDADE E FEFO FORAM APROVADOS.';

END;
$$;

ROLLBACK;
