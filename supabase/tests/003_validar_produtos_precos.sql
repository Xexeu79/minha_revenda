-- MINHA REVENDA - Validacao estrutural da migration 003 (somente leitura)
SELECT schemaname, tablename, tableowner, rowsecurity AS sn_rls
FROM pg_tables
WHERE schemaname = 'revenda'
ORDER BY tablename;

SELECT schemaname, tablename, policyname, roles, cmd
FROM pg_policies
WHERE schemaname = 'revenda'
ORDER BY tablename, policyname;

SELECT event_object_table AS tabela, trigger_name, event_manipulation AS evento, action_timing AS momento
FROM information_schema.triggers
WHERE trigger_schema = 'revenda'
ORDER BY event_object_table, trigger_name, event_manipulation;

SELECT n.nspname AS schema, p.proname AS funcao, p.prosecdef AS sn_security_definer,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS sn_authenticated
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'revenda_privado'
ORDER BY p.proname;

SELECT c.relname AS view, c.reloptions AS opcoes
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'revenda' AND c.relname = 'vw_produto_preco_vigente';

SELECT t.tablename,
       has_table_privilege('authenticated', format('%I.%I', t.schemaname,t.tablename), 'SELECT') AS sn_select,
       has_any_column_privilege('authenticated', format('%I.%I', t.schemaname,t.tablename), 'INSERT') AS sn_insert,
       has_any_column_privilege('authenticated', format('%I.%I', t.schemaname,t.tablename), 'UPDATE') AS sn_update,
       has_table_privilege('authenticated', format('%I.%I', t.schemaname,t.tablename), 'DELETE') AS sn_delete,
       has_any_column_privilege('anon', format('%I.%I', t.schemaname,t.tablename), 'SELECT') AS sn_anon
FROM pg_tables t
WHERE t.schemaname = 'revenda'
  AND t.tablename IN ('produto','produto_fornecedor','produto_preco','produto_foto')
ORDER BY t.tablename;

SELECT (SELECT count(*) FROM revenda.empresa) AS qt_empresas,
       (SELECT count(*) FROM revenda.produto) AS qt_produtos,
       (SELECT count(*) FROM revenda.produto_fornecedor) AS qt_produto_fornecedor,
       (SELECT count(*) FROM revenda.produto_preco) AS qt_precos,
       (SELECT count(*) FROM revenda.produto_foto) AS qt_fotos;
