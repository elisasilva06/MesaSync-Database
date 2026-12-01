# MesaSync — Database

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Database-336791)
![Flyway](https://img.shields.io/badge/Flyway-Migrations-CC0200)
![SQL](https://img.shields.io/badge/SQL-PL%2FpgSQL-blue)
![Status](https://img.shields.io/badge/Status-Piloto%20validado-green)

## 1. Sobre o projeto

O MesaSync é um sistema de gerenciamento de estoque e planejamento de compras voltado ao setor de alimentação.

A solução integra informações sobre produtos, fornecedores, movimentações de estoque, consumo, perdas e previsões de demanda, oferecendo suporte à tomada de decisão e ao planejamento das compras.

Este repositório é responsável pela camada de persistência do sistema, incluindo a estrutura relacional, as regras de integridade, as migrações, as consultas analíticas e os testes do banco de dados.

## 2. Objetivos

- Centralizar os dados operacionais do sistema.
- Garantir a integridade e a consistência das informações.
- Controlar entradas e saídas de produtos.
- Gerenciar lotes e datas de validade.
- Preservar o histórico de movimentações e decisões.
- Disponibilizar dados de consumo para Machine Learning.
- Armazenar previsões de demanda.
- Apoiar o planejamento de compras.
- Disponibilizar indicadores para o dashboard.
- Permitir a reprodução do banco em diferentes ambientes.

## 3. Tecnologias utilizadas

| Tecnologia | Finalidade |
|---|---|
| PostgreSQL | Sistema gerenciador de banco de dados relacional |
| SQL | Definição, manipulação e consulta dos dados |
| PL/pgSQL | Implementação de funções e regras de negócio |
| Flyway | Versionamento e execução das migrações |
| PowerShell | Automação dos procedimentos de desenvolvimento e testes |
| Git | Controle de versão |
| GitHub | Armazenamento e colaboração no código |
| Supabase | Ambiente de hospedagem PostgreSQL planejado |

O ambiente local foi desenvolvido utilizando PostgreSQL 18.4 e Flyway Community Edition 13.13.0.

## 4. Arquitetura

O banco de dados foi projetado para atender às necessidades do frontend, backend e serviço de Machine Learning.

O frontend deverá acessar os dados por meio da API do backend, sem estabelecer conexões diretas com o PostgreSQL.

A estrutura relacional armazena as informações operacionais, enquanto as funções, os gatilhos e as restrições garantem a aplicação das regras implementadas.

As Views disponibilizam consultas padronizadas para os serviços consumidores.

## 5. Módulos do banco de dados

### 5.1. Usuários e perfis

Responsável pelo armazenamento dos usuários e de seus respectivos perfis.

Tabelas:

- perfis
- usuarios

Perfis previstos:

- ADMINISTRADOR
- GESTOR

A definição definitiva da autenticação e das permissões depende do alinhamento com a equipe de desenvolvimento.

### 5.2. Produtos e unidades

Responsável pelos cadastros de produtos, categorias, unidades de medida, conversões e parâmetros de reposição.

Tabelas:

- categorias
- unidades_medida
- produtos
- conversoes_produto
- parametros_compra

### 5.3. Fornecedores

Responsável pelo cadastro dos fornecedores e das condições comerciais associadas aos produtos.

Tabelas:

- fornecedores
- fornecedor_produtos

### 5.4. Estoque e recebimentos

Responsável pelo controle dos lotes, recebimentos, movimentações e perdas.

Tabelas:

- lotes
- recebimentos
- recebimento_itens
- movimentacoes_estoque
- perdas

### 5.5. Consumo e histórico operacional

Responsável pela consolidação do consumo diário e pelo registro das condições de funcionamento do estabelecimento.

Tabelas:

- calendario_operacional
- consumos_diarios

### 5.6. Previsão de demanda

Responsável pelo armazenamento dos métodos, execuções e resultados produzidos pelo serviço de Machine Learning.

Tabelas:

- metodos_previsao
- execucoes_previsao
- previsoes_demanda

### 5.7. Planejamento de compras

Responsável pela geração de sugestões, armazenamento das memórias de cálculo, registro das decisões e controle dos pedidos.

Tabelas:

- listas_compras
- lista_compra_itens
- memorias_calculo_compra
- decisoes_compra
- compras
- compra_itens

## 6. Estrutura do repositório

A pasta database concentra os recursos relacionados à persistência dos dados.

| Diretório | Responsabilidade |
|---|---|
| config/ | Configurações complementares |
| diagrams/ | Diagramas e representação da modelagem |
| docs/ | Documentação técnica |
| migrations/ | Migrações versionadas pelo Flyway |
| scripts/ | Scripts auxiliares |
| seeds/ | Recursos auxiliares de inicialização de dados |
| tests/ | Testes estruturais e funcionais |

Os dados iniciais essenciais são inseridos pelas migrações versionadas.

O arquivo .env.example apresenta as variáveis de configuração necessárias para estabelecer a conexão com o banco.

## 7. Pré-requisitos

Para reproduzir o ambiente local, é necessário possuir:

- Git;
- PostgreSQL;
- PostgreSQL CLI (psql);
- Flyway CLI;
- PowerShell.

O VS Code é recomendado como ambiente de desenvolvimento.

## 8. Configuração do ambiente

### 8.1. Clonar o repositório

    git clone https://github.com/elisasilva06/MesaSync-Database.git

    cd MesaSync-Database

### 8.2. Preparar o PostgreSQL

Conecte-se ao servidor PostgreSQL utilizando uma conta administrativa.

    psql -h localhost -p 5432 -U postgres -d postgres

Em uma instalação nova, crie o usuário responsável pelas migrações.

    CREATE ROLE mesasync_migrator
    WITH LOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE;

Configure a senha interativamente.

    \password mesasync_migrator

Crie o banco de desenvolvimento.

    CREATE DATABASE mesasync_dev
    WITH OWNER mesasync_migrator
    ENCODING 'UTF8'
    TEMPLATE template0;

Conecte-se ao banco criado.

    \c mesasync_dev

Crie o schema da aplicação.

    CREATE SCHEMA mesasync
    AUTHORIZATION mesasync_migrator;

Configure o schema padrão do usuário.

    ALTER ROLE mesasync_migrator
    IN DATABASE mesasync_dev
    SET search_path TO mesasync;

Encerre a conexão.

    \q

Essas instruções destinam-se a uma instalação nova. Não devem ser executadas novamente sobre um ambiente já configurado sem verificar os objetos existentes.

### 8.3. Configurar as variáveis do Flyway

No PowerShell, a partir da raiz do repositório:

    $env:FLYWAY_URL = "jdbc:postgresql://localhost:5432/mesasync_dev"

    $env:FLYWAY_USER = "mesasync_migrator"

    $env:FLYWAY_SCHEMAS = "mesasync"

    $env:FLYWAY_DEFAULT_SCHEMA = "mesasync"

    $env:FLYWAY_LOCATIONS = "filesystem:database/migrations"

    $env:FLYWAY_CLEAN_DISABLED = "true"

Informe a senha de forma interativa.

    $credencial = Get-Credential `
        -UserName "mesasync_migrator" `
        -Message "Informe a senha do banco MesaSync"

    $env:FLYWAY_PASSWORD = $credencial.GetNetworkCredential().Password

    Remove-Variable credencial

As variáveis permanecerão disponíveis durante a sessão atual do terminal.

Não devem ser registradas senhas reais nos arquivos versionados pelo Git.

## 9. Execução das migrações

Verificar a situação das migrações:

    flyway info

Aplicar as migrações pendentes:

    flyway migrate

Validar o histórico:

    flyway validate

Verificar novamente a versão do banco:

    flyway info

As migrações devem ser executadas em ordem e não devem ser alteradas após sua aplicação.

Eventuais correções devem ser registradas em novas migrações versionadas.

## 10. Histórico das migrações

| Versão | Responsabilidade |
|---|---|
| V1 | Usuários e perfis |
| V2 | Produtos e unidades |
| V3 | Fornecedores |
| V4 | Estoque e movimentações |
| V5 | Consumo e histórico operacional |
| V6 | Previsão de demanda |
| V7 | Planejamento de compras |
| V8 | Integridade complementar |
| V9 | Otimização inicial dos índices |
| V10.1 | Auditoria e proteção do histórico |
| V10.2 | Integridade e saldo de estoque |
| V10.3 | Recebimentos e entregas |
| V10.4 | Validade e FEFO |
| V10.5 | Consumo e previsões |
| V10.6 | Sugestões e decisões de compra |
| V11 | Views operacionais e analíticas |
| V12 | Dados iniciais |
| V12.1 | Registro histórico da migração inicialmente vazia |
| V12.2 | Ajuste definitivo dos perfis |

Versão atual validada localmente: 12.2.

A migração V12.1 foi preservada vazia para manter a consistência do histórico do Flyway. A correção efetiva dos perfis foi realizada pela V12.2.

## 11. Regras de negócio

Entre as regras implementadas estão:

- Controle de unicidade dos cadastros.
- Integridade dos relacionamentos.
- Bloqueio de estoque negativo.
- Controle de entradas e saídas.
- Proteção do histórico de movimentações.
- Controle de recebimentos parciais e integrais.
- Bloqueio de recebimentos acima das quantidades compradas.
- Controle de validade dos lotes.
- Priorização de consumo por FEFO.
- Distinção entre estoque contábil e estoque disponível.
- Consolidação do consumo diário.
- Distinção entre consumo zero e dados ausentes.
- Validação dos registros destinados ao treinamento.
- Controle das execuções de previsão.
- Horizontes de previsão de 7, 14 e 30 dias.
- Geração de sugestões de reposição.
- Preservação das memórias de cálculo.
- Histórico de aprovação, alteração e rejeição de sugestões.
- Controle das quantidades autorizadas para compra.

## 12. Views disponíveis

| View | Finalidade |
|---|---|
| vw_estoque_lotes | Estoque individual dos lotes |
| vw_estoque_produtos | Estoque consolidado por produto |
| vw_lotes_vencimento | Monitoramento de vencimentos |
| vw_consumo_historico | Histórico diário de consumo |
| vw_dados_treinamento | Registros elegíveis para treinamento |
| vw_previsoes_diarias | Resultados diários das previsões |
| vw_previsoes_consolidadas | Demanda consolidada por horizonte |
| vw_sugestoes_compras | Sugestões e decisões vigentes |
| vw_compras_pendentes | Compras aguardando recebimento |
| vw_perdas_estoque | Histórico de perdas |
| vw_dashboard_operacional | Indicadores gerais do sistema |

## 13. Testes automatizados

A suíte de testes foi desenvolvida utilizando SQL, PL/pgSQL e PowerShell.

Para executar os testes, utilize:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\database\tests\executar_testes.ps1"

O executor solicitará a senha do banco local e realizará as verificações na ordem definida pelos arquivos.

| Arquivo | Cenários principais |
|---|---:|
| 01_estrutura.sql | 7 |
| 02_integridade.sql | 11 |
| 03_estoque.sql | 13 |
| 04_recebimentos.sql | 12 |
| 05_validade_fefo.sql | 12 |
| 06_consumo.sql | 12 |
| 07_previsoes.sql | 16 |
| 08_compras.sql | 17 |
| 09_views.sql | 11 |
| Total | 111 |

Resultado registrado em 1º de dezembro de 2026:

- Arquivos aprovados: 9.
- Arquivos reprovados: 0.
- Arquivos pendentes: 0.

Os testes utilizam transações com ROLLBACK para desfazer os registros temporários.

A suíte deve ser executada exclusivamente no ambiente local de desenvolvimento, sem operações simultâneas de outros serviços.

A aprovação confirma os cenários executados, mas não substitui testes específicos de concorrência, desempenho e segurança.

## 14. Consultas de exemplo

Consultar o estoque disponível:

    SELECT *
    FROM mesasync.vw_estoque_produtos
    WHERE ativo = TRUE
    ORDER BY nome_produto;

Consultar os dados disponíveis para Machine Learning:

    SELECT *
    FROM mesasync.vw_dados_treinamento
    ORDER BY produto_id, data_referencia;

Consultar as sugestões de compra:

    SELECT *
    FROM mesasync.vw_sugestoes_compras;

Consultar os indicadores do dashboard:

    SELECT *
    FROM mesasync.vw_dashboard_operacional;

## 15. Integração com outros serviços

### Backend

O backend será responsável pela comunicação com o banco de dados, pela disponibilização das APIs e pelo controle das operações realizadas pelos usuários.

As funções e Views existentes poderão ser utilizadas para reduzir a duplicação das regras implementadas no PostgreSQL.

### Machine Learning

O serviço de Machine Learning utilizará o histórico validado de consumo para preparar os dados, treinar os modelos e produzir previsões.

O banco de dados será responsável por armazenar os resultados e preservar o histórico das execuções.

Os algoritmos de previsão não fazem parte deste repositório.

### Frontend

O frontend deverá consumir as informações disponibilizadas pela API do backend.

Não deverá possuir credenciais de acesso direto ao PostgreSQL.

## 16. Implantação

A hospedagem do banco está planejada para o Supabase.

As migrações versionadas permitirão reproduzir a estrutura do ambiente local na infraestrutura remota, após a verificação de compatibilidade.

A implantação será documentada em um guia específico.

O ambiente remoto ainda não foi validado.

## 17. Documentação complementar

- docs/arquitetura_banco.md
- docs/dicionario_dados.md
- docs/regras_negocio.md
- docs/guia_integracao_backend.md
- docs/guia_integracao_ml.md
- docs/relatorio_testes.md
- docs/guia_supabase.md
- diagrams/DER_MesaSync.mmd

Os documentos complementares encontram-se em fase de elaboração.

## 18. Convenções de desenvolvimento

- Utilizar nomes em português para os objetos do banco.
- Adotar snake_case para tabelas, colunas e funções.
- Utilizar migrações versionadas para alterações estruturais.
- Não modificar migrações já aplicadas.
- Utilizar transações nos testes.
- Preservar o histórico dos registros operacionais.
- Documentar novas regras de negócio.
- Não versionar credenciais reais.
- Executar os testes antes de disponibilizar alterações para a equipe.

## 19. Situação atual

| Componente | Situação |
|---|---|
| Estrutura relacional | Implementada |
| Tabelas de negócio | 25 |
| Migrações aplicadas | 19 |
| Views | 11 |
| Perfis de acesso | 2 |
| Unidades iniciais | 9 |
| Suíte de testes | 9 de 9 arquivos aprovados |
| Documentação técnica | Em elaboração |
| Implantação no Supabase | Pendente |
| Integração entre serviços | Pendente |
| Segurança e autenticação definitiva | Aguardando decisão da equipe |

## 20. Manutenção e evolução

O banco foi desenvolvido para atender ao escopo inicial do piloto do MesaSync.

Novas funcionalidades deverão ser incorporadas por meio de migrações, acompanhadas de testes e atualizações na documentação.

A implantação em produção dependerá da definição das permissões, autenticação, procedimentos de backup e demais requisitos operacionais.

---

MesaSync Database — Camada de persistência e gerenciamento de dados.