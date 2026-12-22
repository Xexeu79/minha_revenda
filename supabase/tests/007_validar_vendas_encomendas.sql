/* MINHA REVENDA - Validacao estrutural 007. Somente leitura. */
SELECT (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    round(pg_database_size(current_database())/1000000.0,2) AS tamanho_mb;
-- Esperado: 33 tabelas, 33 RLS, 53 politicas, 12 views.
SELECT tablename,rowsecurity AS sn_rls FROM pg_tables WHERE schemaname='revenda'
AND tablename IN ('venda','venda_item','venda_autorizacao','venda_entrega','venda_entrega_item') ORDER BY tablename;
SELECT r.rolname,t.tablename,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'SELECT') AS sn_select,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'INSERT') AS sn_insert,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'UPDATE') AS sn_update,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'DELETE') AS sn_delete
FROM pg_roles r CROSS JOIN pg_tables t WHERE t.schemaname='revenda' AND r.rolname IN ('anon','authenticated','service_role')
AND t.tablename IN ('venda','venda_item','venda_autorizacao','venda_entrega','venda_entrega_item') ORDER BY 1,2;
SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='revenda' AND p.proname IN ('fn_registrar_venda','fn_reservar_item_venda','fn_autorizar_item_venda',
    'fn_registrar_entrega_venda','fn_cancelar_venda','fn_liberar_reserva_estoque'))
OR (n.nspname='revenda_privado' AND p.proname IN ('fn_venda_proteger_historico','fn_movimentar_estoque',
    'fn_movimentar_estoque_007','fn_adicionar_reserva_venda_007')) ORDER BY 1,2;
SELECT c.relname,c.reloptions FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relname IN ('vw_venda_item_resumo','vw_venda_resumo','vw_venda_autorizacao_disponivel','vw_venda_item_lucro','vw_venda_lucro')
ORDER BY c.relname;
SELECT conname,pg_get_constraintdef(oid) AS definicao FROM pg_constraint WHERE conrelid='revenda.estoque_movimento'::regclass
    AND conname IN ('ck_estoque_movimento_origem_venda','ck_estoque_movimento_tipo_007','ck_estoque_movimento_sinal_007','uk_estoque_movimento_venda_entrega_item')
ORDER BY conname;
-- Entregas sem baixa ou com produto/quantidade incorreta: nenhuma linha.
SELECT e.cd_empresa,e.cd_venda_entrega_item,e.qt_entregue,m.cd_estoque_movimento,m.qt_movimento
FROM revenda.venda_entrega_item e JOIN revenda.venda_item i ON i.cd_empresa=e.cd_empresa AND i.cd_venda_item=e.cd_venda_item
LEFT JOIN revenda.estoque_movimento m ON m.cd_empresa=e.cd_empresa AND m.cd_venda_entrega_item=e.cd_venda_entrega_item
WHERE m.cd_estoque_movimento IS NULL OR m.qt_movimento<>-e.qt_entregue OR m.cd_produto<>i.cd_produto;
-- Conferencia de valores da venda: nenhuma divergencia.
SELECT v.cd_empresa,v.cd_venda,v.vl_liquido_produtos,sum(i.vl_liquido) AS vl_itens
FROM revenda.venda v JOIN revenda.venda_item i ON i.cd_empresa=v.cd_empresa AND i.cd_venda=v.cd_venda
GROUP BY v.cd_empresa,v.cd_venda,v.vl_liquido_produtos HAVING sum(i.vl_liquido)<>v.vl_liquido_produtos;
SELECT (SELECT count(*) FROM auth.users) AS qt_auth,(SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.venda) AS qt_vendas,(SELECT count(*) FROM revenda.venda_item) AS qt_itens,
    (SELECT count(*) FROM revenda.venda_entrega) AS qt_entregas,(SELECT count(*) FROM revenda.venda_entrega_item) AS qt_entrega_itens,
    (SELECT count(*) FROM revenda.venda_autorizacao) AS qt_autorizacoes,
    (SELECT count(*) FROM revenda.estoque_reserva) AS qt_reservas,(SELECT count(*) FROM revenda.estoque_movimento) AS qt_movimentos;
