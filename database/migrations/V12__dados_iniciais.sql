
-- ============================================================
-- MesaSync Database
-- Migracao: V12 - Dados iniciais
--
-- Responsabilidade:
-- Disponibilizar os registros essenciais para a inicializacao
-- do sistema, sem incluir dados operacionais ficticios.
-- ============================================================


-- ============================================================
-- 1. PERFIS DE ACESSO
-- ============================================================

INSERT INTO mesasync.perfis (
    nome,
    descricao
)
VALUES
(
    'ADMINISTRADOR',
    'Responsavel pela administracao do sistema, usuarios e configuracoes.'
),
(
    'GESTOR',
    'Responsavel pelo planejamento, indicadores e decisoes de compra.'
),
(
    'OPERADOR',
    'Responsavel pelos registros operacionais de estoque, consumo e perdas.'
)
ON CONFLICT (nome)
DO NOTHING;


-- ============================================================
-- 2. UNIDADES DE MEDIDA
-- ============================================================

INSERT INTO mesasync.unidades_medida (
    nome,
    sigla,
    grandeza,
    ativo
)
VALUES

-- Unidades de massa.

(
    'Quilograma',
    'kg',
    'MASSA',
    TRUE
),
(
    'Grama',
    'g',
    'MASSA',
    TRUE
),

-- Unidades de volume.

(
    'Litro',
    'L',
    'VOLUME',
    TRUE
),
(
    'Mililitro',
    'mL',
    'VOLUME',
    TRUE
),

-- Unidades de contagem.

(
    'Unidade',
    'un',
    'CONTAGEM',
    TRUE
),
(
    'Duzia',
    'dz',
    'CONTAGEM',
    TRUE
),

-- Unidades comerciais de embalagem.

(
    'Caixa',
    'cx',
    'EMBALAGEM',
    TRUE
),
(
    'Pacote',
    'pct',
    'EMBALAGEM',
    TRUE
),
(
    'Saco',
    'sc',
    'EMBALAGEM',
    TRUE
)

ON CONFLICT (sigla)
DO NOTHING;


-- ============================================================
-- 3. VALIDACAO DOS DADOS ESSENCIAIS
-- ============================================================

DO $$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM mesasync.perfis
        WHERE nome IN (
            'ADMINISTRADOR',
            'GESTOR',
            'OPERADOR'
        )
    ) <> 3
    THEN

        RAISE EXCEPTION
            'Falha na inicializacao dos perfis de acesso.';

    END IF;


    IF (
        SELECT COUNT(*)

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

        WHERE u.ativo = TRUE

    ) <> 9
    THEN

        RAISE EXCEPTION
            'Falha na inicializacao das unidades de medida.';

    END IF;


    RAISE NOTICE
        'Dados iniciais do MesaSync validados com sucesso.';

END;
$$;
