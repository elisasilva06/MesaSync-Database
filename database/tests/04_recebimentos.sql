
-- ============================================================
-- MesaSync Database
-- Teste 04 - Recebimentos e controle de entregas
--
-- Responsabilidade:
-- Validar recebimentos avulsos, entradas automaticas,
-- entregas parciais e integridade dos pedidos de compra.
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
    v_conversao BIGINT;

    v_fornecedor BIGINT;
    v_oferta BIGINT;

    v_lote_avulso BIGINT;
    v_lote_compra BIGINT;

    v_recebimento BIGINT;
    v_recebimento_parcial BIGINT;
    v_recebimento_excedente BIGINT;
    v_recebimento_final BIGINT;

    v_metodo BIGINT;
    v_execucao BIGINT;
    v_lista BIGINT;
    v_lista_item BIGINT;
    v_decisao BIGINT;

    v_compra BIGINT;
    v_compra_item BIGINT;

    v_status VARCHAR(25);
    v_hoje DATE;

BEGIN

    -- ========================================================
    -- PREPARACAO DOS DADOS TEMPORARIOS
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
        'Usuario teste recebimentos',
        'recebimentos@example.invalid',
        'HASH_FICTICIO_TESTE'
    )
    RETURNING id INTO v_usuario;


    INSERT INTO mesasync.categorias (nome)
    VALUES ('CATEGORIA_TESTE_RECEBIMENTOS')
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
        'TESTE_RECEBIMENTO_01',
        'Arroz teste',
        FALSE
    )
    RETURNING id INTO v_produto;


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
        'Conversao direta para kg'
    )
    RETURNING id INTO v_conversao;


    INSERT INTO mesasync.fornecedores (nome)
    VALUES ('FORNECEDOR_TESTE_RECEBIMENTOS')
    RETURNING id INTO v_fornecedor;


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


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote
    )
    VALUES (
        v_produto,
        'LOTE_AVULSO_TESTE'
    )
    RETURNING id INTO v_lote_avulso;


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote
    )
    VALUES (
        v_produto,
        'LOTE_COMPRA_TESTE'
    )
    RETURNING id INTO v_lote_compra;


    INSERT INTO mesasync.recebimentos (
        fornecedor_id,
        registrado_por
    )
    VALUES (
        v_fornecedor,
        v_usuario
    )
    RETURNING id INTO v_recebimento;


    -- ========================================================
    -- TESTE 1 - RECEBIMENTO VAZIO
    -- ========================================================

    BEGIN

        PERFORM mesasync.fn_confirmar_recebimento(
            v_recebimento
        );

        RAISE EXCEPTION
            'TESTE 1 FALHOU: recebimento vazio confirmado.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'Nao e permitido confirmar um recebimento sem itens%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 1 APROVADO: recebimento vazio bloqueado.';

    END;


    -- ========================================================
    -- TESTE 2 - RECEBIMENTO EM RASCUNHO
    -- ========================================================

    INSERT INTO mesasync.recebimento_itens (
        recebimento_id,
        produto_id,
        lote_id,
        conversao_produto_id,
        quantidade_original,
        fator_conversao_aplicado
    )
    VALUES (
        v_recebimento,
        v_produto,
        v_lote_avulso,
        v_conversao,
        20,
        1
    );


    IF mesasync.fn_saldo_lote(v_lote_avulso)
        IS DISTINCT FROM 0::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 2 FALHOU: rascunho alterou o estoque.';

    END IF;


    RAISE NOTICE
        'TESTE 2 APROVADO: rascunho nao altera o estoque.';


    -- ========================================================
    -- TESTE 3 - RECEBIMENTO AVULSO CONFIRMADO
    -- ========================================================

    PERFORM mesasync.fn_confirmar_recebimento(
        v_recebimento
    );


    IF mesasync.fn_saldo_lote(v_lote_avulso)
        IS DISTINCT FROM 20::NUMERIC
    THEN

        RAISE EXCEPTION
            'TESTE 3 FALHOU: entrada automatica incorreta.';

    END IF;


    RAISE NOTICE
        'TESTE 3 APROVADO: entrada automatica de 20 kg.';


    -- ========================================================
    -- TESTE 4 - CONFIRMACAO DUPLICADA
    -- ========================================================

    BEGIN

        PERFORM mesasync.fn_confirmar_recebimento(
            v_recebimento
        );

        RAISE EXCEPTION
            'TESTE 4 FALHOU: confirmacao duplicada.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 4 APROVADO: confirmacao duplicada bloqueada.';

    END;


    -- ========================================================
    -- TESTE 5 - ALTERACAO DE ITEM CONFIRMADO
    -- ========================================================

    BEGIN

        UPDATE mesasync.recebimento_itens

        SET quantidade_original = 999

        WHERE recebimento_id = v_recebimento;

        RAISE EXCEPTION
            'TESTE 5 FALHOU: item confirmado alterado.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 5 APROVADO: item confirmado protegido.';

    END;


    -- ========================================================
    -- TESTE 6 - EXCLUSAO DE RECEBIMENTO CONFIRMADO
    -- ========================================================

    BEGIN

        DELETE FROM mesasync.recebimentos

        WHERE id = v_recebimento;

        RAISE EXCEPTION
            'TESTE 6 FALHOU: recebimento confirmado excluido.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 6 APROVADO: exclusao bloqueada.';

    END;


    -- ========================================================
    -- PREPARACAO DA PREVISAO E SUGESTAO DE COMPRA
    -- ========================================================

    -- Isola os produtos do teste.
    -- Todas as alteracoes serao desfeitas pelo ROLLBACK.

    UPDATE mesasync.produtos

    SET ativo = FALSE

    WHERE id <> v_produto
        AND ativo = TRUE;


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


    INSERT INTO mesasync.metodos_previsao (
        nome,
        versao
    )
    VALUES (
        'METODO_TESTE_RECEBIMENTOS',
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


    v_lista := mesasync.fn_gerar_lista_compras(
        v_execucao,
        v_usuario
    );


    SELECT id
    INTO STRICT v_lista_item
    FROM mesasync.lista_compra_itens
    WHERE lista_compra_id = v_lista
        AND produto_id = v_produto;


    -- Demanda: 105 kg.
    -- Estoque disponivel: 20 kg.
    -- Estoque de seguranca: 10 kg.
    -- Necessidade: 95 kg.
    -- Multiplo: 10 kg.
    -- Sugestao esperada: 100 kg.

    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.lista_compra_itens

        WHERE id = v_lista_item
            AND quantidade_sugerida = 100

    )
    THEN

        RAISE EXCEPTION
            'Preparacao falhou: sugestao esperada de 100 kg.';

    END IF;


    v_decisao :=
        mesasync.fn_registrar_decisao_compra(
            v_lista_item,
            v_usuario,
            'APROVADA'
        );


    -- ========================================================
    -- TESTE 7 - PEDIDO DE COMPRA
    -- ========================================================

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
        'PEDIDO-TESTE-04',
        v_hoje,
        v_hoje + 3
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
        v_lista_item,
        v_decisao,
        'APROVADA',
        v_produto,
        v_oferta,
        v_conversao,
        100,
        1,
        5
    )
    RETURNING id INTO v_compra_item;


    UPDATE mesasync.compras

    SET status = 'SOLICITADA'

    WHERE id = v_compra;


    UPDATE mesasync.compras

    SET status = 'CONFIRMADA'

    WHERE id = v_compra;


    IF NOT EXISTS (

        SELECT 1
        FROM mesasync.compras

        WHERE id = v_compra
            AND status = 'CONFIRMADA'

    )
    OR NOT EXISTS (

        SELECT 1
        FROM mesasync.compra_itens

        WHERE id = v_compra_item
            AND quantidade_base = 100
            AND valor_total = 500

    )
    THEN

        RAISE EXCEPTION
            'TESTE 7 FALHOU: pedido incorreto.';

    END IF;


    RAISE NOTICE
        'TESTE 7 APROVADO: pedido de 100 kg confirmado.';


    -- ========================================================
    -- TESTE 8 - PRIMEIRA ENTREGA PARCIAL
    -- ========================================================

    INSERT INTO mesasync.recebimentos (
        fornecedor_id,
        registrado_por,
        compra_id
    )
    VALUES (
        v_fornecedor,
        v_usuario,
        v_compra
    )
    RETURNING id INTO v_recebimento_parcial;


    INSERT INTO mesasync.recebimento_itens (
        recebimento_id,
        produto_id,
        lote_id,
        conversao_produto_id,
        quantidade_original,
        fator_conversao_aplicado,
        compra_id,
        compra_item_id
    )
    VALUES (
        v_recebimento_parcial,
        v_produto,
        v_lote_compra,
        v_conversao,
        60,
        1,
        v_compra,
        v_compra_item
    );


    PERFORM mesasync.fn_confirmar_recebimento(
        v_recebimento_parcial
    );


    SELECT status
    INTO STRICT v_status
    FROM mesasync.compras
    WHERE id = v_compra;


    IF v_status <> 'RECEBIDA_PARCIAL'

       OR mesasync.fn_quantidade_recebida(
           v_compra_item
       ) IS DISTINCT FROM 60::NUMERIC

       OR mesasync.fn_saldo_lote(
           v_lote_compra
       ) IS DISTINCT FROM 60::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 8 FALHOU: recebimento parcial incorreto.';

    END IF;


    RAISE NOTICE
        'TESTE 8 APROVADO: 60 kg recebidos; faltam 40 kg.';


    -- ========================================================
    -- TESTE 9 - ENTREGA SUPERIOR AO PEDIDO
    -- ========================================================

    BEGIN

        INSERT INTO mesasync.recebimentos (
            fornecedor_id,
            registrado_por,
            compra_id
        )
        VALUES (
            v_fornecedor,
            v_usuario,
            v_compra
        )
        RETURNING id INTO v_recebimento_excedente;


        INSERT INTO mesasync.recebimento_itens (
            recebimento_id,
            produto_id,
            lote_id,
            conversao_produto_id,
            quantidade_original,
            fator_conversao_aplicado,
            compra_id,
            compra_item_id
        )
        VALUES (
            v_recebimento_excedente,
            v_produto,
            v_lote_compra,
            v_conversao,
            50,
            1,
            v_compra,
            v_compra_item
        );


        PERFORM mesasync.fn_confirmar_recebimento(
            v_recebimento_excedente
        );


        RAISE EXCEPTION
            'TESTE 9 FALHOU: recebimento excedente permitido.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'A quantidade recebida ultrapassa%'
            THEN
                RAISE;
            END IF;


            RAISE NOTICE
                'TESTE 9 APROVADO: entrega excedente bloqueada.';

    END;


    IF mesasync.fn_saldo_lote(v_lote_compra)
        IS DISTINCT FROM 60::NUMERIC

       OR mesasync.fn_quantidade_recebida(
           v_compra_item
       ) IS DISTINCT FROM 60::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 9 FALHOU: saldo alterado apos erro.';

    END IF;


    -- ========================================================
    -- TESTE 10 - ENTREGA FINAL
    -- ========================================================

    INSERT INTO mesasync.recebimentos (
        fornecedor_id,
        registrado_por,
        compra_id
    )
    VALUES (
        v_fornecedor,
        v_usuario,
        v_compra
    )
    RETURNING id INTO v_recebimento_final;


    INSERT INTO mesasync.recebimento_itens (
        recebimento_id,
        produto_id,
        lote_id,
        conversao_produto_id,
        quantidade_original,
        fator_conversao_aplicado,
        compra_id,
        compra_item_id
    )
    VALUES (
        v_recebimento_final,
        v_produto,
        v_lote_compra,
        v_conversao,
        40,
        1,
        v_compra,
        v_compra_item
    );


    PERFORM mesasync.fn_confirmar_recebimento(
        v_recebimento_final
    );


    SELECT status
    INTO STRICT v_status
    FROM mesasync.compras
    WHERE id = v_compra;


    IF v_status <> 'RECEBIDA'

       OR mesasync.fn_quantidade_recebida(
           v_compra_item
       ) IS DISTINCT FROM 100::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 10 FALHOU: pedido nao finalizado.';

    END IF;


    RAISE NOTICE
        'TESTE 10 APROVADO: pedido integralmente recebido.';


    -- ========================================================
    -- TESTE 11 - CONSISTENCIA DAS MOVIMENTACOES
    -- ========================================================

    IF mesasync.fn_saldo_lote(
        v_lote_avulso
    ) IS DISTINCT FROM 20::NUMERIC

       OR mesasync.fn_saldo_lote(
           v_lote_compra
       ) IS DISTINCT FROM 100::NUMERIC

       OR mesasync.fn_saldo_produto(
           v_produto
       ) IS DISTINCT FROM 120::NUMERIC

    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: saldo final incorreto.';

    END IF;


    IF (

        SELECT COUNT(*)

        FROM mesasync.movimentacoes_estoque

        WHERE produto_id = v_produto
            AND tipo = 'RECEBIMENTO'

    ) <> 3

    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: movimentacoes duplicadas ou ausentes.';

    END IF;


    IF EXISTS (

        SELECT 1

        FROM mesasync.vw_compras_pendentes

        WHERE compra_id = v_compra

    )
    THEN

        RAISE EXCEPTION
            'TESTE 11 FALHOU: pedido concluido ainda pendente.';

    END IF;


    RAISE NOTICE
        'TESTE 11 APROVADO: saldo final de 120 kg e tres entradas.';


    -- ========================================================
    -- TESTE 12 - CANCELAMENTO DE PEDIDO RECEBIDO
    -- ========================================================

    BEGIN

        UPDATE mesasync.compras

        SET status = 'CANCELADA'

        WHERE id = v_compra;


        RAISE EXCEPTION
            'TESTE 12 FALHOU: pedido recebido cancelado.';

    EXCEPTION

        WHEN check_violation OR SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 12 APROVADO: cancelamento bloqueado.';

    END;


    -- ========================================================
    -- RESULTADO FINAL
    -- ========================================================

    RAISE NOTICE
        'TODOS OS 12 TESTES DE RECEBIMENTOS FORAM APROVADOS.';

END;
$$;

ROLLBACK;
