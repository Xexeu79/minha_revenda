/*
 Teste 016: seguranca da gestao financeira apos migration 014.
 Executar no DEV, como postgres, em uma sessao. ROLLBACK ao final.
 Dados de teste ficticios; sequences podem avancar. Em erro, ROLLBACK.
*/
BEGIN;
-- Identidades exclusivas desta suite.
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000161','authenticated','authenticated','fin014-admin@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000162','authenticated','authenticated','fin014-operador@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000163','authenticated','authenticated','fin014-consulta@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000161','ADMIN FIN 014'),
 ('00000000-0000-4000-8000-000000000162','OPERADOR FIN 014'),
 ('00000000-0000-4000-8000-000000000163','CONSULTA FIN 014');
DO $$
DECLARE a bigint; b bigint; c bigint; d bigint;
BEGIN
 INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA FIN 014 A') RETURNING cd_empresa INTO a;
 INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA FIN 014 B') RETURNING cd_empresa INTO b;
 INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000161',a,'ADMIN'),
 ('00000000-0000-4000-8000-000000000162',a,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000163',a,'CONSULTA');
 INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta)
 VALUES(a,'FIN 014 BANCO','BANCO') RETURNING cd_conta_financeira INTO c;
 INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta)
 VALUES(a,'FIN 014 CARTEIRA','DINHEIRO') RETURNING cd_conta_financeira INTO d;
 PERFORM set_config('teste.e014',a::text,true);
 PERFORM set_config('teste.b014',b::text,true);
 PERFORM set_config('teste.c014',c::text,true);
 PERFORM set_config('teste.d014',d::text,true);
END $$;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000161',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000161","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.e014')::bigint;
 c bigint:=current_setting('teste.c014')::bigint; d bigint:=current_setting('teste.d014')::bigint;
 hoje date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
 t uuid:=gen_random_uuid(); est uuid:=gen_random_uuid();
BEGIN
 IF auth.uid() IS DISTINCT FROM '00000000-0000-4000-8000-000000000161'::uuid THEN RAISE EXCEPTION 'Identidade ADMIN incorreta'; END IF;
 PERFORM revenda.fn_registrar_movimento_caixa(a,c,'SALDO_INICIAL',100,hoje-1,'Teste',gen_random_uuid());
 PERFORM revenda.fn_registrar_movimento_caixa(a,c,'RECEITA_AVULSA',5,hoje,'Teste',gen_random_uuid());
 PERFORM revenda.fn_registrar_movimento_caixa(a,c,'DESPESA_AVULSA',2,hoje,'Teste',gen_random_uuid());
 PERFORM revenda.fn_registrar_movimento_caixa(a,c,'TRANSFERENCIA',10,hoje,'Teste',t,NULL,NULL,d);
 IF (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=c) IS DISTINCT FROM 93::numeric
 OR (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=d) IS DISTINCT FROM 10::numeric THEN
 RAISE EXCEPTION 'Saldos apos transferencia incorretos'; END IF;
 IF revenda.fn_saldo_abertura_financeiro(a,hoje,hoje,c) IS DISTINCT FROM 100::numeric
 OR revenda.fn_saldo_abertura_financeiro(a,hoje,hoje,d) IS DISTINCT FROM 0::numeric THEN
 RAISE EXCEPTION 'Saldo de abertura filtrado incorreto'; END IF;
 PERFORM revenda.fn_estornar_operacao_caixa(a,t,est,hoje,'Teste');
 IF (SELECT count(*) FROM revenda.vw_caixa_movimento_classificado WHERE cd_operacao=t AND sn_estornado)<>2
 OR (SELECT count(*) FROM revenda.caixa_movimento WHERE cd_operacao=est AND cd_movimento_origem IS NOT NULL)<>2
 OR (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=c) IS DISTINCT FROM 103::numeric
 OR (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=d) IS DISTINCT FROM 0::numeric THEN
 RAISE EXCEPTION 'Estorno integral ou indicador incorreto'; END IF;
 BEGIN
   PERFORM revenda.fn_estornar_operacao_caixa(a,t,gen_random_uuid(),hoje,'Duplicado');
   RAISE EXCEPTION 'Estorno duplicado permitido';
 EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN
   PERFORM revenda.fn_registrar_movimento_caixa(current_setting('teste.b014')::bigint,c,'RECEITA_AVULSA',1,hoje,'Invasao',gen_random_uuid());
   RAISE EXCEPTION 'ADMIN movimentou outra empresa';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('teste.t014',t::text,true);
END $$;
-- Cada perfil nao administrativo: 4 tipos de movimento e estorno devem falhar com 42501.
DO $$
DECLARE a bigint:=current_setting('teste.e014')::bigint;
 c bigint:=current_setting('teste.c014')::bigint; d bigint:=current_setting('teste.d014')::bigint;
 hoje date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
 u uuid; tipo text;
BEGIN
 FOREACH u IN ARRAY ARRAY['00000000-0000-4000-8000-000000000162'::uuid,'00000000-0000-4000-8000-000000000163'::uuid] LOOP
   PERFORM set_config('request.jwt.claim.sub',u::text,true);
   PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
   IF auth.uid() IS DISTINCT FROM u THEN RAISE EXCEPTION 'Identidade incorreta'; END IF;
   FOREACH tipo IN ARRAY ARRAY['RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA','SALDO_INICIAL'] LOOP
     BEGIN
       PERFORM revenda.fn_registrar_movimento_caixa(a,c,tipo,1,hoje,'Teste negado',gen_random_uuid(),NULL,NULL,CASE WHEN tipo='TRANSFERENCIA' THEN d ELSE NULL END);
       RAISE EXCEPTION 'FALHA: % conseguiu executar %',u,tipo;
     EXCEPTION WHEN insufficient_privilege THEN NULL; END;
   END LOOP;
   BEGIN
     PERFORM revenda.fn_estornar_operacao_caixa(a,current_setting('teste.t014')::uuid,gen_random_uuid(),hoje,'Teste negado');
     RAISE EXCEPTION 'FALHA: % conseguiu estornar',u;
   EXCEPTION WHEN insufficient_privilege THEN NULL; END;
   IF u='00000000-0000-4000-8000-000000000162'::uuid THEN
     BEGIN
       PERFORM revenda.fn_saldo_abertura_financeiro(a,hoje,hoje,c);
       RAISE EXCEPTION 'OPERADOR consultou saldo de abertura';
     EXCEPTION WHEN insufficient_privilege THEN NULL; END;
     IF EXISTS(SELECT 1 FROM revenda.vw_conta_financeira_saldo WHERE cd_empresa=a)
     OR EXISTS(SELECT 1 FROM revenda.vw_caixa_movimento_classificado WHERE cd_empresa=a)
     OR EXISTS(SELECT 1 FROM revenda.vw_fluxo_caixa_diario WHERE cd_empresa=a)
     OR EXISTS(SELECT 1 FROM revenda.vw_agenda_financeira WHERE cd_empresa=a) THEN
       RAISE EXCEPTION 'OPERADOR acessou visao gerencial';
     END IF;
   ELSE
     IF revenda.fn_saldo_abertura_financeiro(a,hoje,hoje,NULL) IS DISTINCT FROM 100::numeric THEN
       RAISE EXCEPTION 'CONSULTA nao visualiza saldo de abertura';
     END IF;
     IF (SELECT count(*) FROM revenda.vw_conta_financeira_saldo WHERE cd_empresa=a)<>2
     OR (SELECT count(*) FROM revenda.vw_caixa_movimento_classificado WHERE cd_empresa=a)<>7 THEN
       RAISE EXCEPTION 'CONSULTA nao visualiza todos os registros esperados';
     END IF;
   END IF;
 END LOOP;
END $$;
RESET ROLE;
SELECT 'APROVADO' AS resultado, 'ADMIN, CONSULTA, OPERADOR, isolamento e estorno integral' AS mensagem;
ROLLBACK;
