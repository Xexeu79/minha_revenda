/* DEV somente. Migration 016 aplicada. Executar integralmente como postgres.
   Fixtures ficticias. ROLLBACK final; sequencias podem avancar. */
BEGIN;
SELECT set_config('teste.u_admin',gen_random_uuid()::text,true);
SELECT set_config('teste.u_operador',gen_random_uuid()::text,true);
SELECT set_config('teste.u_consulta',gen_random_uuid()::text,true);
SELECT set_config('teste.u_externo',gen_random_uuid()::text,true);
SELECT set_config('teste.op',gen_random_uuid()::text,true);
SELECT set_config('teste.tx',txid_current()::text,true);
INSERT INTO auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at)
SELECT u,'authenticated','authenticated',u::text||'@example.invalid',now(),now(),now()
FROM (VALUES (current_setting('teste.u_admin')::uuid),
    (current_setting('teste.u_operador')::uuid),
    (current_setting('teste.u_consulta')::uuid),
    (current_setting('teste.u_externo')::uuid)) x(u);
INSERT INTO revenda.usuario(cd_usuario,nm_usuario)
VALUES (current_setting('teste.u_admin')::uuid,'ADMIN 018'),
    (current_setting('teste.u_operador')::uuid,'OPERADOR 018'),
    (current_setting('teste.u_consulta')::uuid,'CONSULTA 018'),
    (current_setting('teste.u_externo')::uuid,'EXTERNO 018');
WITH e AS (INSERT INTO revenda.empresa(nm_empresa) VALUES('AUDITORIA CONSULTA 018 A') RETURNING cd_empresa)
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM e;
WITH e AS (INSERT INTO revenda.empresa(nm_empresa) VALUES('AUDITORIA CONSULTA 018 B') RETURNING cd_empresa)
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM e;
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil)
VALUES (current_setting('teste.u_admin')::uuid,current_setting('teste.empresa_a')::bigint,'ADMIN'),
    (current_setting('teste.u_operador')::uuid,current_setting('teste.empresa_a')::bigint,'OPERADOR'),
    (current_setting('teste.u_consulta')::uuid,current_setting('teste.empresa_a')::bigint,'CONSULTA'),
    (current_setting('teste.u_externo')::uuid,current_setting('teste.empresa_b')::bigint,'ADMIN');
WITH c AS (INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES(current_setting('teste.empresa_a')::bigint,'CLIENTE 018') RETURNING cd_cliente)
SELECT set_config('teste.cliente',cd_cliente::text,true) FROM c;
WITH c AS (INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta)
VALUES(current_setting('teste.empresa_a')::bigint,'CAIXA 018','DINHEIRO') RETURNING cd_conta_financeira)
SELECT set_config('teste.caixa',cd_conta_financeira::text,true) FROM c;
WITH c AS (INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta)
VALUES(current_setting('teste.empresa_a')::bigint,'BANCO 018','BANCO') RETURNING cd_conta_financeira)
SELECT set_config('teste.banco',cd_conta_financeira::text,true) FROM c;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_admin'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_admin'),'role','authenticated')::text,true);
DO $$
DECLARE
    a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    adm uuid:=current_setting('teste.u_admin')::uuid;
    op uuid:=current_setting('teste.op')::uuid;
    tx bigint:=current_setting('teste.tx')::bigint;
    cli bigint:=current_setting('teste.cliente')::bigint;
    caixa bigint:=current_setting('teste.caixa')::bigint;
    banco bigint:=current_setting('teste.banco')::bigint;
    hoje date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    j jsonb; j2 jsonb; e jsonb; cursor_id bigint; n bigint;
BEGIN
    UPDATE revenda.cliente SET vl_limite_credito=0 WHERE cd_empresa=a AND cd_cliente=cli;
    UPDATE revenda.cliente SET nm_cliente='DADO_PRIVADO_018' WHERE cd_empresa=a AND cd_cliente=cli;
    PERFORM revenda.fn_registrar_movimento_caixa(a,caixa,'SALDO_INICIAL',100,hoje,'Teste 018',gen_random_uuid());
    PERFORM revenda.fn_registrar_movimento_caixa(a,caixa,'TRANSFERENCIA',5,hoje,'Teste 018',op,NULL,NULL,banco);
    SELECT count(*) INTO n FROM revenda.auditoria_evento WHERE cd_empresa=a;

    j:=revenda.fn_consultar_auditoria(a,hoje,hoje,p_limite=>100);
    IF NOT coalesce(j->>'cd_empresa'=a::text AND jsonb_array_length(j->'eventos')>0
        AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(j->'eventos') x WHERE x->>'cd_empresa'<>a::text),false)
    THEN RAISE EXCEPTION 'TESTE 01 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 01 OK - ADMIN consulta somente sua empresa';

    IF NOT coalesce(j->'eventos'->0->>'dt_evento_local' LIKE to_char(hoje,'DD/MM/YYYY')||' %'
        AND jsonb_typeof(j->'eventos'->0->'cd_auditoria_evento')='string'
        AND jsonb_typeof(j->'eventos'->0->'nr_transacao')='string'
        AND jsonb_typeof(j->'eventos'->0->'js_chave'->'cd_empresa')='string',false)
    THEN RAISE EXCEPTION 'TESTE 02 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Horario Brasilia e identificadores textuais exatos';

    j:=revenda.fn_consultar_auditoria(a,hoje-1,hoje-1);
    IF jsonb_array_length(j->'eventos') IS DISTINCT FROM 0 OR j->>'tem_mais' IS DISTINCT FROM 'false'
    THEN RAISE EXCEPTION 'TESTE 03 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 03 OK - Periodo sem eventos';

    j:=revenda.fn_consultar_auditoria(a,hoje,hoje,p_tabela=>'cliente',p_acao=>'UPDATE',p_usuario=>adm);
    IF NOT coalesce(jsonb_array_length(j->'eventos')=2
        AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(j->'eventos') x
            WHERE x->>'nm_tabela'<>'cliente' OR x->>'tp_acao'<>'UPDATE' OR x->>'cd_usuario'<>adm::text),false)
    THEN RAISE EXCEPTION 'TESTE 04 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 04 OK - Intersecao dos filtros de tabela, acao e usuario';

    e:=j->'eventos'->1;
    IF NOT coalesce(e->'js_antes'->'vl_limite_credito'='null'::jsonb
        AND e->'js_antes' ? 'vl_limite_credito'
        AND (e->'js_depois'->>'vl_limite_credito')::numeric=0
        AND e->'js_chave'->>'cd_cliente'=cli::text,false)
    THEN RAISE EXCEPTION 'TESTE 05 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 05 OK - Nulo preservado distinto de zero';

    e:=j->'eventos'->0;
    IF NOT coalesce(e->'js_antes'='{}'::jsonb AND e->'js_depois'='{}'::jsonb
        AND e->'ar_campos_alterados' ? 'nm_cliente' AND NOT (j::text LIKE '%DADO_PRIVADO_018%'),false)
    THEN RAISE EXCEPTION 'TESTE 06 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 06 OK - Campo privado indica alteracao sem divulgar valor';

    j:=revenda.fn_consultar_auditoria(a,hoje,hoje,p_tabela=>'cliente',p_acao=>'INSERT',p_origem=>'BANCO');
    IF NOT coalesce(jsonb_array_length(j->'eventos')=1
        AND j->'eventos'->0->'cd_usuario'='null'::jsonb
        AND j->'eventos'->0->'js_antes'='null'::jsonb,false)
    THEN RAISE EXCEPTION 'TESTE 07 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 07 OK - Origem BANCO e lado anterior nao aplicavel';

    j:=revenda.fn_consultar_auditoria(a,hoje,hoje,p_origem=>'AUTENTICADO');
    IF NOT coalesce(jsonb_array_length(j->'eventos')>=5
        AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(j->'eventos') x WHERE x->>'tp_origem'<>'AUTENTICADO'),false)
    THEN RAISE EXCEPTION 'TESTE 08 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 08 OK - Origem AUTENTICADO';

    j:=revenda.fn_consultar_auditoria(a,hoje,hoje,p_tabela=>'cliente',p_acao=>'DELETE');
    IF jsonb_array_length(j->'eventos') IS DISTINCT FROM 0 THEN RAISE EXCEPTION 'TESTE 09 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 09 OK - Filtro sem correspondencia';

    j:=revenda.fn_consultar_auditoria(a,hoje,hoje,p_limite=>2);
    IF NOT coalesce(jsonb_array_length(j->'eventos')=2 AND j->>'tem_mais'='true'
        AND (j->'eventos'->0->>'cd_auditoria_evento')::bigint>(j->'eventos'->1->>'cd_auditoria_evento')::bigint,false)
    THEN RAISE EXCEPTION 'TESTE 10 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 10 OK - Limite, ordenacao e mais resultados';

    cursor_id:=(j->'eventos'->1->>'cd_auditoria_evento')::bigint;
    j2:=revenda.fn_consultar_auditoria(a,hoje,hoje,p_antes=>cursor_id,p_limite=>2);
    IF NOT coalesce(jsonb_array_length(j2->'eventos')=2
        AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(j2->'eventos') x
            WHERE (x->>'cd_auditoria_evento')::bigint>=cursor_id),false)
    THEN RAISE EXCEPTION 'TESTE 11 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 11 OK - Proxima pagina sem duplicar eventos';

    j:=revenda.fn_consultar_auditoria(a,p_operacao=>op);
    IF NOT coalesce(jsonb_array_length(j->'eventos')=2 AND j->>'tem_mais'='false'
        AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(j->'eventos') x
            WHERE x->>'cd_operacao'<>op::text OR x->>'nm_tabela'<>'caixa_movimento'),false)
    THEN RAISE EXCEPTION 'TESTE 12 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 12 OK - Operacao de transferencia agrupa as duas pernas';

    j:=revenda.fn_consultar_auditoria(a,p_operacao=>op,p_limite=>1);
    j2:=revenda.fn_consultar_auditoria(a,p_operacao=>op,p_limite=>1,p_antes=>(j->'eventos'->0->>'cd_auditoria_evento')::bigint);
    IF NOT coalesce(j->>'tem_mais'='true' AND j2->>'tem_mais'='false' AND jsonb_array_length(j2->'eventos')=1
        AND j->'eventos'->0->>'cd_auditoria_evento'<>j2->'eventos'->0->>'cd_auditoria_evento',false)
    THEN RAISE EXCEPTION 'TESTE 13 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 13 OK - Pagina final da operacao relacionada';

    j:=revenda.fn_consultar_auditoria(a,p_transacao=>tx,p_limite=>100);
    IF NOT coalesce(jsonb_array_length(j->'eventos')>2
        AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(j->'eventos') x
            WHERE x->>'nr_transacao'<>tx::text OR x->>'cd_empresa'<>a::text),false)
    THEN RAISE EXCEPTION 'TESTE 14 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 14 OK - Transacao compartilhada por varias tabelas, escopo local';

    BEGIN
        PERFORM revenda.fn_consultar_auditoria(b,p_transacao=>tx);
        RAISE EXCEPTION 'TESTE 15 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 15 OK - Empresa alheia bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_consultar_auditoria(a,hoje,hoje,p_operacao=>op);
        RAISE EXCEPTION 'TESTE 16 FALHOU';
    EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'TESTE 16 OK - Referencia relacionada sem filtros conflitantes'; END;
    BEGIN
        PERFORM revenda.fn_consultar_auditoria(a,p_operacao=>op,p_transacao=>tx);
        RAISE EXCEPTION 'TESTE 17 FALHOU';
    EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'TESTE 17 OK - Duas referencias simultaneas bloqueadas'; END;
    BEGIN
        PERFORM revenda.fn_consultar_auditoria(a,hoje,hoje,p_limite=>101);
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'TESTE 18 OK - Limite maximo validado'; END;
    BEGIN
        PERFORM revenda.fn_consultar_auditoria(a,hoje,hoje,p_antes=>0);
        RAISE EXCEPTION 'TESTE 19 FALHOU';
    EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'TESTE 19 OK - Cursor invalido bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_consultar_auditoria(a);
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 20 OK - Consulta geral exige periodo'; END;
    BEGIN
        PERFORM revenda.fn_consultar_auditoria(a,hoje,hoje+1);
        RAISE EXCEPTION 'TESTE 21 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 21 OK - Futuro bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_consultar_auditoria(a,hoje-366,hoje);
        RAISE EXCEPTION 'TESTE 22 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 22 OK - Periodo excessivo bloqueado'; END;

    IF n<>(SELECT count(*) FROM revenda.auditoria_evento WHERE cd_empresa=a)
    THEN RAISE EXCEPTION 'TESTE 23 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 23 OK - Consulta nao modifica a trilha';
END $$;

SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_operador'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_operador'),'role','authenticated')::text,true);
DO $$ BEGIN
    PERFORM revenda.fn_consultar_auditoria(current_setting('teste.empresa_a')::bigint);
    RAISE EXCEPTION 'TESTE 24 FALHOU';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 24 OK - OPERADOR nao consulta'; END $$;

SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_consulta'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_consulta'),'role','authenticated')::text,true);
DO $$ BEGIN
    PERFORM revenda.fn_consultar_auditoria(current_setting('teste.empresa_a')::bigint,p_transacao=>current_setting('teste.tx')::bigint);
    RAISE EXCEPTION 'TESTE 25 FALHOU';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 25 OK - CONSULTA nao consulta por referencia'; END $$;

SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_externo'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_externo'),'role','authenticated')::text,true);
DO $$
DECLARE b bigint:=current_setting('teste.empresa_b')::bigint; j jsonb;
BEGIN
    j:=revenda.fn_consultar_auditoria(b,p_transacao=>current_setting('teste.tx')::bigint);
    IF NOT coalesce(jsonb_array_length(j->'eventos')>0 AND NOT EXISTS(
        SELECT 1 FROM jsonb_array_elements(j->'eventos') x WHERE x->>'cd_empresa'<>b::text),false)
    THEN RAISE EXCEPTION 'TESTE 26 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 26 OK - Mesmo numero de transacao nao revela outra empresa';
END $$;

RESET ROLE;
-- Inativar somente a fixture ADMIN (privilegio de banco) e manter seu JWT.
UPDATE revenda.usuario_empresa SET sn_ativo=false
WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND cd_usuario=current_setting('teste.u_admin')::uuid;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_admin'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_admin'),'role','authenticated')::text,true);
DO $$ BEGIN
    PERFORM revenda.fn_consultar_auditoria(current_setting('teste.empresa_a')::bigint);
    RAISE EXCEPTION 'TESTE 27 FALHOU';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 27 OK - Vinculo inativo perde acesso com JWT anterior'; END $$;

RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$ BEGIN
    PERFORM revenda.fn_consultar_auditoria(1);
    RAISE EXCEPTION 'TESTE 28 FALHOU';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 28 OK - Anonimo nao executa RPC'; END $$;

RESET ROLE;
DO $$
DECLARE f regprocedure:='revenda.fn_consultar_auditoria(bigint,date,date,text,text,text,uuid,uuid,bigint,bigint,integer)'::regprocedure;
BEGIN
    IF NOT coalesce(EXISTS(SELECT 1 FROM pg_proc p WHERE p.oid=f AND NOT p.prosecdef AND p.provolatile='s'
        AND p.proconfig @> ARRAY['search_path=""']
        AND has_function_privilege('authenticated',p.oid,'EXECUTE')
        AND NOT has_function_privilege('anon',p.oid,'EXECUTE')
        AND NOT has_function_privilege('service_role',p.oid,'EXECUTE')),false)
    THEN RAISE EXCEPTION 'TESTE 29 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 29 OK - RPC invoker, search_path fixo e ACL restrita';
    IF NOT coalesce(EXISTS(SELECT 1 FROM pg_tables WHERE schemaname='revenda' AND tablename='auditoria_evento' AND rowsecurity)
       AND NOT has_table_privilege('authenticated','revenda.auditoria_evento','INSERT')
       AND NOT has_table_privilege('authenticated','revenda.auditoria_evento','UPDATE')
       AND NOT has_table_privilege('authenticated','revenda.auditoria_evento','DELETE')
       AND NOT has_table_privilege('authenticated','revenda.auditoria_evento','TRUNCATE'),false)
    THEN RAISE EXCEPTION 'TESTE 30 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 30 OK - RLS e trilha somente leitura preservadas';
END $$;

SELECT 'APROVADO' AS resultado,30 AS qt_testes_aprovados,'CONSULTA DE AUDITORIA VALIDADA' AS mensagem;
ROLLBACK;
