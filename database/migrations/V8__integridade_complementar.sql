
-- ============================================================
-- MesaSync Database
-- Migracao: V8 - Integridade complementar
--
-- Responsabilidade:
-- Complementar os relacionamentos entre os modulos
-- e reforcar as restricoes de integridade dos dados.
-- ============================================================


-- ============================================================
-- 1. INTEGRACAO ENTRE COMPRAS E RECEBIMENTOS
-- ============================================================


-- Permite identificar a compra associada ao recebimento.
-- Recebimentos sem pedido anterior continuam permitidos.

ALTER TABLE mesasync.recebimentos

    ADD COLUMN compra_id BIGINT,

    ADD CONSTRAINT fk_recebimentos_compra_fornecedor
        FOREIGN KEY (
            compra_id,
            fornecedor_id
        )
        REFERENCES mesasync.compras (
            id,
            fornecedor_id
        )
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    ADD CONSTRAINT uq_recebimentos_id_compra
        UNIQUE (id, compra_id);


-- Chave complementar para identificar o item comprado
-- e garantir a correspondencia entre pedido, produto
-- e conversao utilizada.

ALTER TABLE mesasync.compra_itens

    ADD CONSTRAINT uq_compra_itens_origem
        UNIQUE (
            id,
            compra_id,
            produto_id,
            conversao_produto_id
        );


-- Relaciona cada item recebido ao respectivo item comprado.
-- Permite varios recebimentos para um mesmo item de compra.

ALTER TABLE mesasync.recebimento_itens

    ADD COLUMN compra_id BIGINT,

    ADD COLUMN compra_item_id BIGINT,

    ADD CONSTRAINT fk_recebimento_itens_compra_item
        FOREIGN KEY (
            compra_item_id,
            compra_id,
            produto_id,
            conversao_produto_id
        )
        REFERENCES mesasync.compra_itens (
            id,
            compra_id,
            produto_id,
            conversao_produto_id
        )
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    ADD CONSTRAINT fk_recebimento_itens_pedido
        FOREIGN KEY (
            recebimento_id,
            compra_id
        )
        REFERENCES mesasync.recebimentos (
            id,
            compra_id
        )
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    ADD CONSTRAINT ck_recebimento_itens_vinculo_compra
        CHECK (
            (
                compra_id IS NULL
                AND compra_item_id IS NULL
            )
            OR
            (
                compra_id IS NOT NULL
                AND compra_item_id IS NOT NULL
            )
        );


-- ============================================================
-- 2. INTEGRIDADE DOS VALORES NUMERICOS
-- ============================================================


-- Impede valores especiais NaN nas conversoes.

ALTER TABLE mesasync.conversoes_produto

    ADD CONSTRAINT ck_conversoes_fator_valido
        CHECK (
            fator_conversao <> 'NaN'::NUMERIC
        );


-- Reforca a integridade dos parametros de reposicao.

ALTER TABLE mesasync.parametros_compra

    ADD CONSTRAINT ck_parametros_seguranca_valida
        CHECK (
            estoque_seguranca <> 'NaN'::NUMERIC
        ),

    ADD CONSTRAINT ck_parametros_multiplo_valido
        CHECK (
            multiplo_compra <> 'NaN'::NUMERIC
        );


-- Reforca a integridade dos precos dos fornecedores.

ALTER TABLE mesasync.fornecedor_produtos

    ADD CONSTRAINT ck_fornecedor_preco_valido
        CHECK (
            preco_embalagem IS NULL
            OR preco_embalagem <> 'NaN'::NUMERIC
        );


-- ============================================================
-- 3. INTEGRIDADE DAS DECISOES DE COMPRA
-- ============================================================


-- Preserva a quantidade originalmente sugerida
-- junto ao registro da decisao.

ALTER TABLE mesasync.decisoes_compra

    ADD COLUMN quantidade_sugerida_original NUMERIC(18,6);


-- Preenche a nova coluna caso ja existam decisoes.

UPDATE mesasync.decisoes_compra AS decisao

SET quantidade_sugerida_original =
    item.quantidade_sugerida

FROM mesasync.lista_compra_itens AS item

WHERE item.id = decisao.lista_compra_item_id;


-- Torna obrigatoria a quantidade original.

ALTER TABLE mesasync.decisoes_compra

    ALTER COLUMN quantidade_sugerida_original
        SET NOT NULL,

    ADD CONSTRAINT fk_decisoes_sugestao_original
        FOREIGN KEY (
            lista_compra_item_id,
            quantidade_sugerida_original
        )
        REFERENCES mesasync.lista_compra_itens (
            id,
            quantidade_sugerida
        )
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    ADD CONSTRAINT ck_decisoes_sugestao_original
        CHECK (
            quantidade_sugerida_original >= 0
            AND quantidade_sugerida_original <> 'NaN'::NUMERIC
        ),

    ADD CONSTRAINT ck_decisoes_aprovacao_original
        CHECK (
            tipo_decisao <> 'APROVADA'
            OR quantidade_aprovada =
                quantidade_sugerida_original
        ),

    ADD CONSTRAINT ck_decisoes_alteracao_quantidade
        CHECK (
            tipo_decisao <> 'ALTERADA'
            OR quantidade_aprovada <>
                quantidade_sugerida_original
        );


-- ============================================================
-- 4. INDICES DOS NOVOS RELACIONAMENTOS
-- ============================================================


CREATE INDEX idx_recebimentos_compra
    ON mesasync.recebimentos (compra_id);


CREATE INDEX idx_recebimento_itens_compra
    ON mesasync.recebimento_itens (compra_id);


CREATE INDEX idx_recebimento_itens_compra_item
    ON mesasync.recebimento_itens (compra_item_id);
