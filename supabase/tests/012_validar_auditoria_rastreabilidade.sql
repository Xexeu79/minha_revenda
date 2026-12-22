/* MINHA REVENDA - Validacao estrutural 012. DEV, somente leitura como postgres. */
SELECT
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    (SELECT count(*) FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace
        WHERE n.nspname='revenda' AND t.tgname='trg_auditoria_capturar_012' AND t.tgenabled IN ('O','A')) AS qt_tabelas_auditadas,
    round(pg_database_size(current_database())/1024.0/1024.0,2) AS tamanho_mb;

-- Deve haver 49 linhas com trigger habilitada e tgtype=29 (AFTER ROW I/U/D).
SELECT c.relname AS tabela,t.tgname,t.tgenabled,t.tgtype
FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND t.tgname='trg_auditoria_capturar_012' ORDER BY 1;

-- Divergencias de cobertura: esperado zero linhas.
SELECT c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relkind='r' AND c.relname NOT IN ('usuario','auditoria_evento')
AND NOT EXISTS(SELECT 1 FROM pg_trigger t WHERE t.tgrelid=c.oid AND t.tgname='trg_auditoria_capturar_012'
    AND t.tgenabled IN ('O','A') AND t.tgtype=29);

-- Uma politica SELECT, somente ADMIN (perfil no helper).
SELECT policyname,roles,cmd,qual,with_check FROM pg_policies
WHERE schemaname='revenda' AND tablename='auditoria_evento';

-- Nenhuma escrita direta, inclusive TRUNCATE. authenticated apenas SELECT.
SELECT r.rolname,
    has_table_privilege(r.rolname,'revenda.auditoria_evento','SELECT') AS sn_select,
    has_table_privilege(r.rolname,'revenda.auditoria_evento','INSERT') AS sn_insert,
    has_table_privilege(r.rolname,'revenda.auditoria_evento','UPDATE') AS sn_update,
    has_table_privilege(r.rolname,'revenda.auditoria_evento','DELETE') AS sn_delete,
    has_table_privilege(r.rolname,'revenda.auditoria_evento','TRUNCATE') AS sn_truncate,
    has_sequence_privilege(r.rolname,'revenda.auditoria_evento_cd_auditoria_evento_seq','USAGE') AS sn_sequencia
FROM pg_roles r WHERE r.rolname IN ('anon','authenticated','service_role') ORDER BY 1;

SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='revenda_privado' AND p.proname IN ('fn_auditoria_capturar_012','fn_auditoria_proteger_012')
ORDER BY 2;

SELECT tgname,tgenabled,tgtype FROM pg_trigger
WHERE tgrelid='revenda.auditoria_evento'::regclass AND tgname='trg_auditoria_evento_proteger_012';

SELECT indexname,indexdef FROM pg_indexes
WHERE schemaname='revenda' AND tablename='auditoria_evento' ORDER BY indexname;

-- Contagem final: em DEV vazio, todas devem permanecer zeradas apos o teste.
SELECT (SELECT count(*) FROM auth.users) AS qt_auth,
    (SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.cliente) AS qt_clientes,
    (SELECT count(*) FROM revenda.produto) AS qt_produtos,
    (SELECT count(*) FROM revenda.venda) AS qt_vendas,
    (SELECT count(*) FROM revenda.compra) AS qt_compras,
    (SELECT count(*) FROM revenda.caixa_movimento) AS qt_caixa,
    (SELECT count(*) FROM revenda.estoque_movimento) AS qt_estoque,
    (SELECT count(*) FROM revenda.auditoria_evento) AS qt_auditoria;
