-- Remove o perfil indevido, desde que nao esteja em uso.

DELETE FROM mesasync.perfis
WHERE nome = 'OPERADOR';

UPDATE mesasync.perfis
SET descricao =
    'Responsavel pelo gerenciamento operacional, estoque, previsoes e decisoes de compra.'
WHERE nome = 'GESTOR';
