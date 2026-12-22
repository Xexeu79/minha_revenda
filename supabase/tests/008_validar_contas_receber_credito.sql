/* MINHA REVENDA - Validacao estrutural 008. Somente leitura. */
SELECT (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    round(pg_database_size(current_database())/1024.0/1024.0,2) AS tamanho_mb;
-- Esperado: 38 tabelas, 38 RLS, 58 politicas, 17 views.
SELECT tablename,rowsecurity AS sn_rls FROM pg_tables WHERE schemaname='revenda'
    AND tablename IN ('credito_autorizacao','venda_plano','conta_receber','renegociacao_cliente','renegociacao_cliente_item')
ORDER BY tablename;
SELECT r.rolname,t.tablename,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'SELECT') AS sn_select,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'INSERT') AS sn_insert,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'UPDATE') AS sn_update,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'DELETE') AS sn_delete
FROM pg_roles r CROSS JOIN pg_tables t WHERE t.schemaname='revenda' AND r.rolname IN ('anon','authenticated','service_role')
AND t.tablename IN ('credito_autorizacao','venda_plano','conta_receber','renegociacao_cliente','renegociacao_cliente_item') ORDER BY 1,2;
SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='revenda' AND p.proname IN ('fn_autorizar_credito_venda','fn_registrar_venda_financeira',
    'fn_registrar_venda','fn_renegociar_cliente','fn_cancelar_venda'))
OR (n.nspname='revenda_privado' AND p.proname IN ('fn_financeiro_receber_imutavel_008','fn_cronograma_008',
    'fn_registrar_venda_comercial_008','fn_cancelar_venda_comercial_008')) ORDER BY 1,2;
SELECT c.relname,c.reloptions FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relname IN ('vw_conta_receber_saldo','vw_cliente_credito','vw_venda_financeiro',
    'vw_conta_receber_cobranca','vw_credito_autorizacao_disponivel') ORDER BY c.relname;
-- Vendas sem plano ou cujo total nao confere com os titulos: nenhuma linha.
SELECT v.cd_empresa,v.cd_venda,v.vl_total,p.cd_venda_plano,coalesce(sum(c.vl_parcela),0) AS vl_titulos
FROM revenda.venda v LEFT JOIN revenda.venda_plano p ON p.cd_empresa=v.cd_empresa AND p.cd_venda=v.cd_venda
LEFT JOIN revenda.conta_receber c ON c.cd_empresa=p.cd_empresa AND c.cd_venda_plano=p.cd_venda_plano
GROUP BY v.cd_empresa,v.cd_venda,v.vl_total,p.cd_venda_plano
HAVING p.cd_venda_plano IS NULL OR coalesce(sum(c.vl_parcela),0)<>v.vl_total;
-- Renegociacoes cujo principal ou cronograma nao conferem: nenhuma linha.
SELECT r.cd_empresa,r.cd_renegociacao,r.vl_divida_original,r.vl_total
FROM revenda.renegociacao_cliente r
WHERE r.vl_divida_original<>(SELECT coalesce(sum(i.vl_saldo_original),0) FROM revenda.renegociacao_cliente_item i
    WHERE i.cd_empresa=r.cd_empresa AND i.cd_renegociacao=r.cd_renegociacao)
OR r.vl_total<>(SELECT coalesce(sum(c.vl_parcela),0) FROM revenda.conta_receber c
    WHERE c.cd_empresa=r.cd_empresa AND c.cd_renegociacao=r.cd_renegociacao);
-- Titulos cancelados ou renegociados nao podem continuar compondo saldo.
SELECT * FROM revenda.vw_conta_receber_saldo WHERE tp_status IN ('CANCELADA','RENEGOCIADA') AND vl_saldo<>0;
SELECT (SELECT count(*) FROM auth.users) AS qt_auth,(SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.venda) AS qt_vendas,(SELECT count(*) FROM revenda.venda_plano) AS qt_planos,
    (SELECT count(*) FROM revenda.conta_receber) AS qt_titulos,(SELECT count(*) FROM revenda.credito_autorizacao) AS qt_autorizacoes,
    (SELECT count(*) FROM revenda.renegociacao_cliente) AS qt_renegociacoes,(SELECT count(*) FROM revenda.renegociacao_cliente_item) AS qt_origens;
