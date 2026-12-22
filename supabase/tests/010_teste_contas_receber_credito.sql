/* MINHA REVENDA - Teste 010: Contas a receber e credito.
 DEV como postgres em uma unica sessao. Em erro interromper e executar ROLLBACK.
 Dados ficticios revertidos; sequences podem avancar. */
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000081','authenticated','authenticated','receber-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000082','authenticated','authenticated','receber-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000083','authenticated','authenticated','receber-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000084','authenticated','authenticated','receber-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000081','ADMIN RECEBER A'),
 ('00000000-0000-4000-8000-000000000082','OPERADOR RECEBER A'),
 ('00000000-0000-4000-8000-000000000083','CONSULTA RECEBER A'),
 ('00000000-0000-4000-8000-000000000084','ADMIN RECEBER B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA RECEBER A'),('EMPRESA RECEBER B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA RECEBER A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA RECEBER B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000081',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000082',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000083',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000084',current_setting('teste.empresa_b')::bigint,'ADMIN');

INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES
 (current_setting('teste.empresa_a')::bigint,'CLIENTE CR LIVRE'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE CR LIM'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE CR ZERO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE CR VENCIDO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE CR CANCELAR'),
 (current_setting('teste.empresa_b')::bigint,'CLIENTE CR B');
SELECT set_config('teste.cli_livre',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE CR LIVRE';
SELECT set_config('teste.cli_lim',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE CR LIM';
SELECT set_config('teste.cli_zero',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE CR ZERO';
SELECT set_config('teste.cli_vencido',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE CR VENCIDO';
SELECT set_config('teste.cli_cancelar',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE CR CANCELAR';
SELECT set_config('teste.cli_b',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE CR B';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO CR A' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO CR B' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod_a',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO CR A';
SELECT set_config('teste.prod_b',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO CR B';
DO $$
BEGIN
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda_privado.fn_cronograma_008(30,DATE '2028-01-01','PARCELADO',0,3,'MENSAL',DATE '2028-01-31',NULL) WHERE nr_parcela=2 AND dt_vencimento=DATE '2028-02-29') AND EXISTS(SELECT 1 FROM revenda_privado.fn_cronograma_008(30,DATE '2028-01-01','PARCELADO',0,3,'MENSAL',DATE '2028-01-31',NULL) WHERE nr_parcela=3 AND dt_vencimento=DATE '2028-03-31')),false) THEN RAISE EXCEPTION 'TESTE 01 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Mes com dia 31 preserva ancora mensal';
END;
$$;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000081',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000081","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    UPDATE revenda.cliente SET vl_limite_credito=100 WHERE cd_cliente=lim;
    UPDATE revenda.cliente SET vl_limite_credito=0 WHERE cd_cliente=zer;
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'SALDO_INICIAL',10,d-1,gen_random_uuid(),'Inicial',100);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=liv AND vl_limite_credito IS NULL AND vl_credito_disponivel IS NULL) AND EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=zer AND vl_limite_credito=0 AND vl_credito_disponivel=0)),false) THEN RAISE EXCEPTION 'TESTE 02 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Limite nulo ilimitado e zero sem credito';
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000082',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000082","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    v:=revenda.fn_registrar_venda_financeira(a,NULL,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',10)),gen_random_uuid());
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND cd_cliente IS NULL AND tp_parcela='AVISTA' AND dt_vencimento=d AND vl_saldo=10 AND vl_recebido=0)),false) THEN RAISE EXCEPTION 'TESTE 03 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 03 OK - Venda a vista anonima gera titulo ainda nao pago';
    v:=revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',100.01)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_entrada=>10,p_qt_parcelas=>3);
    PERFORM set_config('teste.venda_livre',v::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.venda_plano WHERE cd_venda=v AND vl_entrada_prevista=10 AND qt_parcelas=3) AND (SELECT count(*) FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v)=4),false) THEN RAISE EXCEPTION 'TESTE 04 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 04 OK - Entrada prevista mais tres parcelas';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=3 AND vl_parcela=30.01) AND (SELECT sum(vl_parcela) FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v)=100.01),false) THEN RAISE EXCEPTION 'TESTE 05 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 05 OK - Centavos fecham na ultima parcela';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=liv AND vl_saldo_devedor=100.01) AND NOT EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 06 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 06 OK - Entrada nao baixa caixa nem reduz exposicao';
    v:=revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',40)),gen_random_uuid(),p_qt_parcelas=>2,p_periodicidade=>'SEMANAL',p_primeiro_vencimento=>d+7);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=2 AND dt_vencimento=d+14 AND vl_parcela=20)),false) THEN RAISE EXCEPTION 'TESTE 07 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 07 OK - Parcelas semanais';
    v:=revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_qt_parcelas=>2,p_periodicidade=>'QUINZENAL',p_primeiro_vencimento=>d+15);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=2 AND dt_vencimento=d+30)),false) THEN RAISE EXCEPTION 'TESTE 08 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 08 OK - Parcelas quinzenais';
    v:=revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',25)),gen_random_uuid(),p_qt_parcelas=>2,p_periodicidade=>'PERSONALIZADA',p_datas=>ARRAY[d+3,d+12]);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=1 AND dt_vencimento=d+3) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=2 AND dt_vencimento=d+12)),false) THEN RAISE EXCEPTION 'TESTE 09 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 09 OK - Vencimentos personalizados';
    v:=revenda.fn_registrar_venda_financeira(a,liv,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO',p_entrada=>5);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND tp_parcela='FIADO' AND dt_vencimento IS NULL AND vl_saldo=15 AND tp_status='SEM_VENCIMENTO') AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND tp_parcela='ENTRADA' AND vl_saldo=5)),false) THEN RAISE EXCEPTION 'TESTE 10 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 10 OK - Fiado com entrada e saldo sem vencimento';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=liv AND vl_saldo_devedor=215.01 AND vl_vencido=0 AND NOT sn_inadimplente)),false) THEN RAISE EXCEPTION 'TESTE 11 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 11 OK - Fiado sem vencimento nao e inadimplencia';
    SELECT count(*) INTO n0 FROM revenda.venda WHERE cd_empresa=a;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d-1);
        RAISE EXCEPTION 'TESTE 12 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 12 OK - Primeiro vencimento anterior a venda bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_qt_parcelas=>3,p_periodicidade=>'PERSONALIZADA',p_datas=>ARRAY[d+1,d+2]);
        RAISE EXCEPTION 'TESTE 13 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 13 OK - Datas personalizadas incompletas bloqueadas'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_qt_parcelas=>2,p_periodicidade=>'PERSONALIZADA',p_datas=>ARRAY[d+1,d+1]);
        RAISE EXCEPTION 'TESTE 14 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 14 OK - Datas repetidas bloqueadas'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_entrada=>0.001);
        RAISE EXCEPTION 'TESTE 15 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 15 OK - Entrada com fracao de centavo bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_entrada=>30);
        RAISE EXCEPTION 'TESTE 16 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 16 OK - Entrada igual ao total bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',0.02)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_qt_parcelas=>3);
        RAISE EXCEPTION 'TESTE 17 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 17 OK - Parcelas menores que um centavo bloqueadas'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,cb,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 18 OK - Cliente de outra empresa bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',pb,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
        RAISE EXCEPTION 'TESTE 19 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 19 OK - Produto de outra empresa bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',30)),gen_random_uuid(),p_entrada=>10);
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 20 OK - Venda a vista com entrada indevida bloqueada'; END;
    IF NOT coalesce(((SELECT count(*) FROM revenda.venda WHERE cd_empresa=a)=n0),false) THEN RAISE EXCEPTION 'TESTE 21 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 21 OK - Falhas de cronograma revertem vendas integralmente';
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,zer,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',1)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
        RAISE EXCEPTION 'TESTE 22 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 22 OK - Limite zero bloqueia venda a prazo'; END;
    v:=revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',100)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_entrada=>20,p_qt_parcelas=>2);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=100 AND vl_credito_disponivel=0 AND NOT sn_limite_excedido)),false) THEN RAISE EXCEPTION 'TESTE 23 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 23 OK - Venda no limite exato permitida inclusive entrada';
    SELECT qt_reservada INTO saldo FROM revenda.vw_estoque_disponivel WHERE cd_produto=p;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',1)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
        RAISE EXCEPTION 'TESTE 24 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 24 OK - Excesso de credito bloqueia venda e reserva'; END;
    IF NOT coalesce(((SELECT qt_reservada FROM revenda.vw_estoque_disponivel WHERE cd_produto=p)=saldo),false) THEN RAISE EXCEPTION 'TESTE 25 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 25 OK - Reserva de estoque revertida apos negacao de credito';
    BEGIN
        PERFORM revenda.fn_autorizar_credito_venda(a,lim,gen_random_uuid(),20,'Sem permissao');
        RAISE EXCEPTION 'TESTE 26 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 26 OK - Operador nao autoriza credito'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000081',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000081","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
        RAISE EXCEPTION 'TESTE 27 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 27 OK - ADMIN nao ignora limite sem autorizacao'; END;
    op:=gen_random_uuid(); aut:=revenda.fn_autorizar_credito_venda(a,lim,op,20,'Liberacao excepcional');
    PERFORM set_config('teste.op_lim',op::text,true);
    PERFORM set_config('teste.aut_lim',aut::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.credito_autorizacao WHERE cd_credito_autorizacao=aut AND cd_operacao_venda=op AND vl_venda_maximo=20 AND vl_exposicao_maxima=120 AND vl_vencido_maximo=0)),false) THEN RAISE EXCEPTION 'TESTE 28 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 28 OK - Autorizacao vinculada a cliente operacao e teto';
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000082',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000082","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    aut:=current_setting('teste.aut_lim')::bigint; op:=current_setting('teste.op_lim')::uuid;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_autorizacao=>aut);
        RAISE EXCEPTION 'TESTE 29 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 29 OK - Autorizacao nao serve a outra operacao'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,zer,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),op,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_autorizacao=>aut);
        RAISE EXCEPTION 'TESTE 30 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 30 OK - Autorizacao nao serve a outro cliente'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',21)),op,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_autorizacao=>aut);
        RAISE EXCEPTION 'TESTE 31 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 31 OK - Valor acima da autorizacao bloqueado'; END;
    IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.credito_autorizacao WHERE cd_credito_autorizacao=aut) AND EXISTS(SELECT 1 FROM revenda.vw_credito_autorizacao_disponivel WHERE cd_credito_autorizacao=aut AND NOT sn_utilizada)),false) THEN RAISE EXCEPTION 'TESTE 32 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 32 OK - Operador consulta autorizacao sem dados administrativos';
    v:=revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),op,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_autorizacao=>aut);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.venda_plano WHERE cd_venda=v AND cd_credito_autorizacao=aut) AND EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=120 AND sn_limite_excedido) AND EXISTS(SELECT 1 FROM revenda.vw_credito_autorizacao_disponivel WHERE cd_credito_autorizacao=aut AND sn_utilizada)),false) THEN RAISE EXCEPTION 'TESTE 33 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 33 OK - Venda excedente autorizada e registrada uma vez';
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),op,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_autorizacao=>aut);
        RAISE EXCEPTION 'TESTE 34 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 34 OK - Operacao de venda repetida nao duplica titulos'; END;
    v:=revenda.fn_registrar_venda_financeira(a,ven,d-10,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',100)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d-5,p_pc_juros=>3,p_pc_multa=>2);
    PERFORM set_config('teste.venda_vencida',v::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND tp_status='VENCIDA' AND qt_dias_atraso=5 AND vl_juros_sugerido=0.50 AND vl_multa_sugerida=2 AND vl_saldo=100)),false) THEN RAISE EXCEPTION 'TESTE 35 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 35 OK - Parcela vencida e sugestao de juros/multa sem alterar principal';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=ven AND vl_limite_credito IS NULL AND sn_inadimplente AND vl_vencido=100)),false) THEN RAISE EXCEPTION 'TESTE 36 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 36 OK - Inadimplencia independe de limite ilimitado';
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,ven,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
        RAISE EXCEPTION 'TESTE 37 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 37 OK - Inadimplente nao compra a prazo sem autorizacao'; END;
    v:=revenda.fn_registrar_venda_financeira(a,ven,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',10)),gen_random_uuid());
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND tp_parcela='AVISTA' AND vl_saldo=10)),false) THEN RAISE EXCEPTION 'TESTE 38 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 38 OK - Inadimplente pode comprar a vista';
    BEGIN
        PERFORM revenda.fn_renegociar_cliente(a,ven,d,ARRAY[1::bigint],gen_random_uuid(),'Indevida',1,'MENSAL',d+30);
        RAISE EXCEPTION 'TESTE 39 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 39 OK - Operador nao renegocia'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000081',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000081","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    op:=gen_random_uuid(); aut:=revenda.fn_autorizar_credito_venda(a,ven,op,20,'Cliente em atraso');
    PERFORM set_config('teste.op_ven',op::text,true);
    PERFORM set_config('teste.aut_ven',aut::text,true);
    v:=revenda.fn_registrar_venda_financeira(a,ven,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',1)),gen_random_uuid());
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,ven,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),op,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_autorizacao=>aut);
        RAISE EXCEPTION 'TESTE 40 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 40 OK - Nova exposicao invalida autorizacao anterior'; END;
    aut:=revenda.fn_autorizar_credito_venda(a,ven,op,20,'Reavaliacao apos nova venda');
    PERFORM set_config('teste.aut_ven',aut::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.credito_autorizacao WHERE cd_credito_autorizacao=aut AND vl_exposicao_maxima=131 AND vl_vencido_maximo=100)),false) THEN RAISE EXCEPTION 'TESTE 41 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 41 OK - ADMIN pode emitir nova autorizacao para a mesma operacao';
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000082',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000082","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    aut:=current_setting('teste.aut_ven')::bigint; op:=current_setting('teste.op_ven')::uuid;
    v:=revenda.fn_registrar_venda_financeira(a,ven,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20)),op,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_autorizacao=>aut);
    PERFORM set_config('teste.venda_aut_ven',v::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=ven AND vl_saldo_devedor=131 AND vl_vencido=100)),false) THEN RAISE EXCEPTION 'TESTE 42 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 42 OK - Inadimplente compra a prazo com autorizacao expressa';
    v:=revenda.fn_registrar_venda_financeira(a,can,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',30)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
    PERFORM set_config('teste.venda_cancelar',v::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=can AND vl_saldo_devedor=30)),false) THEN RAISE EXCEPTION 'TESTE 43 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 43 OK - Fiado com produto reservado gera saldo a receber';
    BEGIN
        PERFORM revenda.fn_cancelar_venda(a,v,'Indevido');
        RAISE EXCEPTION 'TESTE 44 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 44 OK - Operador nao cancela venda'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000081',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000081","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    v:=current_setting('teste.venda_cancelar')::bigint; PERFORM revenda.fn_cancelar_venda(a,v,'Desistencia');
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND vl_parcela=30 AND vl_saldo=0 AND tp_status='CANCELADA') AND EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=can AND vl_saldo_devedor=0)),false) THEN RAISE EXCEPTION 'TESTE 45 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 45 OK - Cancelamento elimina saldo e preserva titulo';
    SELECT array_agg(cd_conta_receber ORDER BY cd_conta_receber) INTO ids FROM revenda.vw_conta_receber_saldo WHERE cd_venda IN (current_setting('teste.venda_vencida')::bigint,current_setting('teste.venda_aut_ven')::bigint);
    BEGIN
        PERFORM revenda.fn_renegociar_cliente(a,ven,d,ARRAY[ids[1],ids[1]],gen_random_uuid(),'Repetido',2,'MENSAL',d+30);
        RAISE EXCEPTION 'TESTE 46 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 46 OK - Renegociacao rejeita titulo repetido'; END;
    BEGIN
        PERFORM revenda.fn_renegociar_cliente(a,liv,d,ids,gen_random_uuid(),'Outro cliente',2,'MENSAL',d+30);
        RAISE EXCEPTION 'TESTE 47 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 47 OK - Renegociacao rejeita titulo de outro cliente'; END;
    r:=revenda.fn_renegociar_cliente(a,ven,d,ids,gen_random_uuid(),'Acordo',2,'MENSAL',d+10,p_desconto=>10,p_acrescimo=>5);
    PERFORM set_config('teste.reneg',r::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.renegociacao_cliente WHERE cd_renegociacao=r AND vl_divida_original=120 AND vl_desconto=10 AND vl_acrescimo=5 AND vl_total=115) AND (SELECT count(*) FROM revenda.renegociacao_cliente_item WHERE cd_renegociacao=r)=2),false) THEN RAISE EXCEPTION 'TESTE 48 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 48 OK - Renegociacao consolida dividas de duas vendas';
    IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=ANY(ids) AND (tp_status<>'RENEGOCIADA' OR vl_saldo<>0)) AND (SELECT count(*) FROM revenda.vw_conta_receber_saldo WHERE cd_renegociacao=r AND vl_parcela=57.50 AND vl_saldo=57.50)=2),false) THEN RAISE EXCEPTION 'TESTE 49 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 49 OK - Titulos originais preservados e novas parcelas fecham valor';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=ven AND vl_saldo_devedor=126 AND vl_vencido=0 AND NOT sn_inadimplente)),false) THEN RAISE EXCEPTION 'TESTE 50 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 50 OK - Credito nao duplica divida renegociada';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_venda_financeiro WHERE cd_venda=current_setting('teste.venda_vencida')::bigint AND tp_financeiro='RENEGOCIADA' AND vl_renegociado=100 AND vl_recebido=0)),false) THEN RAISE EXCEPTION 'TESTE 51 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 51 OK - Venda original sinaliza renegociacao e nao recebimento';
    BEGIN
        PERFORM revenda.fn_renegociar_cliente(a,ven,d,ids,gen_random_uuid(),'Repetida',2,'MENSAL',d+30);
        RAISE EXCEPTION 'TESTE 52 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 52 OK - Titulo renegociado nao pode ser reaproveitado'; END;
    BEGIN
        PERFORM revenda.fn_cancelar_venda(a,current_setting('teste.venda_vencida')::bigint,'Indevido');
        RAISE EXCEPTION 'TESTE 53 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 53 OK - Venda com divida renegociada nao cancela'; END;
    SELECT array_agg(cd_conta_receber ORDER BY cd_conta_receber) INTO ids FROM revenda.vw_conta_receber_saldo WHERE cd_renegociacao=r;
    r:=revenda.fn_renegociar_cliente(a,ven,d,ids,gen_random_uuid(),'Novo acordo',1,'MENSAL',d+20);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=ven AND vl_saldo_devedor=126) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_renegociacao=r AND vl_saldo=115)),false) THEN RAISE EXCEPTION 'TESTE 54 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 54 OK - Renegociacao sucessiva conserva saldo sem duplicar';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_cobranca WHERE cd_cliente=ven AND vl_saldo=115) AND NOT EXISTS(SELECT 1 FROM revenda.vw_conta_receber_cobranca WHERE vl_saldo<=0)),false) THEN RAISE EXCEPTION 'TESTE 55 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 55 OK - Cobranca lista apenas titulos abertos do cliente';
    BEGIN
        INSERT INTO revenda.conta_receber(cd_empresa,cd_cliente,nr_parcela,tp_parcela,dt_emissao,dt_vencimento,vl_parcela) VALUES(a,ven,1,'PARCELA',d,d,1);
        RAISE EXCEPTION 'TESTE 56 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 56 OK - Insercao direta de titulo bloqueada inclusive ADMIN'; END;
    BEGIN
        PERFORM revenda_privado.fn_registrar_venda_comercial_008(a,liv,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 57 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 57 OK - ADMIN nao usa RPC comercial privada para burlar credito'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000083',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000083","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=ven AND vl_saldo_devedor=126) AND EXISTS(SELECT 1 FROM revenda.credito_autorizacao WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 58 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 58 OK - CONSULTA visualiza saldo e autorizacoes';
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',10)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
        RAISE EXCEPTION 'TESTE 59 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 59 OK - CONSULTA nao registra vendas'; END;
    BEGIN
        PERFORM revenda.fn_autorizar_credito_venda(a,liv,gen_random_uuid(),10,'Indevido');
        RAISE EXCEPTION 'TESTE 60 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 60 OK - CONSULTA nao autoriza credito'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000084',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000084","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.credito_autorizacao WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.venda_plano WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.conta_receber WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.renegociacao_cliente WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.renegociacao_cliente_item WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_venda_financeiro WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_conta_receber_cobranca WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_credito_autorizacao_disponivel WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 61 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 61 OK - Isolamento multiempresa nas cinco tabelas e cinco views';
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',10)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
        RAISE EXCEPTION 'TESTE 62 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 62 OK - RPC bloqueia empresa alheia'; END;
END;
$$;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$
BEGIN
    BEGIN
        PERFORM 1 FROM revenda.vw_conta_receber_saldo;
        RAISE EXCEPTION 'TESTE 63 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 63 OK - Anonimo nao consulta recebiveis'; END;
    BEGIN
        PERFORM revenda.fn_autorizar_credito_venda(1,1,gen_random_uuid(),10,'Anonimo');
        RAISE EXCEPTION 'TESTE 64 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 64 OK - Anonimo nao invoca RPC'; END;
END;
$$;
RESET ROLE;
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; v2 bigint; r bigint; aut bigint; op uuid; ids bigint[]; saldo numeric; n0 bigint;

BEGIN
    BEGIN
        UPDATE revenda.conta_receber SET vl_parcela=vl_parcela+0.01 WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 65 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 65 OK - Trigger impede alteracao do principal inclusive postgres'; END;
    BEGIN
        DELETE FROM revenda.renegociacao_cliente_item WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 66 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 66 OK - Trigger impede exclusao do historico inclusive postgres'; END;
    IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.venda v LEFT JOIN revenda.venda_plano p ON p.cd_empresa=v.cd_empresa AND p.cd_venda=v.cd_venda WHERE v.cd_empresa=a AND (p.cd_venda_plano IS NULL OR v.vl_total<>(SELECT coalesce(sum(c.vl_parcela),0) FROM revenda.conta_receber c WHERE c.cd_empresa=p.cd_empresa AND c.cd_venda_plano=p.cd_venda_plano))) AND NOT EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 67 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 67 OK - Todos os planos concilam e nenhum recebimento foi presumido';
END;
$$;
-- Fixture administrativa de autorizacao expirada, sem aguardar 24h.
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    op uuid:=gen_random_uuid(); aut bigint;
BEGIN
    INSERT INTO revenda.credito_autorizacao(cd_empresa,cd_cliente,cd_operacao_venda,vl_venda_maximo,vl_exposicao_maxima,
        vl_vencido_maximo,ds_motivo,cd_usuario_autorizacao,dt_autorizacao,dt_validade)
    VALUES(a,lim,op,20,140,0,'Fixture expirada','00000000-0000-4000-8000-000000000081',
        clock_timestamp()-interval '2 days',clock_timestamp()-interval '1 day')
    RETURNING cd_credito_autorizacao INTO aut;
    PERFORM set_config('teste.op_expirado',op::text,true);
    PERFORM set_config('teste.aut_expirado',aut::text,true);
END;
$$;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000082',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000082","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    lim bigint:=current_setting('teste.cli_lim')::bigint; liv bigint:=current_setting('teste.cli_livre')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint;
BEGIN
    itens:=jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',20));
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',itens,current_setting('teste.op_expirado')::uuid,
            p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_autorizacao=>current_setting('teste.aut_expirado')::bigint);
        RAISE EXCEPTION 'TESTE 68 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 68 OK - Autorizacao expirada bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda(a,lim,d,'PARCELADO',itens,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 69 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 69 OK - RPC anterior tambem respeita limite'; END;
    v:=revenda.fn_registrar_venda(a,liv,d,'PARCELADO',itens,gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=1 AND vl_saldo=20 AND dt_vencimento=d+30)
        THEN RAISE EXCEPTION 'TESTE 70 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 70 OK - RPC anterior gera plano padrao sem presumir recebimento';
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,liv,d,'PARCELADO',itens,gen_random_uuid(),
            p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_pc_juros=>-1);
        RAISE EXCEPTION 'TESTE 71 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 71 OK - Taxa negativa bloqueada'; END;
END;
$$;
RESET ROLE;
SELECT 'APROVADO' AS resultado,71 AS qt_testes_aprovados,'CONTAS A RECEBER E CREDITO VALIDADOS' AS mensagem;
ROLLBACK;
