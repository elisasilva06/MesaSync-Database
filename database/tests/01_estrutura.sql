
-- ============================================================
-- MesaSync Database
-- Teste 01 - Validacao estrutural
--
-- Responsabilidade:
-- Verificar a existencia dos objetos essenciais do banco.
-- ============================================================

\set ON_ERROR_STOP on

BEGIN;

DO $$
DECLARE

    v_total INTEGER;
    v_tabela TEXT;
    v_view TEXT;

    v_tabelas TEXT[] := ARRAY[
        'perfis',
        'usuarios',
        'categorias',
        'unidades_medida',
        'produtos',
        'conversoes_produto',
        'parametros_compra',
        'fornecedores',
        'fornecedor_produtos',
        'lotes',
        'recebimentos',
        'recebimento_itens',
        'movimentacoes_estoque',
        'perdas',
        'calendario_operacional',
        'consumos_diarios',
        'metodos_previsao',
        'execucoes_previsao',
        'previsoes_demanda',
        'listas_compras',
        'lista_compra_itens',
        'memorias_calculo_compra',
        'decisoes_compra',
        'compras',
        'compra_itens'
    ];

    v_views TEXT[] := ARRAY[
        'vw_estoque_lotes',
        'vw_estoque_produtos',
        'vw_lotes_vencimento',
        'vw_consumo_historico',
        'vw_dados_treinamento',
        'vw_previsoes_diarias',
        'vw_previsoes_consolidadas',
        'vw_sugestoes_compras',
        'vw_compras_pendentes',
        'vw_perdas_estoque',
        'vw_dashboard_operacional'
    ];

BEGIN

    -- TESTE 1: Existencia do schema.

    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.schemata
        WHERE schema_name = 'mesasync'
    )
    THEN
        RAISE EXCEPTION
            'TESTE 1 FALHOU: schema inexistente.';
    END IF;

    RAISE NOTICE
        'TESTE 1 APROVADO: schema mesasync encontrado.';


    -- TESTE 2: Existencia das tabelas planejadas.

    FOREACH v_tabela IN ARRAY v_tabelas
    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM information_schema.tables
            WHERE table_schema = 'mesasync'
                AND table_name = v_tabela
                AND table_type = 'BASE TABLE'
        )
        THEN
            RAISE EXCEPTION
                'TESTE 2 FALHOU: tabela % inexistente.',
                v_tabela;
        END IF;

    END LOOP;

    RAISE NOTICE
        'TESTE 2 APROVADO: 25 tabelas esperadas encontradas.';


    -- TESTE 3: Chaves primarias.

    FOREACH v_tabela IN ARRAY v_tabelas
    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM information_schema.table_constraints
            WHERE table_schema = 'mesasync'
                AND table_name = v_tabela
                AND constraint_type = 'PRIMARY KEY'
        )
        THEN
            RAISE EXCEPTION
                'TESTE 3 FALHOU: tabela % sem chave primaria.',
                v_tabela;
        END IF;

    END LOOP;

    RAISE NOTICE
        'TESTE 3 APROVADO: todas as tabelas possuem chave primaria.';


    -- TESTE 4: Existencia das views.

    FOREACH v_view IN ARRAY v_views
    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM information_schema.views
            WHERE table_schema = 'mesasync'
                AND table_name = v_view
        )
        THEN
            RAISE EXCEPTION
                'TESTE 4 FALHOU: view % inexistente.',
                v_view;
        END IF;

    END LOOP;

    RAISE NOTICE
        'TESTE 4 APROVADO: 11 views encontradas.';


    -- TESTE 5: Perfis corretos.

    SELECT COUNT(*)
    INTO v_total
    FROM mesasync.perfis;

    IF v_total <> 2

        OR NOT EXISTS (
            SELECT 1
            FROM mesasync.perfis
            WHERE nome = 'ADMINISTRADOR'
        )

        OR NOT EXISTS (
            SELECT 1
            FROM mesasync.perfis
            WHERE nome = 'GESTOR'
        )

    THEN

        RAISE EXCEPTION
            'TESTE 5 FALHOU: perfis de acesso incorretos.';

    END IF;

    RAISE NOTICE
        'TESTE 5 APROVADO: somente ADMINISTRADOR e GESTOR.';


    -- TESTE 6: Unidades de medida essenciais.

    SELECT COUNT(*)
    INTO v_total

    FROM mesasync.unidades_medida AS u

    JOIN (
        VALUES
            ('kg', 'MASSA'),
            ('g', 'MASSA'),
            ('L', 'VOLUME'),
            ('mL', 'VOLUME'),
            ('un', 'CONTAGEM'),
            ('dz', 'CONTAGEM'),
            ('cx', 'EMBALAGEM'),
            ('pct', 'EMBALAGEM'),
            ('sc', 'EMBALAGEM')
    ) AS esperado(sigla, grandeza)

        ON u.sigla = esperado.sigla
        AND u.grandeza = esperado.grandeza

    WHERE u.ativo = TRUE;

    IF v_total <> 9 THEN

        RAISE EXCEPTION
            'TESTE 6 FALHOU: unidades essenciais incorretas.';

    END IF;

    RAISE NOTICE
        'TESTE 6 APROVADO: nove unidades essenciais encontradas.';


    -- TESTE 7: Gatilhos habilitados.

    IF EXISTS (

        SELECT 1

        FROM pg_trigger AS t

        JOIN pg_class AS c
            ON c.oid = t.tgrelid

        JOIN pg_namespace AS n
            ON n.oid = c.relnamespace

        WHERE n.nspname = 'mesasync'
            AND NOT t.tgisinternal
            AND t.tgenabled NOT IN ('O', 'A')

    )
    THEN

        RAISE EXCEPTION
            'TESTE 7 FALHOU: existem gatilhos nao habilitados no modo normal.';

    END IF;

    RAISE NOTICE
        'TESTE 7 APROVADO: nenhum gatilho proprio encontrado desabilitado.';


    RAISE NOTICE
        'TODOS OS TESTES ESTRUTURAIS FORAM APROVADOS.';

END;
$$;

ROLLBACK;
