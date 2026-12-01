
-- ============================================================
-- MesaSync Database
-- Migracao: V10.6 - Sugestoes e decisoes de compra
--
-- Responsabilidade:
-- Gerar sugestoes de reposicao, preservar os calculos,
-- registrar decisoes e controlar as quantidades autorizadas.
-- ============================================================


-- ============================================================
-- 1. CONTROLE DE CONCORRENCIA DAS DECISOES
-- ============================================================

ALTER TABLE mesasync.lista_compra_itens
    ADD COLUMN versao_decisoes BIGINT NOT NULL DEFAULT 0;


-- ============================================================
-- 2. CALCULO DAS ENTREGAS PENDENTES
-- ============================================================

CREATE FUNCTION mesasync.fn_entradas_pendentes(
    p_produto_id BIGINT,
    p_data_limite DATE
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$

    SELECT COALESCE(

        SUM(
            GREATEST(
                0,
                ci.quantidade_base
                - mesasync.fn_quantidade_recebida(ci.id)
            )
        ),

        0
    )

    FROM mesasync.compra_itens AS ci

    JOIN mesasync.compras AS c
        ON c.id = ci.compra_id

    WHERE ci.produto_id = p_produto_id

        AND c.status IN (
            'CONFIRMADA',
            'RECEBIDA_PARCIAL'
        )

        AND c.previsao_entrega BETWEEN

            (
                CURRENT_TIMESTAMP
                AT TIME ZONE 'America/Fortaleza'
            )::DATE

            AND p_data_limite;

$$;


-- ============================================================
-- 3. ESTIMATIVA DA DATA DE RUPTURA
-- ============================================================

CREATE FUNCTION mesasync.fn_estimar_ruptura(
    p_execucao_id BIGINT,
    p_produto_id BIGINT
)
RETURNS DATE
LANGUAGE sql
STABLE
AS $$

    WITH demanda_acumulada AS (

        SELECT

            e.data_inicio_previsao
                + (p.dia_horizonte::INTEGER - 1)
                AS data_prevista,

            SUM(p.quantidade_prevista) OVER (
                ORDER BY p.dia_horizonte
                ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW
            ) AS consumo_acumulado

        FROM mesasync.previsoes_demanda AS p

        JOIN mesasync.execucoes_previsao AS e
            ON e.id = p.execucao_id

        WHERE p.execucao_id = p_execucao_id
            AND p.produto_id = p_produto_id
            AND e.status = 'CONCLUIDA'

    )

    SELECT MIN(d.data_prevista)

    FROM demanda_acumulada AS d

    WHERE d.consumo_acumulado >

        mesasync.fn_saldo_disponivel_produto(
            p_produto_id,
            d.data_prevista
        )

        + mesasync.fn_entradas_pendentes(
            p_produto_id,
            d.data_prevista
        );

$$;


-- ============================================================
-- 4. GERACAO DAS SUGESTOES DE COMPRA
-- ============================================================

CREATE FUNCTION mesasync.fn_gerar_lista_compras(
    p_execucao_id BIGINT,
    p_usuario_id BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE

    v_execucao mesasync.execucoes_previsao%ROWTYPE;

    v_lista_id BIGINT;
    v_item_id BIGINT;
    v_produto RECORD;

    v_demanda NUMERIC;
    v_estoque NUMERIC;
    v_pendentes NUMERIC;
    v_necessidade NUMERIC;
    v_sugestao NUMERIC;

    v_data_ruptura DATE;
    v_risco VARCHAR(20);
    v_prioridade VARCHAR(15);

    v_hoje DATE;

BEGIN

    v_hoje := (
        clock_timestamp()
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;


    -- Valida o usuario responsavel.

    IF NOT EXISTS (

        SELECT 1
        FROM mesasync.usuarios

        WHERE id = p_usuario_id
            AND ativo = TRUE

    )
    THEN

        RAISE EXCEPTION
            'Usuario inexistente ou inativo.'
            USING ERRCODE = '23514';

    END IF;


    -- Recupera exclusivamente previsoes concluidas.

    SELECT *

    INTO v_execucao

    FROM mesasync.execucoes_previsao

    WHERE id = p_execucao_id
        AND status = 'CONCLUIDA';


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'A lista exige uma previsao concluida.'
            USING ERRCODE = '23514';

    END IF;


    -- Impede utilizar horizontes ja iniciados
    -- em dias anteriores ao dia atual.

    IF v_execucao.data_inicio_previsao < v_hoje THEN

        RAISE EXCEPTION
            'A previsao utilizada esta desatualizada.'
            USING ERRCODE = '23514';

    END IF;


    -- Todos os produtos ativos abrangidos pela
    -- previsao precisam possuir parametros de compra.

    IF EXISTS (

        SELECT 1

        FROM mesasync.produtos AS p

        WHERE p.ativo = TRUE

            AND p.id = ANY(
                v_execucao.produtos_esperados
            )

            AND NOT EXISTS (

                SELECT 1

                FROM mesasync.parametros_compra AS pc

                WHERE pc.produto_id = p.id

            )

    )
    THEN

        RAISE EXCEPTION
            'Existem produtos sem parametros de compra.'
            USING ERRCODE = '23514';

    END IF;


    -- Cria o cabecalho da lista.

    INSERT INTO mesasync.listas_compras (
        execucao_previsao_id,
        gerado_por,
        horizonte_dias,
        status
    )
    VALUES (
        p_execucao_id,
        p_usuario_id,
        v_execucao.horizonte_dias,
        'RASCUNHO'
    )
    RETURNING id INTO v_lista_id;


    -- Processa os produtos contemplados pela previsao.

    FOR v_produto IN

        SELECT

            p.id AS produto_id,

            pc.estoque_seguranca,
            pc.multiplo_compra,
            pc.antecedencia_dias

        FROM mesasync.produtos AS p

        JOIN mesasync.parametros_compra AS pc
            ON pc.produto_id = p.id

        WHERE p.ativo = TRUE

            AND p.id = ANY(
                v_execucao.produtos_esperados
            )

        ORDER BY p.id

    LOOP

        -- Serializa operacoes de estoque do produto.

        UPDATE mesasync.produtos

        SET versao_estoque = versao_estoque + 1

        WHERE id = v_produto.produto_id;


        -- Demanda total prevista.

        SELECT SUM(quantidade_prevista)

        INTO v_demanda

        FROM mesasync.previsoes_demanda

        WHERE execucao_id = p_execucao_id

            AND produto_id =
                v_produto.produto_id;


        IF v_demanda IS NULL THEN

            RAISE EXCEPTION
                'Produto sem previsao de demanda.'
                USING ERRCODE = '23514';

        END IF;


        -- Saldo apto ao consumo.

        v_estoque :=
            mesasync.fn_saldo_disponivel_produto(
                v_produto.produto_id,
                v_hoje
            );


        -- Pedidos confirmados com entrega prevista.

        v_pendentes :=
            mesasync.fn_entradas_pendentes(
                v_produto.produto_id,
                v_execucao.data_fim_previsao
            );


        -- Necessidade liquida de reposicao.

        v_necessidade := GREATEST(

            0,

            v_demanda
            + v_produto.estoque_seguranca
            - v_estoque
            - v_pendentes

        );


        -- Ajuste ao multiplo de compra.

        v_sugestao := CEIL(

            v_necessidade
            / v_produto.multiplo_compra

        ) * v_produto.multiplo_compra;


        -- Estimativa preliminar de ruptura.

        v_data_ruptura :=
            mesasync.fn_estimar_ruptura(
                p_execucao_id,
                v_produto.produto_id
            );


        -- Classificacao preliminar do risco.

        IF v_data_ruptura IS NOT NULL

           AND v_data_ruptura <=
               v_hoje + v_produto.antecedencia_dias

        THEN

            v_risco := 'CRITICO';
            v_prioridade := 'URGENTE';


        ELSIF v_data_ruptura IS NOT NULL THEN

            v_risco := 'ALTO';
            v_prioridade := 'ALTA';


        ELSIF v_necessidade > 0 THEN

            v_risco := 'MEDIO';
            v_prioridade := 'NORMAL';


        ELSE

            v_risco := 'BAIXO';
            v_prioridade := 'BAIXA';

        END IF;


        -- Registra a sugestao original.

        INSERT INTO mesasync.lista_compra_itens (
            lista_compra_id,
            produto_id,
            quantidade_sugerida,
            risco_ruptura,
            data_estimada_ruptura,
            prioridade,
            justificativa
        )
        VALUES (
            v_lista_id,
            v_produto.produto_id,
            v_sugestao,
            v_risco,
            v_data_ruptura,
            v_prioridade,
            'Sugestao baseada na previsao, estoque e parametros de reposicao.'
        )
        RETURNING id INTO v_item_id;


        -- Preserva os valores utilizados no calculo.

        INSERT INTO mesasync.memorias_calculo_compra (
            lista_compra_item_id,
            demanda_prevista,
            estoque_disponivel,
            estoque_seguranca,
            entradas_pendentes,
            multiplo_compra,
            antecedencia_dias,
            necessidade_liquida,
            quantidade_calculada,
            versao_regra,
            detalhes_calculo
        )
        VALUES (
            v_item_id,
            v_demanda,
            v_estoque,
            v_produto.estoque_seguranca,
            v_pendentes,
            v_produto.multiplo_compra,
            v_produto.antecedencia_dias,
            v_necessidade,
            v_sugestao,
            '1.0',
            jsonb_build_object(
                'execucao_previsao_id',
                p_execucao_id,

                'horizonte_dias',
                v_execucao.horizonte_dias,

                'data_referencia',
                v_hoje,

                'data_fim_previsao',
                v_execucao.data_fim_previsao,

                'formula',
                'MAX(0, demanda + seguranca - estoque - pendentes)',

                'arredondamento',
                'CEIL(necessidade / multiplo) * multiplo',

                'risco_ruptura',
                v_risco,

                'data_estimada_ruptura',
                v_data_ruptura,

                'excedente_arredondamento',
                v_sugestao - v_necessidade
            )
        );

    END LOOP;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.lista_compra_itens

        WHERE lista_compra_id = v_lista_id

    )
    THEN

        RAISE EXCEPTION
            'Nao existem produtos elegiveis para a lista.'
            USING ERRCODE = '23514';

    END IF;


    UPDATE mesasync.listas_compras

    SET status = 'EM_ANALISE'

    WHERE id = v_lista_id;


    RETURN v_lista_id;

END;
$$;


-- ============================================================
-- 5. PROTECAO DAS SUGESTOES ORIGINAIS
-- ============================================================

CREATE FUNCTION mesasync.fn_proteger_sugestao()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF TG_OP = 'INSERT' THEN

        IF NOT EXISTS (

            SELECT 1

            FROM mesasync.listas_compras

            WHERE id = NEW.lista_compra_id
                AND status = 'RASCUNHO'

        )
        THEN

            RAISE EXCEPTION
                'Somente listas em rascunho podem receber sugestoes.'
                USING ERRCODE = '55000';

        END IF;

        RETURN NEW;

    END IF;


    IF TG_OP = 'DELETE' THEN

        RAISE EXCEPTION
            'Sugestoes de compra nao podem ser excluidas.'
            USING ERRCODE = '55000';

    END IF;


    -- Permite apenas a atualizacao da versao
    -- utilizada no controle de concorrencia.

    IF (

        to_jsonb(NEW) - 'versao_decisoes'

    ) IS DISTINCT FROM (

        to_jsonb(OLD) - 'versao_decisoes'

    )
    THEN

        RAISE EXCEPTION
            'A sugestao original nao pode ser modificada.'
            USING ERRCODE = '55000';

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_lista_itens_proteger
BEFORE INSERT OR UPDATE OR DELETE
ON mesasync.lista_compra_itens
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_proteger_sugestao();


CREATE TRIGGER trg_lista_itens_impedir_truncate
BEFORE TRUNCATE
ON mesasync.lista_compra_itens
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();


-- ============================================================
-- 6. CONSULTA DA DECISAO MAIS RECENTE
-- ============================================================

CREATE FUNCTION mesasync.fn_decisao_vigente(
    p_lista_item_id BIGINT
)
RETURNS BIGINT
LANGUAGE sql
STABLE
AS $$

    SELECT id

    FROM mesasync.decisoes_compra

    WHERE lista_compra_item_id = p_lista_item_id

    ORDER BY id DESC

    LIMIT 1;

$$;


-- ============================================================
-- 7. VALIDACAO DAS DECISOES DE COMPRA
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_decisao_compra()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_sugestao NUMERIC;
    v_lista_id BIGINT;
    v_status_lista VARCHAR(25);

BEGIN

    -- Serializa decisoes concorrentes do mesmo item.

    UPDATE mesasync.lista_compra_itens

    SET versao_decisoes = versao_decisoes + 1

    WHERE id = NEW.lista_compra_item_id

    RETURNING
        quantidade_sugerida,
        lista_compra_id

    INTO
        v_sugestao,
        v_lista_id;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Item de lista inexistente.'
            USING ERRCODE = '23503';

    END IF;


    SELECT status

    INTO v_status_lista

    FROM mesasync.listas_compras

    WHERE id = v_lista_id

    FOR SHARE;


    IF v_status_lista NOT IN (
        'EM_ANALISE',
        'ANALISADA'
    )
    THEN

        RAISE EXCEPTION
            'A lista nao esta disponivel para decisao.'
            USING ERRCODE = '23514';

    END IF;


    IF NOT EXISTS (

        SELECT 1

        FROM mesasync.usuarios

        WHERE id = NEW.usuario_id
            AND ativo = TRUE

    )
    THEN

        RAISE EXCEPTION
            'Usuario inexistente ou inativo.'
            USING ERRCODE = '23514';

    END IF;


    -- Impede alterar a autorizacao quando
    -- ja existe pedido nao cancelado.

    IF EXISTS (

        SELECT 1

        FROM mesasync.compra_itens AS ci

        JOIN mesasync.compras AS c
            ON c.id = ci.compra_id

        WHERE ci.lista_compra_item_id =
            NEW.lista_compra_item_id

            AND c.status <> 'CANCELADA'

    )
    THEN

        RAISE EXCEPTION
            'O item ja possui pedido de compra vinculado.'
            USING ERRCODE = '55000';

    END IF;


    -- Preserva a quantidade sugerida pelo sistema.

    NEW.quantidade_sugerida_original :=
        v_sugestao;

    NEW.decidido_em := clock_timestamp();


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_decisoes_validar
BEFORE INSERT
ON mesasync.decisoes_compra
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_decisao_compra();


-- ============================================================
-- 8. REGISTRO DAS DECISOES
-- ============================================================

CREATE FUNCTION mesasync.fn_registrar_decisao_compra(
    p_lista_item_id BIGINT,
    p_usuario_id BIGINT,
    p_tipo_decisao VARCHAR,
    p_quantidade NUMERIC DEFAULT NULL,
    p_justificativa TEXT DEFAULT NULL
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE

    v_sugestao NUMERIC;
    v_quantidade NUMERIC;
    v_decisao_id BIGINT;

BEGIN

    SELECT quantidade_sugerida

    INTO v_sugestao

    FROM mesasync.lista_compra_itens

    WHERE id = p_lista_item_id;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Item de lista inexistente.'
            USING ERRCODE = '23503';

    END IF;


    CASE p_tipo_decisao

        WHEN 'APROVADA' THEN
            v_quantidade := v_sugestao;

        WHEN 'REJEITADA' THEN
            v_quantidade := 0;

        WHEN 'ALTERADA' THEN
            v_quantidade := p_quantidade;

        ELSE

            RAISE EXCEPTION
                'Tipo de decisao invalido.'
                USING ERRCODE = '23514';

    END CASE;


    INSERT INTO mesasync.decisoes_compra (
        lista_compra_item_id,
        usuario_id,
        tipo_decisao,
        quantidade_aprovada,
        quantidade_sugerida_original,
        justificativa
    )
    VALUES (
        p_lista_item_id,
        p_usuario_id,
        p_tipo_decisao,
        v_quantidade,
        v_sugestao,
        p_justificativa
    )
    RETURNING id INTO v_decisao_id;


    RETURN v_decisao_id;

END;
$$;


-- ============================================================
-- 9. VALIDACAO DOS ITENS DE COMPRA
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_item_compra()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_status_compra VARCHAR(25);
    v_decisao_vigente BIGINT;
    v_quantidade_autorizada NUMERIC;
    v_quantidade_comprometida NUMERIC;
    v_quantidade_nova NUMERIC;

    v_fator NUMERIC;
    v_multiplo INTEGER;

BEGIN

    -- Itens somente podem ser modificados
    -- enquanto o pedido estiver em rascunho.

    IF TG_OP = 'DELETE' THEN

        UPDATE mesasync.compras

        SET versao_recebimentos =
            versao_recebimentos + 1

        WHERE id = OLD.compra_id
            AND status = 'RASCUNHO';


        IF NOT FOUND THEN

            RAISE EXCEPTION
                'Somente pedidos em rascunho podem ter itens excluidos.'
                USING ERRCODE = '55000';

        END IF;


        RETURN OLD;

    END IF;


    IF TG_OP = 'UPDATE' THEN

        IF NEW.compra_id IS DISTINCT FROM OLD.compra_id

           OR NEW.lista_compra_item_id IS DISTINCT FROM
               OLD.lista_compra_item_id

           OR NEW.decisao_compra_id IS DISTINCT FROM
               OLD.decisao_compra_id

        THEN

            RAISE EXCEPTION
                'A origem do item de compra nao pode ser alterada.'
                USING ERRCODE = '55000';

        END IF;

    END IF;


    UPDATE mesasync.compras

    SET versao_recebimentos =
        versao_recebimentos + 1

    WHERE id = NEW.compra_id

    RETURNING status
    INTO v_status_compra;


    IF NOT FOUND
       OR v_status_compra <> 'RASCUNHO'
    THEN

        RAISE EXCEPTION
            'Somente pedidos em rascunho podem receber alteracoes.'
            USING ERRCODE = '55000';

    END IF;


    -- Serializa compras sobre a mesma sugestao.

    UPDATE mesasync.lista_compra_itens

    SET versao_decisoes = versao_decisoes + 1

    WHERE id = NEW.lista_compra_item_id;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Sugestao de compra inexistente.'
            USING ERRCODE = '23503';

    END IF;


    v_decisao_vigente :=
        mesasync.fn_decisao_vigente(
            NEW.lista_compra_item_id
        );


    IF NEW.decisao_compra_id
        IS DISTINCT FROM v_decisao_vigente
    THEN

        RAISE EXCEPTION
            'A compra deve utilizar a decisao vigente.'
            USING ERRCODE = '23514';

    END IF;


    SELECT quantidade_aprovada

    INTO v_quantidade_autorizada

    FROM mesasync.decisoes_compra

    WHERE id = NEW.decisao_compra_id

        AND tipo_decisao IN (
            'APROVADA',
            'ALTERADA'
        );


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Nao existe autorizacao valida para a compra.'
            USING ERRCODE = '23514';

    END IF;


    -- Valida o fornecedor e a conversao comercial.

    SELECT

        cp.fator_conversao,
        fp.multiplo_embalagens

    INTO
        v_fator,
        v_multiplo

    FROM mesasync.fornecedor_produtos AS fp

    JOIN mesasync.conversoes_produto AS cp
        ON cp.id = fp.conversao_produto_id

    JOIN mesasync.fornecedores AS f
        ON f.id = fp.fornecedor_id

    WHERE fp.id = NEW.fornecedor_produto_id

        AND fp.produto_id = NEW.produto_id

        AND fp.fornecedor_id = NEW.fornecedor_id

        AND fp.conversao_produto_id =
            NEW.conversao_produto_id

        AND fp.ativo = TRUE

        AND cp.ativo = TRUE

        AND f.ativo = TRUE;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Oferta comercial inexistente ou inativa.'
            USING ERRCODE = '23514';

    END IF;


    IF NEW.fator_conversao_aplicado
        IS DISTINCT FROM v_fator
    THEN

        RAISE EXCEPTION
            'Fator de conversao comercial invalido.'
            USING ERRCODE = '23514';

    END IF;


    IF MOD(
        NEW.quantidade_embalagens,
        v_multiplo
    ) <> 0
    THEN

        RAISE EXCEPTION
            'Quantidade fora do multiplo comercial do fornecedor.'
            USING ERRCODE = '23514';

    END IF;


    -- Calcula a quantidade antes da geracao
    -- automatica da coluna quantidade_base.

    v_quantidade_nova := ROUND(

        NEW.quantidade_embalagens
        * NEW.fator_conversao_aplicado,

        6

    );


    -- Soma os pedidos existentes nao cancelados.

    SELECT COALESCE(
        SUM(ci.quantidade_base),
        0
    )

    INTO v_quantidade_comprometida

    FROM mesasync.compra_itens AS ci

    JOIN mesasync.compras AS c
        ON c.id = ci.compra_id

    WHERE ci.lista_compra_item_id =
        NEW.lista_compra_item_id

        AND c.status <> 'CANCELADA'

        AND ci.id IS DISTINCT FROM NEW.id;


    IF (

        v_quantidade_comprometida
        + v_quantidade_nova

    ) > v_quantidade_autorizada

    THEN

        RAISE EXCEPTION
            'A quantidade comprada ultrapassa a quantidade autorizada.'
            USING ERRCODE = '23514';

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_compra_itens_validar
BEFORE INSERT OR UPDATE OR DELETE
ON mesasync.compra_itens
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_item_compra();


-- ============================================================
-- 10. CONTROLE DO STATUS DOS PEDIDOS
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_status_compra()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_total BIGINT;
    v_completos BIGINT;
    v_recebidos BIGINT;

BEGIN

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'RASCUNHO' THEN

            RAISE EXCEPTION
                'Novos pedidos devem iniciar em RASCUNHO.'
                USING ERRCODE = '23514';

        END IF;

        RETURN NEW;

    END IF;


    IF TG_OP = 'DELETE' THEN

        IF OLD.status <> 'RASCUNHO' THEN

            RAISE EXCEPTION
                'Pedidos finalizados nao podem ser excluidos.'
                USING ERRCODE = '55000';

        END IF;

        RETURN OLD;

    END IF;


    IF OLD.status <> 'RASCUNHO'

       AND NEW.fornecedor_id IS DISTINCT FROM
           OLD.fornecedor_id

    THEN

        RAISE EXCEPTION
            'O fornecedor do pedido nao pode ser alterado.'
            USING ERRCODE = '55000';

    END IF;


    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;


    -- Controla as transicoes permitidas.

    IF NOT (

        (
            OLD.status = 'RASCUNHO'
            AND NEW.status IN (
                'SOLICITADA',
                'CANCELADA'
            )
        )

        OR

        (
            OLD.status = 'SOLICITADA'
            AND NEW.status IN (
                'CONFIRMADA',
                'CANCELADA',
                'RECEBIDA_PARCIAL',
                'RECEBIDA'
            )
        )

        OR

        (
            OLD.status = 'CONFIRMADA'
            AND NEW.status IN (
                'CANCELADA',
                'RECEBIDA_PARCIAL',
                'RECEBIDA'
            )
        )

        OR

        (
            OLD.status = 'RECEBIDA_PARCIAL'
            AND NEW.status = 'RECEBIDA'
        )

    )
    THEN

        RAISE EXCEPTION
            'Transicao de status de compra invalida.'
            USING ERRCODE = '23514';

    END IF;


    SELECT

        COUNT(*),

        COUNT(*) FILTER (
            WHERE mesasync.fn_quantidade_recebida(id)
                >= quantidade_base
        ),

        COUNT(*) FILTER (
            WHERE mesasync.fn_quantidade_recebida(id) > 0
        )

    INTO
        v_total,
        v_completos,
        v_recebidos

    FROM mesasync.compra_itens

    WHERE compra_id = OLD.id;


    IF NEW.status = 'SOLICITADA'
       AND v_total = 0
    THEN

        RAISE EXCEPTION
            'Nao e permitido solicitar um pedido sem itens.'
            USING ERRCODE = '23514';

    END IF;


    IF NEW.status = 'RECEBIDA'

       AND (
           v_total = 0
           OR v_completos <> v_total
       )

    THEN

        RAISE EXCEPTION
            'O pedido ainda nao foi recebido integralmente.'
            USING ERRCODE = '23514';

    END IF;


    IF NEW.status = 'RECEBIDA_PARCIAL'

       AND (
           v_recebidos = 0
           OR v_completos = v_total
       )

    THEN

        RAISE EXCEPTION
            'O pedido nao possui recebimento parcial valido.'
            USING ERRCODE = '23514';

    END IF;


    IF NEW.status = 'CANCELADA'
       AND v_recebidos > 0
    THEN

        RAISE EXCEPTION
            'Pedidos com recebimentos nao podem ser cancelados diretamente.'
            USING ERRCODE = '55000';

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_compras_validar_status
BEFORE INSERT OR UPDATE OR DELETE
ON mesasync.compras
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_status_compra();


-- ============================================================
-- 11. PROTECAO CONTRA TRUNCAMENTO
-- ============================================================

CREATE TRIGGER trg_compras_impedir_truncate
BEFORE TRUNCATE
ON mesasync.compras
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();


CREATE TRIGGER trg_compra_itens_impedir_truncate
BEFORE TRUNCATE
ON mesasync.compra_itens
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();


CREATE TRIGGER trg_listas_impedir_truncate
BEFORE TRUNCATE
ON mesasync.listas_compras
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();
