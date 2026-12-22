/* MINHA REVENDA - Validacao 011. Somente leitura, como postgres.
   Os testes funcionais simulam JWT e perfis em transacao separada. */
SELECT
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    round(pg_database_size(current_database())/1024.0/1024.0,2) AS tamanho_mb;

SELECT c.relname AS view,c.reloptions,
    has_table_privilege('anon',c.oid,'SELECT') AS sn_anon,
    has_table_privilege('authenticated',c.oid,'SELECT') AS sn_authenticated,
    has_table_privilege('service_role',c.oid,'SELECT') AS sn_service_role
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relkind='v' AND c.relname IN
('vw_caixa_movimento_classificado','vw_fluxo_caixa_diario','vw_despesa_categoria_diaria',
 'vw_resultado_evento','vw_resultado_diario','vw_desempenho_produto_diario',
 'vw_desempenho_cliente_diario','vw_agenda_financeira')
ORDER BY c.relname;

SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='revenda' AND p.proname IN ('fn_dashboard_operacional','fn_dashboard_gerencial'))
OR (n.nspname='revenda_privado' AND p.proname='fn_validar_periodo_dashboard_011')
ORDER BY 1,2;

SELECT tablename,indexname,indexdef FROM pg_indexes
WHERE schemaname='revenda' AND indexname IN
('idx_caixa_relatorio_data_011','idx_venda_entrega_data_011','idx_devolucao_data_011',
 'idx_estoque_movimento_data_011','idx_pagamento_data_011','idx_recebimento_data_011','idx_liquidacao_data_011')
ORDER BY indexname;

-- Nenhuma divergencia de contabilizacao de caixa: estornos sem origem ou
-- classificacao por conta/valor inconsistente. Consulta de tabelas como postgres,
-- pois as novas views aplicam o perfil JWT e nao retornam linhas sem usuario.
SELECT e.cd_empresa,e.cd_caixa_movimento,e.cd_movimento_origem
FROM revenda.caixa_movimento e LEFT JOIN revenda.caixa_movimento o
    ON o.cd_empresa=e.cd_empresa AND o.cd_caixa_movimento=e.cd_movimento_origem
WHERE e.tp_movimento='ESTORNO' AND
(o.cd_caixa_movimento IS NULL OR e.cd_conta_financeira<>o.cd_conta_financeira
 OR e.vl_movimento<>-o.vl_movimento OR o.tp_movimento='ESTORNO');

-- Nenhuma divergencia de estoque por entrega.
SELECT i.cd_empresa,i.cd_venda_entrega_item FROM revenda.venda_entrega_item i
LEFT JOIN revenda.estoque_movimento m USING(cd_empresa,cd_venda_entrega_item)
WHERE m.cd_estoque_movimento IS NULL OR m.qt_movimento<>-i.qt_entregue;

-- Nenhuma divergencia entre liquidacao e caixa original (valor apos taxa).
SELECT l.cd_empresa,l.cd_recebimento_liquidacao FROM revenda.recebimento_liquidacao l
LEFT JOIN revenda.caixa_movimento m USING(cd_empresa,cd_caixa_movimento)
WHERE m.cd_caixa_movimento IS NULL OR m.vl_movimento<>l.vl_liquido OR m.tp_movimento<>'RECEBIMENTO_CLIENTE';

SELECT (SELECT count(*) FROM auth.users) AS qt_auth,
    (SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.venda) AS qt_vendas,
    (SELECT count(*) FROM revenda.compra) AS qt_compras,
    (SELECT count(*) FROM revenda.recebimento_cliente) AS qt_recebimentos,
    (SELECT count(*) FROM revenda.devolucao_venda) AS qt_devolucoes,
    (SELECT count(*) FROM revenda.caixa_movimento) AS qt_movimentos_caixa,
    (SELECT count(*) FROM revenda.estoque_movimento) AS qt_movimentos_estoque;
