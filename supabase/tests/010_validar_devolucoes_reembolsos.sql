/* MINHA REVENDA - Validacao 010. Consulta somente leitura, como postgres. */
SELECT
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    round(pg_database_size(current_database())/1024.0/1024.0,2) AS tamanho_mb;
SELECT tablename,rowsecurity AS sn_rls FROM pg_tables WHERE schemaname='revenda' AND tablename LIKE 'devolucao_%' ORDER BY 1;
SELECT r.rolname,t.tablename,
    has_table_privilege(r.rolname,format('%I.%I',t.schemaname,t.tablename),'SELECT') AS sn_select,
    has_table_privilege(r.rolname,format('%I.%I',t.schemaname,t.tablename),'INSERT') AS sn_insert,
    has_table_privilege(r.rolname,format('%I.%I',t.schemaname,t.tablename),'UPDATE') AS sn_update,
    has_table_privilege(r.rolname,format('%I.%I',t.schemaname,t.tablename),'DELETE') AS sn_delete
FROM pg_tables t CROSS JOIN pg_roles r WHERE t.schemaname='revenda' AND t.tablename LIKE 'devolucao_%'
AND r.rolname IN ('anon','authenticated','service_role') ORDER BY 1,2;
SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='revenda' AND p.proname IN ('fn_registrar_devolucao_venda','fn_aplicar_credito_devolucao','fn_registrar_reembolso_cliente'))
OR (n.nspname='revenda_privado' AND p.proname LIKE '%devolucao_010') ORDER BY 1,2;
SELECT c.relname,c.reloptions FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relkind='v' AND c.relname IN
('vw_venda_devolucao_resumo','vw_devolucao_credito_saldo','vw_cliente_credito_devolucao','vw_conta_receber_saldo',
 'vw_venda_financeiro','vw_venda_item_lucro','vw_venda_lucro') ORDER BY 1;
-- Todas as consultas de divergencia abaixo devem retornar zero linhas.
SELECT s.* FROM revenda.vw_devolucao_credito_saldo s WHERE vl_saldo_credito<0;
SELECT s.* FROM revenda.vw_conta_receber_saldo s WHERE vl_saldo<0;
SELECT d.cd_empresa,d.cd_devolucao FROM revenda.devolucao_venda d
WHERE d.vl_produtos<>coalesce((SELECT sum(i.vl_produtos) FROM revenda.devolucao_venda_item i WHERE i.cd_empresa=d.cd_empresa AND i.cd_devolucao=d.cd_devolucao),0)
OR d.vl_abatimento<>coalesce((SELECT sum(a.vl_abatimento) FROM revenda.devolucao_abatimento a WHERE a.cd_empresa=d.cd_empresa AND a.cd_devolucao=d.cd_devolucao),0);
SELECT i.cd_empresa,i.cd_venda_entrega_item FROM revenda.devolucao_venda_item i
JOIN revenda.venda_entrega_item e USING(cd_empresa,cd_venda_entrega_item)
GROUP BY i.cd_empresa,i.cd_venda_entrega_item,e.qt_entregue HAVING sum(i.qt_devolvida)>e.qt_entregue;
SELECT i.cd_empresa,i.cd_devolucao_item FROM revenda.devolucao_venda_item i
LEFT JOIN revenda.devolucao_venda_custo c USING(cd_empresa,cd_devolucao_item)
LEFT JOIN revenda.estoque_movimento m USING(cd_empresa,cd_devolucao_item)
WHERE c.cd_devolucao_item IS NULL OR (i.tp_condicao='AVARIA' AND (m.cd_estoque_movimento IS NOT NULL OR c.vl_custo_reintegrado<>0))
OR (i.tp_condicao='REVENDA' AND (m.cd_estoque_movimento IS NULL OR m.qt_movimento<>i.qt_devolvida OR m.vl_custo_movimento<>c.vl_custo_reintegrado OR c.vl_custo_reintegrado<>c.vl_custo_original));
SELECT k.cd_empresa,k.cd_devolucao_credito_movimento FROM revenda.devolucao_credito_movimento k
LEFT JOIN revenda.caixa_movimento m USING(cd_empresa,cd_caixa_movimento)
WHERE k.tp_movimento='REEMBOLSO' AND (m.cd_caixa_movimento IS NULL OR m.vl_movimento<>-k.vl_movimento OR m.tp_movimento<>'REEMBOLSO_CLIENTE');
SELECT
    (SELECT count(*) FROM auth.users) AS qt_auth,
    (SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.devolucao_venda) AS qt_devolucoes,
    (SELECT count(*) FROM revenda.devolucao_venda_item) AS qt_itens,
    (SELECT count(*) FROM revenda.devolucao_venda_custo) AS qt_custos,
    (SELECT count(*) FROM revenda.devolucao_abatimento) AS qt_abatimentos,
    (SELECT count(*) FROM revenda.devolucao_credito_movimento) AS qt_credito_movimentos,
    (SELECT count(*) FROM revenda.estoque_movimento) AS qt_movimentos_estoque,
    (SELECT count(*) FROM revenda.caixa_movimento) AS qt_movimentos_caixa;
