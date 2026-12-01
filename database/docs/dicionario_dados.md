# Dicionário de Dados — MesaSync

## 1. Identificação do banco

| Propriedade | Valor |
|---|---|
| Banco de dados | mesasync_dev |
| Schema | mesasync |
| PostgreSQL | 18.4 |
| Data de geração | 01/12/2026 19:28:37 |
| Versão Flyway | 12.2 |

Documento gerado automaticamente a partir dos metadados do PostgreSQL.
A tabela interna flyway_schema_history não integra as tabelas de negócio.

## 2. Resumo estrutural

| Objeto | Quantidade |
|---|---:|
| Tabelas | 25 |
| Views | 11 |
| Funções | 35 |
| Índices | 112 |
| Gatilhos próprios | 37 |

## 3. Convenções

- PK: chave primária.
- FK: chave estrangeira.
- UNIQUE: restrição de unicidade.
- CHECK: restrição de validação.
- NULL: ausência de valor.
- IDENTITY: coluna com geração automática de identificadores.
- GENERATED: coluna calculada automaticamente.
- O símbolo "—" indica uma informação não aplicável ou não documentada.

## 4. Tabelas do sistema

### 4.1. calendario_operacional

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| data_referencia | date | Não | — | — | PK | — |
| situacao | character varying(20) | Não | — | 'NAO_CONFIRMADO'::character varying | — | — |
| evento_especial | character varying(150) | Sim | — | — | — | — |
| observacoes | text | Sim | — | — | — | — |
| atualizado_por | bigint | Sim | — | — | FK | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_calendario_evento` — CHECK: `CHECK (evento_especial IS NULL OR btrim(evento_especial::text) <> ''::text)`
- `ck_calendario_situacao` — CHECK: `CHECK (situacao::text = ANY (ARRAY['ABERTO'::character varying, 'FECHADO'::character varying, 'NAO_CONFIRMADO'::character varying]::text[]))`
- `fk_calendario_usuario` — FOREIGN KEY: `FOREIGN KEY (atualizado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `calendario_operacional_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `calendario_operacional_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `calendario_operacional_data_referencia_not_null` — NOT NULL: `NOT NULL data_referencia`
- `calendario_operacional_situacao_not_null` — NOT NULL: `NOT NULL situacao`
- `pk_calendario_operacional` — PRIMARY KEY: `PRIMARY KEY (data_referencia)`

**Índices**

- `idx_calendario_atualizado_por`: `CREATE INDEX idx_calendario_atualizado_por ON mesasync.calendario_operacional USING btree (atualizado_por)`
- `idx_calendario_situacao`: `CREATE INDEX idx_calendario_situacao ON mesasync.calendario_operacional USING btree (situacao)`
- `pk_calendario_operacional`: `CREATE UNIQUE INDEX pk_calendario_operacional ON mesasync.calendario_operacional USING btree (data_referencia)`

**Gatilhos**

- `trg_calendario_operacional_atualizado_em`: `CREATE TRIGGER trg_calendario_operacional_atualizado_em BEFORE UPDATE ON calendario_operacional FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`

---

### 4.2. categorias

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| nome | character varying(80) | Não | — | — | UNIQUE | — |
| descricao | text | Sim | — | — | — | — |
| ativo | boolean | Não | — | true | — | — |

**Restrições**

- `ck_categorias_nome` — CHECK: `CHECK (btrim(nome::text) <> ''::text)`
- `categorias_ativo_not_null` — NOT NULL: `NOT NULL ativo`
- `categorias_id_not_null` — NOT NULL: `NOT NULL id`
- `categorias_nome_not_null` — NOT NULL: `NOT NULL nome`
- `pk_categorias` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_categorias_nome` — UNIQUE: `UNIQUE (nome)`

**Índices**

- `pk_categorias`: `CREATE UNIQUE INDEX pk_categorias ON mesasync.categorias USING btree (id)`
- `uq_categorias_nome`: `CREATE UNIQUE INDEX uq_categorias_nome ON mesasync.categorias USING btree (nome)`

**Gatilhos**

Nenhum gatilho próprio cadastrado.

---

### 4.3. compra_itens

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| compra_id | bigint | Não | — | — | FK, UNIQUE | — |
| fornecedor_id | bigint | Não | — | — | FK | — |
| lista_compra_item_id | bigint | Não | — | — | FK | — |
| decisao_compra_id | bigint | Não | — | — | FK, UNIQUE | — |
| tipo_decisao | character varying(20) | Não | — | — | FK | — |
| produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| fornecedor_produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| conversao_produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| quantidade_embalagens | numeric(14,3) | Não | — | — | — | — |
| fator_conversao_aplicado | numeric(18,9) | Não | — | — | — | — |
| quantidade_base | numeric(18,6) | Sim | GENERATED | (quantidade_embalagens * fator_conversao_aplicado) | — | — |
| preco_embalagem | numeric(14,2) | Não | — | — | — | — |
| valor_total | numeric(20,2) | Sim | GENERATED | (quantidade_embalagens * preco_embalagem) | — | — |
| observacoes | text | Sim | — | — | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_compra_itens_decisao` — CHECK: `CHECK (tipo_decisao::text = ANY (ARRAY['APROVADA'::character varying, 'ALTERADA'::character varying]::text[]))`
- `ck_compra_itens_embalagens` — CHECK: `CHECK (quantidade_embalagens > 0::numeric AND quantidade_embalagens <> 'NaN'::numeric)`
- `ck_compra_itens_fator` — CHECK: `CHECK (fator_conversao_aplicado > 0::numeric AND fator_conversao_aplicado <> 'NaN'::numeric)`
- `ck_compra_itens_preco` — CHECK: `CHECK (preco_embalagem >= 0::numeric AND preco_embalagem <> 'NaN'::numeric)`
- `ck_compra_itens_quantidade_base` — CHECK: `CHECK (quantidade_base > 0::numeric AND quantidade_base <> 'NaN'::numeric)`
- `fk_compra_itens_compra` — FOREIGN KEY: `FOREIGN KEY (compra_id, fornecedor_id) REFERENCES compras(id, fornecedor_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_compra_itens_decisao` — FOREIGN KEY: `FOREIGN KEY (decisao_compra_id, lista_compra_item_id, tipo_decisao) REFERENCES decisoes_compra(id, lista_compra_item_id, tipo_decisao) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_compra_itens_lista` — FOREIGN KEY: `FOREIGN KEY (lista_compra_item_id, produto_id) REFERENCES lista_compra_itens(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_compra_itens_oferta` — FOREIGN KEY: `FOREIGN KEY (fornecedor_produto_id, fornecedor_id, produto_id, conversao_produto_id) REFERENCES fornecedor_produtos(id, fornecedor_id, produto_id, conversao_produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `compra_itens_compra_id_not_null` — NOT NULL: `NOT NULL compra_id`
- `compra_itens_conversao_produto_id_not_null` — NOT NULL: `NOT NULL conversao_produto_id`
- `compra_itens_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `compra_itens_decisao_compra_id_not_null` — NOT NULL: `NOT NULL decisao_compra_id`
- `compra_itens_fator_conversao_aplicado_not_null` — NOT NULL: `NOT NULL fator_conversao_aplicado`
- `compra_itens_fornecedor_id_not_null` — NOT NULL: `NOT NULL fornecedor_id`
- `compra_itens_fornecedor_produto_id_not_null` — NOT NULL: `NOT NULL fornecedor_produto_id`
- `compra_itens_id_not_null` — NOT NULL: `NOT NULL id`
- `compra_itens_lista_compra_item_id_not_null` — NOT NULL: `NOT NULL lista_compra_item_id`
- `compra_itens_preco_embalagem_not_null` — NOT NULL: `NOT NULL preco_embalagem`
- `compra_itens_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `compra_itens_quantidade_embalagens_not_null` — NOT NULL: `NOT NULL quantidade_embalagens`
- `compra_itens_tipo_decisao_not_null` — NOT NULL: `NOT NULL tipo_decisao`
- `pk_compra_itens` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_compra_itens_id_produto` — UNIQUE: `UNIQUE (id, produto_id)`
- `uq_compra_itens_oferta_decisao` — UNIQUE: `UNIQUE (compra_id, fornecedor_produto_id, decisao_compra_id)`
- `uq_compra_itens_origem` — UNIQUE: `UNIQUE (id, compra_id, produto_id, conversao_produto_id)`

**Índices**

- `idx_compra_itens_decisao`: `CREATE INDEX idx_compra_itens_decisao ON mesasync.compra_itens USING btree (decisao_compra_id)`
- `idx_compra_itens_lista`: `CREATE INDEX idx_compra_itens_lista ON mesasync.compra_itens USING btree (lista_compra_item_id)`
- `idx_compra_itens_oferta`: `CREATE INDEX idx_compra_itens_oferta ON mesasync.compra_itens USING btree (fornecedor_produto_id)`
- `idx_compra_itens_produto`: `CREATE INDEX idx_compra_itens_produto ON mesasync.compra_itens USING btree (produto_id)`
- `pk_compra_itens`: `CREATE UNIQUE INDEX pk_compra_itens ON mesasync.compra_itens USING btree (id)`
- `uq_compra_itens_id_produto`: `CREATE UNIQUE INDEX uq_compra_itens_id_produto ON mesasync.compra_itens USING btree (id, produto_id)`
- `uq_compra_itens_oferta_decisao`: `CREATE UNIQUE INDEX uq_compra_itens_oferta_decisao ON mesasync.compra_itens USING btree (compra_id, fornecedor_produto_id, decisao_compra_id)`
- `uq_compra_itens_origem`: `CREATE UNIQUE INDEX uq_compra_itens_origem ON mesasync.compra_itens USING btree (id, compra_id, produto_id, conversao_produto_id)`

**Gatilhos**

- `trg_compra_itens_impedir_truncate`: `CREATE TRIGGER trg_compra_itens_impedir_truncate BEFORE TRUNCATE ON compra_itens FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`
- `trg_compra_itens_validar`: `CREATE TRIGGER trg_compra_itens_validar BEFORE INSERT OR DELETE OR UPDATE ON compra_itens FOR EACH ROW EXECUTE FUNCTION fn_validar_item_compra()`

---

### 4.4. compras

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| fornecedor_id | bigint | Não | — | — | FK, UNIQUE | — |
| registrado_por | bigint | Não | — | — | FK | — |
| status | character varying(25) | Não | — | 'RASCUNHO'::character varying | — | — |
| numero_pedido | character varying(80) | Sim | — | — | — | — |
| data_pedido | date | Não | — | CURRENT_DATE | — | — |
| previsao_entrega | date | Sim | — | — | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| observacoes | text | Sim | — | — | — | — |
| chave_compra | uuid | Não | — | gen_random_uuid() | UNIQUE | — |
| versao_recebimentos | bigint | Não | — | 0 | — | — |

**Restrições**

- `ck_compras_previsao_entrega` — CHECK: `CHECK (previsao_entrega IS NULL OR previsao_entrega >= data_pedido)`
- `ck_compras_status` — CHECK: `CHECK (status::text = ANY (ARRAY['RASCUNHO'::character varying, 'SOLICITADA'::character varying, 'CONFIRMADA'::character varying, 'RECEBIDA_PARCIAL'::character varying, 'RECEBIDA'::character varying, 'CANCELADA'::character varying]::text[]))`
- `fk_compras_fornecedor` — FOREIGN KEY: `FOREIGN KEY (fornecedor_id) REFERENCES fornecedores(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_compras_usuario` — FOREIGN KEY: `FOREIGN KEY (registrado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `compras_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `compras_chave_compra_not_null` — NOT NULL: `NOT NULL chave_compra`
- `compras_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `compras_data_pedido_not_null` — NOT NULL: `NOT NULL data_pedido`
- `compras_fornecedor_id_not_null` — NOT NULL: `NOT NULL fornecedor_id`
- `compras_id_not_null` — NOT NULL: `NOT NULL id`
- `compras_registrado_por_not_null` — NOT NULL: `NOT NULL registrado_por`
- `compras_status_not_null` — NOT NULL: `NOT NULL status`
- `compras_versao_recebimentos_not_null` — NOT NULL: `NOT NULL versao_recebimentos`
- `pk_compras` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_compras_chave` — UNIQUE: `UNIQUE (chave_compra)`
- `uq_compras_id_fornecedor` — UNIQUE: `UNIQUE (id, fornecedor_id)`

**Índices**

- `idx_compras_entregas_pendentes`: `CREATE INDEX idx_compras_entregas_pendentes ON mesasync.compras USING btree (previsao_entrega, fornecedor_id) WHERE ((status)::text = ANY ((ARRAY['SOLICITADA'::character varying, 'CONFIRMADA'::character varying, 'RECEBIDA_PARCIAL'::character varying])::text[]))`
- `idx_compras_fornecedor`: `CREATE INDEX idx_compras_fornecedor ON mesasync.compras USING btree (fornecedor_id)`
- `idx_compras_status_data`: `CREATE INDEX idx_compras_status_data ON mesasync.compras USING btree (status, data_pedido)`
- `idx_compras_usuario`: `CREATE INDEX idx_compras_usuario ON mesasync.compras USING btree (registrado_por)`
- `pk_compras`: `CREATE UNIQUE INDEX pk_compras ON mesasync.compras USING btree (id)`
- `uq_compras_chave`: `CREATE UNIQUE INDEX uq_compras_chave ON mesasync.compras USING btree (chave_compra)`
- `uq_compras_id_fornecedor`: `CREATE UNIQUE INDEX uq_compras_id_fornecedor ON mesasync.compras USING btree (id, fornecedor_id)`

**Gatilhos**

- `trg_compras_atualizado_em`: `CREATE TRIGGER trg_compras_atualizado_em BEFORE UPDATE ON compras FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`
- `trg_compras_impedir_truncate`: `CREATE TRIGGER trg_compras_impedir_truncate BEFORE TRUNCATE ON compras FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`
- `trg_compras_validar_status`: `CREATE TRIGGER trg_compras_validar_status BEFORE INSERT OR DELETE OR UPDATE ON compras FOR EACH ROW EXECUTE FUNCTION fn_validar_status_compra()`

---

### 4.5. consumos_diarios

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| data_referencia | date | Não | — | — | FK, UNIQUE | — |
| quantidade_consumida | numeric(18,6) | Sim | — | — | — | — |
| status_dado | character varying(20) | Não | — | 'AUSENTE'::character varying | — | — |
| origem | character varying(20) | Não | — | 'PENDENTE'::character varying | — | — |
| observacoes | text | Sim | — | — | — | — |
| consolidado_em | timestamp with time zone | Sim | — | — | — | — |
| validado_por | bigint | Sim | — | — | FK | — |
| validado_em | timestamp with time zone | Sim | — | — | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_consumos_origem` — CHECK: `CHECK (origem::text = ANY (ARRAY['MOVIMENTACOES'::character varying, 'IMPORTACAO'::character varying, 'MANUAL'::character varying, 'PENDENTE'::character varying]::text[]))`
- `ck_consumos_origem_status` — CHECK: `CHECK (status_dado::text = 'AUSENTE'::text AND origem::text = 'PENDENTE'::text OR status_dado::text <> 'AUSENTE'::text AND origem::text <> 'PENDENTE'::text)`
- `ck_consumos_quantidade` — CHECK: `CHECK (quantidade_consumida >= 0::numeric AND quantidade_consumida <> 'NaN'::numeric)`
- `ck_consumos_status` — CHECK: `CHECK (status_dado::text = ANY (ARRAY['REGISTRADO'::character varying, 'ZERO_CONFIRMADO'::character varying, 'AUSENTE'::character varying, 'INCONSISTENTE'::character varying]::text[]))`
- `ck_consumos_status_quantidade` — CHECK: `CHECK (status_dado::text = 'REGISTRADO'::text AND quantidade_consumida IS NOT NULL AND quantidade_consumida > 0::numeric OR status_dado::text = 'ZERO_CONFIRMADO'::text AND quantidade_consumida IS NOT NULL AND quantidade_consumida = 0::numeric OR status_dado::text = 'AUSENTE'::text AND quantidade_consumida IS NULL OR status_dado::text = 'INCONSISTENTE'::text AND observacoes IS NOT NULL AND btrim(observacoes) <> ''::text)`
- `ck_consumos_validacao` — CHECK: `CHECK (validado_por IS NULL AND validado_em IS NULL OR validado_por IS NOT NULL AND validado_em IS NOT NULL AND (status_dado::text = ANY (ARRAY['REGISTRADO'::character varying, 'ZERO_CONFIRMADO'::character varying]::text[])))`
- `fk_consumos_calendario` — FOREIGN KEY: `FOREIGN KEY (data_referencia) REFERENCES calendario_operacional(data_referencia) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_consumos_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_consumos_usuario_validador` — FOREIGN KEY: `FOREIGN KEY (validado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `consumos_diarios_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `consumos_diarios_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `consumos_diarios_data_referencia_not_null` — NOT NULL: `NOT NULL data_referencia`
- `consumos_diarios_id_not_null` — NOT NULL: `NOT NULL id`
- `consumos_diarios_origem_not_null` — NOT NULL: `NOT NULL origem`
- `consumos_diarios_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `consumos_diarios_status_dado_not_null` — NOT NULL: `NOT NULL status_dado`
- `pk_consumos_diarios` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_consumos_produto_data` — UNIQUE: `UNIQUE (produto_id, data_referencia)`

**Índices**

- `idx_consumos_data`: `CREATE INDEX idx_consumos_data ON mesasync.consumos_diarios USING btree (data_referencia)`
- `idx_consumos_historico_conhecido`: `CREATE INDEX idx_consumos_historico_conhecido ON mesasync.consumos_diarios USING btree (produto_id, data_referencia) WHERE ((status_dado)::text = ANY ((ARRAY['REGISTRADO'::character varying, 'ZERO_CONFIRMADO'::character varying])::text[]))`
- `idx_consumos_status_data`: `CREATE INDEX idx_consumos_status_data ON mesasync.consumos_diarios USING btree (status_dado, data_referencia)`
- `idx_consumos_validado_por`: `CREATE INDEX idx_consumos_validado_por ON mesasync.consumos_diarios USING btree (validado_por)`
- `pk_consumos_diarios`: `CREATE UNIQUE INDEX pk_consumos_diarios ON mesasync.consumos_diarios USING btree (id)`
- `uq_consumos_produto_data`: `CREATE UNIQUE INDEX uq_consumos_produto_data ON mesasync.consumos_diarios USING btree (produto_id, data_referencia)`

**Gatilhos**

- `trg_consumos_diarios_atualizado_em`: `CREATE TRIGGER trg_consumos_diarios_atualizado_em BEFORE UPDATE ON consumos_diarios FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`

---

### 4.6. conversoes_produto

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| unidade_origem_id | bigint | Não | — | — | FK, UNIQUE | — |
| fator_conversao | numeric(18,9) | Não | — | — | UNIQUE | — |
| descricao | character varying(150) | Não | — | — | — | — |
| ativo | boolean | Não | — | true | — | — |

**Restrições**

- `ck_conversoes_descricao` — CHECK: `CHECK (btrim(descricao::text) <> ''::text)`
- `ck_conversoes_fator` — CHECK: `CHECK (fator_conversao > 0::numeric)`
- `ck_conversoes_fator_valido` — CHECK: `CHECK (fator_conversao <> 'NaN'::numeric)`
- `fk_conversoes_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_conversoes_unidade_origem` — FOREIGN KEY: `FOREIGN KEY (unidade_origem_id) REFERENCES unidades_medida(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `conversoes_produto_ativo_not_null` — NOT NULL: `NOT NULL ativo`
- `conversoes_produto_descricao_not_null` — NOT NULL: `NOT NULL descricao`
- `conversoes_produto_fator_conversao_not_null` — NOT NULL: `NOT NULL fator_conversao`
- `conversoes_produto_id_not_null` — NOT NULL: `NOT NULL id`
- `conversoes_produto_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `conversoes_produto_unidade_origem_id_not_null` — NOT NULL: `NOT NULL unidade_origem_id`
- `pk_conversoes_produto` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_conversoes_apresentacao` — UNIQUE: `UNIQUE (produto_id, unidade_origem_id, fator_conversao)`
- `uq_conversoes_id_produto` — UNIQUE: `UNIQUE (id, produto_id)`

**Índices**

- `idx_conversoes_unidade_origem`: `CREATE INDEX idx_conversoes_unidade_origem ON mesasync.conversoes_produto USING btree (unidade_origem_id)`
- `pk_conversoes_produto`: `CREATE UNIQUE INDEX pk_conversoes_produto ON mesasync.conversoes_produto USING btree (id)`
- `uq_conversoes_apresentacao`: `CREATE UNIQUE INDEX uq_conversoes_apresentacao ON mesasync.conversoes_produto USING btree (produto_id, unidade_origem_id, fator_conversao)`
- `uq_conversoes_id_produto`: `CREATE UNIQUE INDEX uq_conversoes_id_produto ON mesasync.conversoes_produto USING btree (id, produto_id)`

**Gatilhos**

Nenhum gatilho próprio cadastrado.

---

### 4.7. decisoes_compra

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| lista_compra_item_id | bigint | Não | — | — | FK, UNIQUE | — |
| usuario_id | bigint | Não | — | — | FK | — |
| tipo_decisao | character varying(20) | Não | — | — | UNIQUE | — |
| quantidade_aprovada | numeric(18,6) | Não | — | — | — | — |
| justificativa | text | Sim | — | — | — | — |
| decidido_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| chave_decisao | uuid | Não | — | gen_random_uuid() | UNIQUE | — |
| quantidade_sugerida_original | numeric(18,6) | Não | — | — | FK | — |

**Restrições**

- `ck_decisoes_alteracao_quantidade` — CHECK: `CHECK (tipo_decisao::text <> 'ALTERADA'::text OR quantidade_aprovada <> quantidade_sugerida_original)`
- `ck_decisoes_aprovacao_original` — CHECK: `CHECK (tipo_decisao::text <> 'APROVADA'::text OR quantidade_aprovada = quantidade_sugerida_original)`
- `ck_decisoes_justificativa` — CHECK: `CHECK (tipo_decisao::text = 'APROVADA'::text OR justificativa IS NOT NULL AND btrim(justificativa) <> ''::text)`
- `ck_decisoes_quantidade` — CHECK: `CHECK (quantidade_aprovada <> 'NaN'::numeric AND (tipo_decisao::text = 'REJEITADA'::text AND quantidade_aprovada = 0::numeric OR (tipo_decisao::text = ANY (ARRAY['APROVADA'::character varying, 'ALTERADA'::character varying]::text[])) AND quantidade_aprovada > 0::numeric))`
- `ck_decisoes_sugestao_original` — CHECK: `CHECK (quantidade_sugerida_original >= 0::numeric AND quantidade_sugerida_original <> 'NaN'::numeric)`
- `ck_decisoes_tipo` — CHECK: `CHECK (tipo_decisao::text = ANY (ARRAY['APROVADA'::character varying, 'ALTERADA'::character varying, 'REJEITADA'::character varying]::text[]))`
- `fk_decisoes_lista_item` — FOREIGN KEY: `FOREIGN KEY (lista_compra_item_id) REFERENCES lista_compra_itens(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_decisoes_sugestao_original` — FOREIGN KEY: `FOREIGN KEY (lista_compra_item_id, quantidade_sugerida_original) REFERENCES lista_compra_itens(id, quantidade_sugerida) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_decisoes_usuario` — FOREIGN KEY: `FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `decisoes_compra_chave_decisao_not_null` — NOT NULL: `NOT NULL chave_decisao`
- `decisoes_compra_decidido_em_not_null` — NOT NULL: `NOT NULL decidido_em`
- `decisoes_compra_id_not_null` — NOT NULL: `NOT NULL id`
- `decisoes_compra_lista_compra_item_id_not_null` — NOT NULL: `NOT NULL lista_compra_item_id`
- `decisoes_compra_quantidade_aprovada_not_null` — NOT NULL: `NOT NULL quantidade_aprovada`
- `decisoes_compra_quantidade_sugerida_original_not_null` — NOT NULL: `NOT NULL quantidade_sugerida_original`
- `decisoes_compra_tipo_decisao_not_null` — NOT NULL: `NOT NULL tipo_decisao`
- `decisoes_compra_usuario_id_not_null` — NOT NULL: `NOT NULL usuario_id`
- `pk_decisoes_compra` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_decisoes_chave` — UNIQUE: `UNIQUE (chave_decisao)`
- `uq_decisoes_id_item_tipo` — UNIQUE: `UNIQUE (id, lista_compra_item_id, tipo_decisao)`

**Índices**

- `idx_decisoes_item_data`: `CREATE INDEX idx_decisoes_item_data ON mesasync.decisoes_compra USING btree (lista_compra_item_id, decidido_em DESC, id DESC)`
- `idx_decisoes_usuario`: `CREATE INDEX idx_decisoes_usuario ON mesasync.decisoes_compra USING btree (usuario_id)`
- `pk_decisoes_compra`: `CREATE UNIQUE INDEX pk_decisoes_compra ON mesasync.decisoes_compra USING btree (id)`
- `uq_decisoes_chave`: `CREATE UNIQUE INDEX uq_decisoes_chave ON mesasync.decisoes_compra USING btree (chave_decisao)`
- `uq_decisoes_id_item_tipo`: `CREATE UNIQUE INDEX uq_decisoes_id_item_tipo ON mesasync.decisoes_compra USING btree (id, lista_compra_item_id, tipo_decisao)`

**Gatilhos**

- `trg_decisoes_impedir_truncate`: `CREATE TRIGGER trg_decisoes_impedir_truncate BEFORE TRUNCATE ON decisoes_compra FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`
- `trg_decisoes_proteger_historico`: `CREATE TRIGGER trg_decisoes_proteger_historico BEFORE DELETE OR UPDATE ON decisoes_compra FOR EACH ROW EXECUTE FUNCTION fn_proteger_historico()`
- `trg_decisoes_validar`: `CREATE TRIGGER trg_decisoes_validar BEFORE INSERT ON decisoes_compra FOR EACH ROW EXECUTE FUNCTION fn_validar_decisao_compra()`

---

### 4.8. execucoes_previsao

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| metodo_id | bigint | Não | — | — | FK | — |
| solicitado_por | bigint | Sim | — | — | FK | — |
| horizonte_dias | smallint | Não | — | — | UNIQUE | — |
| data_inicio_historico | date | Não | — | — | — | — |
| data_fim_historico | date | Não | — | — | — | — |
| data_inicio_previsao | date | Não | — | — | — | — |
| data_fim_previsao | date | Sim | GENERATED | (data_inicio_previsao + ((horizonte_dias)::integer - 1)) | — | — |
| status | character varying(20) | Não | — | 'PENDENTE'::character varying | — | — |
| parametros | jsonb | Não | — | '{}'::jsonb | — | — |
| metricas | jsonb | Não | — | '{}'::jsonb | — | — |
| solicitado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| iniciado_em | timestamp with time zone | Sim | — | — | — | — |
| finalizado_em | timestamp with time zone | Sim | — | — | — | — |
| mensagem_erro | text | Sim | — | — | — | — |
| observacoes | text | Sim | — | — | — | — |
| chave_execucao | uuid | Não | — | gen_random_uuid() | UNIQUE | — |
| produtos_esperados | bigint[] | Não | — | ARRAY[]::bigint[] | — | — |
| versao_resultados | bigint | Não | — | 0 | — | — |

**Restrições**

- `ck_execucoes_finalizacao` — CHECK: `CHECK (finalizado_em IS NULL OR finalizado_em >= solicitado_em AND (iniciado_em IS NULL OR finalizado_em >= iniciado_em))`
- `ck_execucoes_horizonte` — CHECK: `CHECK (horizonte_dias = ANY (ARRAY[7, 14, 30]))`
- `ck_execucoes_inicio` — CHECK: `CHECK (iniciado_em IS NULL OR iniciado_em >= solicitado_em)`
- `ck_execucoes_mensagem_erro` — CHECK: `CHECK (status::text = 'FALHA'::text AND mensagem_erro IS NOT NULL AND btrim(mensagem_erro) <> ''::text OR status::text <> 'FALHA'::text AND mensagem_erro IS NULL)`
- `ck_execucoes_metricas` — CHECK: `CHECK (jsonb_typeof(metricas) = 'object'::text)`
- `ck_execucoes_parametros` — CHECK: `CHECK (jsonb_typeof(parametros) = 'object'::text)`
- `ck_execucoes_periodo_historico` — CHECK: `CHECK (data_fim_historico >= data_inicio_historico)`
- `ck_execucoes_periodo_previsao` — CHECK: `CHECK (data_inicio_previsao > data_fim_historico)`
- `ck_execucoes_status` — CHECK: `CHECK (status::text = ANY (ARRAY['PENDENTE'::character varying, 'PROCESSANDO'::character varying, 'CONCLUIDA'::character varying, 'FALHA'::character varying, 'CANCELADA'::character varying]::text[]))`
- `ck_execucoes_status_datas` — CHECK: `CHECK (status::text = 'PENDENTE'::text AND iniciado_em IS NULL AND finalizado_em IS NULL OR status::text = 'PROCESSANDO'::text AND iniciado_em IS NOT NULL AND finalizado_em IS NULL OR (status::text = ANY (ARRAY['CONCLUIDA'::character varying, 'FALHA'::character varying]::text[])) AND iniciado_em IS NOT NULL AND finalizado_em IS NOT NULL OR status::text = 'CANCELADA'::text AND finalizado_em IS NOT NULL)`
- `fk_execucoes_metodo` — FOREIGN KEY: `FOREIGN KEY (metodo_id) REFERENCES metodos_previsao(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_execucoes_usuario` — FOREIGN KEY: `FOREIGN KEY (solicitado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `execucoes_previsao_chave_execucao_not_null` — NOT NULL: `NOT NULL chave_execucao`
- `execucoes_previsao_data_fim_historico_not_null` — NOT NULL: `NOT NULL data_fim_historico`
- `execucoes_previsao_data_inicio_historico_not_null` — NOT NULL: `NOT NULL data_inicio_historico`
- `execucoes_previsao_data_inicio_previsao_not_null` — NOT NULL: `NOT NULL data_inicio_previsao`
- `execucoes_previsao_horizonte_dias_not_null` — NOT NULL: `NOT NULL horizonte_dias`
- `execucoes_previsao_id_not_null` — NOT NULL: `NOT NULL id`
- `execucoes_previsao_metodo_id_not_null` — NOT NULL: `NOT NULL metodo_id`
- `execucoes_previsao_metricas_not_null` — NOT NULL: `NOT NULL metricas`
- `execucoes_previsao_parametros_not_null` — NOT NULL: `NOT NULL parametros`
- `execucoes_previsao_produtos_esperados_not_null` — NOT NULL: `NOT NULL produtos_esperados`
- `execucoes_previsao_solicitado_em_not_null` — NOT NULL: `NOT NULL solicitado_em`
- `execucoes_previsao_status_not_null` — NOT NULL: `NOT NULL status`
- `execucoes_previsao_versao_resultados_not_null` — NOT NULL: `NOT NULL versao_resultados`
- `pk_execucoes_previsao` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_execucoes_chave` — UNIQUE: `UNIQUE (chave_execucao)`
- `uq_execucoes_id_horizonte` — UNIQUE: `UNIQUE (id, horizonte_dias)`

**Índices**

- `idx_execucoes_concluidas_horizonte`: `CREATE INDEX idx_execucoes_concluidas_horizonte ON mesasync.execucoes_previsao USING btree (horizonte_dias, data_inicio_previsao DESC, finalizado_em DESC) WHERE ((status)::text = 'CONCLUIDA'::text)`
- `idx_execucoes_horizonte_data`: `CREATE INDEX idx_execucoes_horizonte_data ON mesasync.execucoes_previsao USING btree (horizonte_dias, data_inicio_previsao)`
- `idx_execucoes_metodo`: `CREATE INDEX idx_execucoes_metodo ON mesasync.execucoes_previsao USING btree (metodo_id)`
- `idx_execucoes_status_data`: `CREATE INDEX idx_execucoes_status_data ON mesasync.execucoes_previsao USING btree (status, solicitado_em DESC)`
- `idx_execucoes_usuario`: `CREATE INDEX idx_execucoes_usuario ON mesasync.execucoes_previsao USING btree (solicitado_por)`
- `pk_execucoes_previsao`: `CREATE UNIQUE INDEX pk_execucoes_previsao ON mesasync.execucoes_previsao USING btree (id)`
- `uq_execucoes_chave`: `CREATE UNIQUE INDEX uq_execucoes_chave ON mesasync.execucoes_previsao USING btree (chave_execucao)`
- `uq_execucoes_id_horizonte`: `CREATE UNIQUE INDEX uq_execucoes_id_horizonte ON mesasync.execucoes_previsao USING btree (id, horizonte_dias)`

**Gatilhos**

- `trg_execucoes_impedir_truncate`: `CREATE TRIGGER trg_execucoes_impedir_truncate BEFORE TRUNCATE ON execucoes_previsao FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`
- `trg_execucoes_previsao_validar`: `CREATE TRIGGER trg_execucoes_previsao_validar BEFORE INSERT OR DELETE OR UPDATE ON execucoes_previsao FOR EACH ROW EXECUTE FUNCTION fn_validar_execucao_previsao()`

---

### 4.9. fornecedor_produtos

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| fornecedor_id | bigint | Não | — | — | FK, UNIQUE | — |
| produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| conversao_produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| multiplo_embalagens | integer | Não | — | 1 | — | — |
| prazo_entrega_dias | integer | Sim | — | — | — | — |
| preco_embalagem | numeric(14,2) | Sim | — | — | — | — |
| ativo | boolean | Não | — | true | — | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_fornecedor_preco_valido` — CHECK: `CHECK (preco_embalagem IS NULL OR preco_embalagem <> 'NaN'::numeric)`
- `ck_fornecedor_produtos_multiplo` — CHECK: `CHECK (multiplo_embalagens > 0)`
- `ck_fornecedor_produtos_prazo` — CHECK: `CHECK (prazo_entrega_dias >= 0)`
- `ck_fornecedor_produtos_preco` — CHECK: `CHECK (preco_embalagem >= 0::numeric)`
- `fk_fornecedor_produtos_conversao` — FOREIGN KEY: `FOREIGN KEY (conversao_produto_id, produto_id) REFERENCES conversoes_produto(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_fornecedor_produtos_fornecedor` — FOREIGN KEY: `FOREIGN KEY (fornecedor_id) REFERENCES fornecedores(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_fornecedor_produtos_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fornecedor_produtos_ativo_not_null` — NOT NULL: `NOT NULL ativo`
- `fornecedor_produtos_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `fornecedor_produtos_conversao_produto_id_not_null` — NOT NULL: `NOT NULL conversao_produto_id`
- `fornecedor_produtos_fornecedor_id_not_null` — NOT NULL: `NOT NULL fornecedor_id`
- `fornecedor_produtos_id_not_null` — NOT NULL: `NOT NULL id`
- `fornecedor_produtos_multiplo_embalagens_not_null` — NOT NULL: `NOT NULL multiplo_embalagens`
- `fornecedor_produtos_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `pk_fornecedor_produtos` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_fornecedor_produtos_apresentacao` — UNIQUE: `UNIQUE (fornecedor_id, produto_id, conversao_produto_id)`
- `uq_fornecedor_produtos_oferta` — UNIQUE: `UNIQUE (id, fornecedor_id, produto_id, conversao_produto_id)`

**Índices**

- `idx_fornecedor_produtos_conversao`: `CREATE INDEX idx_fornecedor_produtos_conversao ON mesasync.fornecedor_produtos USING btree (conversao_produto_id, produto_id)`
- `idx_fornecedor_produtos_ofertas_ativas`: `CREATE INDEX idx_fornecedor_produtos_ofertas_ativas ON mesasync.fornecedor_produtos USING btree (produto_id, fornecedor_id) WHERE (ativo = true)`
- `idx_fornecedor_produtos_produto`: `CREATE INDEX idx_fornecedor_produtos_produto ON mesasync.fornecedor_produtos USING btree (produto_id)`
- `pk_fornecedor_produtos`: `CREATE UNIQUE INDEX pk_fornecedor_produtos ON mesasync.fornecedor_produtos USING btree (id)`
- `uq_fornecedor_produtos_apresentacao`: `CREATE UNIQUE INDEX uq_fornecedor_produtos_apresentacao ON mesasync.fornecedor_produtos USING btree (fornecedor_id, produto_id, conversao_produto_id)`
- `uq_fornecedor_produtos_oferta`: `CREATE UNIQUE INDEX uq_fornecedor_produtos_oferta ON mesasync.fornecedor_produtos USING btree (id, fornecedor_id, produto_id, conversao_produto_id)`

**Gatilhos**

- `trg_fornecedor_produtos_atualizado_em`: `CREATE TRIGGER trg_fornecedor_produtos_atualizado_em BEFORE UPDATE ON fornecedor_produtos FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`

---

### 4.10. fornecedores

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| nome | character varying(150) | Não | — | — | — | — |
| telefone | character varying(25) | Sim | — | — | — | — |
| email | character varying(254) | Sim | — | — | — | — |
| responsavel_contato | character varying(150) | Sim | — | — | — | — |
| prazo_medio_entrega_dias | integer | Sim | — | — | — | — |
| observacoes | text | Sim | — | — | — | — |
| ativo | boolean | Não | — | true | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_fornecedores_email` — CHECK: `CHECK (email IS NULL OR email::text = btrim(email::text) AND email::text <> ''::text)`
- `ck_fornecedores_nome` — CHECK: `CHECK (btrim(nome::text) <> ''::text)`
- `ck_fornecedores_prazo_entrega` — CHECK: `CHECK (prazo_medio_entrega_dias >= 0)`
- `fornecedores_ativo_not_null` — NOT NULL: `NOT NULL ativo`
- `fornecedores_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `fornecedores_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `fornecedores_id_not_null` — NOT NULL: `NOT NULL id`
- `fornecedores_nome_not_null` — NOT NULL: `NOT NULL nome`
- `pk_fornecedores` — PRIMARY KEY: `PRIMARY KEY (id)`

**Índices**

- `pk_fornecedores`: `CREATE UNIQUE INDEX pk_fornecedores ON mesasync.fornecedores USING btree (id)`

**Gatilhos**

- `trg_fornecedores_atualizado_em`: `CREATE TRIGGER trg_fornecedores_atualizado_em BEFORE UPDATE ON fornecedores FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`

---

### 4.11. lista_compra_itens

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| lista_compra_id | bigint | Não | — | — | FK, UNIQUE | — |
| produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| quantidade_sugerida | numeric(18,6) | Não | — | — | UNIQUE | — |
| risco_ruptura | character varying(20) | Não | — | — | — | — |
| data_estimada_ruptura | date | Sim | — | — | — | — |
| prioridade | character varying(15) | Não | — | 'NORMAL'::character varying | — | — |
| justificativa | text | Não | — | — | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| versao_decisoes | bigint | Não | — | 0 | — | — |

**Restrições**

- `ck_lista_itens_justificativa` — CHECK: `CHECK (btrim(justificativa) <> ''::text)`
- `ck_lista_itens_prioridade` — CHECK: `CHECK (prioridade::text = ANY (ARRAY['BAIXA'::character varying, 'NORMAL'::character varying, 'ALTA'::character varying, 'URGENTE'::character varying]::text[]))`
- `ck_lista_itens_quantidade` — CHECK: `CHECK (quantidade_sugerida >= 0::numeric AND quantidade_sugerida <> 'NaN'::numeric)`
- `ck_lista_itens_risco` — CHECK: `CHECK (risco_ruptura::text = ANY (ARRAY['BAIXO'::character varying, 'MEDIO'::character varying, 'ALTO'::character varying, 'CRITICO'::character varying, 'INDETERMINADO'::character varying]::text[]))`
- `fk_lista_itens_lista` — FOREIGN KEY: `FOREIGN KEY (lista_compra_id) REFERENCES listas_compras(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_lista_itens_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `lista_compra_itens_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `lista_compra_itens_id_not_null` — NOT NULL: `NOT NULL id`
- `lista_compra_itens_justificativa_not_null` — NOT NULL: `NOT NULL justificativa`
- `lista_compra_itens_lista_compra_id_not_null` — NOT NULL: `NOT NULL lista_compra_id`
- `lista_compra_itens_prioridade_not_null` — NOT NULL: `NOT NULL prioridade`
- `lista_compra_itens_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `lista_compra_itens_quantidade_sugerida_not_null` — NOT NULL: `NOT NULL quantidade_sugerida`
- `lista_compra_itens_risco_ruptura_not_null` — NOT NULL: `NOT NULL risco_ruptura`
- `lista_compra_itens_versao_decisoes_not_null` — NOT NULL: `NOT NULL versao_decisoes`
- `pk_lista_compra_itens` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_lista_itens_id_produto` — UNIQUE: `UNIQUE (id, produto_id)`
- `uq_lista_itens_id_quantidade` — UNIQUE: `UNIQUE (id, quantidade_sugerida)`
- `uq_lista_itens_produto` — UNIQUE: `UNIQUE (lista_compra_id, produto_id)`

**Índices**

- `idx_lista_itens_produto`: `CREATE INDEX idx_lista_itens_produto ON mesasync.lista_compra_itens USING btree (produto_id)`
- `idx_lista_itens_risco`: `CREATE INDEX idx_lista_itens_risco ON mesasync.lista_compra_itens USING btree (risco_ruptura)`
- `pk_lista_compra_itens`: `CREATE UNIQUE INDEX pk_lista_compra_itens ON mesasync.lista_compra_itens USING btree (id)`
- `uq_lista_itens_id_produto`: `CREATE UNIQUE INDEX uq_lista_itens_id_produto ON mesasync.lista_compra_itens USING btree (id, produto_id)`
- `uq_lista_itens_id_quantidade`: `CREATE UNIQUE INDEX uq_lista_itens_id_quantidade ON mesasync.lista_compra_itens USING btree (id, quantidade_sugerida)`
- `uq_lista_itens_produto`: `CREATE UNIQUE INDEX uq_lista_itens_produto ON mesasync.lista_compra_itens USING btree (lista_compra_id, produto_id)`

**Gatilhos**

- `trg_lista_itens_impedir_truncate`: `CREATE TRIGGER trg_lista_itens_impedir_truncate BEFORE TRUNCATE ON lista_compra_itens FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`
- `trg_lista_itens_proteger`: `CREATE TRIGGER trg_lista_itens_proteger BEFORE INSERT OR DELETE OR UPDATE ON lista_compra_itens FOR EACH ROW EXECUTE FUNCTION fn_proteger_sugestao()`

---

### 4.12. listas_compras

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| execucao_previsao_id | bigint | Não | — | — | FK | — |
| gerado_por | bigint | Sim | — | — | FK | — |
| horizonte_dias | smallint | Não | — | — | FK | — |
| status | character varying(25) | Não | — | 'RASCUNHO'::character varying | — | — |
| gerado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| observacoes | text | Sim | — | — | — | — |
| chave_geracao | uuid | Não | — | gen_random_uuid() | UNIQUE | — |

**Restrições**

- `ck_listas_horizonte` — CHECK: `CHECK (horizonte_dias = ANY (ARRAY[7, 14, 30]))`
- `ck_listas_status` — CHECK: `CHECK (status::text = ANY (ARRAY['RASCUNHO'::character varying, 'EM_ANALISE'::character varying, 'ANALISADA'::character varying, 'CANCELADA'::character varying]::text[]))`
- `fk_listas_execucao_previsao` — FOREIGN KEY: `FOREIGN KEY (execucao_previsao_id, horizonte_dias) REFERENCES execucoes_previsao(id, horizonte_dias) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_listas_usuario` — FOREIGN KEY: `FOREIGN KEY (gerado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `listas_compras_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `listas_compras_chave_geracao_not_null` — NOT NULL: `NOT NULL chave_geracao`
- `listas_compras_execucao_previsao_id_not_null` — NOT NULL: `NOT NULL execucao_previsao_id`
- `listas_compras_gerado_em_not_null` — NOT NULL: `NOT NULL gerado_em`
- `listas_compras_horizonte_dias_not_null` — NOT NULL: `NOT NULL horizonte_dias`
- `listas_compras_id_not_null` — NOT NULL: `NOT NULL id`
- `listas_compras_status_not_null` — NOT NULL: `NOT NULL status`
- `pk_listas_compras` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_listas_chave_geracao` — UNIQUE: `UNIQUE (chave_geracao)`

**Índices**

- `idx_listas_execucao`: `CREATE INDEX idx_listas_execucao ON mesasync.listas_compras USING btree (execucao_previsao_id)`
- `idx_listas_status_data`: `CREATE INDEX idx_listas_status_data ON mesasync.listas_compras USING btree (status, gerado_em DESC)`
- `idx_listas_usuario`: `CREATE INDEX idx_listas_usuario ON mesasync.listas_compras USING btree (gerado_por)`
- `pk_listas_compras`: `CREATE UNIQUE INDEX pk_listas_compras ON mesasync.listas_compras USING btree (id)`
- `uq_listas_chave_geracao`: `CREATE UNIQUE INDEX uq_listas_chave_geracao ON mesasync.listas_compras USING btree (chave_geracao)`

**Gatilhos**

- `trg_listas_compras_atualizado_em`: `CREATE TRIGGER trg_listas_compras_atualizado_em BEFORE UPDATE ON listas_compras FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`
- `trg_listas_impedir_truncate`: `CREATE TRIGGER trg_listas_impedir_truncate BEFORE TRUNCATE ON listas_compras FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`

---

### 4.13. lotes

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| codigo_lote | character varying(80) | Não | — | — | UNIQUE | — |
| data_fabricacao | date | Sim | — | — | — | — |
| data_validade | date | Sim | — | — | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| observacoes | text | Sim | — | — | — | — |
| versao_movimentacao | bigint | Não | — | 0 | — | — |

**Restrições**

- `ck_lotes_codigo` — CHECK: `CHECK (btrim(codigo_lote::text) <> ''::text)`
- `ck_lotes_datas` — CHECK: `CHECK (data_fabricacao IS NULL OR data_validade IS NULL OR data_validade >= data_fabricacao)`
- `fk_lotes_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `lotes_codigo_lote_not_null` — NOT NULL: `NOT NULL codigo_lote`
- `lotes_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `lotes_id_not_null` — NOT NULL: `NOT NULL id`
- `lotes_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `lotes_versao_movimentacao_not_null` — NOT NULL: `NOT NULL versao_movimentacao`
- `pk_lotes` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_lotes_id_produto` — UNIQUE: `UNIQUE (id, produto_id)`
- `uq_lotes_produto_codigo` — UNIQUE: `UNIQUE (produto_id, codigo_lote)`

**Índices**

- `idx_lotes_produto_validade`: `CREATE INDEX idx_lotes_produto_validade ON mesasync.lotes USING btree (produto_id, data_validade)`
- `pk_lotes`: `CREATE UNIQUE INDEX pk_lotes ON mesasync.lotes USING btree (id)`
- `uq_lotes_id_produto`: `CREATE UNIQUE INDEX uq_lotes_id_produto ON mesasync.lotes USING btree (id, produto_id)`
- `uq_lotes_produto_codigo`: `CREATE UNIQUE INDEX uq_lotes_produto_codigo ON mesasync.lotes USING btree (produto_id, codigo_lote)`

**Gatilhos**

- `trg_lotes_validar`: `CREATE TRIGGER trg_lotes_validar BEFORE INSERT OR UPDATE OF produto_id, codigo_lote, data_fabricacao, data_validade ON lotes FOR EACH ROW EXECUTE FUNCTION fn_validar_lote()`

---

### 4.14. memorias_calculo_compra

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| lista_compra_item_id | bigint | Não | — | — | FK, UNIQUE | — |
| demanda_prevista | numeric(18,6) | Não | — | — | — | — |
| estoque_disponivel | numeric(18,6) | Não | — | — | — | — |
| estoque_seguranca | numeric(18,6) | Não | — | — | — | — |
| entradas_pendentes | numeric(18,6) | Não | — | 0 | — | — |
| multiplo_compra | numeric(18,6) | Não | — | — | — | — |
| antecedencia_dias | integer | Não | — | — | — | — |
| necessidade_liquida | numeric(18,6) | Não | — | — | — | — |
| quantidade_calculada | numeric(18,6) | Não | — | — | FK | — |
| versao_regra | character varying(40) | Não | — | — | — | — |
| detalhes_calculo | jsonb | Não | — | '{}'::jsonb | — | — |
| calculado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_memorias_antecedencia` — CHECK: `CHECK (antecedencia_dias >= 0)`
- `ck_memorias_demanda` — CHECK: `CHECK (demanda_prevista >= 0::numeric AND demanda_prevista <> 'NaN'::numeric)`
- `ck_memorias_detalhes` — CHECK: `CHECK (jsonb_typeof(detalhes_calculo) = 'object'::text)`
- `ck_memorias_entradas` — CHECK: `CHECK (entradas_pendentes >= 0::numeric AND entradas_pendentes <> 'NaN'::numeric)`
- `ck_memorias_estoque` — CHECK: `CHECK (estoque_disponivel >= 0::numeric AND estoque_disponivel <> 'NaN'::numeric)`
- `ck_memorias_multiplo` — CHECK: `CHECK (multiplo_compra > 0::numeric AND multiplo_compra <> 'NaN'::numeric)`
- `ck_memorias_necessidade` — CHECK: `CHECK (necessidade_liquida >= 0::numeric AND necessidade_liquida <> 'NaN'::numeric)`
- `ck_memorias_quantidade_calculada` — CHECK: `CHECK (quantidade_calculada >= necessidade_liquida AND quantidade_calculada <> 'NaN'::numeric AND mod(quantidade_calculada, NULLIF(multiplo_compra, 0::numeric)) = 0::numeric)`
- `ck_memorias_seguranca` — CHECK: `CHECK (estoque_seguranca >= 0::numeric AND estoque_seguranca <> 'NaN'::numeric)`
- `ck_memorias_versao` — CHECK: `CHECK (btrim(versao_regra::text) <> ''::text)`
- `fk_memorias_lista_item` — FOREIGN KEY: `FOREIGN KEY (lista_compra_item_id, quantidade_calculada) REFERENCES lista_compra_itens(id, quantidade_sugerida) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `memorias_calculo_compra_antecedencia_dias_not_null` — NOT NULL: `NOT NULL antecedencia_dias`
- `memorias_calculo_compra_calculado_em_not_null` — NOT NULL: `NOT NULL calculado_em`
- `memorias_calculo_compra_demanda_prevista_not_null` — NOT NULL: `NOT NULL demanda_prevista`
- `memorias_calculo_compra_detalhes_calculo_not_null` — NOT NULL: `NOT NULL detalhes_calculo`
- `memorias_calculo_compra_entradas_pendentes_not_null` — NOT NULL: `NOT NULL entradas_pendentes`
- `memorias_calculo_compra_estoque_disponivel_not_null` — NOT NULL: `NOT NULL estoque_disponivel`
- `memorias_calculo_compra_estoque_seguranca_not_null` — NOT NULL: `NOT NULL estoque_seguranca`
- `memorias_calculo_compra_id_not_null` — NOT NULL: `NOT NULL id`
- `memorias_calculo_compra_lista_compra_item_id_not_null` — NOT NULL: `NOT NULL lista_compra_item_id`
- `memorias_calculo_compra_multiplo_compra_not_null` — NOT NULL: `NOT NULL multiplo_compra`
- `memorias_calculo_compra_necessidade_liquida_not_null` — NOT NULL: `NOT NULL necessidade_liquida`
- `memorias_calculo_compra_quantidade_calculada_not_null` — NOT NULL: `NOT NULL quantidade_calculada`
- `memorias_calculo_compra_versao_regra_not_null` — NOT NULL: `NOT NULL versao_regra`
- `pk_memorias_calculo_compra` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_memorias_lista_item` — UNIQUE: `UNIQUE (lista_compra_item_id)`

**Índices**

- `pk_memorias_calculo_compra`: `CREATE UNIQUE INDEX pk_memorias_calculo_compra ON mesasync.memorias_calculo_compra USING btree (id)`
- `uq_memorias_lista_item`: `CREATE UNIQUE INDEX uq_memorias_lista_item ON mesasync.memorias_calculo_compra USING btree (lista_compra_item_id)`

**Gatilhos**

- `trg_memorias_impedir_truncate`: `CREATE TRIGGER trg_memorias_impedir_truncate BEFORE TRUNCATE ON memorias_calculo_compra FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`
- `trg_memorias_proteger_historico`: `CREATE TRIGGER trg_memorias_proteger_historico BEFORE DELETE OR UPDATE ON memorias_calculo_compra FOR EACH ROW EXECUTE FUNCTION fn_proteger_historico()`

---

### 4.15. metodos_previsao

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| nome | character varying(100) | Não | — | — | UNIQUE | — |
| versao | character varying(40) | Não | — | — | UNIQUE | — |
| descricao | text | Sim | — | — | — | — |
| ativo | boolean | Não | — | true | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_metodos_nome` — CHECK: `CHECK (btrim(nome::text) <> ''::text)`
- `ck_metodos_versao` — CHECK: `CHECK (btrim(versao::text) <> ''::text)`
- `metodos_previsao_ativo_not_null` — NOT NULL: `NOT NULL ativo`
- `metodos_previsao_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `metodos_previsao_id_not_null` — NOT NULL: `NOT NULL id`
- `metodos_previsao_nome_not_null` — NOT NULL: `NOT NULL nome`
- `metodos_previsao_versao_not_null` — NOT NULL: `NOT NULL versao`
- `pk_metodos_previsao` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_metodos_nome_versao` — UNIQUE: `UNIQUE (nome, versao)`

**Índices**

- `pk_metodos_previsao`: `CREATE UNIQUE INDEX pk_metodos_previsao ON mesasync.metodos_previsao USING btree (id)`
- `uq_metodos_nome_versao`: `CREATE UNIQUE INDEX uq_metodos_nome_versao ON mesasync.metodos_previsao USING btree (nome, versao)`

**Gatilhos**

Nenhum gatilho próprio cadastrado.

---

### 4.16. movimentacoes_estoque

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| produto_id | bigint | Não | — | — | FK | — |
| lote_id | bigint | Não | — | — | FK | — |
| usuario_id | bigint | Não | — | — | FK | — |
| recebimento_item_id | bigint | Sim | — | — | FK, UNIQUE | — |
| tipo | character varying(30) | Não | — | — | UNIQUE | — |
| sentido | character varying(10) | Não | — | — | — | — |
| quantidade | numeric(18,6) | Não | — | — | — | — |
| ocorrido_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| registrado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| justificativa | text | Sim | — | — | — | — |
| chave_operacao | uuid | Não | — | gen_random_uuid() | UNIQUE | — |
| movimentacao_origem_id | bigint | Sim | — | — | FK | — |

**Restrições**

- `ck_movimentacoes_justificativa` — CHECK: `CHECK ((tipo::text <> ALL (ARRAY['AJUSTE_ENTRADA'::character varying, 'AJUSTE_SAIDA'::character varying]::text[])) OR justificativa IS NOT NULL AND btrim(justificativa) <> ''::text)`
- `ck_movimentacoes_origem_propria` — CHECK: `CHECK (movimentacao_origem_id IS NULL OR movimentacao_origem_id <> id)`
- `ck_movimentacoes_origem_recebimento` — CHECK: `CHECK (tipo::text = 'RECEBIMENTO'::text AND recebimento_item_id IS NOT NULL OR tipo::text <> 'RECEBIMENTO'::text AND recebimento_item_id IS NULL)`
- `ck_movimentacoes_origem_tipo` — CHECK: `CHECK (movimentacao_origem_id IS NULL OR (tipo::text = ANY (ARRAY['AJUSTE_ENTRADA'::character varying, 'AJUSTE_SAIDA'::character varying]::text[])))`
- `ck_movimentacoes_quantidade` — CHECK: `CHECK (quantidade > 0::numeric AND quantidade <> 'NaN'::numeric)`
- `ck_movimentacoes_tipo_sentido` — CHECK: `CHECK ((tipo::text = ANY (ARRAY['ESTOQUE_INICIAL'::character varying, 'RECEBIMENTO'::character varying, 'AJUSTE_ENTRADA'::character varying]::text[])) AND sentido::text = 'ENTRADA'::text OR (tipo::text = ANY (ARRAY['CONSUMO'::character varying, 'PERDA'::character varying, 'AJUSTE_SAIDA'::character varying]::text[])) AND sentido::text = 'SAIDA'::text)`
- `fk_movimentacoes_lote` — FOREIGN KEY: `FOREIGN KEY (lote_id, produto_id) REFERENCES lotes(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_movimentacoes_origem` — FOREIGN KEY: `FOREIGN KEY (movimentacao_origem_id) REFERENCES movimentacoes_estoque(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_movimentacoes_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_movimentacoes_recebimento_item` — FOREIGN KEY: `FOREIGN KEY (recebimento_item_id, produto_id, lote_id) REFERENCES recebimento_itens(id, produto_id, lote_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_movimentacoes_usuario` — FOREIGN KEY: `FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `movimentacoes_estoque_chave_operacao_not_null` — NOT NULL: `NOT NULL chave_operacao`
- `movimentacoes_estoque_id_not_null` — NOT NULL: `NOT NULL id`
- `movimentacoes_estoque_lote_id_not_null` — NOT NULL: `NOT NULL lote_id`
- `movimentacoes_estoque_ocorrido_em_not_null` — NOT NULL: `NOT NULL ocorrido_em`
- `movimentacoes_estoque_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `movimentacoes_estoque_quantidade_not_null` — NOT NULL: `NOT NULL quantidade`
- `movimentacoes_estoque_registrado_em_not_null` — NOT NULL: `NOT NULL registrado_em`
- `movimentacoes_estoque_sentido_not_null` — NOT NULL: `NOT NULL sentido`
- `movimentacoes_estoque_tipo_not_null` — NOT NULL: `NOT NULL tipo`
- `movimentacoes_estoque_usuario_id_not_null` — NOT NULL: `NOT NULL usuario_id`
- `pk_movimentacoes_estoque` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_movimentacoes_chave_operacao` — UNIQUE: `UNIQUE (chave_operacao)`
- `uq_movimentacoes_id_tipo` — UNIQUE: `UNIQUE (id, tipo)`
- `uq_movimentacoes_recebimento_item` — UNIQUE: `UNIQUE (recebimento_item_id)`

**Índices**

- `idx_movimentacoes_consumo_diario`: `CREATE INDEX idx_movimentacoes_consumo_diario ON mesasync.movimentacoes_estoque USING btree (produto_id, ocorrido_em) WHERE ((tipo)::text = 'CONSUMO'::text)`
- `idx_movimentacoes_lote_data`: `CREATE INDEX idx_movimentacoes_lote_data ON mesasync.movimentacoes_estoque USING btree (lote_id, ocorrido_em)`
- `idx_movimentacoes_origem`: `CREATE INDEX idx_movimentacoes_origem ON mesasync.movimentacoes_estoque USING btree (movimentacao_origem_id)`
- `idx_movimentacoes_produto_data`: `CREATE INDEX idx_movimentacoes_produto_data ON mesasync.movimentacoes_estoque USING btree (produto_id, ocorrido_em)`
- `idx_movimentacoes_usuario`: `CREATE INDEX idx_movimentacoes_usuario ON mesasync.movimentacoes_estoque USING btree (usuario_id)`
- `pk_movimentacoes_estoque`: `CREATE UNIQUE INDEX pk_movimentacoes_estoque ON mesasync.movimentacoes_estoque USING btree (id)`
- `uq_movimentacoes_chave_operacao`: `CREATE UNIQUE INDEX uq_movimentacoes_chave_operacao ON mesasync.movimentacoes_estoque USING btree (chave_operacao)`
- `uq_movimentacoes_id_tipo`: `CREATE UNIQUE INDEX uq_movimentacoes_id_tipo ON mesasync.movimentacoes_estoque USING btree (id, tipo)`
- `uq_movimentacoes_recebimento_item`: `CREATE UNIQUE INDEX uq_movimentacoes_recebimento_item ON mesasync.movimentacoes_estoque USING btree (recebimento_item_id)`

**Gatilhos**

- `trg_00_movimentacoes_validade`: `CREATE TRIGGER trg_00_movimentacoes_validade BEFORE INSERT ON movimentacoes_estoque FOR EACH ROW EXECUTE FUNCTION fn_validar_validade_movimentacao()`
- `trg_movimentacoes_impedir_truncate`: `CREATE TRIGGER trg_movimentacoes_impedir_truncate BEFORE TRUNCATE ON movimentacoes_estoque FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`
- `trg_movimentacoes_invalidar_consumo`: `CREATE TRIGGER trg_movimentacoes_invalidar_consumo AFTER INSERT ON movimentacoes_estoque FOR EACH ROW EXECUTE FUNCTION fn_invalidar_consumo_consolidado()`
- `trg_movimentacoes_proteger_historico`: `CREATE TRIGGER trg_movimentacoes_proteger_historico BEFORE DELETE OR UPDATE ON movimentacoes_estoque FOR EACH ROW EXECUTE FUNCTION fn_proteger_historico()`
- `trg_movimentacoes_validar`: `CREATE TRIGGER trg_movimentacoes_validar BEFORE INSERT ON movimentacoes_estoque FOR EACH ROW EXECUTE FUNCTION fn_validar_movimentacao()`

---

### 4.17. parametros_compra

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| produto_id | bigint | Não | — | — | PK, FK | — |
| estoque_seguranca | numeric(14,3) | Não | — | — | — | — |
| multiplo_compra | numeric(14,3) | Não | — | — | — | — |
| antecedencia_dias | integer | Não | — | — | — | — |
| atualizado_por | bigint | Não | — | — | FK | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_parametros_antecedencia` — CHECK: `CHECK (antecedencia_dias >= 0)`
- `ck_parametros_estoque_seguranca` — CHECK: `CHECK (estoque_seguranca >= 0::numeric)`
- `ck_parametros_multiplo_compra` — CHECK: `CHECK (multiplo_compra > 0::numeric)`
- `ck_parametros_multiplo_valido` — CHECK: `CHECK (multiplo_compra <> 'NaN'::numeric)`
- `ck_parametros_seguranca_valida` — CHECK: `CHECK (estoque_seguranca <> 'NaN'::numeric)`
- `fk_parametros_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_parametros_usuario` — FOREIGN KEY: `FOREIGN KEY (atualizado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `parametros_compra_antecedencia_dias_not_null` — NOT NULL: `NOT NULL antecedencia_dias`
- `parametros_compra_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `parametros_compra_atualizado_por_not_null` — NOT NULL: `NOT NULL atualizado_por`
- `parametros_compra_estoque_seguranca_not_null` — NOT NULL: `NOT NULL estoque_seguranca`
- `parametros_compra_multiplo_compra_not_null` — NOT NULL: `NOT NULL multiplo_compra`
- `parametros_compra_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `pk_parametros_compra` — PRIMARY KEY: `PRIMARY KEY (produto_id)`

**Índices**

- `idx_parametros_atualizado_por`: `CREATE INDEX idx_parametros_atualizado_por ON mesasync.parametros_compra USING btree (atualizado_por)`
- `pk_parametros_compra`: `CREATE UNIQUE INDEX pk_parametros_compra ON mesasync.parametros_compra USING btree (produto_id)`

**Gatilhos**

- `trg_parametros_compra_atualizado_em`: `CREATE TRIGGER trg_parametros_compra_atualizado_em BEFORE UPDATE ON parametros_compra FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`

---

### 4.18. perdas

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| movimentacao_id | bigint | Não | — | — | FK, UNIQUE | — |
| tipo_movimentacao | character varying(30) | Não | — | 'PERDA'::character varying | FK | — |
| motivo | character varying(30) | Não | — | — | — | — |
| descricao | text | Sim | — | — | — | — |
| custo_estimado | numeric(14,2) | Sim | — | — | — | — |

**Restrições**

- `ck_perdas_custo` — CHECK: `CHECK (custo_estimado >= 0::numeric AND custo_estimado <> 'NaN'::numeric)`
- `ck_perdas_descricao` — CHECK: `CHECK (motivo::text <> 'OUTRO'::text OR descricao IS NOT NULL AND btrim(descricao) <> ''::text)`
- `ck_perdas_motivo` — CHECK: `CHECK (motivo::text = ANY (ARRAY['VENCIMENTO'::character varying, 'DETERIORACAO'::character varying, 'AVARIA'::character varying, 'DESPERDICIO'::character varying, 'OUTRO'::character varying]::text[]))`
- `ck_perdas_tipo_movimentacao` — CHECK: `CHECK (tipo_movimentacao::text = 'PERDA'::text)`
- `fk_perdas_movimentacao` — FOREIGN KEY: `FOREIGN KEY (movimentacao_id, tipo_movimentacao) REFERENCES movimentacoes_estoque(id, tipo) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `perdas_id_not_null` — NOT NULL: `NOT NULL id`
- `perdas_motivo_not_null` — NOT NULL: `NOT NULL motivo`
- `perdas_movimentacao_id_not_null` — NOT NULL: `NOT NULL movimentacao_id`
- `perdas_tipo_movimentacao_not_null` — NOT NULL: `NOT NULL tipo_movimentacao`
- `pk_perdas` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_perdas_movimentacao` — UNIQUE: `UNIQUE (movimentacao_id)`

**Índices**

- `idx_perdas_motivo`: `CREATE INDEX idx_perdas_motivo ON mesasync.perdas USING btree (motivo)`
- `pk_perdas`: `CREATE UNIQUE INDEX pk_perdas ON mesasync.perdas USING btree (id)`
- `uq_perdas_movimentacao`: `CREATE UNIQUE INDEX uq_perdas_movimentacao ON mesasync.perdas USING btree (movimentacao_id)`

**Gatilhos**

- `trg_perdas_impedir_truncate`: `CREATE TRIGGER trg_perdas_impedir_truncate BEFORE TRUNCATE ON perdas FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`
- `trg_perdas_proteger_historico`: `CREATE TRIGGER trg_perdas_proteger_historico BEFORE DELETE OR UPDATE ON perdas FOR EACH ROW EXECUTE FUNCTION fn_proteger_historico()`

---

### 4.19. perfis

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| nome | character varying(30) | Não | — | — | UNIQUE | — |
| descricao | text | Não | — | — | — | — |

**Restrições**

- `ck_perfis_nome` — CHECK: `CHECK (btrim(nome::text) <> ''::text)`
- `perfis_descricao_not_null` — NOT NULL: `NOT NULL descricao`
- `perfis_id_not_null` — NOT NULL: `NOT NULL id`
- `perfis_nome_not_null` — NOT NULL: `NOT NULL nome`
- `pk_perfis` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_perfis_nome` — UNIQUE: `UNIQUE (nome)`

**Índices**

- `pk_perfis`: `CREATE UNIQUE INDEX pk_perfis ON mesasync.perfis USING btree (id)`
- `uq_perfis_nome`: `CREATE UNIQUE INDEX uq_perfis_nome ON mesasync.perfis USING btree (nome)`

**Gatilhos**

Nenhum gatilho próprio cadastrado.

---

### 4.20. previsoes_demanda

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| execucao_id | bigint | Não | — | — | FK, UNIQUE | — |
| produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| horizonte_dias | smallint | Não | — | — | FK | — |
| dia_horizonte | smallint | Não | — | — | UNIQUE | — |
| quantidade_prevista | numeric(18,6) | Não | — | — | — | — |
| limite_inferior | numeric(18,6) | Sim | — | — | — | — |
| limite_superior | numeric(18,6) | Sim | — | — | — | — |
| nivel_confianca | numeric(5,4) | Sim | — | — | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |

**Restrições**

- `ck_previsoes_dia` — CHECK: `CHECK (dia_horizonte >= 1 AND dia_horizonte <= horizonte_dias)`
- `ck_previsoes_horizonte` — CHECK: `CHECK (horizonte_dias = ANY (ARRAY[7, 14, 30]))`
- `ck_previsoes_intervalo_completo` — CHECK: `CHECK (limite_inferior IS NULL AND limite_superior IS NULL AND nivel_confianca IS NULL OR limite_inferior IS NOT NULL AND limite_superior IS NOT NULL AND nivel_confianca IS NOT NULL)`
- `ck_previsoes_limite_inferior` — CHECK: `CHECK (limite_inferior >= 0::numeric AND limite_inferior <> 'NaN'::numeric AND limite_inferior <= quantidade_prevista)`
- `ck_previsoes_limite_superior` — CHECK: `CHECK (limite_superior >= quantidade_prevista AND limite_superior <> 'NaN'::numeric)`
- `ck_previsoes_nivel_confianca` — CHECK: `CHECK (nivel_confianca > 0::numeric AND nivel_confianca < 1::numeric)`
- `ck_previsoes_quantidade` — CHECK: `CHECK (quantidade_prevista >= 0::numeric AND quantidade_prevista <> 'NaN'::numeric)`
- `fk_previsoes_execucao` — FOREIGN KEY: `FOREIGN KEY (execucao_id, horizonte_dias) REFERENCES execucoes_previsao(id, horizonte_dias) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_previsoes_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `previsoes_demanda_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `previsoes_demanda_dia_horizonte_not_null` — NOT NULL: `NOT NULL dia_horizonte`
- `previsoes_demanda_execucao_id_not_null` — NOT NULL: `NOT NULL execucao_id`
- `previsoes_demanda_horizonte_dias_not_null` — NOT NULL: `NOT NULL horizonte_dias`
- `previsoes_demanda_id_not_null` — NOT NULL: `NOT NULL id`
- `previsoes_demanda_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `previsoes_demanda_quantidade_prevista_not_null` — NOT NULL: `NOT NULL quantidade_prevista`
- `pk_previsoes_demanda` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_previsoes_execucao_produto_dia` — UNIQUE: `UNIQUE (execucao_id, produto_id, dia_horizonte)`
- `uq_previsoes_id_produto` — UNIQUE: `UNIQUE (id, produto_id)`

**Índices**

- `idx_previsoes_produto_execucao`: `CREATE INDEX idx_previsoes_produto_execucao ON mesasync.previsoes_demanda USING btree (produto_id, execucao_id)`
- `pk_previsoes_demanda`: `CREATE UNIQUE INDEX pk_previsoes_demanda ON mesasync.previsoes_demanda USING btree (id)`
- `uq_previsoes_execucao_produto_dia`: `CREATE UNIQUE INDEX uq_previsoes_execucao_produto_dia ON mesasync.previsoes_demanda USING btree (execucao_id, produto_id, dia_horizonte)`
- `uq_previsoes_id_produto`: `CREATE UNIQUE INDEX uq_previsoes_id_produto ON mesasync.previsoes_demanda USING btree (id, produto_id)`

**Gatilhos**

- `trg_previsoes_demanda_validar`: `CREATE TRIGGER trg_previsoes_demanda_validar BEFORE INSERT OR DELETE OR UPDATE ON previsoes_demanda FOR EACH ROW EXECUTE FUNCTION fn_validar_resultado_previsao()`
- `trg_previsoes_impedir_truncate`: `CREATE TRIGGER trg_previsoes_impedir_truncate BEFORE TRUNCATE ON previsoes_demanda FOR EACH STATEMENT EXECUTE FUNCTION fn_proteger_historico()`

---

### 4.21. produtos

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| categoria_id | bigint | Não | — | — | FK | — |
| unidade_base_id | bigint | Não | — | — | FK | — |
| codigo | character varying(40) | Não | — | — | UNIQUE | — |
| nome | character varying(150) | Não | — | — | — | — |
| descricao | text | Sim | — | — | — | — |
| controla_validade | boolean | Não | — | — | — | — |
| ativo | boolean | Não | — | true | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| versao_estoque | bigint | Não | — | 0 | — | — |

**Restrições**

- `ck_produtos_codigo` — CHECK: `CHECK (btrim(codigo::text) <> ''::text)`
- `ck_produtos_nome` — CHECK: `CHECK (btrim(nome::text) <> ''::text)`
- `fk_produtos_categoria` — FOREIGN KEY: `FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_produtos_unidade_base` — FOREIGN KEY: `FOREIGN KEY (unidade_base_id) REFERENCES unidades_medida(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `produtos_ativo_not_null` — NOT NULL: `NOT NULL ativo`
- `produtos_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `produtos_categoria_id_not_null` — NOT NULL: `NOT NULL categoria_id`
- `produtos_codigo_not_null` — NOT NULL: `NOT NULL codigo`
- `produtos_controla_validade_not_null` — NOT NULL: `NOT NULL controla_validade`
- `produtos_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `produtos_id_not_null` — NOT NULL: `NOT NULL id`
- `produtos_nome_not_null` — NOT NULL: `NOT NULL nome`
- `produtos_unidade_base_id_not_null` — NOT NULL: `NOT NULL unidade_base_id`
- `produtos_versao_estoque_not_null` — NOT NULL: `NOT NULL versao_estoque`
- `pk_produtos` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_produtos_codigo` — UNIQUE: `UNIQUE (codigo)`

**Índices**

- `idx_produtos_categoria`: `CREATE INDEX idx_produtos_categoria ON mesasync.produtos USING btree (categoria_id)`
- `idx_produtos_unidade_base`: `CREATE INDEX idx_produtos_unidade_base ON mesasync.produtos USING btree (unidade_base_id)`
- `pk_produtos`: `CREATE UNIQUE INDEX pk_produtos ON mesasync.produtos USING btree (id)`
- `uq_produtos_codigo`: `CREATE UNIQUE INDEX uq_produtos_codigo ON mesasync.produtos USING btree (codigo)`

**Gatilhos**

- `trg_produtos_atualizado_em`: `CREATE TRIGGER trg_produtos_atualizado_em BEFORE UPDATE ON produtos FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`
- `trg_produtos_controle_validade`: `CREATE TRIGGER trg_produtos_controle_validade BEFORE UPDATE OF controla_validade ON produtos FOR EACH ROW EXECUTE FUNCTION fn_validar_controle_validade()`

---

### 4.22. recebimento_itens

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| recebimento_id | bigint | Não | — | — | FK | — |
| produto_id | bigint | Não | — | — | FK, UNIQUE | — |
| lote_id | bigint | Não | — | — | FK, UNIQUE | — |
| conversao_produto_id | bigint | Não | — | — | FK | — |
| quantidade_original | numeric(14,3) | Não | — | — | — | — |
| fator_conversao_aplicado | numeric(18,9) | Não | — | — | — | — |
| quantidade_base | numeric(18,6) | Sim | GENERATED | (quantidade_original * fator_conversao_aplicado) | — | — |
| custo_unitario_original | numeric(14,2) | Sim | — | — | — | — |
| observacoes | text | Sim | — | — | — | — |
| compra_id | bigint | Sim | — | — | FK | — |
| compra_item_id | bigint | Sim | — | — | FK | — |

**Restrições**

- `ck_recebimento_itens_custo` — CHECK: `CHECK (custo_unitario_original >= 0::numeric AND custo_unitario_original <> 'NaN'::numeric)`
- `ck_recebimento_itens_fator` — CHECK: `CHECK (fator_conversao_aplicado > 0::numeric AND fator_conversao_aplicado <> 'NaN'::numeric)`
- `ck_recebimento_itens_quantidade` — CHECK: `CHECK (quantidade_original > 0::numeric AND quantidade_original <> 'NaN'::numeric)`
- `ck_recebimento_itens_quantidade_base` — CHECK: `CHECK (quantidade_base > 0::numeric AND quantidade_base <> 'NaN'::numeric)`
- `ck_recebimento_itens_vinculo_compra` — CHECK: `CHECK (compra_id IS NULL AND compra_item_id IS NULL OR compra_id IS NOT NULL AND compra_item_id IS NOT NULL)`
- `fk_recebimento_itens_compra_item` — FOREIGN KEY: `FOREIGN KEY (compra_item_id, compra_id, produto_id, conversao_produto_id) REFERENCES compra_itens(id, compra_id, produto_id, conversao_produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_recebimento_itens_conversao` — FOREIGN KEY: `FOREIGN KEY (conversao_produto_id, produto_id) REFERENCES conversoes_produto(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_recebimento_itens_lote` — FOREIGN KEY: `FOREIGN KEY (lote_id, produto_id) REFERENCES lotes(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_recebimento_itens_pedido` — FOREIGN KEY: `FOREIGN KEY (recebimento_id, compra_id) REFERENCES recebimentos(id, compra_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_recebimento_itens_produto` — FOREIGN KEY: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_recebimento_itens_recebimento` — FOREIGN KEY: `FOREIGN KEY (recebimento_id) REFERENCES recebimentos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `recebimento_itens_conversao_produto_id_not_null` — NOT NULL: `NOT NULL conversao_produto_id`
- `recebimento_itens_fator_conversao_aplicado_not_null` — NOT NULL: `NOT NULL fator_conversao_aplicado`
- `recebimento_itens_id_not_null` — NOT NULL: `NOT NULL id`
- `recebimento_itens_lote_id_not_null` — NOT NULL: `NOT NULL lote_id`
- `recebimento_itens_produto_id_not_null` — NOT NULL: `NOT NULL produto_id`
- `recebimento_itens_quantidade_original_not_null` — NOT NULL: `NOT NULL quantidade_original`
- `recebimento_itens_recebimento_id_not_null` — NOT NULL: `NOT NULL recebimento_id`
- `pk_recebimento_itens` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_recebimento_item_produto_lote` — UNIQUE: `UNIQUE (id, produto_id, lote_id)`

**Índices**

- `idx_recebimento_itens_compra`: `CREATE INDEX idx_recebimento_itens_compra ON mesasync.recebimento_itens USING btree (compra_id)`
- `idx_recebimento_itens_compra_item`: `CREATE INDEX idx_recebimento_itens_compra_item ON mesasync.recebimento_itens USING btree (compra_item_id)`
- `idx_recebimento_itens_conversao`: `CREATE INDEX idx_recebimento_itens_conversao ON mesasync.recebimento_itens USING btree (conversao_produto_id, produto_id)`
- `idx_recebimento_itens_lote`: `CREATE INDEX idx_recebimento_itens_lote ON mesasync.recebimento_itens USING btree (lote_id, produto_id)`
- `idx_recebimento_itens_produto`: `CREATE INDEX idx_recebimento_itens_produto ON mesasync.recebimento_itens USING btree (produto_id)`
- `idx_recebimento_itens_recebimento`: `CREATE INDEX idx_recebimento_itens_recebimento ON mesasync.recebimento_itens USING btree (recebimento_id)`
- `pk_recebimento_itens`: `CREATE UNIQUE INDEX pk_recebimento_itens ON mesasync.recebimento_itens USING btree (id)`
- `uq_recebimento_item_produto_lote`: `CREATE UNIQUE INDEX uq_recebimento_item_produto_lote ON mesasync.recebimento_itens USING btree (id, produto_id, lote_id)`

**Gatilhos**

- `trg_recebimento_itens_validar`: `CREATE TRIGGER trg_recebimento_itens_validar BEFORE INSERT OR DELETE OR UPDATE ON recebimento_itens FOR EACH ROW EXECUTE FUNCTION fn_validar_item_recebimento()`

---

### 4.23. recebimentos

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK, UNIQUE | — |
| fornecedor_id | bigint | Não | — | — | FK | — |
| registrado_por | bigint | Não | — | — | FK | — |
| numero_documento | character varying(80) | Sim | — | — | — | — |
| recebido_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| status | character varying(20) | Não | — | 'RASCUNHO'::character varying | — | — |
| observacoes | text | Sim | — | — | — | — |
| compra_id | bigint | Sim | — | — | FK, UNIQUE | — |
| versao_itens | bigint | Não | — | 0 | — | — |

**Restrições**

- `ck_recebimentos_status` — CHECK: `CHECK (status::text = ANY (ARRAY['RASCUNHO'::character varying, 'CONFIRMADO'::character varying, 'CANCELADO'::character varying]::text[]))`
- `fk_recebimentos_compra_fornecedor` — FOREIGN KEY: `FOREIGN KEY (compra_id, fornecedor_id) REFERENCES compras(id, fornecedor_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_recebimentos_fornecedor` — FOREIGN KEY: `FOREIGN KEY (fornecedor_id) REFERENCES fornecedores(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `fk_recebimentos_usuario` — FOREIGN KEY: `FOREIGN KEY (registrado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `recebimentos_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `recebimentos_fornecedor_id_not_null` — NOT NULL: `NOT NULL fornecedor_id`
- `recebimentos_id_not_null` — NOT NULL: `NOT NULL id`
- `recebimentos_recebido_em_not_null` — NOT NULL: `NOT NULL recebido_em`
- `recebimentos_registrado_por_not_null` — NOT NULL: `NOT NULL registrado_por`
- `recebimentos_status_not_null` — NOT NULL: `NOT NULL status`
- `recebimentos_versao_itens_not_null` — NOT NULL: `NOT NULL versao_itens`
- `pk_recebimentos` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_recebimentos_id_compra` — UNIQUE: `UNIQUE (id, compra_id)`

**Índices**

- `idx_recebimentos_compra`: `CREATE INDEX idx_recebimentos_compra ON mesasync.recebimentos USING btree (compra_id)`
- `idx_recebimentos_data`: `CREATE INDEX idx_recebimentos_data ON mesasync.recebimentos USING btree (recebido_em)`
- `idx_recebimentos_fornecedor`: `CREATE INDEX idx_recebimentos_fornecedor ON mesasync.recebimentos USING btree (fornecedor_id)`
- `idx_recebimentos_usuario`: `CREATE INDEX idx_recebimentos_usuario ON mesasync.recebimentos USING btree (registrado_por)`
- `pk_recebimentos`: `CREATE UNIQUE INDEX pk_recebimentos ON mesasync.recebimentos USING btree (id)`
- `uq_recebimentos_id_compra`: `CREATE UNIQUE INDEX uq_recebimentos_id_compra ON mesasync.recebimentos USING btree (id, compra_id)`

**Gatilhos**

- `trg_recebimentos_processar`: `CREATE TRIGGER trg_recebimentos_processar AFTER UPDATE OF status ON recebimentos FOR EACH ROW WHEN (old.status::text IS DISTINCT FROM new.status::text AND new.status::text = 'CONFIRMADO'::text) EXECUTE FUNCTION fn_processar_recebimento()`
- `trg_recebimentos_validar`: `CREATE TRIGGER trg_recebimentos_validar BEFORE INSERT OR DELETE OR UPDATE ON recebimentos FOR EACH ROW EXECUTE FUNCTION fn_validar_recebimento()`

---

### 4.24. unidades_medida

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| nome | character varying(60) | Não | — | — | — | — |
| sigla | character varying(15) | Não | — | — | UNIQUE | — |
| grandeza | character varying(20) | Não | — | — | — | — |
| ativo | boolean | Não | — | true | — | — |

**Restrições**

- `ck_unidades_medida_grandeza` — CHECK: `CHECK (grandeza::text = ANY (ARRAY['MASSA'::character varying, 'VOLUME'::character varying, 'CONTAGEM'::character varying, 'EMBALAGEM'::character varying]::text[]))`
- `ck_unidades_medida_nome` — CHECK: `CHECK (btrim(nome::text) <> ''::text)`
- `ck_unidades_medida_sigla` — CHECK: `CHECK (btrim(sigla::text) <> ''::text)`
- `unidades_medida_ativo_not_null` — NOT NULL: `NOT NULL ativo`
- `unidades_medida_grandeza_not_null` — NOT NULL: `NOT NULL grandeza`
- `unidades_medida_id_not_null` — NOT NULL: `NOT NULL id`
- `unidades_medida_nome_not_null` — NOT NULL: `NOT NULL nome`
- `unidades_medida_sigla_not_null` — NOT NULL: `NOT NULL sigla`
- `pk_unidades_medida` — PRIMARY KEY: `PRIMARY KEY (id)`
- `uq_unidades_medida_sigla` — UNIQUE: `UNIQUE (sigla)`

**Índices**

- `pk_unidades_medida`: `CREATE UNIQUE INDEX pk_unidades_medida ON mesasync.unidades_medida USING btree (id)`
- `uq_unidades_medida_sigla`: `CREATE UNIQUE INDEX uq_unidades_medida_sigla ON mesasync.unidades_medida USING btree (sigla)`

**Gatilhos**

Nenhum gatilho próprio cadastrado.

---

### 4.25. usuarios

Sem comentário cadastrado no banco.

**Colunas**

| Coluna | Tipo | Aceita NULL | Geração | Padrão/Expressão | Chaves | Descrição |
|---|---|---|---|---|---|---|
| id | bigint | Não | IDENTITY BY DEFAULT | — | PK | — |
| perfil_id | bigint | Não | — | — | FK | — |
| nome | character varying(150) | Não | — | — | — | — |
| email | character varying(254) | Não | — | — | — | — |
| senha_hash | text | Não | — | — | — | — |
| ativo | boolean | Não | — | true | — | — |
| criado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| atualizado_em | timestamp with time zone | Não | — | CURRENT_TIMESTAMP | — | — |
| ultimo_acesso_em | timestamp with time zone | Sim | — | — | — | — |

**Restrições**

- `ck_usuarios_email` — CHECK: `CHECK (email::text = btrim(email::text) AND email::text <> ''::text)`
- `ck_usuarios_nome` — CHECK: `CHECK (btrim(nome::text) <> ''::text)`
- `ck_usuarios_senha_hash` — CHECK: `CHECK (btrim(senha_hash) <> ''::text)`
- `fk_usuarios_perfis` — FOREIGN KEY: `FOREIGN KEY (perfil_id) REFERENCES perfis(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- `usuarios_ativo_not_null` — NOT NULL: `NOT NULL ativo`
- `usuarios_atualizado_em_not_null` — NOT NULL: `NOT NULL atualizado_em`
- `usuarios_criado_em_not_null` — NOT NULL: `NOT NULL criado_em`
- `usuarios_email_not_null` — NOT NULL: `NOT NULL email`
- `usuarios_id_not_null` — NOT NULL: `NOT NULL id`
- `usuarios_nome_not_null` — NOT NULL: `NOT NULL nome`
- `usuarios_perfil_id_not_null` — NOT NULL: `NOT NULL perfil_id`
- `usuarios_senha_hash_not_null` — NOT NULL: `NOT NULL senha_hash`
- `pk_usuarios` — PRIMARY KEY: `PRIMARY KEY (id)`

**Índices**

- `idx_usuarios_perfil_id`: `CREATE INDEX idx_usuarios_perfil_id ON mesasync.usuarios USING btree (perfil_id)`
- `pk_usuarios`: `CREATE UNIQUE INDEX pk_usuarios ON mesasync.usuarios USING btree (id)`
- `uq_usuarios_email_normalizado`: `CREATE UNIQUE INDEX uq_usuarios_email_normalizado ON mesasync.usuarios USING btree (lower((email)::text))`

**Gatilhos**

- `trg_usuarios_atualizado_em`: `CREATE TRIGGER trg_usuarios_atualizado_em BEFORE UPDATE ON usuarios FOR EACH ROW EXECUTE FUNCTION fn_atualizar_timestamp()`

---


## 5. Relacionamentos entre tabelas

As definições abaixo são extraídas das chaves estrangeiras efetivamente cadastradas.

- **calendario_operacional → usuarios** — `fk_calendario_usuario`: `FOREIGN KEY (atualizado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **compra_itens → compras** — `fk_compra_itens_compra`: `FOREIGN KEY (compra_id, fornecedor_id) REFERENCES compras(id, fornecedor_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **compra_itens → decisoes_compra** — `fk_compra_itens_decisao`: `FOREIGN KEY (decisao_compra_id, lista_compra_item_id, tipo_decisao) REFERENCES decisoes_compra(id, lista_compra_item_id, tipo_decisao) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **compra_itens → lista_compra_itens** — `fk_compra_itens_lista`: `FOREIGN KEY (lista_compra_item_id, produto_id) REFERENCES lista_compra_itens(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **compra_itens → fornecedor_produtos** — `fk_compra_itens_oferta`: `FOREIGN KEY (fornecedor_produto_id, fornecedor_id, produto_id, conversao_produto_id) REFERENCES fornecedor_produtos(id, fornecedor_id, produto_id, conversao_produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **compras → fornecedores** — `fk_compras_fornecedor`: `FOREIGN KEY (fornecedor_id) REFERENCES fornecedores(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **compras → usuarios** — `fk_compras_usuario`: `FOREIGN KEY (registrado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **consumos_diarios → calendario_operacional** — `fk_consumos_calendario`: `FOREIGN KEY (data_referencia) REFERENCES calendario_operacional(data_referencia) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **consumos_diarios → produtos** — `fk_consumos_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **consumos_diarios → usuarios** — `fk_consumos_usuario_validador`: `FOREIGN KEY (validado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **conversoes_produto → produtos** — `fk_conversoes_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **conversoes_produto → unidades_medida** — `fk_conversoes_unidade_origem`: `FOREIGN KEY (unidade_origem_id) REFERENCES unidades_medida(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **decisoes_compra → lista_compra_itens** — `fk_decisoes_lista_item`: `FOREIGN KEY (lista_compra_item_id) REFERENCES lista_compra_itens(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **decisoes_compra → lista_compra_itens** — `fk_decisoes_sugestao_original`: `FOREIGN KEY (lista_compra_item_id, quantidade_sugerida_original) REFERENCES lista_compra_itens(id, quantidade_sugerida) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **decisoes_compra → usuarios** — `fk_decisoes_usuario`: `FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **execucoes_previsao → metodos_previsao** — `fk_execucoes_metodo`: `FOREIGN KEY (metodo_id) REFERENCES metodos_previsao(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **execucoes_previsao → usuarios** — `fk_execucoes_usuario`: `FOREIGN KEY (solicitado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **fornecedor_produtos → conversoes_produto** — `fk_fornecedor_produtos_conversao`: `FOREIGN KEY (conversao_produto_id, produto_id) REFERENCES conversoes_produto(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **fornecedor_produtos → fornecedores** — `fk_fornecedor_produtos_fornecedor`: `FOREIGN KEY (fornecedor_id) REFERENCES fornecedores(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **fornecedor_produtos → produtos** — `fk_fornecedor_produtos_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **lista_compra_itens → listas_compras** — `fk_lista_itens_lista`: `FOREIGN KEY (lista_compra_id) REFERENCES listas_compras(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **lista_compra_itens → produtos** — `fk_lista_itens_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **listas_compras → execucoes_previsao** — `fk_listas_execucao_previsao`: `FOREIGN KEY (execucao_previsao_id, horizonte_dias) REFERENCES execucoes_previsao(id, horizonte_dias) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **listas_compras → usuarios** — `fk_listas_usuario`: `FOREIGN KEY (gerado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **lotes → produtos** — `fk_lotes_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **memorias_calculo_compra → lista_compra_itens** — `fk_memorias_lista_item`: `FOREIGN KEY (lista_compra_item_id, quantidade_calculada) REFERENCES lista_compra_itens(id, quantidade_sugerida) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **movimentacoes_estoque → lotes** — `fk_movimentacoes_lote`: `FOREIGN KEY (lote_id, produto_id) REFERENCES lotes(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **movimentacoes_estoque → movimentacoes_estoque** — `fk_movimentacoes_origem`: `FOREIGN KEY (movimentacao_origem_id) REFERENCES movimentacoes_estoque(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **movimentacoes_estoque → produtos** — `fk_movimentacoes_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **movimentacoes_estoque → recebimento_itens** — `fk_movimentacoes_recebimento_item`: `FOREIGN KEY (recebimento_item_id, produto_id, lote_id) REFERENCES recebimento_itens(id, produto_id, lote_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **movimentacoes_estoque → usuarios** — `fk_movimentacoes_usuario`: `FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **parametros_compra → produtos** — `fk_parametros_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **parametros_compra → usuarios** — `fk_parametros_usuario`: `FOREIGN KEY (atualizado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **perdas → movimentacoes_estoque** — `fk_perdas_movimentacao`: `FOREIGN KEY (movimentacao_id, tipo_movimentacao) REFERENCES movimentacoes_estoque(id, tipo) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **previsoes_demanda → execucoes_previsao** — `fk_previsoes_execucao`: `FOREIGN KEY (execucao_id, horizonte_dias) REFERENCES execucoes_previsao(id, horizonte_dias) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **previsoes_demanda → produtos** — `fk_previsoes_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **produtos → categorias** — `fk_produtos_categoria`: `FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **produtos → unidades_medida** — `fk_produtos_unidade_base`: `FOREIGN KEY (unidade_base_id) REFERENCES unidades_medida(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimento_itens → compra_itens** — `fk_recebimento_itens_compra_item`: `FOREIGN KEY (compra_item_id, compra_id, produto_id, conversao_produto_id) REFERENCES compra_itens(id, compra_id, produto_id, conversao_produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimento_itens → conversoes_produto** — `fk_recebimento_itens_conversao`: `FOREIGN KEY (conversao_produto_id, produto_id) REFERENCES conversoes_produto(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimento_itens → lotes** — `fk_recebimento_itens_lote`: `FOREIGN KEY (lote_id, produto_id) REFERENCES lotes(id, produto_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimento_itens → recebimentos** — `fk_recebimento_itens_pedido`: `FOREIGN KEY (recebimento_id, compra_id) REFERENCES recebimentos(id, compra_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimento_itens → produtos** — `fk_recebimento_itens_produto`: `FOREIGN KEY (produto_id) REFERENCES produtos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimento_itens → recebimentos** — `fk_recebimento_itens_recebimento`: `FOREIGN KEY (recebimento_id) REFERENCES recebimentos(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimentos → compras** — `fk_recebimentos_compra_fornecedor`: `FOREIGN KEY (compra_id, fornecedor_id) REFERENCES compras(id, fornecedor_id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimentos → fornecedores** — `fk_recebimentos_fornecedor`: `FOREIGN KEY (fornecedor_id) REFERENCES fornecedores(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **recebimentos → usuarios** — `fk_recebimentos_usuario`: `FOREIGN KEY (registrado_por) REFERENCES usuarios(id) ON UPDATE RESTRICT ON DELETE RESTRICT`
- **usuarios → perfis** — `fk_usuarios_perfis`: `FOREIGN KEY (perfil_id) REFERENCES perfis(id) ON UPDATE RESTRICT ON DELETE RESTRICT`

## 6. Views operacionais e analíticas

### 6.1. vw_compras_pendentes

Itens comprados com quantidades pendentes de recebimento.

| Coluna | Tipo de dado |
|---|---|
| compra_id | bigint |
| compra_item_id | bigint |
| numero_pedido | character varying(80) |
| fornecedor_id | bigint |
| fornecedor | character varying(150) |
| produto_id | bigint |
| nome_produto | character varying(150) |
| unidade_medida | character varying(15) |
| quantidade_comprada | numeric(18,6) |
| quantidade_recebida | numeric |
| quantidade_pendente | numeric |
| data_pedido | date |
| previsao_entrega | date |
| status | character varying(25) |
| situacao_entrega | text |

**Definição SQL**

```sql
 WITH recebidos AS (
         SELECT ri.compra_item_id,
            sum(ri.quantidade_base) AS quantidade_recebida
           FROM recebimento_itens ri
             JOIN recebimentos r_1 ON r_1.id = ri.recebimento_id
          WHERE r_1.status::text = 'CONFIRMADO'::text AND ri.compra_item_id IS NOT NULL
          GROUP BY ri.compra_item_id
        )
 SELECT c.id AS compra_id,
    ci.id AS compra_item_id,
    c.numero_pedido,
    f.id AS fornecedor_id,
    f.nome AS fornecedor,
    p.id AS produto_id,
    p.nome AS nome_produto,
    u.sigla AS unidade_medida,
    ci.quantidade_base AS quantidade_comprada,
    COALESCE(r.quantidade_recebida, 0::numeric) AS quantidade_recebida,
    GREATEST(ci.quantidade_base - COALESCE(r.quantidade_recebida, 0::numeric), 0::numeric) AS quantidade_pendente,
    c.data_pedido,
    c.previsao_entrega,
    c.status,
        CASE
            WHEN c.previsao_entrega IS NULL THEN 'SEM_PREVISAO'::text
            WHEN c.previsao_entrega < (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date THEN 'ATRASADA'::text
            WHEN c.previsao_entrega = (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date THEN 'PREVISTA_HOJE'::text
            ELSE 'NO_PRAZO'::text
        END AS situacao_entrega
   FROM compra_itens ci
     JOIN compras c ON c.id = ci.compra_id
     JOIN fornecedores f ON f.id = c.fornecedor_id
     JOIN produtos p ON p.id = ci.produto_id
     JOIN unidades_medida u ON u.id = p.unidade_base_id
     LEFT JOIN recebidos r ON r.compra_item_id = ci.id
  WHERE (c.status::text = ANY (ARRAY['SOLICITADA'::character varying, 'CONFIRMADA'::character varying, 'RECEBIDA_PARCIAL'::character varying]::text[])) AND ci.quantidade_base > COALESCE(r.quantidade_recebida, 0::numeric);
```

### 6.2. vw_consumo_historico

Historico diario de consumo e qualidade dos dados.

| Coluna | Tipo de dado |
|---|---|
| consumo_id | bigint |
| produto_id | bigint |
| codigo_produto | character varying(40) |
| nome_produto | character varying(150) |
| unidade_medida | character varying(15) |
| data_referencia | date |
| funcionamento | character varying(20) |
| evento_especial | character varying(150) |
| dia_semana | integer |
| mes | integer |
| ano | integer |
| quantidade_consumida | numeric(18,6) |
| status_dado | character varying(20) |
| origem | character varying(20) |
| validado | boolean |
| consolidado_em | timestamp with time zone |
| validado_em | timestamp with time zone |
| observacoes | text |

**Definição SQL**

```sql
 SELECT cd.id AS consumo_id,
    cd.produto_id,
    p.codigo AS codigo_produto,
    p.nome AS nome_produto,
    u.sigla AS unidade_medida,
    cd.data_referencia,
    co.situacao AS funcionamento,
    co.evento_especial,
    EXTRACT(isodow FROM cd.data_referencia)::integer AS dia_semana,
    EXTRACT(month FROM cd.data_referencia)::integer AS mes,
    EXTRACT(year FROM cd.data_referencia)::integer AS ano,
    cd.quantidade_consumida,
    cd.status_dado,
    cd.origem,
    cd.validado_em IS NOT NULL AS validado,
    cd.consolidado_em,
    cd.validado_em,
    cd.observacoes
   FROM consumos_diarios cd
     JOIN produtos p ON p.id = cd.produto_id
     JOIN unidades_medida u ON u.id = p.unidade_base_id
     JOIN calendario_operacional co ON co.data_referencia = cd.data_referencia;
```

### 6.3. vw_dados_treinamento

Registros de consumo validados candidatos ao treinamento de modelos.

| Coluna | Tipo de dado |
|---|---|
| produto_id | bigint |
| codigo_produto | character varying(40) |
| unidade_medida | character varying(15) |
| data_referencia | date |
| dia_semana | integer |
| mes | integer |
| ano | integer |
| funcionamento | character varying(20) |
| evento_especial | character varying(150) |
| quantidade_consumida | numeric(18,6) |
| origem | character varying(20) |

**Definição SQL**

```sql
 SELECT produto_id,
    codigo_produto,
    unidade_medida,
    data_referencia,
    dia_semana,
    mes,
    ano,
    funcionamento,
    evento_especial,
    quantidade_consumida,
    origem
   FROM vw_consumo_historico
  WHERE validado = true AND quantidade_consumida IS NOT NULL AND data_referencia < (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date AND (status_dado::text = 'REGISTRADO'::text AND funcionamento::text = 'ABERTO'::text OR status_dado::text = 'ZERO_CONFIRMADO'::text AND (funcionamento::text = ANY (ARRAY['ABERTO'::character varying, 'FECHADO'::character varying]::text[])));
```

### 6.4. vw_dashboard_operacional

Indicadores gerais para o dashboard operacional do MesaSync.

| Coluna | Tipo de dado |
|---|---|
| data_referencia | date |
| total_produtos_ativos | bigint |
| total_fornecedores_ativos | bigint |
| produtos_sem_estoque | bigint |
| produtos_abaixo_seguranca | bigint |
| lotes_vencidos | bigint |
| lotes_proximos_vencimento | bigint |
| compras_pendentes | bigint |
| compras_atrasadas | bigint |
| sugestoes_aguardando_decisao | bigint |
| registros_consumo_ausentes | bigint |
| registros_consumo_inconsistentes | bigint |
| perdas_registradas_mes | bigint |
| custo_estimado_perdas_mes | numeric |

**Definição SQL**

```sql
 SELECT (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date AS data_referencia,
    ( SELECT count(*) AS count
           FROM produtos
          WHERE produtos.ativo = true) AS total_produtos_ativos,
    ( SELECT count(*) AS count
           FROM fornecedores
          WHERE fornecedores.ativo = true) AS total_fornecedores_ativos,
    ( SELECT count(*) AS count
           FROM vw_estoque_produtos
          WHERE vw_estoque_produtos.ativo = true AND vw_estoque_produtos.situacao_estoque = 'SEM_ESTOQUE'::text) AS produtos_sem_estoque,
    ( SELECT count(*) AS count
           FROM vw_estoque_produtos
          WHERE vw_estoque_produtos.ativo = true AND vw_estoque_produtos.situacao_estoque = 'ABAIXO_SEGURANCA'::text) AS produtos_abaixo_seguranca,
    ( SELECT count(*) AS count
           FROM vw_lotes_vencimento
          WHERE vw_lotes_vencimento.situacao_lote = 'VENCIDO'::text) AS lotes_vencidos,
    ( SELECT count(*) AS count
           FROM vw_lotes_vencimento
          WHERE vw_lotes_vencimento.situacao_lote = 'PROXIMO_VENCIMENTO'::text) AS lotes_proximos_vencimento,
    ( SELECT count(DISTINCT vw_compras_pendentes.compra_id) AS count
           FROM vw_compras_pendentes) AS compras_pendentes,
    ( SELECT count(DISTINCT vw_compras_pendentes.compra_id) AS count
           FROM vw_compras_pendentes
          WHERE vw_compras_pendentes.situacao_entrega = 'ATRASADA'::text) AS compras_atrasadas,
    ( SELECT count(*) AS count
           FROM vw_sugestoes_compras
          WHERE vw_sugestoes_compras.status_decisao::text = 'PENDENTE'::text AND vw_sugestoes_compras.status_lista::text = 'EM_ANALISE'::text) AS sugestoes_aguardando_decisao,
    ( SELECT count(*) AS count
           FROM consumos_diarios
          WHERE consumos_diarios.status_dado::text = 'AUSENTE'::text) AS registros_consumo_ausentes,
    ( SELECT count(*) AS count
           FROM consumos_diarios
          WHERE consumos_diarios.status_dado::text = 'INCONSISTENTE'::text) AS registros_consumo_inconsistentes,
    ( SELECT count(*) AS count
           FROM vw_perdas_estoque
          WHERE vw_perdas_estoque.data_referencia >= date_trunc('month'::text, (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text))::date AND vw_perdas_estoque.data_referencia <= (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date) AS perdas_registradas_mes,
    ( SELECT COALESCE(sum(vw_perdas_estoque.custo_estimado), 0::numeric) AS "coalesce"
           FROM vw_perdas_estoque
          WHERE vw_perdas_estoque.data_referencia >= date_trunc('month'::text, (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text))::date AND vw_perdas_estoque.data_referencia <= (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date) AS custo_estimado_perdas_mes;
```

### 6.5. vw_estoque_lotes

Saldo contabil, disponibilidade e validade por lote.

| Coluna | Tipo de dado |
|---|---|
| lote_id | bigint |
| produto_id | bigint |
| codigo_produto | character varying(40) |
| nome_produto | character varying(150) |
| produto_ativo | boolean |
| unidade_medida | character varying(15) |
| codigo_lote | character varying(80) |
| data_fabricacao | date |
| data_validade | date |
| saldo_contabil | numeric |
| saldo_disponivel | numeric |
| situacao_lote | text |

**Definição SQL**

```sql
 WITH saldos AS (
         SELECT movimentacoes_estoque.lote_id,
            sum(
                CASE
                    WHEN movimentacoes_estoque.sentido::text = 'ENTRADA'::text THEN movimentacoes_estoque.quantidade
                    ELSE - movimentacoes_estoque.quantidade
                END) AS saldo
           FROM movimentacoes_estoque
          GROUP BY movimentacoes_estoque.lote_id
        )
 SELECT l.id AS lote_id,
    p.id AS produto_id,
    p.codigo AS codigo_produto,
    p.nome AS nome_produto,
    p.ativo AS produto_ativo,
    u.sigla AS unidade_medida,
    l.codigo_lote,
    l.data_fabricacao,
    l.data_validade,
    COALESCE(s.saldo, 0::numeric) AS saldo_contabil,
        CASE
            WHEN p.ativo = false THEN 0::numeric
            WHEN l.data_validade < (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date THEN 0::numeric
            WHEN p.controla_validade = true AND l.data_validade IS NULL THEN 0::numeric
            ELSE GREATEST(COALESCE(s.saldo, 0::numeric), 0::numeric)
        END AS saldo_disponivel,
        CASE
            WHEN COALESCE(s.saldo, 0::numeric) < 0::numeric THEN 'INCONSISTENTE'::text
            WHEN COALESCE(s.saldo, 0::numeric) = 0::numeric THEN 'SEM_ESTOQUE'::text
            WHEN p.controla_validade = true AND l.data_validade IS NULL THEN 'VALIDADE_AUSENTE'::text
            WHEN l.data_validade IS NULL THEN 'SEM_VENCIMENTO'::text
            WHEN l.data_validade < (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date THEN 'VENCIDO'::text
            WHEN l.data_validade <= ((CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date + 7) THEN 'PROXIMO_VENCIMENTO'::text
            ELSE 'VALIDO'::text
        END AS situacao_lote
   FROM lotes l
     JOIN produtos p ON p.id = l.produto_id
     JOIN unidades_medida u ON u.id = p.unidade_base_id
     LEFT JOIN saldos s ON s.lote_id = l.id;
```

### 6.6. vw_estoque_produtos

Estoque consolidado por produto e parametros de reposicao.

| Coluna | Tipo de dado |
|---|---|
| produto_id | bigint |
| codigo | character varying(40) |
| nome_produto | character varying(150) |
| categoria | character varying(80) |
| unidade_medida | character varying(15) |
| ativo | boolean |
| controla_validade | boolean |
| saldo_contabil | numeric |
| saldo_disponivel | numeric |
| saldo_vencido | numeric |
| estoque_seguranca | numeric(14,3) |
| multiplo_compra | numeric(14,3) |
| antecedencia_dias | integer |
| situacao_estoque | text |

**Definição SQL**

```sql
 WITH saldos AS (
         SELECT vw_estoque_lotes.produto_id,
            sum(vw_estoque_lotes.saldo_contabil) AS saldo_contabil,
            sum(vw_estoque_lotes.saldo_disponivel) AS saldo_disponivel,
            sum(vw_estoque_lotes.saldo_contabil) FILTER (WHERE vw_estoque_lotes.situacao_lote = 'VENCIDO'::text) AS saldo_vencido
           FROM vw_estoque_lotes
          GROUP BY vw_estoque_lotes.produto_id
        )
 SELECT p.id AS produto_id,
    p.codigo,
    p.nome AS nome_produto,
    c.nome AS categoria,
    u.sigla AS unidade_medida,
    p.ativo,
    p.controla_validade,
    COALESCE(s.saldo_contabil, 0::numeric) AS saldo_contabil,
    COALESCE(s.saldo_disponivel, 0::numeric) AS saldo_disponivel,
    COALESCE(s.saldo_vencido, 0::numeric) AS saldo_vencido,
    pc.estoque_seguranca,
    pc.multiplo_compra,
    pc.antecedencia_dias,
        CASE
            WHEN p.ativo = false THEN 'INATIVO'::text
            WHEN COALESCE(s.saldo_contabil, 0::numeric) < 0::numeric THEN 'INCONSISTENTE'::text
            WHEN COALESCE(s.saldo_disponivel, 0::numeric) = 0::numeric THEN 'SEM_ESTOQUE'::text
            WHEN pc.produto_id IS NULL THEN 'SEM_PARAMETROS'::text
            WHEN COALESCE(s.saldo_disponivel, 0::numeric) < pc.estoque_seguranca THEN 'ABAIXO_SEGURANCA'::text
            ELSE 'ADEQUADO'::text
        END AS situacao_estoque
   FROM produtos p
     JOIN categorias c ON c.id = p.categoria_id
     JOIN unidades_medida u ON u.id = p.unidade_base_id
     LEFT JOIN parametros_compra pc ON pc.produto_id = p.id
     LEFT JOIN saldos s ON s.produto_id = p.id;
```

### 6.7. vw_lotes_vencimento

Lotes vencidos ou proximos do vencimento com saldo positivo.

| Coluna | Tipo de dado |
|---|---|
| lote_id | bigint |
| produto_id | bigint |
| nome_produto | character varying(150) |
| codigo_lote | character varying(80) |
| unidade_medida | character varying(15) |
| data_validade | date |
| dias_restantes | integer |
| saldo_contabil | numeric |
| saldo_disponivel | numeric |
| situacao_lote | text |

**Definição SQL**

```sql
 SELECT lote_id,
    produto_id,
    nome_produto,
    codigo_lote,
    unidade_medida,
    data_validade,
    data_validade - (CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text)::date AS dias_restantes,
    saldo_contabil,
    saldo_disponivel,
    situacao_lote
   FROM vw_estoque_lotes
  WHERE data_validade IS NOT NULL AND saldo_contabil > 0::numeric AND (situacao_lote = ANY (ARRAY['VENCIDO'::text, 'PROXIMO_VENCIMENTO'::text]));
```

### 6.8. vw_perdas_estoque

Historico detalhado das perdas de estoque.

| Coluna | Tipo de dado |
|---|---|
| perda_id | bigint |
| movimentacao_id | bigint |
| produto_id | bigint |
| nome_produto | character varying(150) |
| lote_id | bigint |
| codigo_lote | character varying(80) |
| data_validade | date |
| unidade_medida | character varying(15) |
| quantidade_perdida | numeric(18,6) |
| motivo | character varying(30) |
| descricao | text |
| custo_estimado | numeric(14,2) |
| ocorrido_em | timestamp with time zone |
| data_referencia | date |
| usuario_id | bigint |
| responsavel | character varying(150) |

**Definição SQL**

```sql
 SELECT pe.id AS perda_id,
    me.id AS movimentacao_id,
    p.id AS produto_id,
    p.nome AS nome_produto,
    l.id AS lote_id,
    l.codigo_lote,
    l.data_validade,
    u.sigla AS unidade_medida,
    me.quantidade AS quantidade_perdida,
    pe.motivo,
    pe.descricao,
    pe.custo_estimado,
    me.ocorrido_em,
    (me.ocorrido_em AT TIME ZONE 'America/Fortaleza'::text)::date AS data_referencia,
    us.id AS usuario_id,
    us.nome AS responsavel
   FROM perdas pe
     JOIN movimentacoes_estoque me ON me.id = pe.movimentacao_id
     JOIN produtos p ON p.id = me.produto_id
     JOIN lotes l ON l.id = me.lote_id
     JOIN unidades_medida u ON u.id = p.unidade_base_id
     JOIN usuarios us ON us.id = me.usuario_id;
```

### 6.9. vw_previsoes_consolidadas

Demanda prevista consolidada por produto e horizonte.

| Coluna | Tipo de dado |
|---|---|
| execucao_id | bigint |
| metodo | character varying(100) |
| versao_metodo | character varying(40) |
| produto_id | bigint |
| nome_produto | character varying(150) |
| unidade_medida | character varying(15) |
| horizonte_dias | smallint |
| data_inicio_previsao | date |
| data_fim_previsao | date |
| dias_previstos | bigint |
| demanda_total_prevista | numeric |
| demanda_media_diaria | numeric |
| finalizado_em | timestamp with time zone |

**Definição SQL**

```sql
 SELECT execucao_id,
    metodo,
    versao_metodo,
    produto_id,
    nome_produto,
    unidade_medida,
    horizonte_dias,
    min(data_prevista) AS data_inicio_previsao,
    max(data_prevista) AS data_fim_previsao,
    count(*) AS dias_previstos,
    sum(quantidade_prevista) AS demanda_total_prevista,
    round(avg(quantidade_prevista), 6) AS demanda_media_diaria,
    finalizado_em
   FROM vw_previsoes_diarias
  GROUP BY execucao_id, metodo, versao_metodo, produto_id, nome_produto, unidade_medida, horizonte_dias, finalizado_em;
```

### 6.10. vw_previsoes_diarias

Resultados diarios das execucoes de previsao concluidas.

| Coluna | Tipo de dado |
|---|---|
| previsao_id | bigint |
| execucao_id | bigint |
| metodo | character varying(100) |
| versao_metodo | character varying(40) |
| produto_id | bigint |
| nome_produto | character varying(150) |
| unidade_medida | character varying(15) |
| horizonte_dias | smallint |
| dia_horizonte | smallint |
| data_prevista | date |
| quantidade_prevista | numeric(18,6) |
| limite_inferior | numeric(18,6) |
| limite_superior | numeric(18,6) |
| nivel_confianca | numeric(5,4) |
| finalizado_em | timestamp with time zone |

**Definição SQL**

```sql
 SELECT pd.id AS previsao_id,
    ep.id AS execucao_id,
    mp.nome AS metodo,
    mp.versao AS versao_metodo,
    p.id AS produto_id,
    p.nome AS nome_produto,
    u.sigla AS unidade_medida,
    ep.horizonte_dias,
    pd.dia_horizonte,
    ep.data_inicio_previsao + (pd.dia_horizonte::integer - 1) AS data_prevista,
    pd.quantidade_prevista,
    pd.limite_inferior,
    pd.limite_superior,
    pd.nivel_confianca,
    ep.finalizado_em
   FROM previsoes_demanda pd
     JOIN execucoes_previsao ep ON ep.id = pd.execucao_id
     JOIN metodos_previsao mp ON mp.id = ep.metodo_id
     JOIN produtos p ON p.id = pd.produto_id
     JOIN unidades_medida u ON u.id = p.unidade_base_id
  WHERE ep.status::text = 'CONCLUIDA'::text;
```

### 6.11. vw_sugestoes_compras

Sugestoes de reposicao, memoria de calculo e decisao vigente.

| Coluna | Tipo de dado |
|---|---|
| lista_compra_id | bigint |
| lista_compra_item_id | bigint |
| execucao_previsao_id | bigint |
| horizonte_dias | smallint |
| status_lista | character varying(25) |
| produto_id | bigint |
| nome_produto | character varying(150) |
| unidade_medida | character varying(15) |
| demanda_prevista | numeric(18,6) |
| estoque_disponivel | numeric(18,6) |
| estoque_seguranca | numeric(18,6) |
| entradas_pendentes | numeric(18,6) |
| multiplo_compra | numeric(18,6) |
| necessidade_liquida | numeric(18,6) |
| quantidade_sugerida | numeric(18,6) |
| risco_ruptura | character varying(20) |
| data_estimada_ruptura | date |
| prioridade | character varying(15) |
| justificativa_sugestao | text |
| decisao_id | bigint |
| status_decisao | character varying |
| quantidade_aprovada | numeric(18,6) |
| justificativa_decisao | text |
| decidido_em | timestamp with time zone |
| versao_regra | character varying(40) |
| detalhes_calculo | jsonb |
| gerado_em | timestamp with time zone |

**Definição SQL**

```sql
 SELECT lc.id AS lista_compra_id,
    li.id AS lista_compra_item_id,
    lc.execucao_previsao_id,
    lc.horizonte_dias,
    lc.status AS status_lista,
    p.id AS produto_id,
    p.nome AS nome_produto,
    u.sigla AS unidade_medida,
    mc.demanda_prevista,
    mc.estoque_disponivel,
    mc.estoque_seguranca,
    mc.entradas_pendentes,
    mc.multiplo_compra,
    mc.necessidade_liquida,
    li.quantidade_sugerida,
    li.risco_ruptura,
    li.data_estimada_ruptura,
    li.prioridade,
    li.justificativa AS justificativa_sugestao,
    dc.id AS decisao_id,
    COALESCE(dc.tipo_decisao, 'PENDENTE'::character varying) AS status_decisao,
    dc.quantidade_aprovada,
    dc.justificativa AS justificativa_decisao,
    dc.decidido_em,
    mc.versao_regra,
    mc.detalhes_calculo,
    lc.gerado_em
   FROM lista_compra_itens li
     JOIN listas_compras lc ON lc.id = li.lista_compra_id
     JOIN produtos p ON p.id = li.produto_id
     JOIN unidades_medida u ON u.id = p.unidade_base_id
     LEFT JOIN memorias_calculo_compra mc ON mc.lista_compra_item_id = li.id
     LEFT JOIN LATERAL ( SELECT decisoes_compra.id,
            decisoes_compra.tipo_decisao,
            decisoes_compra.quantidade_aprovada,
            decisoes_compra.justificativa,
            decisoes_compra.decidido_em
           FROM decisoes_compra
          WHERE decisoes_compra.lista_compra_item_id = li.id
          ORDER BY decisoes_compra.id DESC
         LIMIT 1) dc ON true;
```


## 7. Catálogo de funções

| Função | Argumentos | Retorno | Linguagem |
|---|---|---|---|
| fn_atualizar_status_compra | p_compra_id bigint | void | plpgsql |
| fn_atualizar_timestamp |  | trigger | plpgsql |
| fn_concluir_execucao_previsao | p_execucao_id bigint, p_metricas jsonb DEFAULT '{}'::jsonb | void | plpgsql |
| fn_confirmar_recebimento | p_recebimento_id bigint | void | plpgsql |
| fn_consolidar_consumo_diario | p_produto_id bigint, p_data_referencia date, p_confirmar_zero boolean DEFAULT false | numeric | plpgsql |
| fn_consolidar_consumos_do_dia | p_data_referencia date | integer | plpgsql |
| fn_decisao_vigente | p_lista_item_id bigint | bigint | sql |
| fn_entradas_pendentes | p_produto_id bigint, p_data_limite date | numeric | sql |
| fn_estimar_ruptura | p_execucao_id bigint, p_produto_id bigint | date | sql |
| fn_gerar_lista_compras | p_execucao_id bigint, p_usuario_id bigint | bigint | plpgsql |
| fn_iniciar_execucao_previsao | p_execucao_id bigint | void | plpgsql |
| fn_invalidar_consumo_consolidado |  | trigger | plpgsql |
| fn_lotes_fefo | p_produto_id bigint, p_data_referencia date DEFAULT ((CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text))::date | TABLE(lote_id bigint, codigo_lote character varying, data_validade date, saldo_disponivel numeric) | sql |
| fn_lotes_proximos_vencimento | p_dias integer DEFAULT 7 | TABLE(produto_id bigint, nome_produto character varying, lote_id bigint, codigo_lote character varying, data_validade date, dias_restantes integer, saldo numeric) | plpgsql |
| fn_processar_recebimento |  | trigger | plpgsql |
| fn_proteger_historico |  | trigger | plpgsql |
| fn_proteger_sugestao |  | trigger | plpgsql |
| fn_quantidade_recebida | p_compra_item_id bigint | numeric | sql |
| fn_registrar_consumo_fefo | p_produto_id bigint, p_usuario_id bigint, p_quantidade numeric, p_justificativa text DEFAULT NULL::text | numeric | plpgsql |
| fn_registrar_decisao_compra | p_lista_item_id bigint, p_usuario_id bigint, p_tipo_decisao character varying, p_quantidade numeric DEFAULT NULL::numeric, p_justificativa text DEFAULT NULL::text | bigint | plpgsql |
| fn_saldo_disponivel_produto | p_produto_id bigint, p_data_referencia date DEFAULT ((CURRENT_TIMESTAMP AT TIME ZONE 'America/Fortaleza'::text))::date | numeric | sql |
| fn_saldo_lote | p_lote_id bigint | numeric | sql |
| fn_saldo_produto | p_produto_id bigint | numeric | sql |
| fn_validar_consumo_diario | p_produto_id bigint, p_data_referencia date, p_usuario_id bigint | void | plpgsql |
| fn_validar_controle_validade |  | trigger | plpgsql |
| fn_validar_decisao_compra |  | trigger | plpgsql |
| fn_validar_execucao_previsao |  | trigger | plpgsql |
| fn_validar_item_compra |  | trigger | plpgsql |
| fn_validar_item_recebimento |  | trigger | plpgsql |
| fn_validar_lote |  | trigger | plpgsql |
| fn_validar_movimentacao |  | trigger | plpgsql |
| fn_validar_recebimento |  | trigger | plpgsql |
| fn_validar_resultado_previsao |  | trigger | plpgsql |
| fn_validar_status_compra |  | trigger | plpgsql |
| fn_validar_validade_movimentacao |  | trigger | plpgsql |

## 8. Manutenção do documento

Este documento deve ser regenerado após alterações na estrutura do banco.
A participação de uma coluna em uma chave composta não implica unicidade individual.
Índices únicos baseados em expressões devem ser consultados na seção de índices.
As descrições dependem dos comentários cadastrados no PostgreSQL.
As migrações SQL constituem a referência para a reprodução da estrutura.

---

MesaSync Database — Dicionário de dados gerado automaticamente.
