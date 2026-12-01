
-- ============================================================
-- MesaSync Database
-- Migracao: V10.2 - Integridade e saldo de estoque
--
-- Responsabilidade:
-- Calcular os saldos, impedir movimentacoes inconsistentes
-- e controlar operacoes concorrentes sobre o mesmo lote.
-- ============================================================


-- ============================================================
-- 1. CONTROLE DE CONCORRENCIA DOS LOTES
-- ============================================================

ALTER TABLE mesasync.lotes
    ADD COLUMN versao_movimentacao BIGINT NOT NULL DEFAULT 0;


-- ============================================================
-- 2. RASTREABILIDADE DAS CORRECOES
-- ============================================================

ALTER TABLE mesasync.movimentacoes_estoque

    ADD COLUMN movimentacao_origem_id BIGINT,

    ADD CONSTRAINT fk_movimentacoes_origem
        FOREIGN KEY (movimentacao_origem_id)
        REFERENCES mesasync.movimentacoes_estoque (id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    ADD CONSTRAINT ck_movimentacoes_origem_tipo
        CHECK (
            movimentacao_origem_id IS NULL
            OR tipo IN (
                'AJUSTE_ENTRADA',
                'AJUSTE_SAIDA'
            )
        ),

    ADD CONSTRAINT ck_movimentacoes_origem_propria
        CHECK (
            movimentacao_origem_id IS NULL
            OR movimentacao_origem_id <> id
        );


CREATE INDEX idx_movimentacoes_origem
    ON mesasync.movimentacoes_estoque (
        movimentacao_origem_id
    );


-- ============================================================
-- 3. FUNCAO DE CALCULO DO SALDO POR LOTE
-- ============================================================

CREATE FUNCTION mesasync.fn_saldo_lote(
    p_lote_id BIGINT
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(
        SUM(
            CASE
                WHEN sentido = 'ENTRADA'
                    THEN quantidade
                ELSE -quantidade
            END
        ),
        0
    )
    FROM mesasync.movimentacoes_estoque
    WHERE lote_id = p_lote_id;
$$;


COMMENT ON FUNCTION mesasync.fn_saldo_lote(BIGINT)
IS 'Calcula o saldo contabil do lote pelas movimentacoes registradas.';


-- ============================================================
-- 4. FUNCAO DE CALCULO DO SALDO POR PRODUTO
-- ============================================================

CREATE FUNCTION mesasync.fn_saldo_produto(
    p_produto_id BIGINT
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(
        SUM(
            CASE
                WHEN sentido = 'ENTRADA'
                    THEN quantidade
                ELSE -quantidade
            END
        ),
        0
    )
    FROM mesasync.movimentacoes_estoque
    WHERE produto_id = p_produto_id;
$$;


COMMENT ON FUNCTION mesasync.fn_saldo_produto(BIGINT)
IS 'Calcula o saldo contabil total do produto.';


-- ============================================================
-- 5. VALIDACAO DAS MOVIMENTACOES
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_movimentacao()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_saldo NUMERIC;
    v_produto_ativo BOOLEAN;
    v_usuario_ativo BOOLEAN;

    v_quantidade_recebida NUMERIC;
    v_status_recebimento VARCHAR(20);

    v_origem mesasync.movimentacoes_estoque%ROWTYPE;

BEGIN

    -- Valida a quantidade informada.

    IF NEW.quantidade IS NULL
       OR NEW.quantidade <= 0
       OR NEW.quantidade = 'NaN'::NUMERIC
    THEN

        RAISE EXCEPTION
            'A quantidade da movimentacao deve ser positiva.'

            USING ERRCODE = '23514';

    END IF;


    -- Impede registros de movimentacoes futuras.

    IF NEW.ocorrido_em > clock_timestamp() THEN

        RAISE EXCEPTION
            'Nao e permitido registrar movimentacoes futuras.'

            USING ERRCODE = '23514';

    END IF;


    -- Serializa as movimentacoes do mesmo lote.
    -- A atualizacao da versao cria um conflito de escrita
    -- entre transacoes concorrentes.

    UPDATE mesasync.lotes

    SET versao_movimentacao =
        versao_movimentacao + 1

    WHERE id = NEW.lote_id
        AND produto_id = NEW.produto_id;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Lote inexistente ou incompativel com o produto.'

            USING ERRCODE = '23503';

    END IF;


    -- Verifica a existencia e a situacao do produto.

    SELECT ativo

    INTO v_produto_ativo

    FROM mesasync.produtos

    WHERE id = NEW.produto_id;


    IF NOT FOUND
       OR v_produto_ativo IS NOT TRUE
    THEN

        RAISE EXCEPTION
            'Produto inexistente ou inativo.'

            USING ERRCODE = '23514';

    END IF;


    -- Verifica a situacao do usuario responsavel.

    SELECT ativo

    INTO v_usuario_ativo

    FROM mesasync.usuarios

    WHERE id = NEW.usuario_id;


    IF NOT FOUND
       OR v_usuario_ativo IS NOT TRUE
    THEN

        RAISE EXCEPTION
            'Usuario inexistente ou inativo.'

            USING ERRCODE = '23514';

    END IF;


    -- Impede estoque inicial duplicado para o mesmo lote.

    IF NEW.tipo = 'ESTOQUE_INICIAL'
       AND EXISTS (
            SELECT 1
            FROM mesasync.movimentacoes_estoque
            WHERE lote_id = NEW.lote_id
       )
    THEN

        RAISE EXCEPTION
            'O estoque inicial exige um lote sem movimentacoes anteriores.'

            USING ERRCODE = '23514';

    END IF;


    -- Verifica a origem das movimentacoes corretivas.

    IF NEW.movimentacao_origem_id IS NOT NULL THEN

        SELECT *

        INTO v_origem

        FROM mesasync.movimentacoes_estoque

        WHERE id = NEW.movimentacao_origem_id;


        IF NOT FOUND THEN

            RAISE EXCEPTION
                'Movimentacao de origem inexistente.'

                USING ERRCODE = '23503';

        END IF;


        IF v_origem.produto_id <> NEW.produto_id
           OR v_origem.lote_id <> NEW.lote_id
        THEN

            RAISE EXCEPTION
                'A correcao deve utilizar o mesmo produto e lote da origem.'

                USING ERRCODE = '23514';

        END IF;


        IF NEW.ocorrido_em < v_origem.ocorrido_em THEN

            RAISE EXCEPTION
                'A correcao nao pode anteceder a movimentacao original.'

                USING ERRCODE = '23514';

        END IF;

    END IF;


    -- Valida as movimentacoes originadas de recebimentos.

    IF NEW.tipo = 'RECEBIMENTO' THEN

        SELECT
            item.quantidade_base,
            recebimento.status

        INTO
            v_quantidade_recebida,
            v_status_recebimento

        FROM mesasync.recebimento_itens AS item

        JOIN mesasync.recebimentos AS recebimento
            ON recebimento.id = item.recebimento_id

        WHERE item.id = NEW.recebimento_item_id
            AND item.produto_id = NEW.produto_id
            AND item.lote_id = NEW.lote_id;


        IF NOT FOUND THEN

            RAISE EXCEPTION
                'Item de recebimento inexistente ou incompativel.'

                USING ERRCODE = '23503';

        END IF;


        IF v_status_recebimento <> 'CONFIRMADO' THEN

            RAISE EXCEPTION
                'O recebimento deve estar confirmado.'

                USING ERRCODE = '23514';

        END IF;


        IF NEW.quantidade <> v_quantidade_recebida THEN

            RAISE EXCEPTION
                'Quantidade movimentada diferente da quantidade recebida.'

                USING ERRCODE = '23514';

        END IF;

    END IF;


    -- Calcula o saldo atual depois da serializacao do lote.

    SELECT COALESCE(
        SUM(
            CASE
                WHEN sentido = 'ENTRADA'
                    THEN quantidade
                ELSE -quantidade
            END
        ),
        0
    )

    INTO v_saldo

    FROM mesasync.movimentacoes_estoque

    WHERE lote_id = NEW.lote_id;


    -- Impede saidas superiores ao saldo disponivel.

    IF NEW.sentido = 'SAIDA'
       AND NEW.quantidade > v_saldo
    THEN

        RAISE EXCEPTION
            'Saldo insuficiente no lote %. Disponivel: %. Solicitado: %.',
            NEW.lote_id,
            v_saldo,
            NEW.quantidade

            USING ERRCODE = '23514';

    END IF;


    -- Define a data efetiva de registro da operacao.

    NEW.registrado_em := clock_timestamp();


    RETURN NEW;

END;
$$;


-- ============================================================
-- 6. GATILHO DE VALIDACAO DAS MOVIMENTACOES
-- ============================================================

CREATE TRIGGER trg_movimentacoes_validar
BEFORE INSERT
ON mesasync.movimentacoes_estoque
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_movimentacao();
