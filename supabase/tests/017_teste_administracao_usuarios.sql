/* DEV somente. Requer migration 015. Fixtures ficticias e ROLLBACK.
   Criacao temporaria de auth.users apenas para testes SQL, nunca pelo Flutter. */
BEGIN;

-- IDs novos a cada execucao; config local da transacao.
SELECT set_config('teste.u_admin',gen_random_uuid()::text,true);
SELECT set_config('teste.u_externo',gen_random_uuid()::text,true);
SELECT set_config('teste.u_operador',gen_random_uuid()::text,true);
SELECT set_config('teste.u_consulta',gen_random_uuid()::text,true);
SELECT set_config('teste.u_novo',gen_random_uuid()::text,true);
SELECT set_config('teste.u_inativo',gen_random_uuid()::text,true);
SELECT set_config('teste.u_pendente',gen_random_uuid()::text,true);

INSERT INTO auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at)
SELECT x.uid,'authenticated','authenticated',x.uid::text||'@example.invalid',
       CASE WHEN x.uid=current_setting('teste.u_pendente')::uuid THEN NULL ELSE now() END,
       now(),now()
FROM (VALUES
    (current_setting('teste.u_admin')::uuid),
    (current_setting('teste.u_externo')::uuid),
    (current_setting('teste.u_operador')::uuid),
    (current_setting('teste.u_consulta')::uuid),
    (current_setting('teste.u_novo')::uuid),
    (current_setting('teste.u_inativo')::uuid),
    (current_setting('teste.u_pendente')::uuid)
) x(uid);

WITH e AS (INSERT INTO revenda.empresa(nm_empresa) VALUES('TESTE 017 A') RETURNING cd_empresa)
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM e;
WITH e AS (INSERT INTO revenda.empresa(nm_empresa) VALUES('TESTE 017 B') RETURNING cd_empresa)
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM e;

INSERT INTO revenda.usuario(cd_usuario,nm_usuario,sn_ativo) VALUES
(current_setting('teste.u_admin')::uuid,'Admin A',true),
(current_setting('teste.u_externo')::uuid,'Nome global preservado',true),
(current_setting('teste.u_operador')::uuid,'Operador A',true),
(current_setting('teste.u_consulta')::uuid,'Consulta A',true),
(current_setting('teste.u_inativo')::uuid,'Inativo global',false);
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil,sn_ativo) VALUES
(current_setting('teste.u_admin')::uuid,current_setting('teste.empresa_a')::bigint,'ADMIN',true),
(current_setting('teste.u_externo')::uuid,current_setting('teste.empresa_b')::bigint,'ADMIN',true),
(current_setting('teste.u_operador')::uuid,current_setting('teste.empresa_a')::bigint,'OPERADOR',true),
(current_setting('teste.u_consulta')::uuid,current_setting('teste.empresa_a')::bigint,'CONSULTA',true);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_admin'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_admin'),'role','authenticated')::text,true);

DO $$
DECLARE
    a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    adm uuid:=current_setting('teste.u_admin')::uuid;
    ext uuid:=current_setting('teste.u_externo')::uuid;
    op uuid:=current_setting('teste.u_operador')::uuid;
    novo uuid:=current_setting('teste.u_novo')::uuid;
    inat uuid:=current_setting('teste.u_inativo')::uuid;
    pend uuid:=current_setting('teste.u_pendente')::uuid;
    j jsonb;
    n bigint;
BEGIN
    j:=revenda.fn_listar_usuarios_empresa(a);
    IF NOT coalesce((j->>'cd_empresa')::bigint=a AND jsonb_array_length(j->'usuarios')=3
      AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(j->'usuarios') x WHERE x->>'cd_usuario'=ext::text),false)
    THEN RAISE EXCEPTION 'TESTE 01 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Lista apenas usuarios da empresa A';

    BEGIN
        PERFORM revenda.fn_listar_usuarios_empresa(b);
        RAISE EXCEPTION 'TESTE 02 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 02 OK - Lista empresa alheia bloqueada'; END;

    BEGIN
        PERFORM revenda.fn_vincular_usuario_empresa(b,novo,novo::text||'@example.invalid','Novo','ADMIN');
        RAISE EXCEPTION 'TESTE 03 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 03 OK - Vinculo empresa alheia bloqueado'; END;

    BEGIN
        PERFORM revenda.fn_alterar_vinculo_empresa(b,ext,'CONSULTA',false,'ADMIN',true);
        RAISE EXCEPTION 'TESTE 04 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 04 OK - Edicao empresa alheia bloqueada'; END;

    BEGIN
        PERFORM revenda.fn_vincular_usuario_empresa(a,novo,'errado@example.invalid','Novo','OPERADOR');
        RAISE EXCEPTION 'TESTE 05 FALHOU';
    EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'TESTE 05 OK - UUID e email devem corresponder'; END;

    BEGIN
        PERFORM revenda.fn_vincular_usuario_empresa(a,pend,pend::text||'@example.invalid','Pendente','OPERADOR');
        RAISE EXCEPTION 'TESTE 06 FALHOU';
    EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'TESTE 06 OK - Auth sem confirmacao bloqueado'; END;

    BEGIN
        PERFORM revenda.fn_vincular_usuario_empresa(a,inat,inat::text||'@example.invalid','Inativo','OPERADOR');
        RAISE EXCEPTION 'TESTE 07 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 07 OK - Usuario global inativo bloqueado'; END;

    BEGIN
        PERFORM revenda.fn_vincular_usuario_empresa(a,novo,novo::text||'@example.invalid','Novo','ROOT');
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'TESTE 08 OK - Perfil invalido bloqueado'; END;

    PERFORM revenda.fn_vincular_usuario_empresa(a,novo,novo::text||'@example.invalid','Novo usuario','CONSULTA');
    j:=revenda.fn_listar_usuarios_empresa(a);
    IF NOT coalesce(EXISTS(SELECT 1 FROM jsonb_array_elements(j->'usuarios') x
        WHERE x->>'cd_usuario'=novo::text AND x->>'nm_usuario'='Novo usuario'
        AND x->>'tp_perfil'='CONSULTA' AND (x->>'sn_vinculo_ativo')::boolean),false)
    THEN RAISE EXCEPTION 'TESTE 09 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 09 OK - Primeiro perfil e vinculo criados';

    PERFORM revenda.fn_vincular_usuario_empresa(a,ext,ext::text||'@example.invalid','Nao sobrescrever','ADMIN');
    j:=revenda.fn_listar_usuarios_empresa(a);
    IF NOT coalesce(EXISTS(SELECT 1 FROM jsonb_array_elements(j->'usuarios') x
        WHERE x->>'cd_usuario'=ext::text AND x->>'nm_usuario'='Nome global preservado'),false)
    THEN RAISE EXCEPTION 'TESTE 10 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 10 OK - Vinculo multiempresa preserva nome global';

    BEGIN
        PERFORM revenda.fn_vincular_usuario_empresa(a,novo,novo::text||'@example.invalid','Outro','ADMIN');
        RAISE EXCEPTION 'TESTE 11 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 11 OK - Vinculo duplicado nao altera perfil'; END;

    IF NOT coalesce(EXISTS(SELECT 1 FROM revenda.auditoria_evento
        WHERE cd_empresa=a AND cd_usuario=adm AND nm_tabela='usuario_empresa'
        AND tp_acao='INSERT' AND js_chave->>'cd_usuario'=novo::text
        AND js_depois->>'tp_perfil'='CONSULTA' AND NOT (js_depois ? 'ds_email')),false)
    THEN RAISE EXCEPTION 'TESTE 12 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 12 OK - Auditoria do vinculo identifica ADMIN, sem email';

    BEGIN
        PERFORM revenda.fn_alterar_vinculo_empresa(a,adm,'OPERADOR',true,'ADMIN',true);
        RAISE EXCEPTION 'TESTE 13 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 13 OK - Autorrebaixamento bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_alterar_vinculo_empresa(a,adm,'ADMIN',false,'ADMIN',true);
        RAISE EXCEPTION 'TESTE 14 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 14 OK - Autoinativacao bloqueada'; END;

    PERFORM revenda.fn_alterar_vinculo_empresa(a,op,'OPERADOR',false,'OPERADOR',true);
    j:=revenda.fn_listar_usuarios_empresa(a);
    IF NOT coalesce(EXISTS(SELECT 1 FROM jsonb_array_elements(j->'usuarios') x
        WHERE x->>'cd_usuario'=op::text AND NOT (x->>'sn_vinculo_ativo')::boolean
        AND (x->>'sn_usuario_ativo')::boolean),false)
    THEN RAISE EXCEPTION 'TESTE 15 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 15 OK - Inativacao local e usuario inativo visivel ao ADMIN';

    BEGIN
        PERFORM revenda.fn_alterar_vinculo_empresa(a,op,'CONSULTA',true,'OPERADOR',true);
        RAISE EXCEPTION 'TESTE 16 FALHOU';
    EXCEPTION WHEN serialization_failure THEN RAISE NOTICE 'TESTE 16 OK - Edicao desatualizada rejeitada'; END;

    SELECT count(*) INTO n FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='usuario_empresa'
      AND js_chave->>'cd_usuario'=op::text;
    PERFORM revenda.fn_alterar_vinculo_empresa(a,op,'OPERADOR',false,'OPERADOR',false);
    IF n<>(SELECT count(*) FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='usuario_empresa'
      AND js_chave->>'cd_usuario'=op::text) THEN RAISE EXCEPTION 'TESTE 17 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 17 OK - Sem alteracao nao cria evento artificial';

    IF NOT coalesce(EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND cd_usuario=adm
        AND nm_tabela='usuario_empresa' AND tp_acao='UPDATE' AND js_chave->>'cd_usuario'=op::text
        AND js_antes->>'sn_ativo'='true' AND js_depois->>'sn_ativo'='false'),false)
    THEN RAISE EXCEPTION 'TESTE 18 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 18 OK - Atualizacao auditada com antes e depois';

    BEGIN
        UPDATE revenda.usuario_empresa SET tp_perfil='ADMIN' WHERE cd_usuario=op AND cd_empresa=a;
        RAISE EXCEPTION 'TESTE 19 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 19 OK - UPDATE direto bloqueado'; END;

    BEGIN
        DELETE FROM revenda.usuario_empresa WHERE cd_usuario=op AND cd_empresa=a;
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 20 OK - DELETE direto bloqueado'; END;

    BEGIN
        UPDATE revenda.usuario SET nm_usuario='Alterado' WHERE cd_usuario=adm;
        RAISE EXCEPTION 'TESTE 21 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 21 OK - Perfil global nao editavel diretamente'; END;
END;
$$;

-- Mesmo token: o vinculo desativado deixa de autorizar consultas.
SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_operador'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_operador'),'role','authenticated')::text,true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
BEGIN
    IF EXISTS(SELECT 1 FROM revenda.empresa WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.usuario_empresa WHERE cd_empresa=a)
    THEN RAISE EXCEPTION 'TESTE 22 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 22 OK - Vinculo inativo perde acesso com mesmo JWT';
    BEGIN
        PERFORM revenda.fn_listar_usuarios_empresa(a);
        RAISE EXCEPTION 'TESTE 23 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 23 OK - Inativo nao lista'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_admin'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_admin'),'role','authenticated')::text,true);
SELECT revenda.fn_alterar_vinculo_empresa(current_setting('teste.empresa_a')::bigint,
    current_setting('teste.u_operador')::uuid,'OPERADOR',true,'OPERADOR',false);

SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_operador'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_operador'),'role','authenticated')::text,true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; op uuid:=current_setting('teste.u_operador')::uuid;
    novo uuid:=current_setting('teste.u_novo')::uuid;
BEGIN
    IF NOT EXISTS(SELECT 1 FROM revenda.empresa WHERE cd_empresa=a)
    THEN RAISE EXCEPTION 'TESTE 24 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 24 OK - Reativacao restaura acesso';
    BEGIN
        PERFORM revenda.fn_listar_usuarios_empresa(a);
        RAISE EXCEPTION 'TESTE 25 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 25 OK - OPERADOR nao lista'; END;
    BEGIN
        PERFORM revenda.fn_vincular_usuario_empresa(a,novo,novo::text||'@example.invalid','Novo','ADMIN');
        RAISE EXCEPTION 'TESTE 26 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 26 OK - OPERADOR nao vincula'; END;
    BEGIN
        PERFORM revenda.fn_alterar_vinculo_empresa(a,op,'ADMIN',true,'OPERADOR',true);
        RAISE EXCEPTION 'TESTE 27 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 27 OK - OPERADOR nao eleva perfil'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_consulta'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_consulta'),'role','authenticated')::text,true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    novo uuid:=current_setting('teste.u_novo')::uuid;
BEGIN
    BEGIN
        PERFORM revenda.fn_listar_usuarios_empresa(a);
        RAISE EXCEPTION 'TESTE 28 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 28 OK - CONSULTA nao lista'; END;
    BEGIN
        PERFORM revenda.fn_vincular_usuario_empresa(a,novo,novo::text||'@example.invalid','Novo','ADMIN');
        RAISE EXCEPTION 'TESTE 29 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 29 OK - CONSULTA nao vincula'; END;
    BEGIN
        PERFORM revenda.fn_alterar_vinculo_empresa(a,novo,'ADMIN',true,'CONSULTA',true);
        RAISE EXCEPTION 'TESTE 30 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 30 OK - CONSULTA nao altera perfil'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_externo'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_externo'),'role','authenticated')::text,true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
    adm uuid:=current_setting('teste.u_admin')::uuid; ext uuid:=current_setting('teste.u_externo')::uuid;
    j jsonb;
BEGIN
    j:=revenda.fn_listar_usuarios_empresa(b);
    IF jsonb_array_length(j->'usuarios') IS DISTINCT FROM 1 THEN RAISE EXCEPTION 'TESTE 31 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 31 OK - Empresa B nao recebeu vinculos da A';
    -- Outro admin pode alterar o primeiro, mas nao o proprio vinculo.
    PERFORM revenda.fn_alterar_vinculo_empresa(a,adm,'CONSULTA',true,'ADMIN',true);
    BEGIN
        PERFORM revenda.fn_alterar_vinculo_empresa(a,ext,'CONSULTA',false,'ADMIN',true);
        RAISE EXCEPTION 'TESTE 32 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 32 OK - Ultimo ADMIN nao pode remover o proprio acesso'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub',current_setting('teste.u_admin'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('teste.u_admin'),'role','authenticated')::text,true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    ext uuid:=current_setting('teste.u_externo')::uuid;
BEGIN
    BEGIN
        PERFORM revenda.fn_alterar_vinculo_empresa(a,ext,'CONSULTA',false,'ADMIN',true);
        RAISE EXCEPTION 'TESTE 33 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 33 OK - ADMIN rebaixado perde autorizacao com mesmo JWT'; END;
END;
$$;

RESET ROLE;
DO $$
DECLARE n integer;
BEGIN
    SELECT count(*) INTO n FROM pg_proc p JOIN pg_namespace s ON s.oid=p.pronamespace
    WHERE s.nspname='revenda' AND p.proname IN ('fn_listar_usuarios_empresa','fn_vincular_usuario_empresa','fn_alterar_vinculo_empresa')
    AND p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
    AND has_function_privilege('authenticated',p.oid,'EXECUTE')
    AND NOT has_function_privilege('anon',p.oid,'EXECUTE')
    AND NOT has_function_privilege('service_role',p.oid,'EXECUTE');
    IF n<>3 THEN RAISE EXCEPTION 'TESTE 34 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 34 OK - ACL e search_path das tres RPCs';
    IF has_function_privilege('authenticated','revenda_privado.fn_admin_vinculos_015(bigint,boolean)','EXECUTE') THEN
        RAISE EXCEPTION 'TESTE 35 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 35 OK - Helper privado nao exposto';
    IF EXISTS(SELECT 1 FROM pg_tables WHERE schemaname='revenda' AND NOT rowsecurity) THEN
        RAISE EXCEPTION 'TESTE 36 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 36 OK - RLS permanece em todas as tabelas';
END;
$$;

SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$
BEGIN
    BEGIN
        PERFORM revenda.fn_listar_usuarios_empresa(1);
        RAISE EXCEPTION 'TESTE 37 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 37 OK - Anonimo nao lista'; END;
END;
$$;
RESET ROLE;
SELECT 'APROVADO' AS resultado,37 AS qt_testes_aprovados,'ADMINISTRACAO DE USUARIOS VALIDADA' AS mensagem;
ROLLBACK;
