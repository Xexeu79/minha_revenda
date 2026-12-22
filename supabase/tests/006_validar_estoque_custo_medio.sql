/* MINHA REVENDA - Validacao estrutural 006. Somente leitura como postgres. */
SELECT (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    round(pg_database_size(current_database())/1000000.0,2) AS tamanho_mb;
-- Esperado: 28 tabelas, 28 RLS, 48 politicas, 7 views.
SELECT tablename,rowsecurity AS sn_rls FROM pg_tables WHERE schemaname='revenda'
AND tablename IN ('estoque_saldo','estoque_movimento','estoque_reserva','inventario','inventario_item')
ORDER BY tablename;
SELECT r.rolname,t.tablename,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'SELECT') AS sn_select,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'INSERT') AS sn_insert,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'UPDATE') AS sn_update,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'DELETE') AS sn_delete
FROM pg_roles r CROSS JOIN pg_tables t WHERE t.schemaname='revenda' AND r.rolname IN ('anon','authenticated','service_role')
AND t.tablename IN ('estoque_saldo','estoque_movimento','estoque_reserva','inventario','inventario_item') ORDER BY 1,2;
SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='revenda' AND p.proname IN ('fn_registrar_movimento_estoque','fn_reservar_estoque','fn_liberar_reserva_estoque',
    'fn_registrar_inventario','fn_registrar_recebimento_compra'))
OR (n.nspname='revenda_privado' AND p.proname IN ('fn_estoque_proteger_historico','fn_movimentar_estoque',
    'fn_integrar_item_recebimento_006','fn_estoque_recebimento_trigger_006')) ORDER BY 1,2;
SELECT c.relname,c.reloptions FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relname IN ('vw_estoque_disponivel','vw_estoque_custo') ORDER BY c.relname;
SELECT trigger_name,event_object_table,action_timing,event_manipulation FROM information_schema.triggers
WHERE trigger_schema='revenda' AND trigger_name='trg_compra_recebimento_item_estoque';

-- Conferencia entre saldo materializado e livro de movimentos: nenhuma linha divergente.
SELECT coalesce(s.cd_empresa,m.cd_empresa) AS cd_empresa,coalesce(s.cd_produto,m.cd_produto) AS cd_produto,
    s.qt_fisico,m.qt_movimentos,s.vl_custo_total,m.vl_movimentos
FROM revenda.estoque_saldo s FULL JOIN (
    SELECT cd_empresa,cd_produto,sum(qt_movimento) AS qt_movimentos,sum(vl_custo_movimento) AS vl_movimentos
    FROM revenda.estoque_movimento GROUP BY cd_empresa,cd_produto
) m ON m.cd_empresa=s.cd_empresa AND m.cd_produto=s.cd_produto
WHERE coalesce(s.qt_fisico,0)<>coalesce(m.qt_movimentos,0) OR coalesce(s.vl_custo_total,0)<>coalesce(m.vl_movimentos,0)
OR (s.cd_produto IS NULL AND m.cd_produto IS NOT NULL);

-- Recebimentos sem movimento ou com quantidade/custo diferentes: nenhuma linha.
SELECT i.cd_empresa,i.cd_compra_recebimento_item,i.qt_recebida,i.vl_custo_recebido,m.cd_estoque_movimento
FROM revenda.compra_recebimento_item i LEFT JOIN revenda.estoque_movimento m
    ON m.cd_empresa=i.cd_empresa AND m.cd_compra_recebimento_item=i.cd_compra_recebimento_item
WHERE m.cd_estoque_movimento IS NULL OR m.qt_movimento<>i.qt_recebida OR m.vl_custo_movimento<>i.vl_custo_recebido;

SELECT (SELECT count(*) FROM auth.users) AS qt_auth,(SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.estoque_saldo) AS qt_saldos,(SELECT count(*) FROM revenda.estoque_movimento) AS qt_movimentos,
    (SELECT count(*) FROM revenda.estoque_reserva) AS qt_reservas,(SELECT count(*) FROM revenda.inventario) AS qt_inventarios,
    (SELECT count(*) FROM revenda.inventario_item) AS qt_inventario_itens;
