
# MesaSync Database

Banco de dados relacional da plataforma MesaSync, desenvolvida
para gestao de estoque, planejamento de compras e previsao de
demanda para restaurantes.

## Objetivo

Desenvolver e manter a estrutura PostgreSQL necessaria ao
funcionamento do piloto inicial do MesaSync, contemplando
os 26 requisitos definidos na especificacao do sistema.

## Tecnologias

- PostgreSQL
- SQL
- Flyway
- Supabase
- Git e GitHub
- pgAdmin
- Visual Studio Code

## Modulos do banco de dados

1. Usuarios e controle de acesso
2. Produtos e unidades de medida
3. Fornecedores
4. Estoque e movimentacoes
5. Consumo e historico operacional
6. Previsao de demanda
7. Planejamento de compras

## Estrutura do repositorio

| Diretorio | Finalidade |
|-----------|------------|
| migrations/ | Migracoes SQL versionadas |
| diagrams/ | Diagramas do banco de dados |
| docs/ | Documentacao tecnica |
| config/ | Configuracoes |
| tests/ | Testes de integridade |
| seeds/ | Dados ficticios para testes |
| scripts/ | Scripts auxiliares |

## Arquitetura

O PostgreSQL sera integrado ao backend Java com Spring Boot,
Spring Data JPA e Hibernate.

As alteracoes estruturais serao controladas pelo Flyway.

O banco compartilhado sera hospedado no Supabase.

## Seguranca

Credenciais reais nao devem ser versionadas no repositorio.
O arquivo .env.example serve como modelo de configuracao.

O frontend deve acessar os dados exclusivamente por meio
da API do backend.

## Status

Projeto em desenvolvimento.

Modelagem inicial: 7 modulos e 25 tabelas propostas.
