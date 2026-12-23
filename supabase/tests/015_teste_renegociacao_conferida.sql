/* DEV, como postgres, em uma única sessão.
   Dados fictícios; ao final ROLLBACK. Se ocorrer erro, executar ROLLBACK.
   Sequências de identidade podem avançar. */
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at)
VALUES ('00000000-0000-4000-8000-000000000151','authenticated','authenticated','proposta-15-admin@example.invalid',now(),now()),
       ('00000000-0000-4000-8000-000000000152','authenticated','authenticated','proposta-15-operador@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario)
VALUES ('00000000-0000-4000-8000-000000000151','ADMIN PROPOSTA 15'),
       ('00000000-0000-4000-8000-000000000152','OPERADOR PROPOSTA 15');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA TESTE PROPOSTA 015');
SELECT set_config('teste.empresa15',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA TESTE PROPOSTA 015';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil)
VALUES ('00000000-0000-4000-8000-000000000151',current_setting('teste.empresa15')::bigint,'ADMIN'),
       ('00000000-0000-4000-8000-000000000152',current_setting('teste.empresa15')::bigint,'OPERADOR');
INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES (current_setting('teste.empresa15')::bigint,'CLIENTE PROPOSTA 015');
SELECT set_config('teste.cli15',cd_cliente::text,true) FROM revenda.cliente WHERE cd_empresa=current_setting('teste.empresa15')::bigint AND nm_cliente='CLIENTE PROPOSTA 015';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto,sn_permite_encomenda)
SELECT cd_empresa,cd_marca,'PRODUTO TESTE PROPOSTA 015',true FROM revenda.marca
WHERE cd_empresa=current_setting('teste.empresa15')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod15',cd_produto::text,true) FROM revenda.produto WHERE cd_empresa=current_setting('teste.empresa15')::bigint AND nm_produto='PRODUTO TESTE PROPOSTA 015';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000151',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000151","role":"authenticated"}',true);

DO $$
DECLARE a bigint:=current_setting('teste.empresa15')::bigint;
    c bigint:=current_setting('teste.cli15')::bigint;
    p bigint:=current_setting('teste.prod15')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; ids bigint[]; r bigint; op uuid:=gen_random_uuid(); msg text;
    proposta jsonb;
BEGIN
    v:=revenda.fn_registrar_venda_financeira(a,c,d,'PARCELADO',
        jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',100)),
        gen_random_uuid(),p_qt_parcelas=>2,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
    SELECT array_agg(cd_conta_receber ORDER BY nr_parcela) INTO ids
      FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_venda=v;
    IF cardinality(ids) IS DISTINCT FROM 2 THEN RAISE EXCEPTION 'Fixture: esperadas duas parcelas'; END IF;

    -- Mesmo total, mas cada título diverge um centavo.
    proposta:=jsonb_build_array(jsonb_build_object('cd_conta_receber',ids[1],'vl_saldo',49.99),
        jsonb_build_object('cd_conta_receber',ids[2],'vl_saldo',50.01));
    BEGIN
        PERFORM revenda.fn_renegociar_cliente_conferido(a,c,d,proposta,op,'Proposta divergente',3,'MENSAL',d+30,0,0,0,0);
        RAISE EXCEPTION 'Deveria rejeitar os saldos divergentes';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT;
        IF msg NOT LIKE 'Saldos alterados desde a proposta.%' THEN RAISE EXCEPTION 'Rejeicao inesperada: %',msg; END IF;
    END;
    IF EXISTS(SELECT 1 FROM revenda.renegociacao_cliente WHERE cd_empresa=a AND cd_operacao=op)
       OR EXISTS(SELECT 1 FROM revenda.renegociacao_cliente_item WHERE cd_empresa=a AND cd_conta_receber=ANY(ids))
       OR (SELECT count(*) FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_conta_receber=ANY(ids) AND vl_saldo=50)<>2 THEN
       RAISE EXCEPTION 'Rollback incompleto';
    END IF;
    RAISE NOTICE 'TESTE 01 OK - Divergencia por titulo revertida integralmente';

    proposta:=jsonb_build_array(jsonb_build_object('cd_conta_receber',ids[1],'vl_saldo',50),
        jsonb_build_object('cd_conta_receber',ids[2],'vl_saldo',50));
    r:=revenda.fn_renegociar_cliente_conferido(a,c,d,proposta,gen_random_uuid(),'Acordo conferido',3,'MENSAL',d+30,5,2,0,0);
    IF NOT EXISTS(SELECT 1 FROM revenda.renegociacao_cliente WHERE cd_empresa=a AND cd_renegociacao=r AND vl_total=97)
       OR (SELECT count(*) FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_renegociacao=r)<>3
       OR (SELECT sum(vl_parcela) FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_renegociacao=r) IS DISTINCT FROM 97::numeric
       OR (SELECT count(*) FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_conta_receber=ANY(ids) AND tp_status='RENEGOCIADA' AND vl_saldo=0)<>2 THEN
        RAISE EXCEPTION 'Renegociacao conferida ou cronograma incorreto';
    END IF;
    RAISE NOTICE 'TESTE 02 OK - Proposta correta, tres parcelas somando 97';
    PERFORM set_config('teste.titulo15',(SELECT min(cd_conta_receber)::text FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_renegociacao=r),true);
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000152',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000152","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa15')::bigint; c bigint:=current_setting('teste.cli15')::bigint;
    t bigint:=current_setting('teste.titulo15')::bigint; v numeric;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
    SELECT vl_saldo INTO v FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_conta_receber=t;
    BEGIN
        PERFORM revenda.fn_renegociar_cliente_conferido(a,c,d,
            jsonb_build_array(jsonb_build_object('cd_conta_receber',t,'vl_saldo',v)),
            gen_random_uuid(),'Nao autorizado',1,'MENSAL',d+30,0,0,0,0);
        RAISE EXCEPTION 'Operador conseguiu renegociar';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'TESTE 03 OK - Operador bloqueado pela RPC original';
    END;
END;
$$;
ROLLBACK;
