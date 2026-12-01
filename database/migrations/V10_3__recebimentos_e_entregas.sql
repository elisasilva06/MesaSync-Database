-- ============================================================
-- MesaSync Database
-- Migracao: V10.3 - Recebimentos e controle de entregas
--
-- Responsabilidade:
-- Automatizar a confirmacao dos recebimentos, registrar
-- entradas no estoque e controlar as entregas dos pedidos.
-- ============================================================


-- ============================================================
-- 1. CONTROLE DE CONCORRENCIA DOS RECEBIMENTOS E COMPRAS
-- ============================================================

ALTER TABLE mesasync.recebimentos
    ADD COLUMN versao_itens BIGINT NOT NULL DEFAULT 0;

ALTER TABLE mesasync.compras
    ADD COLUMN versao_recebimentos BIGINT NOT NULL DEFAULT 0;


-- ============================================================
-- 2. VALIDACAO DOS ITENS DE RECEBIMENTO
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_item_recebimento()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_recebimento mesasync.recebimentos%ROWTYPE;
    v_recebimento_id BIGINT;
    v_fator NUMERIC;

BEGIN

    -- Identifica o recebimento associado ao item.

    IF TG_OP = 'DELETE' THEN
        v_recebimento_id := OLD.recebimento_id;
    ELSE
        v_recebimento_id := NEW.recebimento_id;
    END IF;


    -- Impede transferir um item para outro recebimento.

    IF TG_OP = 'UPDATE' THEN

        IF NEW.recebimento_id <> OLD.recebimento_id THEN

            RAISE EXCEPTION
                'Nao e permitido transferir itens entre recebimentos.';

        END IF;

    END IF;


    -- Serializa alteracoes dos itens e confirmacoes
    -- concorrentes do mesmo recebimento.

    UPDATE mesasync.recebimentos

    SET versao_itens = versao_itens + 1

    WHERE id = v_recebimento_id
        AND status = 'RASCUNHO'

    RETURNING *
    INTO v_recebimento;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Somente recebimentos em rascunho podem ter seus itens alterados.'

            USING ERRCODE = '55000';

    END IF;


    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;


    -- Garante a correspondencia entre o pedido
    -- do recebimento e o pedido informado no item.

    IF NEW.compra_id IS DISTINCT FROM
        v_recebimento.compra_id
    THEN

        RAISE EXCEPTION
            'O pedido do item deve corresponder ao pedido do recebimento.'

            USING ERRCODE = '23514';

    END IF;


    -- Para itens vinculados a compras, preserva
    -- o fator negociado no pedido original.

    IF NEW.compra_item_id IS NOT NULL THEN

        SELECT fator_conversao_aplicado

        INTO v_fator

        FROM mesasync.compra_itens

        WHERE id = NEW.compra_item_id;


    ELSE

        -- Recebimentos sem pedido utilizam
        -- a conversao cadastrada para o produto.

        SELECT fator_conversao

        INTO v_fator

        FROM mesasync.conversoes_produto

        WHERE id = NEW.conversao_produto_id
            AND produto_id = NEW.produto_id
            AND ativo = TRUE;

    END IF;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Conversao ou item de compra inexistente.'

            USING ERRCODE = '23503';

    END IF;


    IF NEW.fator_conversao_aplicado
        IS DISTINCT FROM v_fator
    THEN

        RAISE EXCEPTION
            'Fator de conversao incompativel com a origem do recebimento.'

            USING ERRCODE = '23514';

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_recebimento_itens_validar
BEFORE INSERT OR UPDATE OR DELETE
ON mesasync.recebimento_itens
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_item_recebimento();


-- ============================================================
-- 3. CONTROLE DO CICLO DE VIDA DOS RECEBIMENTOS
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_recebimento()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_status_compra VARCHAR(25);

BEGIN

    -- Novos recebimentos devem iniciar em rascunho.

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'RASCUNHO' THEN

            RAISE EXCEPTION
                'Novos recebimentos devem iniciar em RASCUNHO.'

                USING ERRCODE = '23514';

        END IF;

        RETURN NEW;

    END IF;


    -- Somente rascunhos podem ser excluidos.

    IF TG_OP = 'DELETE' THEN

        IF OLD.status <> 'RASCUNHO' THEN

            RAISE EXCEPTION
                'Recebimentos confirmados ou cancelados nao podem ser excluidos.'

                USING ERRCODE = '55000';

        END IF;

        RETURN OLD;

    END IF;


    -- Protege recebimentos finalizados.

    IF OLD.status IN ('CONFIRMADO', 'CANCELADO') THEN

        RAISE EXCEPTION
            'Recebimentos finalizados nao podem ser alterados.'

            USING ERRCODE = '55000';

    END IF;


    -- Impede modificar a origem de um recebimento
    -- que ja possui itens registrados.

    IF (
        NEW.compra_id IS DISTINCT FROM OLD.compra_id
        OR NEW.fornecedor_id IS DISTINCT FROM
            OLD.fornecedor_id
    )
    AND EXISTS (
        SELECT 1
        FROM mesasync.recebimento_itens
        WHERE recebimento_id = OLD.id
    )
    THEN

        RAISE EXCEPTION
            'Remova os itens antes de alterar a origem do recebimento.';

    END IF;


    -- As validacoes seguintes sao executadas
    -- somente durante a confirmacao.

    IF NEW.status <> 'CONFIRMADO' THEN
        RETURN NEW;
    END IF;


    -- Impede confirmar recebimentos vazios.

    IF NOT EXISTS (
        SELECT 1
        FROM mesasync.recebimento_itens
        WHERE recebimento_id = OLD.id
    )
    THEN

        RAISE EXCEPTION
            'Nao e permitido confirmar um recebimento sem itens.'

            USING ERRCODE = '23514';

    END IF;


    -- Impede confirmar recebimentos futuros.

    IF NEW.recebido_em > clock_timestamp() THEN

        RAISE EXCEPTION
            'O recebimento nao pode possuir data futura.'

            USING ERRCODE = '23514';

    END IF;


    -- Serializa recebimentos concorrentes do mesmo pedido.

    IF NEW.compra_id IS NOT NULL THEN

        UPDATE mesasync.compras

        SET versao_recebimentos =
            versao_recebimentos + 1

        WHERE id = NEW.compra_id

        RETURNING status
        INTO v_status_compra;


        IF NOT FOUND
           OR v_status_compra NOT IN (
               'SOLICITADA',
               'CONFIRMADA',
               'RECEBIDA_PARCIAL'
           )
        THEN

            RAISE EXCEPTION
                'O pedido nao esta disponivel para recebimento.'

                USING ERRCODE = '23514';

        END IF;


        -- Verifica se todos os itens pertencem
        -- ao mesmo pedido do recebimento.

        IF EXISTS (

            SELECT 1

            FROM mesasync.recebimento_itens

            WHERE recebimento_id = OLD.id

                AND (
                    compra_item_id IS NULL
                    OR compra_id IS DISTINCT FROM
                        NEW.compra_id
                )

        )
        THEN

            RAISE EXCEPTION
                'Existem itens sem vinculo valido com o pedido.';

        END IF;


        -- Compara o total recebido com a quantidade comprada.
        -- Considera os recebimentos anteriores e o atual.

        IF EXISTS (

            SELECT 1

            FROM mesasync.compra_itens AS ci

            WHERE ci.compra_id = NEW.compra_id

                AND ci.quantidade_base < (

                    SELECT COALESCE(
                        SUM(ri.quantidade_base),
                        0
                    )

                    FROM mesasync.recebimento_itens AS ri

                    JOIN mesasync.recebimentos AS r
                        ON r.id = ri.recebimento_id

                    WHERE ri.compra_item_id = ci.id

                        AND (
                            r.status = 'CONFIRMADO'
                            OR r.id = OLD.id
                        )

                )

        )
        THEN

            RAISE EXCEPTION
                'A quantidade recebida ultrapassa a quantidade comprada.'

                USING ERRCODE = '23514';

        END IF;

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_recebimentos_validar
BEFORE INSERT OR UPDATE OR DELETE
ON mesasync.recebimentos
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_recebimento();


-- ============================================================
-- 4. CALCULO DA QUANTIDADE RECEBIDA POR ITEM DE COMPRA
-- ============================================================

CREATE FUNCTION mesasync.fn_quantidade_recebida(
    p_compra_item_id BIGINT
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(
        SUM(ri.quantidade_base),
        0
    )

    FROM mesasync.recebimento_itens AS ri

    JOIN mesasync.recebimentos AS r
        ON r.id = ri.recebimento_id

    WHERE ri.compra_item_id = p_compra_item_id
        AND r.status = 'CONFIRMADO';
$$;


-- ============================================================
-- 5. ATUALIZACAO DO STATUS DOS PEDIDOS
-- ============================================================

CREATE FUNCTION mesasync.fn_atualizar_status_compra(
    p_compra_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE

    v_total_itens BIGINT;
    v_itens_completos BIGINT;
    v_itens_recebidos BIGINT;

BEGIN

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
        v_total_itens,
        v_itens_completos,
        v_itens_recebidos

    FROM mesasync.compra_itens

    WHERE compra_id = p_compra_id;


    IF v_total_itens = 0 THEN
        RETURN;
    END IF;


    IF v_itens_completos = v_total_itens THEN

        UPDATE mesasync.compras

        SET status = 'RECEBIDA'

        WHERE id = p_compra_id
            AND status IN (
                'SOLICITADA',
                'CONFIRMADA',
                'RECEBIDA_PARCIAL'
            );


    ELSIF v_itens_recebidos > 0 THEN

        UPDATE mesasync.compras

        SET status = 'RECEBIDA_PARCIAL'

        WHERE id = p_compra_id
            AND status IN (
                'SOLICITADA',
                'CONFIRMADA',
                'RECEBIDA_PARCIAL'
            );

    END IF;

END;
$$;


-- ============================================================
-- 6. GERACAO AUTOMATICA DAS ENTRADAS NO ESTOQUE
-- ============================================================

CREATE FUNCTION mesasync.fn_processar_recebimento()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_item RECORD;

BEGIN

    -- Executa somente na transicao para CONFIRMADO.

    IF OLD.status = 'CONFIRMADO'
       OR NEW.status <> 'CONFIRMADO'
    THEN
        RETURN NEW;
    END IF;


    -- Registra uma movimentacao para cada item recebido.
    -- A ordenacao dos lotes reduz conflitos de bloqueio.

    FOR v_item IN

        SELECT
            id,
            produto_id,
            lote_id,
            quantidade_base

        FROM mesasync.recebimento_itens

        WHERE recebimento_id = NEW.id

        ORDER BY lote_id, id

    LOOP

        INSERT INTO mesasync.movimentacoes_estoque (
            produto_id,
            lote_id,
            usuario_id,
            recebimento_item_id,
            tipo,
            sentido,
            quantidade,
            ocorrido_em,
            justificativa
        )
        VALUES (
            v_item.produto_id,
            v_item.lote_id,
            NEW.registrado_por,
            v_item.id,
            'RECEBIMENTO',
            'ENTRADA',
            v_item.quantidade_base,
            NEW.recebido_em,
            'Entrada automatica por recebimento confirmado.'
        );

    END LOOP;


    -- Atualiza o pedido, quando existir.

    IF NEW.compra_id IS NOT NULL THEN

        PERFORM mesasync.fn_atualizar_status_compra(
            NEW.compra_id
        );

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_recebimentos_processar
AFTER UPDATE OF status
ON mesasync.recebimentos
FOR EACH ROW

WHEN (
    OLD.status IS DISTINCT FROM NEW.status
    AND NEW.status = 'CONFIRMADO'
)

EXECUTE FUNCTION mesasync.fn_processar_recebimento();


-- ============================================================
-- 7. FUNCAO DE CONFIRMACAO DO RECEBIMENTO
-- ============================================================

CREATE FUNCTION mesasync.fn_confirmar_recebimento(
    p_recebimento_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN

    UPDATE mesasync.recebimentos

    SET status = 'CONFIRMADO'

    WHERE id = p_recebimento_id
        AND status = 'RASCUNHO';


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Recebimento inexistente ou ja finalizado.'

            USING ERRCODE = '55000';

    END IF;

END;
$$;