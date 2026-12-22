/* MINHA REVENDA - Validacao estrutural 004. Somente leitura, como postgres. */
SELECT
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    round(pg_database_size(current_database())/1000000.0,2) AS tamanho_mb;
-- Esperado imediatamente apos a migration 004: 16 tabelas / 16 RLS / 36 politicas / 2 views.

SELECT tablename,rowsecurity AS sn_rls FROM pg_tables WHERE schemaname='revenda'
AND tablename IN ('conta_financeira','forma_pagamento','categoria_despesa','caixa_movimento')
ORDER BY tablename;

SELECT tablename,policyname,roles,cmd FROM pg_policies WHERE schemaname='revenda'
AND tablename IN ('conta_financeira','forma_pagamento','categoria_despesa','caixa_movimento')
ORDER BY tablename,cmd;

SELECT r.rolname,
    has_table_privilege(r.rolname,'revenda.caixa_movimento','SELECT') AS sn_select,
    has_any_column_privilege(r.rolname,'revenda.caixa_movimento','INSERT') AS sn_insert,
    has_any_column_privilege(r.rolname,'revenda.caixa_movimento','UPDATE') AS sn_update,
    has_table_privilege(r.rolname,'revenda.caixa_movimento','DELETE') AS sn_delete,
    has_table_privilege(r.rolname,'revenda.caixa_movimento','TRUNCATE') AS sn_truncate
FROM pg_roles r WHERE rolname IN ('anon','authenticated','service_role') ORDER BY rolname;

SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='revenda' AND p.proname IN ('fn_registrar_movimento_caixa','fn_estornar_operacao_caixa'))
OR (n.nspname='revenda_privado' AND p.proname IN
    ('fn_criar_cadastros_financeiros','fn_empresa_cadastros_financeiros','fn_caixa_movimento_imutavel'))
ORDER BY n.nspname,p.proname;

SELECT c.relname,c.reloptions FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relname='vw_conta_financeira_saldo';

SELECT (SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.conta_financeira) AS qt_contas,
    (SELECT count(*) FROM revenda.forma_pagamento) AS qt_formas_pagamento,
    (SELECT count(*) FROM revenda.categoria_despesa) AS qt_categorias_despesa,
    (SELECT count(*) FROM revenda.caixa_movimento) AS qt_movimentos;
-- Ambiente DEV vazio: todos zero. Se houver empresas reais, os cadastros iniciais
-- de formas e categorias serao preenchidos; nenhum movimento e criado.
