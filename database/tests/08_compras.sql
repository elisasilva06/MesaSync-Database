
-- ============================================================
-- MesaSync Database
-- Teste 08 - Planejamento e decisoes de compra
--
-- Responsabilidade:
-- Validar sugestoes de reposicao, memorias de calculo,
-- decisoes do gestor e limites de compras autorizadas.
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

    v_metodo BIGINT;
    v_execucao BIGINT;

    v_lista BIGINT;
    v_item BIGINT;

    v_decisao_original BIGINT;
    v_decisao_alterada BIGINT;
    v_decisao_rejeitada BIGINT;

    v_fornecedor BIGINT;
    v_conversao BIGINT;
    v_oferta BIGINT;

    v_compra BIGINT;
    v_compra_adicional BIGINT;
    v_compra_item BIGINT;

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
        'Usuario teste compras',
        'compras@example.invalid',
        'HASH_FICTICIO_TESTE'
    )
    RETURNING id INTO v_usuario;


    INSERT INTO mesasync.categorias (nome)
    VALUES ('CATEGORIA_TESTE_COMPRAS')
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
        'TESTE_COMPRAS_01',
        'Arroz teste compras',
        FALSE
    )
    RETURNING id INTO v_produto;


    -- Isola o produto utilizado no teste.
    -- As alteracoes serao desfeitas pelo ROLLBACK.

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


    INSERT INTO mesasync.lotes (
        produto_id,
        codigo_lote
    )
    VALUES (
        v_produto,
        'LOTE_TESTE_COMPRAS'
    )
    RETURNING id INTO v_lote;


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
        40
    );


    -- ========================================================
    -- PREPARACAO DA PREVISAO DE DEMANDA
    -- ========================================================

    INSERT INTO mesasync.metodos_previsao (
        nome,
        versao,
        descricao
    )
    VALUES (
        'METODO_TESTE_COMPRAS',
        '1.0',
        'Metodo ficticio para teste de planejamento'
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
    -- TESTE 1 - GERACAO DA LISTA DE COMPRAS
    -- ========================================================

    v_lista := mesasync.fn_gerar_lista_compras(
        v_execucao,
        v_usuario
    );


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.listas_compras
        WHERE id = v_lista
            AND execucao_previsao_id = v_execucao
            AND horizonte_dias = 7
            AND status = 'EM_ANALISE'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 1 FALHOU: lista de compras incorreta.';
    END IF;


    SELECT id
    INTO STRICT v_item
    FROM mesasync.lista_compra_itens
    WHERE lista_compra_id = v_lista
        AND produto_id = v_produto;


    RAISE NOTICE
        'TESTE 1 APROVADO: lista de compras gerada.';


    -- ========================================================
    -- TESTE 2 - NECESSIDADE LIQUIDA
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.memorias_calculo_compra
        WHERE lista_compra_item_id = v_item
            AND demanda_prevista = 105
            AND estoque_disponivel = 40
            AND estoque_seguranca = 10
            AND entradas_pendentes = 0
            AND multiplo_compra = 10
            AND necessidade_liquida = 75
    )
    THEN
        RAISE EXCEPTION
            'TESTE 2 FALHOU: necessidade liquida incorreta.';
    END IF;


    RAISE NOTICE
        'TESTE 2 APROVADO: necessidade liquida de 75 kg.';


    -- ========================================================
    -- TESTE 3 - ARREDONDAMENTO DA QUANTIDADE
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.lista_compra_itens
        WHERE id = v_item
            AND quantidade_sugerida = 80
    )
    OR NOT EXISTS (
        SELECT 1
        FROM mesasync.memorias_calculo_compra
        WHERE lista_compra_item_id = v_item
            AND quantidade_calculada = 80
    )
    THEN
        RAISE EXCEPTION
            'TESTE 3 FALHOU: quantidade sugerida incorreta.';
    END IF;


    RAISE NOTICE
        'TESTE 3 APROVADO: sugestao arredondada para 80 kg.';


    -- ========================================================
    -- TESTE 4 - RISCO DE RUPTURA
    -- ========================================================

    -- Estoque inicial: 40 kg.
    -- Demanda diaria: 15 kg.
    -- Terceiro dia: demanda acumulada de 45 kg.
    -- Ruptura prevista antes do prazo de reposicao.

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.lista_compra_itens
        WHERE id = v_item
            AND risco_ruptura = 'CRITICO'
            AND prioridade = 'URGENTE'
            AND data_estimada_ruptura = v_hoje + 2
    )
    THEN
        RAISE EXCEPTION
            'TESTE 4 FALHOU: risco de ruptura incorreto.';
    END IF;


    RAISE NOTICE
        'TESTE 4 APROVADO: risco critico identificado.';


    -- ========================================================
    -- TESTE 5 - APROVACAO DA SUGESTAO
    -- ========================================================

    v_decisao_original :=
        mesasync.fn_registrar_decisao_compra(
            v_item,
            v_usuario,
            'APROVADA'
        );


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.decisoes_compra
        WHERE id = v_decisao_original
            AND tipo_decisao = 'APROVADA'
            AND quantidade_aprovada = 80
            AND quantidade_sugerida_original = 80
            AND usuario_id = v_usuario
    )
    THEN
        RAISE EXCEPTION
            'TESTE 5 FALHOU: aprovacao incorreta.';
    END IF;


    RAISE NOTICE
        'TESTE 5 APROVADO: compra de 80 kg autorizada.';


    -- ========================================================
    -- TESTE 6 - ALTERACAO SEM JUSTIFICATIVA
    -- ========================================================

    BEGIN

        PERFORM mesasync.fn_registrar_decisao_compra(
            v_item,
            v_usuario,
            'ALTERADA',
            60,
            NULL
        );

        RAISE EXCEPTION
            'TESTE 6 FALHOU: alteracao sem justificativa.';

    EXCEPTION

        WHEN check_violation THEN

            RAISE NOTICE
                'TESTE 6 APROVADO: justificativa obrigatoria.';

    END;


    -- ========================================================
    -- TESTE 7 - ALTERACAO COM JUSTIFICATIVA
    -- ========================================================

    v_decisao_alterada :=
        mesasync.fn_registrar_decisao_compra(
            v_item,
            v_usuario,
            'ALTERADA',
            60,
            'Limitacao de armazenamento'
        );


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.decisoes_compra
        WHERE id = v_decisao_alterada
            AND tipo_decisao = 'ALTERADA'
            AND quantidade_aprovada = 60
            AND quantidade_sugerida_original = 80
            AND justificativa = 'Limitacao de armazenamento'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 7 FALHOU: alteracao incorreta.';
    END IF;


    IF mesasync.fn_decisao_vigente(v_item)
        IS DISTINCT FROM v_decisao_alterada
    THEN
        RAISE EXCEPTION
            'TESTE 7 FALHOU: decisao vigente incorreta.';
    END IF;


    RAISE NOTICE
        'TESTE 7 APROVADO: quantidade alterada para 60 kg.';


    -- ========================================================
    -- TESTE 8 - PRESERVACAO DO HISTORICO
    -- ========================================================

    IF (
        SELECT COUNT(*)
        FROM mesasync.decisoes_compra
        WHERE lista_compra_item_id = v_item
    ) <> 2
    THEN
        RAISE EXCEPTION
            'TESTE 8 FALHOU: historico de decisoes incorreto.';
    END IF;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.decisoes_compra
        WHERE id = v_decisao_original
            AND quantidade_aprovada = 80
    )
    THEN
        RAISE EXCEPTION
            'TESTE 8 FALHOU: decisao original perdida.';
    END IF;


    RAISE NOTICE
        'TESTE 8 APROVADO: duas decisoes preservadas.';


    -- ========================================================
    -- TESTE 9 - PROTECAO DA SUGESTAO ORIGINAL
    -- ========================================================

    BEGIN

        UPDATE mesasync.lista_compra_itens
        SET quantidade_sugerida = 999
        WHERE id = v_item;

        RAISE EXCEPTION
            'TESTE 9 FALHOU: sugestao original alterada.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 9 APROVADO: sugestao original protegida.';

    END;


    -- ========================================================
    -- TESTE 10 - PROTECAO DA MEMORIA DE CALCULO
    -- ========================================================

    BEGIN

        UPDATE mesasync.memorias_calculo_compra
        SET demanda_prevista = 999
        WHERE lista_compra_item_id = v_item;

        RAISE EXCEPTION
            'TESTE 10 FALHOU: memoria de calculo alterada.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 10 APROVADO: memoria de calculo protegida.';

    END;


    -- ========================================================
    -- PREPARACAO DO FORNECEDOR E PEDIDOS
    -- ========================================================

    INSERT INTO mesasync.fornecedores (
        nome
    )
    VALUES (
        'FORNECEDOR_TESTE_COMPRAS'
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
        'Conversao direta para kg'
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
        'PEDIDO-TESTE-08',
        v_hoje,
        v_hoje + 3
    )
    RETURNING id INTO v_compra;


    -- ========================================================
    -- TESTE 11 - UTILIZACAO DE DECISAO ANTIGA
    -- ========================================================

    BEGIN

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
            v_decisao_original,
            'APROVADA',
            v_produto,
            v_oferta,
            v_conversao,
            40,
            1,
            5
        );

        RAISE EXCEPTION
            'TESTE 11 FALHOU: decisao antiga utilizada.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'A compra deve utilizar a decisao vigente%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 11 APROVADO: decisao antiga bloqueada.';

    END;


    -- ========================================================
    -- TESTE 12 - COMPRA ACIMA DA AUTORIZACAO
    -- ========================================================

    BEGIN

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
            v_decisao_alterada,
            'ALTERADA',
            v_produto,
            v_oferta,
            v_conversao,
            80,
            1,
            5
        );

        RAISE EXCEPTION
            'TESTE 12 FALHOU: compra acima da autorizacao.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'A quantidade comprada ultrapassa%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 12 APROVADO: compra de 80 kg bloqueada.';

    END;


    -- ========================================================
    -- TESTE 13 - COMPRA DENTRO DA AUTORIZACAO
    -- ========================================================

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
        v_decisao_alterada,
        'ALTERADA',
        v_produto,
        v_oferta,
        v_conversao,
        40,
        1,
        5
    )
    RETURNING id INTO v_compra_item;


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.compra_itens
        WHERE id = v_compra_item
            AND quantidade_base = 40
            AND valor_total = 200
    )
    THEN
        RAISE EXCEPTION
            'TESTE 13 FALHOU: item de compra incorreto.';
    END IF;


    -- Criar um pedido nao deve alterar o estoque fisico.

    IF mesasync.fn_saldo_produto(v_produto)
        IS DISTINCT FROM 40::NUMERIC
    THEN
        RAISE EXCEPTION
            'TESTE 13 FALHOU: pedido alterou o estoque.';
    END IF;


    RAISE NOTICE
        'TESTE 13 APROVADO: pedido de 40 kg no valor de R$ 200.';


    -- ========================================================
    -- TESTE 14 - LIMITE ACUMULADO ENTRE PEDIDOS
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
        'PEDIDO-ADICIONAL-TESTE-08',
        v_hoje,
        v_hoje + 3
    )
    RETURNING id INTO v_compra_adicional;


    -- Ja existem 40 kg comprometidos.
    -- Restam apenas 20 kg autorizados.

    BEGIN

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
            v_compra_adicional,
            v_fornecedor,
            v_item,
            v_decisao_alterada,
            'ALTERADA',
            v_produto,
            v_oferta,
            v_conversao,
            30,
            1,
            5
        );

        RAISE EXCEPTION
            'TESTE 14 FALHOU: limite acumulado ultrapassado.';

    EXCEPTION

        WHEN check_violation THEN

            IF SQLERRM NOT LIKE
                'A quantidade comprada ultrapassa%'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 14 APROVADO: segundo pedido excedente bloqueado.';

    END;


    IF EXISTS (
        SELECT 1
        FROM mesasync.compra_itens
        WHERE compra_id = v_compra_adicional
    )
    THEN
        RAISE EXCEPTION
            'TESTE 14 FALHOU: item invalido permaneceu registrado.';
    END IF;


    -- ========================================================
    -- TESTE 15 - NOVA DECISAO COM PEDIDO VINCULADO
    -- ========================================================

    BEGIN

        PERFORM mesasync.fn_registrar_decisao_compra(
            v_item,
            v_usuario,
            'REJEITADA',
            NULL,
            'Tentativa de rejeicao com pedido existente'
        );

        RAISE EXCEPTION
            'TESTE 15 FALHOU: decisao alterada com pedido ativo.';

    EXCEPTION

        WHEN SQLSTATE '55000' THEN

            RAISE NOTICE
                'TESTE 15 APROVADO: decisao protegida por pedido vinculado.';

    END;


    -- ========================================================
    -- TESTE 16 - CANCELAMENTO E REJEICAO
    -- ========================================================

    UPDATE mesasync.compras
    SET status = 'CANCELADA'
    WHERE id IN (
        v_compra,
        v_compra_adicional
    );


    v_decisao_rejeitada :=
        mesasync.fn_registrar_decisao_compra(
            v_item,
            v_usuario,
            'REJEITADA',
            NULL,
            'Compra suspensa apos cancelamento dos pedidos'
        );


    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.decisoes_compra
        WHERE id = v_decisao_rejeitada
            AND tipo_decisao = 'REJEITADA'
            AND quantidade_aprovada = 0
            AND quantidade_sugerida_original = 80
    )
    THEN
        RAISE EXCEPTION
            'TESTE 16 FALHOU: rejeicao incorreta.';
    END IF;


    IF mesasync.fn_decisao_vigente(v_item)
        IS DISTINCT FROM v_decisao_rejeitada
    THEN
        RAISE EXCEPTION
            'TESTE 16 FALHOU: rejeicao nao vigente.';
    END IF;


    RAISE NOTICE
        'TESTE 16 APROVADO: rejeicao apos cancelamento.';


    -- ========================================================
    -- TESTE 17 - CONSISTENCIA FINAL DAS VIEWS
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.vw_sugestoes_compras
        WHERE lista_compra_item_id = v_item
            AND demanda_prevista = 105
            AND estoque_disponivel = 40
            AND necessidade_liquida = 75
            AND quantidade_sugerida = 80
            AND quantidade_aprovada = 0
            AND status_decisao = 'REJEITADA'
            AND decisao_id = v_decisao_rejeitada
    )
    THEN
        RAISE EXCEPTION
            'TESTE 17 FALHOU: view de sugestoes inconsistente.';
    END IF;


    IF (
        SELECT COUNT(*)
        FROM mesasync.decisoes_compra
        WHERE lista_compra_item_id = v_item
    ) <> 3
    THEN
        RAISE EXCEPTION
            'TESTE 17 FALHOU: historico final incorreto.';
    END IF;


    IF EXISTS (
        SELECT 1
        FROM mesasync.vw_compras_pendentes
        WHERE compra_id IN (
            v_compra,
            v_compra_adicional
        )
    )
    THEN
        RAISE EXCEPTION
            'TESTE 17 FALHOU: compra cancelada listada como pendente.';
    END IF;


    IF mesasync.fn_saldo_produto(v_produto)
        IS DISTINCT FROM 40::NUMERIC
    THEN
        RAISE EXCEPTION
            'TESTE 17 FALHOU: estoque alterado sem recebimento.';
    END IF;


    RAISE NOTICE
        'TESTE 17 APROVADO: views, historico e estoque consistentes.';


    -- ========================================================
    -- RESULTADO FINAL
    -- ========================================================

    RAISE NOTICE
        'TODOS OS 17 TESTES DE COMPRAS FORAM APROVADOS.';

END;
$$;

ROLLBACK;
