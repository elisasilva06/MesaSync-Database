# Arquitetura do Banco de Dados — MesaSync

## 1. Introdução

O banco de dados do MesaSync constitui a camada de persistência responsável pelo armazenamento, pela organização e pelo processamento das informações operacionais relacionadas ao gerenciamento de estoque e ao planejamento de compras.

Sua arquitetura foi desenvolvida considerando a integração entre os componentes de frontend, backend e Machine Learning, buscando garantir a consistência dos dados, a rastreabilidade das operações e a manutenção da estrutura ao longo da evolução do sistema.

## 2. Características da arquitetura

| Característica | Definição |
|---|---|
| Modelo de dados | Relacional |
| SGBD | PostgreSQL |
| Schema da aplicação | mesasync |
| Banco de desenvolvimento | mesasync_dev |
| Gerenciamento de migrações | Flyway |
| Linguagens | SQL e PL/pgSQL |
| Hospedagem prevista | Supabase |
| Versão das migrações | 12.2 |
| Tabelas de negócio | 25 |
| Módulos lógicos | 7 |
| Views | 11 |

A divisão em módulos é lógica. Os módulos compartilham o mesmo banco e schema, mantendo relacionamentos por meio de chaves estrangeiras.

## 3. Arquitetura geral do sistema

A arquitetura prevê a separação das responsabilidades entre as camadas de apresentação, processamento da aplicação, análise preditiva e persistência.

### 3.1. Frontend

Responsável pela interação com os usuários, apresentação dos indicadores, formulários de cadastro e acompanhamento das operações.

O frontend deverá consumir os serviços disponibilizados pela API do backend, sem estabelecer conexões diretas com o banco de dados.

### 3.2. Backend

Responsável pelo processamento das solicitações da aplicação, gerenciamento das operações, comunicação com o PostgreSQL e disponibilização das APIs.

A integração prevista utiliza Java e Spring Boot.

O backend poderá utilizar as funções, Views e restrições existentes para evitar a duplicação das regras de negócio implementadas no banco.

### 3.3. Machine Learning

Responsável pela preparação dos dados históricos, treinamento dos modelos, avaliação dos resultados e geração de previsões de demanda.

O banco disponibiliza uma estrutura para consulta dos registros de consumo validados e armazenamento dos resultados das previsões.

A comunicação entre o serviço de Machine Learning e os demais componentes deverá ser definida em conjunto com a equipe.

### 3.4. Banco de dados

Responsável por:

- Persistência dos dados operacionais.
- Integridade referencial.
- Validação de informações.
- Controle das movimentações de estoque.
- Preservação de históricos.
- Armazenamento das previsões.
- Processamento das sugestões de reposição.
- Disponibilização de consultas analíticas.

## 4. Organização modular

### 4.1. Módulo de usuários e perfis

Responsável pelo armazenamento dos usuários e pela associação aos respectivos perfis de acesso.

| Tabela | Responsabilidade |
|---|---|
| perfis | Armazenar os perfis da aplicação |
| usuarios | Armazenar informações dos usuários |

Os perfis definidos para o piloto são ADMINISTRADOR e GESTOR.

A estrutura permite identificar os responsáveis pelas operações registradas nos demais módulos.

A definição das permissões específicas e da arquitetura de autenticação permanece sob responsabilidade da equipe.

### 4.2. Módulo de produtos e unidades

Centraliza as informações cadastrais dos produtos e os parâmetros necessários ao controle do estoque.

| Tabela | Responsabilidade |
|---|---|
| categorias | Classificar os produtos |
| unidades_medida | Padronizar as unidades utilizadas |
| produtos | Armazenar os produtos cadastrados |
| conversoes_produto | Converter unidades comerciais para a unidade-base |
| parametros_compra | Armazenar os parâmetros de reposição |

Cada produto possui uma unidade-base utilizada para representar suas quantidades no estoque.

As conversões são específicas por produto, permitindo representar diferentes formas de comercialização sem comprometer a consistência das movimentações.

Os parâmetros de compra incluem estoque de segurança, múltiplo de compra e antecedência necessária para reposição.

### 4.3. Módulo de fornecedores

Responsável pelas informações dos fornecedores e pelas condições comerciais dos produtos fornecidos.

| Tabela | Responsabilidade |
|---|---|
| fornecedores | Armazenar os dados cadastrais dos fornecedores |
| fornecedor_produtos | Relacionar produtos, fornecedores e condições comerciais |

A tabela fornecedor_produtos permite associar diferentes fornecedores a um mesmo produto.

Essa estrutura possibilita registrar fatores de conversão, preços de embalagens, múltiplos comerciais e prazos de entrega.

### 4.4. Módulo de estoque e recebimentos

Responsável pelo controle das quantidades armazenadas, recebimentos, lotes, movimentações e perdas.

| Tabela | Responsabilidade |
|---|---|
| lotes | Identificar os lotes e suas datas de validade |
| recebimentos | Registrar os recebimentos de produtos |
| recebimento_itens | Detalhar os produtos e quantidades recebidas |
| movimentacoes_estoque | Registrar entradas e saídas |
| perdas | Detalhar as perdas associadas às movimentações |

O saldo do estoque é calculado a partir das movimentações registradas.

A confirmação de um recebimento gera automaticamente as movimentações de entrada correspondentes.

O banco diferencia o estoque contábil do estoque disponível para consumo, considerando a validade dos lotes.

A estratégia FEFO prioriza a saída dos lotes com vencimento mais próximo, desde que estejam aptos para consumo.

### 4.5. Módulo de consumo e histórico operacional

Responsável pela consolidação dos dados históricos de consumo e pelo registro das condições de funcionamento do estabelecimento.

| Tabela | Responsabilidade |
|---|---|
| calendario_operacional | Registrar os dias de funcionamento e eventos especiais |
| consumos_diarios | Armazenar os registros consolidados de consumo |

O calendário operacional contextualiza os registros históricos.

Os dados de consumo são classificados de acordo com sua disponibilidade e consistência:

- REGISTRADO;
- ZERO_CONFIRMADO;
- AUSENTE;
- INCONSISTENTE.

Essa diferenciação evita que a ausência de informações seja interpretada incorretamente como ausência de consumo.

Os registros validados e considerados elegíveis são disponibilizados por meio da View vw_dados_treinamento.

### 4.6. Módulo de previsão de demanda

Responsável pelo armazenamento dos resultados produzidos pelo serviço de Machine Learning.

| Tabela | Responsabilidade |
|---|---|
| metodos_previsao | Identificar os métodos e suas versões |
| execucoes_previsao | Controlar as execuções e seus resultados gerais |
| previsoes_demanda | Armazenar as previsões individuais por produto e dia |

O modelo relacional contempla horizontes de previsão de 7, 14 e 30 dias.

Cada execução mantém informações sobre o método utilizado, período histórico, horizonte de previsão, parâmetros e métricas informadas pelo serviço de Machine Learning.

As execuções possuem os seguintes estados:

- PENDENTE;
- PROCESSANDO;
- CONCLUIDA;
- FALHA;
- CANCELADA.

Somente as previsões provenientes de execuções concluídas são disponibilizadas nas Views de resultados.

Os algoritmos de previsão são externos ao banco de dados.

### 4.7. Módulo de planejamento de compras

Responsável pela integração das previsões de demanda com os dados de estoque e os parâmetros de reposição.

| Tabela | Responsabilidade |
|---|---|
| listas_compras | Identificar as listas de sugestões |
| lista_compra_itens | Armazenar as sugestões individuais |
| memorias_calculo_compra | Preservar os valores utilizados nos cálculos |
| decisoes_compra | Registrar as decisões dos gestores |
| compras | Armazenar os pedidos de compra |
| compra_itens | Detalhar os produtos e quantidades compradas |

O planejamento utiliza as previsões concluídas para estimar as necessidades de reposição.

A memória de cálculo preserva os valores utilizados na geração de cada sugestão, permitindo sua consulta posteriormente.

As decisões dos gestores são classificadas como:

- APROVADA;
- ALTERADA;
- REJEITADA.

A alteração ou rejeição de uma sugestão não modifica o cálculo original.

Os pedidos de compra são vinculados às decisões registradas e submetidos às regras de controle das quantidades autorizadas.

## 5. Relacionamento entre os módulos

Os módulos são integrados por meio das chaves primárias e estrangeiras presentes nas tabelas.

O cadastro de produtos constitui uma referência central para os módulos de fornecedores, estoque, consumo, previsão e compras.

| Módulo de origem | Módulo relacionado | Finalidade |
|---|---|---|
| Usuários e perfis | Estoque e recebimentos | Identificar responsáveis pelas operações |
| Usuários e perfis | Planejamento de compras | Identificar responsáveis pelas decisões |
| Produtos e unidades | Fornecedores | Associar ofertas comerciais |
| Produtos e unidades | Estoque | Identificar produtos e quantidades |
| Estoque | Consumo | Consolidar movimentações de consumo |
| Consumo | Previsão de demanda | Fornecer histórico para treinamento |
| Previsão de demanda | Planejamento de compras | Estimar necessidades de reposição |
| Estoque | Planejamento de compras | Informar quantidades disponíveis |
| Fornecedores | Planejamento de compras | Associar pedidos e condições comerciais |
| Planejamento de compras | Recebimentos | Acompanhar as entregas |
| Recebimentos | Estoque | Registrar as entradas confirmadas |

O fluxo de informações permite que as operações realizadas em um módulo sejam utilizadas pelos demais, preservando a origem e os vínculos dos registros.

## 6. Fluxo operacional

O funcionamento previsto do sistema considera as seguintes etapas:

1. Cadastro dos produtos e respectivas unidades.
2. Cadastro dos fornecedores e condições comerciais.
3. Registro do estoque inicial e dos recebimentos.
4. Registro das movimentações de consumo e perdas.
5. Consolidação e validação do consumo diário.
6. Disponibilização do histórico ao Machine Learning.
7. Geração e armazenamento das previsões.
8. Cálculo das sugestões de compra.
9. Análise e decisão do gestor.
10. Registro dos pedidos de compra.
11. Confirmação dos recebimentos.
12. Atualização das informações de estoque e indicadores.

Esse processo forma um ciclo contínuo de acompanhamento operacional e planejamento de reposição.

## 7. Camadas internas do banco

### 7.1. Persistência relacional

Composta pelas tabelas responsáveis pelo armazenamento dos dados.

Utiliza chaves primárias, chaves estrangeiras, restrições de unicidade e validações de domínio.

### 7.2. Integridade e regras de negócio

Composta pelas restrições, funções e gatilhos responsáveis pela validação das operações.

As funções permitem executar procedimentos reutilizáveis, enquanto os gatilhos aplicam determinadas regras automaticamente durante as operações sobre as tabelas.

### 7.3. Consultas operacionais e analíticas

Composta pelas Views responsáveis por disponibilizar informações consolidadas.

As Views foram desenvolvidas para reduzir a complexidade das consultas realizadas pelos serviços consumidores.

São utilizadas Views convencionais, que consultam os dados de origem sem armazenar cópias materializadas dos resultados.

### 7.4. Versionamento

Composta pelas migrações SQL gerenciadas pelo Flyway.

Cada migração representa uma alteração identificada da estrutura ou das regras do banco.

O histórico de execução permite acompanhar as versões aplicadas em cada ambiente.

### 7.5. Validação

Composta pelos arquivos de testes SQL e pelo executor PowerShell.

A suíte verifica a estrutura, a integridade dos dados e os principais cenários operacionais.

## 8. Decisões de modelagem

### 8.1. Modelo relacional

O modelo relacional foi adotado devido à existência de relacionamentos estruturados entre produtos, fornecedores, lotes, movimentações e pedidos.

As restrições relacionais auxiliam na prevenção de registros inconsistentes e referências inválidas.

### 8.2. Identificadores

As tabelas de cadastro e as principais entidades operacionais utilizam identificadores numéricos.

Algumas tabelas utilizam chaves baseadas diretamente em atributos de negócio ou relacionamentos, como a data do calendário operacional e o identificador do produto nos parâmetros de compra.

### 8.3. Representação de quantidades e valores

As quantidades e os valores financeiros utilizam tipos numéricos de precisão definida.

Essa escolha reduz problemas associados à representação aproximada de valores decimais por tipos de ponto flutuante.

### 8.4. Controle de datas

O banco diferencia datas operacionais de registros temporais que incluem horário.

As operações relacionadas ao dia de funcionamento consideram o fuso horário America/Fortaleza.

### 8.5. Estoque baseado em movimentações

O saldo é obtido a partir das entradas e saídas registradas.

Essa estratégia permite recuperar o histórico das alterações e identificar a origem das movimentações.

A estrutura também contém mecanismos de controle para impedir retiradas superiores ao saldo disponível nas condições implementadas.

### 8.6. Preservação do histórico

Registros considerados históricos, como movimentações, perdas, memórias de cálculo e decisões de compra, possuem mecanismos de proteção contra alterações e exclusões diretas.

Correções operacionais devem seguir procedimentos compatíveis com a preservação desses registros.

### 8.7. Utilização de JSONB

O tipo JSONB é utilizado em campos que possuem estrutura variável, como parâmetros de previsão, métricas e detalhes complementares das memórias de cálculo.

Os atributos essenciais para os relacionamentos e validações permanecem representados em colunas relacionais.

### 8.8. Índices

Foram definidos índices para apoiar consultas relacionadas aos cadastros, movimentações, consumo, previsões e pedidos.

Também foram utilizados índices parciais para determinados subconjuntos de registros frequentemente consultados.

A avaliação definitiva do desempenho dependerá da utilização de volumes representativos de dados.

## 9. Organização dos ambientes

| Ambiente | Responsabilidade |
|---|---|
| PostgreSQL local | Desenvolvimento e execução dos testes |
| GitHub | Versionamento das migrações e documentação |
| Supabase | Hospedagem planejada para integração da equipe |

O banco local constitui o ambiente atualmente validado.

A implantação no Supabase deverá reproduzir a estrutura por meio das migrações versionadas, após a verificação de compatibilidade do PostgreSQL remoto.

Os arquivos versionados não devem conter credenciais reais de acesso aos ambientes.

## 10. Validação da arquitetura

A estrutura foi submetida a uma suíte composta por nove arquivos de testes, abrangendo 111 cenários principais planejados.

O resultado registrado em 1º de dezembro de 2026 apresentou:

- 9 arquivos aprovados;
- 0 arquivos reprovados;
- 0 arquivos pendentes.

A validação confirma os cenários executados no ambiente local.

Testes específicos de concorrência, desempenho com volumes representativos, segurança e compatibilidade com o ambiente remoto ainda deverão ser realizados.

## 11. Limitações e evolução

A arquitetura atual corresponde ao escopo inicial do piloto do MesaSync.

Os seguintes aspectos permanecem sujeitos a evolução:

- Definição definitiva da autenticação e das permissões.
- Integração efetiva com o backend e o Machine Learning.
- Implantação e validação no Supabase.
- Procedimentos de backup e recuperação.
- Avaliação do desempenho com dados reais.
- Testes de concorrência entre diferentes conexões.
- Refinamento da projeção de ruptura considerando o vencimento individual dos lotes.
- Prevenção de duplicidade de sugestões e pedidos originados de listas diferentes.
- Definição de procedimentos complementares para correções operacionais.

Novas alterações deverão ser realizadas por meio de migrações versionadas, acompanhadas de testes e atualização da documentação.

## 12. Considerações finais

A arquitetura do banco de dados do MesaSync foi estruturada para integrar o gerenciamento de estoque, o histórico de consumo, as previsões de demanda e o planejamento de compras.

A organização modular, associada aos mecanismos de integridade e versionamento, fornece uma base para a integração dos componentes da aplicação e para a evolução das funcionalidades.

A validação local representa a conclusão de uma etapa do desenvolvimento, enquanto a integração entre os serviços e a implantação remota constituem as próximas fases do projeto.