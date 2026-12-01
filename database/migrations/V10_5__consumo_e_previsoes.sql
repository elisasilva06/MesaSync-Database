
-- ============================================================
-- MesaSync Database
-- Migracao: V10.5 - Consumo e previsoes
--
-- Responsabilidade:
-- Consolidar o consumo diario, controlar a qualidade dos
-- dados e preservar a integridade das previsoes de demanda.
-- ============================================================


-- ============================================================
-- 1. CONSOLIDACAO DO CONSUMO DIARIO
-- ============================================================

CREATE FUNCTION mesasync.fn_consolidar_consumo_diario(
    p_produto_id BIGINT,
    p_data_referencia DATE,
    p_confirmar_zero BOOLEAN DEFAULT FALSE
)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE

    v_hoje DATE;
    v_inicio TIMESTAMPTZ;
    v_fim TIMESTAMPTZ;

    v_situacao VARCHAR(20);
    v_quantidade NUMERIC;
    v_status VARCHAR(20);
    v_origem VARCHAR(20);
    v_observacoes TEXT;

BEGIN

    v_hoje := (
        clock_timestamp()
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;


    IF p_data_referencia IS NULL
       OR p_data_referencia > v_hoje
    THEN

        RAISE EXCEPTION
            'Data de consumo invalida.'
            USING ERRCODE = '23514';

    END IF;


    -- Serializa a consolidacao com as movimentacoes
    -- realizadas sobre o mesmo produto.

    UPDATE mesasync.produtos

    SET versao_estoque = versao_estoque + 1

    WHERE id = p_produto_id;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Produto inexistente.'
            USING ERRCODE = '23503';

    END IF;


    -- Cria o dia operacional quando ainda nao existir.

    INSERT INTO mesasync.calendario_operacional (
        data_referencia,
        situacao
    )
    VALUES (
        p_data_referencia,
        'NAO_CONFIRMADO'
    )
    ON CONFLICT (data_referencia)
    DO NOTHING;


    SELECT situacao

    INTO v_situacao

    FROM mesasync.calendario_operacional

    WHERE data_referencia = p_data_referencia

    FOR SHARE;


    -- Preserva dados provenientes de fontes externas
    -- e registros anteriormente validados.

    IF EXISTS (

        SELECT 1
        FROM mesasync.consumos_diarios

        WHERE produto_id = p_produto_id
            AND data_referencia = p_data_referencia

            AND (
                origem IN ('MANUAL', 'IMPORTACAO')
                OR validado_em IS NOT NULL
            )

    )
    THEN

        RAISE EXCEPTION
            'O consumo possui dados externos ou validados que exigem revisao.'
            USING ERRCODE = '55000';

    END IF;


    -- Define o intervalo diario no fuso operacional.

    v_inicio :=
        p_data_referencia::TIMESTAMP
        AT TIME ZONE 'America/Fortaleza';

    v_fim :=
        (p_data_referencia + 1)::TIMESTAMP
        AT TIME ZONE 'America/Fortaleza';


    -- Soma exclusivamente movimentacoes de consumo.

    SELECT SUM(quantidade)

    INTO v_quantidade

    FROM mesasync.movimentacoes_estoque

    WHERE produto_id = p_produto_id
        AND tipo = 'CONSUMO'
        AND ocorrido_em >= v_inicio
        AND ocorrido_em < v_fim;


    -- Identifica correcoes vinculadas a consumos.
    -- Esses registros exigem revisao antes da validacao.

    IF EXISTS (

        SELECT 1

        FROM mesasync.movimentacoes_estoque AS origem

        JOIN mesasync.movimentacoes_estoque AS ajuste
            ON ajuste.movimentacao_origem_id = origem.id

        WHERE origem.produto_id = p_produto_id
            AND origem.tipo = 'CONSUMO'
            AND origem.ocorrido_em >= v_inicio
            AND origem.ocorrido_em < v_fim

    )
    THEN

        v_status := 'INCONSISTENTE';
        v_origem := 'MOVIMENTACOES';

        v_observacoes :=
            'Existem correcoes de consumo que exigem revisao.';


    ELSIF v_quantidade IS NOT NULL
          AND v_situacao = 'FECHADO'
    THEN

        v_status := 'INCONSISTENTE';
        v_origem := 'MOVIMENTACOES';

        v_observacoes :=
            'Consumo registrado em dia informado como fechado.';


    ELSIF v_quantidade IS NOT NULL
          AND v_quantidade > 0
    THEN

        v_status := 'REGISTRADO';
        v_origem := 'MOVIMENTACOES';


    ELSIF p_confirmar_zero IS TRUE THEN

        IF p_data_referencia >= v_hoje
           OR v_situacao = 'NAO_CONFIRMADO'
        THEN

            RAISE EXCEPTION
                'O consumo zero exige um dia encerrado com situacao confirmada.'
                USING ERRCODE = '23514';

        END IF;


        v_quantidade := 0;
        v_status := 'ZERO_CONFIRMADO';
        v_origem := 'MOVIMENTACOES';


    ELSE

        v_quantidade := NULL;
        v_status := 'AUSENTE';
        v_origem := 'PENDENTE';

    END IF;


    -- Insere ou atualiza a consolidacao diaria.

    INSERT INTO mesasync.consumos_diarios (
        produto_id,
        data_referencia,
        quantidade_consumida,
        status_dado,
        origem,
        observacoes,
        consolidado_em
    )
    VALUES (
        p_produto_id,
        p_data_referencia,
        v_quantidade,
        v_status,
        v_origem,
        v_observacoes,
        clock_timestamp()
    )

    ON CONFLICT (produto_id, data_referencia)

    DO UPDATE SET

        quantidade_consumida =
            EXCLUDED.quantidade_consumida,

        status_dado =
            EXCLUDED.status_dado,

        origem =
            EXCLUDED.origem,

        observacoes =
            EXCLUDED.observacoes,

        consolidado_em =
            EXCLUDED.consolidado_em;


    RETURN v_quantidade;

END;
$$;


-- ============================================================
-- 2. CONSOLIDACAO DOS PRODUTOS ATIVOS
-- ============================================================

CREATE FUNCTION mesasync.fn_consolidar_consumos_do_dia(
    p_data_referencia DATE
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_produto RECORD;
    v_total INTEGER := 0;

BEGIN

    FOR v_produto IN

        SELECT id

        FROM mesasync.produtos AS p

        WHERE ativo = TRUE

            AND NOT EXISTS (

                SELECT 1

                FROM mesasync.consumos_diarios AS c

                WHERE c.produto_id = p.id
                    AND c.data_referencia =
                        p_data_referencia

                    AND (
                        c.validado_em IS NOT NULL
                        OR c.origem IN (
                            'MANUAL',
                            'IMPORTACAO'
                        )
                    )

            )

        ORDER BY id

    LOOP

        PERFORM mesasync.fn_consolidar_consumo_diario(
            v_produto.id,
            p_data_referencia,
            FALSE
        );

        v_total := v_total + 1;

    END LOOP;


    RETURN v_total;

END;
$$;


-- ============================================================
-- 3. VALIDACAO MANUAL DO CONSUMO
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_consumo_diario(
    p_produto_id BIGINT,
    p_data_referencia DATE,
    p_usuario_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE

    v_hoje DATE;
    v_situacao VARCHAR(20);

BEGIN

    v_hoje := (
        clock_timestamp()
        AT TIME ZONE 'America/Fortaleza'
    )::DATE;


    IF p_data_referencia IS NULL
       OR p_data_referencia >= v_hoje
    THEN

        RAISE EXCEPTION
            'Somente dias anteriores ao atual podem ser validados.'
            USING ERRCODE = '23514';

    END IF;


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


    UPDATE mesasync.produtos

    SET versao_estoque = versao_estoque + 1

    WHERE id = p_produto_id;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Produto inexistente.'
            USING ERRCODE = '23503';

    END IF;


    SELECT situacao

    INTO v_situacao

    FROM mesasync.calendario_operacional

    WHERE data_referencia = p_data_referencia

    FOR SHARE;


    IF NOT FOUND
       OR v_situacao = 'NAO_CONFIRMADO'
    THEN

        RAISE EXCEPTION
            'O funcionamento do restaurante precisa ser confirmado.'
            USING ERRCODE = '23514';

    END IF;


    UPDATE mesasync.consumos_diarios

    SET

        validado_por = p_usuario_id,

        validado_em = clock_timestamp()

    WHERE produto_id = p_produto_id
        AND data_referencia = p_data_referencia
        AND validado_em IS NULL

        AND (

            status_dado = 'ZERO_CONFIRMADO'

            OR (
                status_dado = 'REGISTRADO'
                AND v_situacao = 'ABERTO'
            )

        );


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Consumo inexistente, ja validado ou inconsistente.'
            USING ERRCODE = '23514';

    END IF;

END;
$$;


-- ============================================================
-- 4. INVALIDACAO DE CONSOLIDACOES DESATUALIZADAS
-- ============================================================

CREATE FUNCTION mesasync.fn_invalidar_consumo_consolidado()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_data DATE;

BEGIN

    IF NEW.tipo = 'CONSUMO' THEN

        v_data := (
            NEW.ocorrido_em
            AT TIME ZONE 'America/Fortaleza'
        )::DATE;


    ELSIF NEW.movimentacao_origem_id IS NOT NULL THEN

        SELECT (
            ocorrido_em
            AT TIME ZONE 'America/Fortaleza'
        )::DATE

        INTO v_data

        FROM mesasync.movimentacoes_estoque

        WHERE id = NEW.movimentacao_origem_id
            AND tipo = 'CONSUMO';


    ELSE

        RETURN NEW;

    END IF;


    IF v_data IS NULL THEN
        RETURN NEW;
    END IF;


    UPDATE mesasync.consumos_diarios

    SET

        status_dado = 'INCONSISTENTE',

        origem = CASE
            WHEN origem = 'PENDENTE'
                THEN 'MOVIMENTACOES'
            ELSE origem
        END,

        observacoes =
            'Movimentacao posterior exige revisao da consolidacao.',

        validado_por = NULL,

        validado_em = NULL

    WHERE produto_id = NEW.produto_id
        AND data_referencia = v_data;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_movimentacoes_invalidar_consumo
AFTER INSERT
ON mesasync.movimentacoes_estoque
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_invalidar_consumo_consolidado();


-- ============================================================
-- 5. CONTROLE DAS EXECUCOES DE PREVISAO
-- ============================================================

-- Preserva os produtos esperados em cada execucao.

ALTER TABLE mesasync.execucoes_previsao

    ADD COLUMN produtos_esperados BIGINT[]
        NOT NULL DEFAULT ARRAY[]::BIGINT[],

    ADD COLUMN versao_resultados BIGINT
        NOT NULL DEFAULT 0;


CREATE FUNCTION mesasync.fn_validar_execucao_previsao()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_produto BIGINT;
    v_total BIGINT;

BEGIN

    -- Novas execucoes devem iniciar como pendentes.

    IF TG_OP = 'INSERT' THEN

        IF NEW.status <> 'PENDENTE' THEN

            RAISE EXCEPTION
                'Novas execucoes devem iniciar como PENDENTE.'
                USING ERRCODE = '23514';

        END IF;


        NEW.produtos_esperados :=
            ARRAY[]::BIGINT[];

        RETURN NEW;

    END IF;


    -- Preserva o historico das execucoes.

    IF TG_OP = 'DELETE' THEN

        RAISE EXCEPTION
            'Execucoes de previsao nao podem ser excluidas.'
            USING ERRCODE = '55000';

    END IF;


    -- Execucoes finalizadas sao imutaveis.

    IF OLD.status IN (
        'CONCLUIDA',
        'FALHA',
        'CANCELADA'
    )
    THEN

        RAISE EXCEPTION
            'Execucao finalizada nao pode ser alterada.'
            USING ERRCODE = '55000';

    END IF;


    -- Impede alterar os parametros fundamentais
    -- depois do inicio do processamento.

    IF OLD.status = 'PROCESSANDO'

       AND (

           NEW.metodo_id IS DISTINCT FROM OLD.metodo_id

           OR NEW.horizonte_dias IS DISTINCT FROM
               OLD.horizonte_dias

           OR NEW.data_inicio_historico IS DISTINCT FROM
               OLD.data_inicio_historico

           OR NEW.data_fim_historico IS DISTINCT FROM
               OLD.data_fim_historico

           OR NEW.data_inicio_previsao IS DISTINCT FROM
               OLD.data_inicio_previsao

           OR NEW.parametros IS DISTINCT FROM
               OLD.parametros

           OR NEW.produtos_esperados IS DISTINCT FROM
               OLD.produtos_esperados

           OR NEW.iniciado_em IS DISTINCT FROM
               OLD.iniciado_em

       )

    THEN

        RAISE EXCEPTION
            'Parametros de uma execucao iniciada nao podem ser alterados.'
            USING ERRCODE = '55000';

    END IF;


    -- Controla as transicoes de status.

    IF NEW.status IS DISTINCT FROM OLD.status THEN

        IF NOT (

            (
                OLD.status = 'PENDENTE'
                AND NEW.status IN (
                    'PROCESSANDO',
                    'CANCELADA'
                )
            )

            OR

            (
                OLD.status = 'PROCESSANDO'
                AND NEW.status IN (
                    'CONCLUIDA',
                    'FALHA',
                    'CANCELADA'
                )
            )

        )
        THEN

            RAISE EXCEPTION
                'Transicao de status de previsao invalida.'
                USING ERRCODE = '23514';

        END IF;

    END IF;


    -- Registra os produtos ativos no inicio da execucao.

    IF OLD.status = 'PENDENTE'
       AND NEW.status = 'PROCESSANDO'
    THEN

        IF NOT EXISTS (

            SELECT 1
            FROM mesasync.metodos_previsao

            WHERE id = NEW.metodo_id
                AND ativo = TRUE

        )
        THEN

            RAISE EXCEPTION
                'Metodo de previsao inexistente ou inativo.'
                USING ERRCODE = '23514';

        END IF;


        SELECT COALESCE(
            ARRAY_AGG(id ORDER BY id),
            ARRAY[]::BIGINT[]
        )

        INTO NEW.produtos_esperados

        FROM mesasync.produtos

        WHERE ativo = TRUE;


        IF CARDINALITY(
            NEW.produtos_esperados
        ) = 0
        THEN

            RAISE EXCEPTION
                'Nao existem produtos ativos para previsao.'
                USING ERRCODE = '23514';

        END IF;


        NEW.iniciado_em := clock_timestamp();

    END IF;


    -- Verifica a cobertura completa das previsoes.

    IF NEW.status = 'CONCLUIDA' THEN

        IF CARDINALITY(
            NEW.produtos_esperados
        ) = 0
        THEN

            RAISE EXCEPTION
                'Execucao sem produtos esperados.'
                USING ERRCODE = '23514';

        END IF;


        FOREACH v_produto IN ARRAY
            NEW.produtos_esperados

        LOOP

            SELECT COUNT(*)

            INTO v_total

            FROM mesasync.previsoes_demanda

            WHERE execucao_id = OLD.id
                AND produto_id = v_produto;


            IF v_total <> NEW.horizonte_dias THEN

                RAISE EXCEPTION
                    'Previsao incompleta para o produto %. Esperado: %. Encontrado: %.',
                    v_produto,
                    NEW.horizonte_dias,
                    v_total

                    USING ERRCODE = '23514';

            END IF;

        END LOOP;


        IF EXISTS (

            SELECT 1

            FROM mesasync.previsoes_demanda

            WHERE execucao_id = OLD.id

                AND NOT (
                    produto_id = ANY(
                        NEW.produtos_esperados
                    )
                )

        )
        THEN

            RAISE EXCEPTION
                'Execucao possui resultados de produtos nao previstos.'
                USING ERRCODE = '23514';

        END IF;

    END IF;


    -- Registra o encerramento da execucao.

    IF NEW.status IN (
        'CONCLUIDA',
        'FALHA',
        'CANCELADA'
    )
    THEN

        NEW.finalizado_em := clock_timestamp();

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_execucoes_previsao_validar
BEFORE INSERT OR UPDATE OR DELETE
ON mesasync.execucoes_previsao
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_execucao_previsao();


-- ============================================================
-- 6. PROTECAO DOS RESULTADOS DAS PREVISOES
-- ============================================================

CREATE FUNCTION mesasync.fn_validar_resultado_previsao()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE

    v_execucao_id BIGINT;
    v_produtos BIGINT[];

BEGIN

    IF TG_OP = 'DELETE' THEN

        v_execucao_id := OLD.execucao_id;

    ELSE

        v_execucao_id := NEW.execucao_id;

    END IF;


    IF TG_OP = 'UPDATE' THEN

        IF NEW.execucao_id IS DISTINCT FROM
            OLD.execucao_id
        THEN

            RAISE EXCEPTION
                'Nao e permitido transferir previsoes entre execucoes.'
                USING ERRCODE = '55000';

        END IF;

    END IF;


    -- Serializa a gravacao dos resultados com
    -- a finalizacao da execucao.

    UPDATE mesasync.execucoes_previsao

    SET versao_resultados = versao_resultados + 1

    WHERE id = v_execucao_id
        AND status = 'PROCESSANDO'

    RETURNING produtos_esperados
    INTO v_produtos;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Somente execucoes em processamento podem ter resultados modificados.'
            USING ERRCODE = '55000';

    END IF;


    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;


    IF NOT (
        NEW.produto_id = ANY(v_produtos)
    )
    THEN

        RAISE EXCEPTION
            'O produto nao pertence ao conjunto esperado da execucao.'
            USING ERRCODE = '23514';

    END IF;


    RETURN NEW;

END;
$$;


CREATE TRIGGER trg_previsoes_demanda_validar
BEFORE INSERT OR UPDATE OR DELETE
ON mesasync.previsoes_demanda
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_validar_resultado_previsao();


-- ============================================================
-- 7. PROTECAO CONTRA TRUNCAMENTO DOS HISTORICOS
-- ============================================================

CREATE TRIGGER trg_execucoes_impedir_truncate
BEFORE TRUNCATE
ON mesasync.execucoes_previsao
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();


CREATE TRIGGER trg_previsoes_impedir_truncate
BEFORE TRUNCATE
ON mesasync.previsoes_demanda
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();


-- ============================================================
-- 8. FUNCOES DE INICIO E FINALIZACAO
-- ============================================================

CREATE FUNCTION mesasync.fn_iniciar_execucao_previsao(
    p_execucao_id BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN

    UPDATE mesasync.execucoes_previsao

    SET status = 'PROCESSANDO'

    WHERE id = p_execucao_id
        AND status = 'PENDENTE';


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Execucao inexistente ou nao pendente.'
            USING ERRCODE = '55000';

    END IF;

END;
$$;


CREATE FUNCTION mesasync.fn_concluir_execucao_previsao(
    p_execucao_id BIGINT,
    p_metricas JSONB DEFAULT '{}'::JSONB
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN

    UPDATE mesasync.execucoes_previsao

    SET

        status = 'CONCLUIDA',

        metricas = p_metricas

    WHERE id = p_execucao_id
        AND status = 'PROCESSANDO';


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Execucao inexistente ou nao esta em processamento.'
            USING ERRCODE = '55000';

    END IF;

END;
$$;
