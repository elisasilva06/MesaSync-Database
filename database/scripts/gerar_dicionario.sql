
-- ============================================================
-- MesaSync Database
-- Gerador do dicionario de dados
--
-- Responsabilidade:
-- Extrair os metadados do PostgreSQL e produzir uma
-- documentacao atualizada em formato Markdown.
--
-- Este script nao modifica a estrutura nem os dados.
-- ============================================================

\set ON_ERROR_STOP on
\pset format unaligned
\pset tuples_only on
\pset pager off

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;

SET LOCAL search_path TO mesasync, pg_catalog;


-- ============================================================
-- 1. CABECALHO
-- ============================================================

SELECT '# Dicionário de Dados — MesaSync';

SELECT '';

SELECT '## 1. Identificação do banco';

SELECT '';

SELECT '| Propriedade | Valor |';

SELECT '|---|---|';

SELECT '| Banco de dados | ' || current_database() || ' |';

SELECT '| Schema | mesasync |';

SELECT '| PostgreSQL | '
    || current_setting('server_version') || ' |';

SELECT '| Data de geração | '
    || TO_CHAR(
        CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza',
        'DD/MM/YYYY HH24:MI:SS'
    ) || ' |';

SELECT '| Versão Flyway | '
    || COALESCE(
        (
            SELECT version
            FROM mesasync.flyway_schema_history
            WHERE success = TRUE
                AND version IS NOT NULL
            ORDER BY installed_rank DESC
            LIMIT 1
        ),
        'Não identificada'
    ) || ' |';

SELECT '';

SELECT 'Documento gerado automaticamente a partir dos metadados do PostgreSQL.';

SELECT 'A tabela interna flyway_schema_history não integra as tabelas de negócio.';

SELECT '';


-- ============================================================
-- 2. RESUMO ESTRUTURAL
-- ============================================================

SELECT '## 2. Resumo estrutural';

SELECT '';

SELECT '| Objeto | Quantidade |';

SELECT '|---|---:|';

SELECT '| Tabelas | ' || COUNT(*) || ' |'
FROM information_schema.tables
WHERE table_schema = 'mesasync'
    AND table_type = 'BASE TABLE'
    AND table_name <> 'flyway_schema_history';

SELECT '| Views | ' || COUNT(*) || ' |'
FROM information_schema.views
WHERE table_schema = 'mesasync';

SELECT '| Funções | ' || COUNT(*) || ' |'
FROM information_schema.routines
WHERE routine_schema = 'mesasync'
    AND routine_type = 'FUNCTION';

SELECT '| Índices | ' || COUNT(*) || ' |'
FROM pg_indexes
WHERE schemaname = 'mesasync'
    AND tablename <> 'flyway_schema_history';

SELECT '| Gatilhos próprios | ' || COUNT(*) || ' |'
FROM pg_trigger AS t
JOIN pg_class AS c
    ON c.oid = t.tgrelid
JOIN pg_namespace AS n
    ON n.oid = c.relnamespace
WHERE n.nspname = 'mesasync'
    AND NOT t.tgisinternal;

SELECT '';

SELECT '## 3. Convenções';

SELECT '';

SELECT '- PK: chave primária.';

SELECT '- FK: chave estrangeira.';

SELECT '- UNIQUE: restrição de unicidade.';

SELECT '- CHECK: restrição de validação.';

SELECT '- NULL: ausência de valor.';

SELECT '- IDENTITY: coluna com geração automática de identificadores.';

SELECT '- GENERATED: coluna calculada automaticamente.';

SELECT '- O símbolo "—" indica uma informação não aplicável ou não documentada.';

SELECT '';


-- ============================================================
-- 3. DOCUMENTACAO DAS TABELAS
-- ============================================================

SELECT '## 4. Tabelas do sistema';

SELECT '';

WITH tabelas AS (

    SELECT

        c.oid AS tabela_oid,

        c.relname AS tabela,

        COALESCE(
            obj_description(c.oid, 'pg_class'),
            'Sem comentário cadastrado no banco.'
        ) AS descricao

    FROM pg_class AS c

    JOIN pg_namespace AS n
        ON n.oid = c.relnamespace

    WHERE n.nspname = 'mesasync'

        AND c.relkind IN ('r', 'p')

        AND c.relname <> 'flyway_schema_history'

),

colunas AS (

    SELECT

        t.tabela_oid,

        a.attnum AS ordem,

        a.attname AS coluna,

        format_type(
            a.atttypid,
            a.atttypmod
        ) AS tipo,

        CASE
            WHEN a.attnotnull THEN 'Não'
            ELSE 'Sim'
        END AS aceita_null,

        CASE

            WHEN a.attidentity = 'a'
                THEN 'IDENTITY ALWAYS'

            WHEN a.attidentity = 'd'
                THEN 'IDENTITY BY DEFAULT'

            WHEN a.attgenerated <> ''
                THEN 'GENERATED'

            ELSE '—'

        END AS geracao,

        COALESCE(
            pg_get_expr(d.adbin, d.adrelid),
            '—'
        ) AS valor_padrao,

        COALESCE(

            NULLIF(

                CONCAT_WS(
                    ', ',

                    CASE WHEN EXISTS (

                        SELECT 1

                        FROM pg_constraint AS ct

                        WHERE ct.conrelid = t.tabela_oid

                            AND ct.contype = 'p'

                            AND a.attnum = ANY(ct.conkey)

                    ) THEN 'PK' END,

                    CASE WHEN EXISTS (

                        SELECT 1

                        FROM pg_constraint AS ct

                        WHERE ct.conrelid = t.tabela_oid

                            AND ct.contype = 'f'

                            AND a.attnum = ANY(ct.conkey)

                    ) THEN 'FK' END,

                    CASE WHEN EXISTS (

                        SELECT 1

                        FROM pg_constraint AS ct

                        WHERE ct.conrelid = t.tabela_oid

                            AND ct.contype = 'u'

                            AND a.attnum = ANY(ct.conkey)

                    ) THEN 'UNIQUE' END

                ),

                ''

            ),

            '—'

        ) AS chaves,

        COALESCE(
            col_description(t.tabela_oid, a.attnum),
            '—'
        ) AS descricao

    FROM tabelas AS t

    JOIN pg_attribute AS a
        ON a.attrelid = t.tabela_oid

    LEFT JOIN pg_attrdef AS d
        ON d.adrelid = a.attrelid
        AND d.adnum = a.attnum

    WHERE a.attnum > 0
        AND NOT a.attisdropped

),

restricoes AS (

    SELECT

        t.tabela_oid,

        ct.conname AS nome,

        CASE ct.contype

            WHEN 'p' THEN 'PRIMARY KEY'

            WHEN 'f' THEN 'FOREIGN KEY'

            WHEN 'u' THEN 'UNIQUE'

            WHEN 'c' THEN 'CHECK'

            WHEN 'n' THEN 'NOT NULL'

            WHEN 'x' THEN 'EXCLUDE'

            ELSE ct.contype::TEXT

        END AS tipo,

        pg_get_constraintdef(ct.oid, TRUE)
            AS definicao

    FROM tabelas AS t

    JOIN pg_constraint AS ct
        ON ct.conrelid = t.tabela_oid

),

indices AS (

    SELECT

        t.tabela_oid,

        i.indexname AS nome,

        i.indexdef AS definicao

    FROM tabelas AS t

    JOIN pg_indexes AS i
        ON i.schemaname = 'mesasync'
        AND i.tablename = t.tabela

),

gatilhos AS (

    SELECT

        t.tabela_oid,

        tr.tgname AS nome,

        pg_get_triggerdef(tr.oid, TRUE)
            AS definicao

    FROM tabelas AS t

    JOIN pg_trigger AS tr
        ON tr.tgrelid = t.tabela_oid

    WHERE NOT tr.tgisinternal

)

SELECT

    '### 4.'

    || ROW_NUMBER() OVER (ORDER BY t.tabela)

    || '. '

    || t.tabela

    || E'\n\n'

    || t.descricao

    || E'\n\n'

    || '**Colunas**'

    || E'\n\n'

    || '| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |'

    || E'\n'

    || '|---|---|---|---|---|---|---|'

    || E'\n'

    || COALESCE(

        (

            SELECT STRING_AGG(

                '| ' || c.coluna

                || ' | ' || c.tipo

                || ' | ' || c.aceita_null

                || ' | ' || c.geracao

                || ' | ' || REPLACE(
                    REGEXP_REPLACE(
                        c.valor_padrao,
                        E'[\r\n]+',
                        ' ',
                        'g'
                    ),
                    '|',
                    '&#124;'
                )

                || ' | ' || c.chaves

                || ' | ' || REPLACE(
                    REGEXP_REPLACE(
                        c.descricao,
                        E'[\r\n]+',
                        ' ',
                        'g'
                    ),
                    '|',
                    '&#124;'
                )

                || ' |',

                E'\n'

                ORDER BY c.ordem

            )

            FROM colunas AS c

            WHERE c.tabela_oid = t.tabela_oid

        ),

        'Nenhuma coluna encontrada.'

    )

    || E'\n\n'

    || '**Restrições**'

    || E'\n\n'

    || COALESCE(

        (

            SELECT STRING_AGG(

                '- `' || r.nome || '` — '

                || r.tipo

                || ': `' || r.definicao || '`',

                E'\n'

                ORDER BY r.tipo, r.nome

            )

            FROM restricoes AS r

            WHERE r.tabela_oid = t.tabela_oid

        ),

        'Nenhuma restrição cadastrada.'

    )

    || E'\n\n'

    || '**Índices**'

    || E'\n\n'

    || COALESCE(

        (

            SELECT STRING_AGG(

                '- `' || i.nome || '`: `'

                || i.definicao || '`',

                E'\n'

                ORDER BY i.nome

            )

            FROM indices AS i

            WHERE i.tabela_oid = t.tabela_oid

        ),

        'Nenhum índice cadastrado.'

    )

    || E'\n\n'

    || '**Gatilhos**'

    || E'\n\n'

    || COALESCE(

        (

            SELECT STRING_AGG(

                '- `' || g.nome || '`: `'

                || g.definicao || '`',

                E'\n'

                ORDER BY g.nome

            )

            FROM gatilhos AS g

            WHERE g.tabela_oid = t.tabela_oid

        ),

        'Nenhum gatilho próprio cadastrado.'

    )

    || E'\n\n---\n'

FROM tabelas AS t

ORDER BY t.tabela;


-- ============================================================
-- 4. RELACIONAMENTOS
-- ============================================================

SELECT '';

SELECT '## 5. Relacionamentos entre tabelas';

SELECT '';

SELECT 'As definições abaixo são extraídas das chaves estrangeiras efetivamente cadastradas.';

SELECT '';

SELECT

    '- **'

    || origem.relname

    || ' → '

    || destino.relname

    || '** — `'

    || ct.conname

    || '`: `'

    || pg_get_constraintdef(ct.oid, TRUE)

    || '`'

FROM pg_constraint AS ct

JOIN pg_class AS origem
    ON origem.oid = ct.conrelid

JOIN pg_class AS destino
    ON destino.oid = ct.confrelid

JOIN pg_namespace AS n
    ON n.oid = origem.relnamespace

WHERE n.nspname = 'mesasync'

    AND ct.contype = 'f'

    AND origem.relname <> 'flyway_schema_history'

ORDER BY origem.relname, ct.conname;


-- ============================================================
-- 5. DOCUMENTACAO DAS VIEWS
-- ============================================================

SELECT '';

SELECT '## 6. Views operacionais e analíticas';

SELECT '';

WITH views AS (

    SELECT

        c.oid AS view_oid,

        c.relname AS nome,

        COALESCE(
            obj_description(c.oid, 'pg_class'),
            'Sem comentário cadastrado.'
        ) AS descricao

    FROM pg_class AS c

    JOIN pg_namespace AS n
        ON n.oid = c.relnamespace

    WHERE n.nspname = 'mesasync'

        AND c.relkind = 'v'

)

SELECT

    '### 6.'

    || ROW_NUMBER() OVER (ORDER BY v.nome)

    || '. '

    || v.nome

    || E'\n\n'

    || v.descricao

    || E'\n\n'

    || '| Coluna | Tipo de dado |'

    || E'\n'

    || '|---|---|'

    || E'\n'

    || COALESCE(

        (

            SELECT STRING_AGG(

                '| ' || a.attname

                || ' | '

                || format_type(
                    a.atttypid,
                    a.atttypmod
                )

                || ' |',

                E'\n'

                ORDER BY a.attnum

            )

            FROM pg_attribute AS a

            WHERE a.attrelid = v.view_oid

                AND a.attnum > 0

                AND NOT a.attisdropped

        ),

        'Nenhuma coluna encontrada.'

    )

    || E'\n\n'

    || '**Definição SQL**'

    || E'\n\n'

    || '```sql'

    || E'\n'

    || pg_get_viewdef(v.view_oid, TRUE)

    || E'\n'

    || '```'

    || E'\n'

FROM views AS v

ORDER BY v.nome;


-- ============================================================
-- 6. FUNCOES
-- ============================================================

SELECT '';

SELECT '## 7. Catálogo de funções';

SELECT '';

SELECT '| Função | Argumentos | Retorno | Linguagem |';

SELECT '|---|---|---|---|';

SELECT

    '| ' || p.proname

    || ' | '

    || REPLACE(
        pg_get_function_arguments(p.oid),
        '|',
        '&#124;'
    )

    || ' | '

    || pg_get_function_result(p.oid)

    || ' | '

    || l.lanname

    || ' |'

FROM pg_proc AS p

JOIN pg_namespace AS n
    ON n.oid = p.pronamespace

JOIN pg_language AS l
    ON l.oid = p.prolang

WHERE n.nspname = 'mesasync'

    AND p.prokind = 'f'

ORDER BY p.proname,
    pg_get_function_identity_arguments(p.oid);


-- ============================================================
-- 7. OBSERVACOES FINAIS
-- ============================================================

SELECT '';

SELECT '## 8. Manutenção do documento';

SELECT '';

SELECT 'Este documento deve ser regenerado após alterações na estrutura do banco.';

SELECT 'A participação de uma coluna em uma chave composta não implica unicidade individual.';

SELECT 'Índices únicos baseados em expressões devem ser consultados na seção de índices.';

SELECT 'As descrições dependem dos comentários cadastrados no PostgreSQL.';

SELECT 'As migrações SQL constituem a referência para a reprodução da estrutura.';

SELECT '';

SELECT '---';

SELECT '';

SELECT 'MesaSync Database — Dicionário de dados gerado automaticamente.';

ROLLBACK;
