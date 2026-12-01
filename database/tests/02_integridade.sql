
-- ============================================================
-- MesaSync Database
-- Teste 02 - Integridade dos dados
--
-- Responsabilidade:
-- Verificar restricoes de unicidade, relacionamentos,
-- validacoes numericas e atualizacao automatica.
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

    v_timestamp_anterior TIMESTAMPTZ;
    v_timestamp_atual TIMESTAMPTZ;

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
        'Usuario teste integridade',
        'integridade@example.invalid',
        'HASH_FICTICIO_TESTE'
    )
    RETURNING id INTO v_usuario;


    INSERT INTO mesasync.categorias (
        nome
    )
    VALUES (
        'CATEGORIA_TESTE_INTEGRIDADE'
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
        'TESTE_INTEGRIDADE_01',
        'Produto temporario',
        TRUE
    )
    RETURNING id INTO v_produto;


    -- ========================================================
    -- TESTE 1 - EMAIL DUPLICADO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.usuarios (
            perfil_id, nome, email, senha_hash
        )
        VALUES (
            v_perfil,
            'Usuario duplicado',
            'integridade@example.invalid',
            'HASH_TESTE'
        );

        RAISE EXCEPTION
            'TESTE 1 FALHOU: email duplicado permitido.';

    EXCEPTION

        WHEN unique_violation THEN

            RAISE NOTICE
                'TESTE 1 APROVADO: email duplicado bloqueado.';

    END;


    -- ========================================================
    -- TESTE 2 - EMAIL COM DIFERENCA DE CAPITALIZACAO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.usuarios (
            perfil_id, nome, email, senha_hash
        )
        VALUES (
            v_perfil,
            'Usuario duplicado',
            'INTEGRIDADE@EXAMPLE.INVALID',
            'HASH_TESTE'
        );

        RAISE EXCEPTION
            'TESTE 2 FALHOU: email equivalente permitido.';

    EXCEPTION

        WHEN unique_violation THEN

            RAISE NOTICE
                'TESTE 2 APROVADO: email equivalente bloqueado.';

    END;


    -- ========================================================
    -- TESTE 3 - PERFIL INEXISTENTE
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.usuarios (
            perfil_id, nome, email, senha_hash
        )
        VALUES (
            -1,
            'Usuario invalido',
            'perfil.invalido@example.invalid',
            'HASH_TESTE'
        );

        RAISE EXCEPTION
            'TESTE 3 FALHOU: perfil inexistente permitido.';

    EXCEPTION

        WHEN foreign_key_violation THEN

            RAISE NOTICE
                'TESTE 3 APROVADO: perfil inexistente bloqueado.';

    END;


    -- ========================================================
    -- TESTE 4 - CODIGO DE PRODUTO DUPLICADO
    -- ========================================================

    BEGIN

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
            'TESTE_INTEGRIDADE_01',
            'Produto duplicado',
            TRUE
        );

        RAISE EXCEPTION
            'TESTE 4 FALHOU: codigo duplicado permitido.';

    EXCEPTION

        WHEN unique_violation THEN

            RAISE NOTICE
                'TESTE 4 APROVADO: codigo duplicado bloqueado.';

    END;


    -- ========================================================
    -- TESTE 5 - UNIDADE DE MEDIDA INEXISTENTE
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.produtos (
            categoria_id,
            unidade_base_id,
            codigo,
            nome,
            controla_validade
        )
        VALUES (
            v_categoria,
            -1,
            'TESTE_UNIDADE_INVALIDA',
            'Produto invalido',
            FALSE
        );

        RAISE EXCEPTION
            'TESTE 5 FALHOU: unidade inexistente permitida.';

    EXCEPTION

        WHEN foreign_key_violation THEN

            RAISE NOTICE
                'TESTE 5 APROVADO: unidade inexistente bloqueada.';

    END;


    -- ========================================================
    -- TESTE 6 - FATOR DE CONVERSAO NEGATIVO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.conversoes_produto (
            produto_id,
            unidade_origem_id,
            fator_conversao,
            descricao
        )
        VALUES (
            v_produto,
            v_unidade,
            -5,
            'Conversao invalida'
        );

        RAISE EXCEPTION
            'TESTE 6 FALHOU: fator negativo permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 6 APROVADO: fator negativo bloqueado.';

    END;


    -- ========================================================
    -- TESTE 7 - FATOR DE CONVERSAO NaN
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.conversoes_produto (
            produto_id,
            unidade_origem_id,
            fator_conversao,
            descricao
        )
        VALUES (
            v_produto,
            v_unidade,
            'NaN'::NUMERIC,
            'Conversao invalida'
        );

        RAISE EXCEPTION
            'TESTE 7 FALHOU: NaN permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 7 APROVADO: NaN bloqueado.';

    END;


    -- ========================================================
    -- TESTE 8 - ESTOQUE DE SEGURANCA NEGATIVO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.parametros_compra (
            produto_id,
            estoque_seguranca,
            multiplo_compra,
            antecedencia_dias,
            atualizado_por
        )
        VALUES (
            v_produto,
            -10,
            5,
            3,
            v_usuario
        );

        RAISE EXCEPTION
            'TESTE 8 FALHOU: estoque de seguranca negativo.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 8 APROVADO: estoque de seguranca negativo bloqueado.';

    END;


    -- ========================================================
    -- TESTE 9 - MULTIPLO DE COMPRA IGUAL A ZERO
    -- ========================================================

    BEGIN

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
            0,
            3,
            v_usuario
        );

        RAISE EXCEPTION
            'TESTE 9 FALHOU: multiplo zero permitido.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 9 APROVADO: multiplo zero bloqueado.';

    END;


    -- ========================================================
    -- TESTE 10 - DATAS DE LOTE INCONSISTENTES
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.lotes (
            produto_id,
            codigo_lote,
            data_fabricacao,
            data_validade
        )
        VALUES (
            v_produto,
            'LOTE_INVALIDO',
            CURRENT_DATE,
            CURRENT_DATE - 1
        );

        RAISE EXCEPTION
            'TESTE 10 FALHOU: datas inconsistentes permitidas.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 10 APROVADO: datas inconsistentes bloqueadas.';

    END;


    -- ========================================================
    -- TESTE 11 - ATUALIZACAO AUTOMATICA DE TIMESTAMP
    -- ========================================================

    SELECT atualizado_em
    INTO STRICT v_timestamp_anterior
    FROM mesasync.produtos
    WHERE id = v_produto;


    PERFORM pg_sleep(0.1);


    UPDATE mesasync.produtos

    SET nome = 'Produto temporario atualizado'

    WHERE id = v_produto;


    SELECT atualizado_em
    INTO STRICT v_timestamp_atual
    FROM mesasync.produtos
    WHERE id = v_produto;


    IF v_timestamp_atual IS NULL
       OR v_timestamp_atual <= v_timestamp_anterior
    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: timestamp nao atualizado.';

    END IF;


    RAISE NOTICE
        'TESTE 11 APROVADO: timestamp atualizado automaticamente.';


    -- ========================================================
    -- RESULTADO FINAL
    -- ========================================================

    RAISE NOTICE
        'TODOS OS 11 TESTES DE INTEGRIDADE FORAM APROVADOS.';

END;
$$;

ROLLBACK;
