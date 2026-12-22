/* MINHA REVENDA - Teste 011: Recebimentos de clientes.
 DEV como postgres em uma unica sessao. Em erro interromper e executar ROLLBACK.
 Dados ficticios revertidos; sequences podem avancar. */
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000091','authenticated','authenticated','pgcliente-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000092','authenticated','authenticated','pgcliente-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000093','authenticated','authenticated','pgcliente-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000094','authenticated','authenticated','pgcliente-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000091','ADMIN PAGCLIENTE A'),
 ('00000000-0000-4000-8000-000000000092','OPERADOR PAGCLIENTE A'),
 ('00000000-0000-4000-8000-000000000093','CONSULTA PAGCLIENTE A'),
 ('00000000-0000-4000-8000-000000000094','ADMIN PAGCLIENTE B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA PAGCLIENTE A'),('EMPRESA PAGCLIENTE B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA PAGCLIENTE A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA PAGCLIENTE B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000091',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000092',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000093',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000094',current_setting('teste.empresa_b')::bigint,'ADMIN');

INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES
 (current_setting('teste.empresa_a')::bigint,'CLIENTE PG LIVRE'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE PG LIM'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE PG ZERO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE PG VENCIDO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE PG CANCELAR'),
 (current_setting('teste.empresa_b')::bigint,'CLIENTE PG B');
SELECT set_config('teste.cli_livre',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE PG LIVRE';
SELECT set_config('teste.cli_lim',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE PG LIM';
SELECT set_config('teste.cli_zero',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE PG ZERO';
SELECT set_config('teste.cli_vencido',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE PG VENCIDO';
SELECT set_config('teste.cli_cancelar',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE PG CANCELAR';
SELECT set_config('teste.cli_b',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE PG B';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO PG A' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO PG B' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod_a',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO PG A';
SELECT set_config('teste.prod_b',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO PG B';

INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta) VALUES
 (current_setting('teste.empresa_a')::bigint,'CAIXA PG A','DINHEIRO'),
 (current_setting('teste.empresa_a')::bigint,'BANCO PG A','BANCO'),
 (current_setting('teste.empresa_b')::bigint,'BANCO PG B','BANCO');
SELECT set_config('teste.cash',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='CAIXA PG A';
SELECT set_config('teste.bank',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='BANCO PG A';
SELECT set_config('teste.bank_b',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='BANCO PG B';
SELECT set_config('teste.pix',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='PIX';
SELECT set_config('teste.din',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='DINHEIRO';
SELECT set_config('teste.card',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='CARTAO_CREDITO';
SELECT set_config('teste.pix_b',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND tp_forma_pagamento='PIX';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000091',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000091","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    UPDATE revenda.cliente SET vl_limite_credito=100 WHERE cd_cliente=lim;
    UPDATE revenda.forma_pagamento SET pc_taxa_referencia=2.5,qt_dias_liquidacao=30 WHERE cd_forma_pagamento=card;
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'SALDO_INICIAL',10,d-1,gen_random_uuid(),'Inicial',50);
    IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca)=0 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=0),false) THEN RAISE EXCEPTION 'TESTE 01 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Contas iniciam sem recebimento presumido';
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000092',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000092","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    v:=revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',100)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_qt_parcelas=>2);
    PERFORM set_config('teste.v',v::text,true);
    SELECT cd_conta_receber INTO t1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=1;
    SELECT cd_conta_receber INTO t2 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=2;
    PERFORM set_config('teste.t1',t1::text,true);
    PERFORM set_config('teste.t2',t2::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=100) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1 AND vl_saldo=50) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t2 AND vl_saldo=50)),false) THEN RAISE EXCEPTION 'TESTE 02 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Venda a prazo nao presume recebimento';
    op:=gen_random_uuid(); itens:=jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',30,'vl_acrescimo',3,'vl_desconto',1)); formas:=jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',20),jsonb_build_object('cd_forma_pagamento',card,'cd_conta_financeira',ba,'vl_recebido',12));
    r:=revenda.fn_registrar_recebimento_cliente(a,lim,d,itens,formas,op);
    PERFORM set_config('teste.r1',r::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1 AND vl_baixado=30 AND vl_recebido=32 AND vl_acrescimo_recebido=3 AND vl_desconto_concedido=1 AND vl_saldo=20 AND tp_status='PARCIAL')),false) THEN RAISE EXCEPTION 'TESTE 03 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 03 OK - Recebimento parcial com acrescimo e desconto';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=70) AND EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_credito_disponivel=30)),false) THEN RAISE EXCEPTION 'TESTE 04 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 04 OK - Limite liberado pelo principal e nao pelo dinheiro';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_recebimento_cliente_resumo WHERE cd_recebimento=r AND vl_recebido=32 AND vl_liquidado=20 AND vl_pendente_liquidacao=12 AND tp_status='PARCIAL')),false) THEN RAISE EXCEPTION 'TESTE 05 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 05 OK - Duas formas recebidas e somente PIX liquidado';
    SELECT cd_recebimento_forma INTO f FROM revenda.recebimento_forma WHERE cd_recebimento=r AND cd_forma_pagamento=card;
    PERFORM set_config('teste.f_card',f::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_recebimento_forma_liquidacao WHERE cd_recebimento_forma=f AND vl_taxa_prevista=0.30 AND dt_prevista=d+30 AND tp_liquidacao='PENDENTE' AND cd_caixa_movimento IS NULL)),false) THEN RAISE EXCEPTION 'TESTE 06 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 06 OK - Taxa e prazo de cartao previstos';
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',1)),op);
        RAISE EXCEPTION 'TESTE 07 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 07 OK - Operacao repetida nao duplica baixa'; END;
    BEGIN
        PERFORM revenda.fn_liquidar_recebimento_cliente(a,f,gen_random_uuid(),d,0.50);
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 08 OK - Operador nao confirma liquidacao posterior'; END;
    BEGIN
        PERFORM revenda.fn_estornar_recebimento_cliente(a,r,gen_random_uuid(),d,'Estorno teste');
        RAISE EXCEPTION 'TESTE 09 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 09 OK - Operador nao estorna'; END;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',21,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',21)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 10 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 10 OK - Baixa superior ao saldo bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0),jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',2)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 11 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 11 OK - Titulo repetido bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',0.001,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',0.001)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 12 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 12 OK - Valor fracionario bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pixb,'cd_conta_financeira',ba,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 13 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 13 OK - Forma de outra empresa bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',bb,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 14 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 14 OK - Conta de outra empresa bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,liv,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 15 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 15 OK - Recebimento de titulo de outro cliente bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d-1,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 16 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 16 OK - Data anterior a venda bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d+1,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 17 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 17 OK - Data futura de recebimento bloqueada'; END;
    SELECT count(*) INTO n0 FROM revenda.recebimento_cliente WHERE cd_empresa=a;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',10,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',9)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 18 OK - Soma das formas divergente bloqueia recebimento'; END;
    IF NOT coalesce(((SELECT count(*) FROM revenda.recebimento_cliente WHERE cd_empresa=a)=n0 AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1 AND vl_saldo=20)),false) THEN RAISE EXCEPTION 'TESTE 19 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 19 OK - Divergencia reverte toda operacao';
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',card,'cd_conta_financeira',ba,'vl_recebido',1, 'sn_liquidar_agora',true)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 20 OK - Liquidacao imediata nao aceita data prevista futura'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000091',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000091","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    r:=current_setting('teste.r1')::bigint;
    f:=current_setting('teste.f_card')::bigint;
    IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=20),false) THEN RAISE EXCEPTION 'TESTE 21 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 21 OK - Caixa nao contem valor de cartao pendente';
    l:=revenda.fn_liquidar_recebimento_cliente(a,f,gen_random_uuid(),d,0.50);
    PERFORM set_config('teste.liq',l::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.recebimento_liquidacao WHERE cd_recebimento_liquidacao=l AND vl_bruto=12 AND vl_taxa=0.50 AND vl_liquido=11.50) AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=31.5),false) THEN RAISE EXCEPTION 'TESTE 22 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 22 OK - Liquidacao posterior registra taxa efetiva e liquido';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=70)),false) THEN RAISE EXCEPTION 'TESTE 23 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 23 OK - Liquidacao nao altera saldo do cliente';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_recebimento_cliente_resumo WHERE cd_recebimento=r AND tp_status='LIQUIDADO' AND vl_liquidado=31.50 AND vl_taxas=0.50 AND vl_pendente_liquidacao=0)),false) THEN RAISE EXCEPTION 'TESTE 24 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 24 OK - Recebimento integralmente liquidado';
    BEGIN
        PERFORM revenda.fn_liquidar_recebimento_cliente(a,f,gen_random_uuid(),d,0.50);
        RAISE EXCEPTION 'TESTE 25 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 25 OK - Segunda liquidacao bloqueada'; END;
    SELECT m.cd_operacao INTO op FROM revenda.recebimento_liquidacao lq JOIN revenda.caixa_movimento m ON m.cd_empresa=lq.cd_empresa AND m.cd_caixa_movimento=lq.cd_caixa_movimento WHERE lq.cd_recebimento_liquidacao=l;
    BEGIN
        PERFORM revenda.fn_estornar_operacao_caixa(a,op,gen_random_uuid(),d,'Indevido');
        RAISE EXCEPTION 'TESTE 26 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 26 OK - Estorno generico de caixa nao burla recebimento'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000092',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000092","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    t1:=current_setting('teste.t1')::bigint;
    t2:=current_setting('teste.t2')::bigint;
    r:=revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',20,'vl_acrescimo',0,'vl_desconto',0),jsonb_build_object('cd_conta_receber',t2,'vl_baixa',10,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',din,'cd_conta_financeira',ca,'vl_recebido',15),jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',15)),gen_random_uuid());
    PERFORM set_config('teste.r2',r::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1 AND tp_status='QUITADA' AND vl_baixado=50 AND vl_recebido=52) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t2 AND vl_saldo=40) AND EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=40)),false) THEN RAISE EXCEPTION 'TESTE 27 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 27 OK - Baixa de varias parcelas com duas formas';
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 28 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 28 OK - Titulo quitado nao recebe novamente'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000091',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000091","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    t1:=current_setting('teste.t1')::bigint;
    t2:=current_setting('teste.t2')::bigint;
    r:=current_setting('teste.r2')::bigint;
    v:=current_setting('teste.v')::bigint;
    IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca)=15 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=46.5),false) THEN RAISE EXCEPTION 'TESTE 29 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 29 OK - Saldos separados em dinheiro e banco';
    BEGIN
        PERFORM revenda.fn_corrigir_recebimento_cliente(a,r,gen_random_uuid(),gen_random_uuid(),d,'Correcao parcial',jsonb_build_array(jsonb_build_object('cd_conta_receber',t2,'vl_baixa',11,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',11)));
        RAISE EXCEPTION 'TESTE 30 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 30 OK - Correcao maior que recebimento original bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_corrigir_recebimento_cliente(a,r,gen_random_uuid(),gen_random_uuid(),d,'Correcao parcial',jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',10,'vl_acrescimo',0,'vl_desconto',0),jsonb_build_object('cd_conta_receber',t2,'vl_baixa',10,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',19)));
        RAISE EXCEPTION 'TESTE 31 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 31 OK - Falha na regravacao reverte o estorno original'; END;
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=40) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_estorno WHERE cd_recebimento=r) AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=46.5),false) THEN RAISE EXCEPTION 'TESTE 32 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 32 OK - Recebimento anterior preservado apos falha de correcao';
    r2:=revenda.fn_corrigir_recebimento_cliente(a,r,gen_random_uuid(),gen_random_uuid(),d,'Correcao parcial',jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',10,'vl_acrescimo',0,'vl_desconto',0),jsonb_build_object('cd_conta_receber',t2,'vl_baixa',10,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',din,'cd_conta_financeira',ca,'vl_recebido',10),jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',10)));
    PERFORM set_config('teste.r_corr',r2::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=50) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1 AND vl_saldo=10) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t2 AND vl_saldo=40) AND EXISTS(SELECT 1 FROM revenda.recebimento_correcao c JOIN revenda.recebimento_estorno e ON e.cd_empresa=c.cd_empresa AND e.cd_recebimento_estorno=c.cd_recebimento_estorno WHERE e.cd_recebimento=r AND c.cd_recebimento_novo=r2)),false) THEN RAISE EXCEPTION 'TESTE 33 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 33 OK - Correcao parcial libera historico e grava remanescente';
    IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca)=10 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=41.5),false) THEN RAISE EXCEPTION 'TESTE 34 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 34 OK - Correcao parcial concilia caixa sem duplicar';
    r:=current_setting('teste.r1')::bigint; e:=revenda.fn_estornar_recebimento_cliente(a,r,gen_random_uuid(),d,'Estorno teste');
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=80) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1 AND vl_saldo=40) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t2 AND vl_saldo=40)),false) THEN RAISE EXCEPTION 'TESTE 35 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 35 OK - Estorno integral de baixa parcial reabre apenas seu principal';
    IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca)=10 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=10 AND (SELECT count(*) FROM revenda.recebimento_estorno_item WHERE cd_recebimento_estorno=e)=2),false) THEN RAISE EXCEPTION 'TESTE 36 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 36 OK - Estorno reverte liquido real e todas formas liquidadas';
    BEGIN
        PERFORM revenda.fn_estornar_recebimento_cliente(a,r,gen_random_uuid(),d,'Estorno teste');
        RAISE EXCEPTION 'TESTE 37 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 37 OK - Segundo estorno bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_cancelar_venda(a,v,'Indevido');
        RAISE EXCEPTION 'TESTE 38 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 38 OK - Venda com recebimento ativo nao cancela'; END;
    r:=current_setting('teste.r_corr')::bigint; PERFORM revenda.fn_estornar_recebimento_cliente(a,r,gen_random_uuid(),d,'Estorno teste');
    PERFORM revenda.fn_cancelar_venda(a,v,'Desistencia');
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=0) AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca)=0 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=0 AND NOT EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND (vl_saldo<>0 OR tp_status<>'CANCELADA'))),false) THEN RAISE EXCEPTION 'TESTE 39 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 39 OK - Venda cancela apos estornos e libera credito';
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 40 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 40 OK - Titulo cancelado nao recebe'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000092',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000092","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',150)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30,p_entrada=>50);
        RAISE EXCEPTION 'TESTE 41 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 41 OK - Entrada apenas prevista nao reduz exposicao'; END;
    SELECT count(*) INTO n0 FROM revenda.venda WHERE cd_empresa=a;
    BEGIN
        PERFORM revenda.fn_registrar_venda_com_recebimento(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',150)),gen_random_uuid(),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',49)),gen_random_uuid(),p_entrada=>50,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
        RAISE EXCEPTION 'TESTE 42 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 42 OK - Venda com entrada divergente reverte venda e recebimento'; END;
    IF NOT coalesce(((SELECT count(*) FROM revenda.venda WHERE cd_empresa=a)=n0 AND EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=0)),false) THEN RAISE EXCEPTION 'TESTE 43 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 43 OK - Falha atomica nao deixa venda ficticia';
    v:=revenda.fn_registrar_venda_com_recebimento(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',150)),gen_random_uuid(),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',50)),gen_random_uuid(),p_entrada=>50,p_qt_parcelas=>2,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
    PERFORM set_config('teste.v_atomic',v::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=lim AND vl_saldo_devedor=100) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND tp_parcela='ENTRADA' AND tp_status='QUITADA' AND vl_recebido=50)),false) THEN RAISE EXCEPTION 'TESTE 44 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 44 OK - Entrada paga atomicamente permite saldo exato no limite';
    BEGIN
        PERFORM revenda.fn_registrar_venda_financeira(a,lim,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',1)),gen_random_uuid(),p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
        RAISE EXCEPTION 'TESTE 45 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 45 OK - Nova venda a prazo acima do limite bloqueada'; END;
    v:=revenda.fn_registrar_venda_com_recebimento(a,NULL,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',10)),gen_random_uuid(),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',din,'cd_conta_financeira',ca,'vl_recebido',10)),gen_random_uuid());
    PERFORM set_config('teste.v_anon_pg',v::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_venda_financeiro WHERE cd_venda=v AND cd_cliente IS NULL AND vl_saldo=0 AND vl_recebido=10 AND tp_financeiro='QUITADA')),false) THEN RAISE EXCEPTION 'TESTE 46 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 46 OK - Venda a vista anonima com recebimento atomico';
    SELECT cd_conta_receber INTO t1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v;
    v:=revenda.fn_registrar_venda_financeira(a,NULL,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',20)),gen_random_uuid());
    SELECT cd_conta_receber INTO t2 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,NULL,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0),jsonb_build_object('cd_conta_receber',t2,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',din,'cd_conta_financeira',ca,'vl_recebido',2)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 47 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 47 OK - Recebimento nao mistura vendas anonimas'; END;
    v:=revenda.fn_registrar_venda_financeira(a,liv,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',40)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
    SELECT cd_conta_receber INTO t1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v;
    PERFORM set_config('teste.t_pending',t1::text,true);
    r:=revenda.fn_registrar_recebimento_cliente(a,liv,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',40,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',card,'cd_conta_financeira',ba,'vl_recebido',40)),gen_random_uuid());
    PERFORM set_config('teste.r_pending',r::text,true);
    SELECT cd_recebimento_forma INTO f FROM revenda.recebimento_forma WHERE cd_recebimento=r;
    PERFORM set_config('teste.f_pending',f::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1 AND tp_status='QUITADA') AND EXISTS(SELECT 1 FROM revenda.vw_recebimento_cliente_resumo WHERE cd_recebimento=r AND tp_status='PENDENTE' AND vl_pendente_liquidacao=40 AND vl_liquidado=0)),false) THEN RAISE EXCEPTION 'TESTE 48 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 48 OK - Cartao pendente quita cliente sem caixa';
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000091',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000091","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    r:=current_setting('teste.r_pending')::bigint;
    f:=current_setting('teste.f_pending')::bigint;
    t1:=current_setting('teste.t_pending')::bigint;
    e:=revenda.fn_estornar_recebimento_cliente(a,r,gen_random_uuid(),d,'Estorno teste');
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1 AND vl_saldo=40) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_estorno_item WHERE cd_recebimento_estorno=e) AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=50 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca)=10),false) THEN RAISE EXCEPTION 'TESTE 49 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 49 OK - Estorno pendente nao gera estorno de caixa';
    BEGIN
        PERFORM revenda.fn_liquidar_recebimento_cliente(a,f,gen_random_uuid(),d,0.50);
        RAISE EXCEPTION 'TESTE 50 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 50 OK - Forma de recebimento estornado nao liquida'; END;
    v:=revenda.fn_registrar_venda_financeira(a,ven,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',100)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
    PERFORM set_config('teste.v_ren',v::text,true);
    SELECT cd_conta_receber INTO t1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v;
    PERFORM set_config('teste.t_ren',t1::text,true);
    r:=revenda.fn_registrar_recebimento_cliente(a,ven,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',30,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',30)),gen_random_uuid());
    PERFORM set_config('teste.r_ren',r::text,true);
    ren:=revenda.fn_renegociar_cliente(a,ven,d,ARRAY[t1],gen_random_uuid(),'Acordo de saldo',2,'MENSAL',d+30);
    PERFORM set_config('teste.ren',ren::text,true);
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.renegociacao_cliente WHERE cd_renegociacao=ren AND vl_divida_original=70 AND vl_total=70) AND EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=ven AND vl_saldo_devedor=70)),false) THEN RAISE EXCEPTION 'TESTE 51 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 51 OK - Renegociacao usa apenas principal em aberto';
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_venda_financeiro WHERE cd_venda=v AND vl_recebido=30 AND vl_renegociado=70 AND vl_saldo=0 AND tp_financeiro='RENEGOCIADA')),false) THEN RAISE EXCEPTION 'TESTE 52 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 52 OK - Historico da venda separa recebido de renegociado';
    BEGIN
        PERFORM revenda.fn_estornar_recebimento_cliente(a,r,gen_random_uuid(),d,'Estorno teste');
        RAISE EXCEPTION 'TESTE 53 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 53 OK - Estorno de recebimento cuja divida foi renegociada bloqueado'; END;
    SELECT cd_conta_receber INTO t2 FROM revenda.conta_receber WHERE cd_renegociacao=ren AND nr_parcela=1;
    r2:=revenda.fn_registrar_recebimento_cliente(a,ven,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t2,'vl_baixa',35,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',35)),gen_random_uuid());
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_cliente_credito WHERE cd_cliente=ven AND vl_saldo_devedor=35) AND EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t2 AND vl_saldo=0)),false) THEN RAISE EXCEPTION 'TESTE 54 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 54 OK - Recebimento de parcela renegociada libera credito';
    IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=115 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca)=10 AND NOT EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a AND tp_movimento='DESPESA_AVULSA')),false) THEN RAISE EXCEPTION 'TESTE 55 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 55 OK - Movimentos efetivos independem de despesa avulsa';
    BEGIN
        INSERT INTO revenda.recebimento_cliente(cd_empresa,cd_operacao,dt_recebimento,vl_baixa,vl_acrescimo,vl_desconto,cd_usuario_cadastro) VALUES(a,gen_random_uuid(),d,1,0,0,auth.uid());
        RAISE EXCEPTION 'TESTE 56 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 56 OK - Insercao direta em recebimento bloqueada'; END;
    BEGIN
        PERFORM revenda_privado.fn_registrar_venda_financeira_009(a,lim,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 57 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 57 OK - Nucleo privado nao permite simular entrada paga'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000093',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000093","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_recebimento_cliente_resumo WHERE cd_empresa=a AND tp_status='LIQUIDADO') AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=115),false) THEN RAISE EXCEPTION 'TESTE 58 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 58 OK - CONSULTA visualiza recebimentos e saldos';
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 59 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 59 OK - CONSULTA nao recebe'; END;
    BEGIN
        PERFORM revenda.fn_liquidar_recebimento_cliente(a,1,gen_random_uuid(),d,0.50);
        RAISE EXCEPTION 'TESTE 60 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 60 OK - CONSULTA nao liquida'; END;
END;
$$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000094',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000094","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    liv bigint:=current_setting('teste.cli_livre')::bigint; lim bigint:=current_setting('teste.cli_lim')::bigint;
    zer bigint:=current_setting('teste.cli_zero')::bigint; ven bigint:=current_setting('teste.cli_vencido')::bigint;
    can bigint:=current_setting('teste.cli_cancelar')::bigint; cb bigint:=current_setting('teste.cli_b')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.recebimento_cliente WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_cliente_item WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_forma WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_liquidacao WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_estorno WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_estorno_item WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_correcao WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_recebimento_forma_liquidacao WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_recebimento_cliente_resumo WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 61 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 61 OK - Isolamento das sete tabelas e duas views';
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_cliente(a,lim,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',1,'vl_baixa',1,'vl_acrescimo',0,'vl_desconto',0)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 62 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 62 OK - RPC de recebimento bloqueia outra empresa'; END;
END;
$$;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$
BEGIN
    BEGIN
        PERFORM 1 FROM revenda.vw_recebimento_cliente_resumo;
        RAISE EXCEPTION 'TESTE 63 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 63 OK - Anonimo nao consulta recebimentos'; END;
    BEGIN
        PERFORM revenda.fn_estornar_recebimento_cliente(1,1,gen_random_uuid(),current_date,'Anonimo');
        RAISE EXCEPTION 'TESTE 64 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 64 OK - Anonimo nao executa RPC'; END;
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
    ca bigint:=current_setting('teste.cash')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    din bigint:=current_setting('teste.din')::bigint; card bigint:=current_setting('teste.card')::bigint;
    pixb bigint:=current_setting('teste.pix_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; t1 bigint;t2 bigint; r bigint; r2 bigint; f bigint; l bigint; e bigint; ren bigint; n0 bigint;
    op uuid; op2 uuid; itens jsonb; formas jsonb; saldo numeric;
BEGIN
    BEGIN
        UPDATE revenda.recebimento_cliente_item SET vl_baixa=vl_baixa+0.01 WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 65 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 65 OK - Historico de baixa imutavel inclusive postgres'; END;
    BEGIN
        DELETE FROM revenda.recebimento_liquidacao WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 66 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 66 OK - Historico de liquidacao imutavel inclusive postgres'; END;
    IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.recebimento_liquidacao l JOIN revenda.caixa_movimento m ON m.cd_empresa=l.cd_empresa AND m.cd_caixa_movimento=l.cd_caixa_movimento WHERE l.cd_empresa=a AND (l.vl_liquido<>m.vl_movimento OR m.tp_movimento<>'RECEBIMENTO_CLIENTE'))),false) THEN RAISE EXCEPTION 'TESTE 67 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 67 OK - Caixa de liquidacao concilia com valores liquidos';
    IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND (vl_saldo<0 OR vl_baixado>vl_parcela)) AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_cliente r WHERE r.cd_empresa=a AND r.vl_recebido<>(SELECT coalesce(sum(f.vl_recebido),0) FROM revenda.recebimento_forma f WHERE f.cd_empresa=r.cd_empresa AND f.cd_recebimento=r.cd_recebimento))),false) THEN RAISE EXCEPTION 'TESTE 68 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 68 OK - Nenhum saldo devedor negativo e todas formas conciliadas';
END;
$$;
SELECT 'APROVADO' AS resultado,68 AS qt_testes_aprovados,'RECEBIMENTOS DE CLIENTES VALIDADOS' AS mensagem;
ROLLBACK;
