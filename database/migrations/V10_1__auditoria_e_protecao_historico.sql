
-- ============================================================
-- MesaSync Database
-- Migracao: V10.1 - Auditoria e protecao do historico
--
-- Responsabilidade:
-- Automatizar as datas de atualizacao e preservar os
-- registros historicos relevantes para a rastreabilidade
-- das operacoes do sistema.
-- ============================================================


-- ============================================================
-- 1. FUNCAO DE ATUALIZACAO AUTOMATICA DE TIMESTAMP
-- ============================================================


CREATE FUNCTION mesasync.fn_atualizar_timestamp()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    NEW.atualizado_em := clock_timestamp();

    RETURN NEW;

END;
$$;


COMMENT ON FUNCTION mesasync.fn_atualizar_timestamp()
IS 'Atualiza automaticamente a data de modificacao do registro.';


-- ============================================================
-- 2. TRIGGERS DE ATUALIZACAO AUTOMATICA
-- ============================================================


-- Usuarios.

CREATE TRIGGER trg_usuarios_atualizado_em
BEFORE UPDATE ON mesasync.usuarios
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- Produtos.

CREATE TRIGGER trg_produtos_atualizado_em
BEFORE UPDATE ON mesasync.produtos
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- Parametros de planejamento de compras.

CREATE TRIGGER trg_parametros_compra_atualizado_em
BEFORE UPDATE ON mesasync.parametros_compra
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- Fornecedores.

CREATE TRIGGER trg_fornecedores_atualizado_em
BEFORE UPDATE ON mesasync.fornecedores
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- Ofertas comerciais dos fornecedores.

CREATE TRIGGER trg_fornecedor_produtos_atualizado_em
BEFORE UPDATE ON mesasync.fornecedor_produtos
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- Calendario operacional.

CREATE TRIGGER trg_calendario_operacional_atualizado_em
BEFORE UPDATE ON mesasync.calendario_operacional
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- Historico diario de consumo.

CREATE TRIGGER trg_consumos_diarios_atualizado_em
BEFORE UPDATE ON mesasync.consumos_diarios
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- Listas de compras.

CREATE TRIGGER trg_listas_compras_atualizado_em
BEFORE UPDATE ON mesasync.listas_compras
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- Pedidos de compra.

CREATE TRIGGER trg_compras_atualizado_em
BEFORE UPDATE ON mesasync.compras
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_atualizar_timestamp();


-- ============================================================
-- 3. FUNCAO DE PROTECAO DOS REGISTROS HISTORICOS
-- ============================================================


CREATE FUNCTION mesasync.fn_proteger_historico()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    RAISE EXCEPTION
        'Operacao % nao permitida na tabela historica %.%',
        TG_OP,
        TG_TABLE_SCHEMA,
        TG_TABLE_NAME

        USING
            ERRCODE = '55000',
            HINT = 'Preserve o registro original e utilize uma operacao corretiva autorizada.';

END;
$$;


COMMENT ON FUNCTION mesasync.fn_proteger_historico()
IS 'Impede alteracoes, exclusoes e truncamentos em tabelas historicas protegidas.';


-- ============================================================
-- 4. PROTECAO DAS MOVIMENTACOES DE ESTOQUE
-- ============================================================


CREATE TRIGGER trg_movimentacoes_proteger_historico
BEFORE UPDATE OR DELETE
ON mesasync.movimentacoes_estoque
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_proteger_historico();


CREATE TRIGGER trg_movimentacoes_impedir_truncate
BEFORE TRUNCATE
ON mesasync.movimentacoes_estoque
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();


-- ============================================================
-- 5. PROTECAO DOS REGISTROS DE PERDAS
-- ============================================================


CREATE TRIGGER trg_perdas_proteger_historico
BEFORE UPDATE OR DELETE
ON mesasync.perdas
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_proteger_historico();


CREATE TRIGGER trg_perdas_impedir_truncate
BEFORE TRUNCATE
ON mesasync.perdas
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();


-- ============================================================
-- 6. PROTECAO DAS MEMORIAS DE CALCULO
-- ============================================================


CREATE TRIGGER trg_memorias_proteger_historico
BEFORE UPDATE OR DELETE
ON mesasync.memorias_calculo_compra
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_proteger_historico();


CREATE TRIGGER trg_memorias_impedir_truncate
BEFORE TRUNCATE
ON mesasync.memorias_calculo_compra
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();


-- ============================================================
-- 7. PROTECAO DAS DECISOES DOS GESTORES
-- ============================================================


CREATE TRIGGER trg_decisoes_proteger_historico
BEFORE UPDATE OR DELETE
ON mesasync.decisoes_compra
FOR EACH ROW
EXECUTE FUNCTION mesasync.fn_proteger_historico();


CREATE TRIGGER trg_decisoes_impedir_truncate
BEFORE TRUNCATE
ON mesasync.decisoes_compra
FOR EACH STATEMENT
EXECUTE FUNCTION mesasync.fn_proteger_historico();

