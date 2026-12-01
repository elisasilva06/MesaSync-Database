
-- ============================================================
-- MesaSync Database
-- Migracao: V10.4 - Controle de validade e FEFO
--
-- Responsabilidade:
-- Controlar a validade dos lotes, identificar o estoque
-- apto ao consumo e distribuir as saidas segundo o FEFO.
-- ============================================================


-- ============================================================
-- 1. CONTROLE DE CONCORRENCIA POR PRODUTO
-- ============================================================

ALTER TABLE mesasync.produtos
    ADD COLUMN versao_estoque BIGINT NOT NULL DEFAULT 0;


-- ============================================================
-- 2. VALIDACAO DOS LOTES
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_lote()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_controla_validade BOOLEAN;

BEGIN

    SELECT controla_validade
    INTO v_controla_validade
    FROM mesasync.produtos
    WHERE id = NEW.produto_id
    FOR SHARE;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Produto do lote inexistente.'
            USING ERRCODE = '23503';

    END IF;


    -- Produtos pereciveis exigem data de validade.

    IF v_controla_validade
       AND NEW.data_validade IS NULL
    THEN

        RAISE EXCEPTION
            'A data de validade e obrigatoria para este produto.'
            USING ERRCODE = '23514';

    END IF;


    -- A identidade e a validade de um lote movimentado
    -- nao podem ser modificadas diretamente.

    IF TG_OP = 'UPDATE' THEN

        IF (
            NEW.produto_id IS DISTINCT FROM OLD.produto_id
            OR NEW.codigo_lote IS DISTINCT FROM OLD.codigo_lote
            OR NEW.data_validade IS DISTINCT FROM OLD.data_validade
            OR NEW.data_fabricacao IS DISTINCT FROM OLD.data_fabricacao
        )
        AND EXISTS (
            SELECT 1
            FROM mesasync.movimentacoes_estoque
            WHERE lote_id = OLD.id
        )
        THEN

            RAISE EXCEPTION
                'Os dados de identificacao de um lote movimentado nao podem ser alterados.'
                USING ERRCODE = '55000';

        END IF;

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_lotes_validar
BEFORE INSERT OR UPDATE OF
    produto_id,
    codigo_lote,
    data_fabricacao,
    data_validade
ON mesasync.lotes
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_lote();


-- ============================================================
-- 3. VALIDACAO DO CONTROLE DE VALIDADE DO PRODUTO
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_controle_validade()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    IF NEW.controla_validade = TRUE
       AND OLD.controla_validade = FALSE

       AND EXISTS (
            SELECT 1
            FROM mesasync.lotes
            WHERE produto_id = OLD.id
                AND data_validade IS NULL
       )
    THEN

        RAISE EXCEPTION
            'Existem lotes sem validade cadastrada para este produto.'
            USING ERRCODE = '23514';

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_produtos_controle_validade
BEFORE UPDATE OF controla_validade
ON mesasync.produtos
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_controle_validade();


-- ============================================================
-- 4. SALDO DISPONIVEL PARA CONSUMO
-- ============================================================

CREATE FUNCTION mesasync.fn_saldo_disponivel_produto(
    p_produto_id BIGINT,
    p_data_referencia DATE DEFAULT (
        CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'
    )::DATE
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$

    SELECT COALESCE(
        SUM(mesasync.fn_saldo_lote(l.id)),
        0
    )

    FROM mesasync.lotes AS l

    JOIN mesasync.produtos AS p
        ON p.id = l.produto_id

    WHERE l.produto_id = p_produto_id

        AND p.ativo = TRUE

        AND (
            l.data_validade >= p_data_referencia
            OR (
                l.data_validade IS NULL
                AND p.controla_validade = FALSE
            )
        )

        AND mesasync.fn_saldo_lote(l.id) > 0;

$$;


COMMENT ON FUNCTION mesasync.fn_saldo_disponivel_produto(
    BIGINT, DATE
)
IS 'Calcula o saldo atual dos lotes aptos ao consumo na data informada.';


-- ============================================================
-- 5. CONSULTA DE LOTES ELEGIVEIS AO FEFO
-- ============================================================

CREATE FUNCTION mesasync.fn_lotes_fefo(
    p_produto_id BIGINT,
    p_data_referencia DATE DEFAULT (
        CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'
    )::DATE
)
RETURNS TABLE (
    lote_id BIGINT,
    codigo_lote VARCHAR,
    data_validade DATE,
    saldo_disponivel NUMERIC
)
LANGUAGE sql
STABLE
AS $$

    SELECT
        l.id,
        l.codigo_lote,
        l.data_validade,
        mesasync.fn_saldo_lote(l.id)

    FROM mesasync.lotes AS l

    JOIN mesasync.produtos AS p
        ON p.id = l.produto_id

    WHERE l.produto_id = p_produto_id

        AND p.ativo = TRUE

        AND (
            l.data_validade >= p_data_referencia
            OR (
                l.data_validade IS NULL
                AND p.controla_validade = FALSE
            )
        )

        AND mesasync.fn_saldo_lote(l.id) > 0

    ORDER BY
        l.data_validade ASC NULLS LAST,
        l.criado_em ASC,
        l.id ASC;

$$;


-- ============================================================
-- 6. VALIDACAO DE VALIDADE NAS MOVIMENTACOES
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_validade_movimentacao()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_validade DATE;
    v_controla_validade BOOLEAN;
    v_data_operacional DATE;
    v_data_movimentacao DATE;
    v_primeiro_lote BIGINT;

BEGIN

    -- Serializa as movimentacoes do mesmo produto
    -- antes do bloqueio individual do lote pela V10.2.

    UPDATE mesasync.produtos
    SET versao_estoque = versao_estoque + 1
    WHERE id = NEW.produto_id;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Produto inexistente.'
            USING ERRCODE = '23503';

    END IF;


    v_data_operacional := (
        clock_timestamp()
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;


    v_data_movimentacao := (
        NEW.ocorrido_em
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;


    SELECT
        l.data_validade,
        p.controla_validade

    INTO
        v_validade,
        v_controla_validade

    FROM mesasync.lotes AS l

    JOIN mesasync.produtos AS p
        ON p.id = l.produto_id

    WHERE l.id = NEW.lote_id
        AND l.produto_id = NEW.produto_id;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Lote inexistente ou incompativel.'
            USING ERRCODE = '23503';

    END IF;


    -- Verifica o cadastro da validade.

    IF v_controla_validade
       AND v_validade IS NULL
    THEN

        RAISE EXCEPTION
            'Lote sem data de validade obrigatoria.'
            USING ERRCODE = '23514';

    END IF;


    -- Impede o recebimento de mercadorias vencidas
    -- na data informada para o recebimento.

    IF NEW.tipo = 'RECEBIMENTO'
       AND v_validade IS NOT NULL
       AND v_validade < v_data_movimentacao
    THEN

        RAISE EXCEPTION
            'Nao e permitido receber mercadoria vencida.'
            USING ERRCODE = '23514';

    END IF;


    IF NEW.tipo = 'CONSUMO' THEN

        -- O consumo operacional deve pertencer ao dia atual.
        -- Importacoes historicas exigirao uma rotina especifica.

        IF v_data_movimentacao <> v_data_operacional THEN

            RAISE EXCEPTION
                'O consumo operacional deve pertencer ao dia atual.'
                USING ERRCODE = '23514';

        END IF;


        -- Lotes vencidos nao podem ser consumidos.

        IF v_validade IS NOT NULL
           AND v_validade < v_data_operacional
        THEN

            RAISE EXCEPTION
                'Nao e permitido consumir um lote vencido.'
                USING ERRCODE = '23514';

        END IF;


        -- Impede que uma insercao direta ignore
        -- a prioridade dos lotes elegiveis.

        SELECT f.lote_id

        INTO v_primeiro_lote

        FROM mesasync.fn_lotes_fefo(
            NEW.produto_id,
            v_data_operacional
        ) AS f

        LIMIT 1;


        IF v_primeiro_lote IS DISTINCT FROM NEW.lote_id THEN

            RAISE EXCEPTION
                'Movimentacao fora da ordem FEFO.'
                USING ERRCODE = '23514';

        END IF;

    END IF;


    RETURN NEW;

END;
$$;


-- O prefixo 00 garante a execucao deste gatilho
-- antes de trg_movimentacoes_validar, criado na V10.2.

CREATE TRIGGER trg_00_movimentacoes_validade
BEFORE INSERT
ON mesasync.movimentacoes_estoque
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_validade_movimentacao();


-- ============================================================
-- 7. REGISTRO AUTOMATICO DE CONSUMO PELO FEFO
-- ============================================================

CREATE FUNCTION mesasync.fn_registrar_consumo_fefo(
    p_produto_id BIGINT,
    p_usuario_id BIGINT,
    p_quantidade NUMERIC,
    p_justificativa TEXT DEFAULT NULL
)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE

    v_restante NUMERIC;
    v_retirada NUMERIC;
    v_disponivel NUMERIC;
    v_data_operacional DATE;
    v_lote RECORD;

BEGIN

    IF p_quantidade IS NULL
       OR p_quantidade <= 0
       OR p_quantidade IN (
           'NaN'::NUMERIC,
           'Infinity'::NUMERIC,
           '-Infinity'::NUMERIC
       )
       OR p_quantidade <> ROUND(p_quantidade, 6)
       OR p_quantidade >= 1000000000000
    THEN

        RAISE EXCEPTION
            'Quantidade de consumo invalida.'
            USING ERRCODE = '23514';

    END IF;


    -- Serializa as retiradas do mesmo produto.

    UPDATE mesasync.produtos

    SET versao_estoque = versao_estoque + 1

    WHERE id = p_produto_id
        AND ativo = TRUE;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Produto inexistente ou inativo.'
            USING ERRCODE = '23514';

    END IF;


    v_data_operacional := (
        clock_timestamp()
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;


    v_disponivel :=
        mesasync.fn_saldo_disponivel_produto(
            p_produto_id,
            v_data_operacional
        );


    IF p_quantidade > v_disponivel THEN

        RAISE EXCEPTION
            'Estoque apto ao consumo insuficiente. Disponivel: %.',
            v_disponivel
            USING ERRCODE = '23514';

    END IF;


    v_restante := p_quantidade;


    -- Distribui a retirada pelos lotes elegiveis.

    FOR v_lote IN

        SELECT *
        FROM mesasync.fn_lotes_fefo(
            p_produto_id,
            v_data_operacional
        )

        ORDER BY
            data_validade ASC NULLS LAST,
            lote_id ASC

    LOOP

        EXIT WHEN v_restante <= 0;


        v_retirada := LEAST(
            v_restante,
            v_lote.saldo_disponivel
        );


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
            p_produto_id,
            v_lote.lote_id,
            p_usuario_id,
            'CONSUMO',
            'SAIDA',
            v_retirada,
            clock_timestamp(),
            p_justificativa
        );


        v_restante :=
            v_restante - v_retirada;

    END LOOP;


    IF v_restante <> 0 THEN

        RAISE EXCEPTION
            'Nao foi possivel concluir a retirada solicitada.'
            USING ERRCODE = '23514';

    END IF;


    RETURN p_quantidade;

END;
$$;


-- ============================================================
-- 8. CONSULTA DE LOTES PROXIMOS DO VENCIMENTO
-- ============================================================

CREATE FUNCTION mesasync.fn_lotes_proximos_vencimento(
    p_dias INTEGER DEFAULT 7
)
RETURNS TABLE (
    produto_id BIGINT,
    nome_produto VARCHAR,
    lote_id BIGINT,
    codigo_lote VARCHAR,
    data_validade DATE,
    dias_restantes INTEGER,
    saldo NUMERIC
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE

    v_hoje DATE;

BEGIN

    IF p_dias IS NULL
       OR p_dias < 0
    THEN

        RAISE EXCEPTION
            'O periodo de alerta deve ser nao negativo.'
            USING ERRCODE = '23514';

    END IF;


    v_hoje := (
        CURRENT_TIMESTAMP
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;


    RETURN QUERY

    SELECT
        p.id,
        p.nome,
        l.id,
        l.codigo_lote,
        l.data_validade,
        l.data_validade - v_hoje,
        mesasync.fn_saldo_lote(l.id)

    FROM mesasync.lotes AS l

    JOIN mesasync.produtos AS p
        ON p.id = l.produto_id

    WHERE p.ativo = TRUE

        AND l.data_validade
            BETWEEN v_hoje AND v_hoje + p_dias

        AND mesasync.fn_saldo_lote(l.id) > 0

    ORDER BY
        l.data_validade,
        p.nome,
        l.id;

END;
$$;
