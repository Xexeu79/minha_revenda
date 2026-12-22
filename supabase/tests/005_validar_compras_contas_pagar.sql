/* MINHA REVENDA - Validacao estrutural 005. Somente leitura. */
SELECT
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    round(pg_database_size(current_database())/1000000.0,2) AS tamanho_mb;
-- Esperado: 23 tabelas, 23 RLS, 43 politicas, 5 views.

SELECT tablename,rowsecurity AS sn_rls FROM pg_tables WHERE schemaname='revenda'
AND tablename IN ('compra','compra_item','compra_parcela','pagamento','pagamento_item','compra_recebimento','compra_recebimento_item')
ORDER BY tablename;

SELECT r.rolname,t.tablename,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'SELECT') AS sn_select,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'INSERT') AS sn_insert,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'UPDATE') AS sn_update,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'DELETE') AS sn_delete
FROM pg_roles r CROSS JOIN pg_tables t
WHERE r.rolname IN ('anon','authenticated','service_role') AND t.schemaname='revenda'
AND t.tablename IN ('compra','compra_item','compra_parcela','pagamento','pagamento_item','compra_recebimento','compra_recebimento_item')
ORDER BY 1,2;

SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='revenda' AND p.proname IN ('fn_registrar_compra','fn_registrar_pagamento_fornecedor',
    'fn_estornar_pagamento_fornecedor','fn_registrar_recebimento_compra','fn_cancelar_compra'))
OR (n.nspname='revenda_privado' AND p.proname IN ('fn_compra_proteger_historico','fn_valor_monetario_005'))
ORDER BY 1,2;

SELECT conname,pg_get_constraintdef(oid) AS definicao FROM pg_constraint
WHERE conrelid='revenda.caixa_movimento'::regclass AND contype='c' ORDER BY conname;

SELECT c.relname,c.reloptions FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relname IN ('vw_compra_parcela_saldo','vw_compra_item_recebimento','vw_compra_resumo')
ORDER BY c.relname;

SELECT (SELECT count(*) FROM auth.users) AS qt_auth,
    (SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.compra) AS qt_compras,
    (SELECT count(*) FROM revenda.compra_item) AS qt_itens,
    (SELECT count(*) FROM revenda.compra_parcela) AS qt_parcelas,
    (SELECT count(*) FROM revenda.pagamento) AS qt_pagamentos,
    (SELECT count(*) FROM revenda.pagamento_item) AS qt_pagamento_itens,
    (SELECT count(*) FROM revenda.compra_recebimento) AS qt_recebimentos,
    (SELECT count(*) FROM revenda.compra_recebimento_item) AS qt_recebimento_itens,
    (SELECT count(*) FROM revenda.caixa_movimento) AS qt_movimentos;
