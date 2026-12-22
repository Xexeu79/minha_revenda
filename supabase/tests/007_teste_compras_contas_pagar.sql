/*
 MINHA REVENDA - Teste 007: Compras e contas a pagar
 DEV, como postgres, uma unica sessao. Em erro interrompa e execute ROLLBACK.
 Dados ficticios revertidos; sequences podem avancar.
*/
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000051','authenticated','authenticated','compra-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000052','authenticated','authenticated','compra-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000053','authenticated','authenticated','compra-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000054','authenticated','authenticated','compra-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000051','ADMIN COMPRA A'),
 ('00000000-0000-4000-8000-000000000052','OPERADOR COMPRA A'),
 ('00000000-0000-4000-8000-000000000053','CONSULTA COMPRA A'),
 ('00000000-0000-4000-8000-000000000054','ADMIN COMPRA B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA COMPRA A'),('EMPRESA COMPRA B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA COMPRA A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA COMPRA B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000051',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000052',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000053',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000054',current_setting('teste.empresa_b')::bigint,'ADMIN');
INSERT INTO revenda.fornecedor(cd_empresa,nm_fornecedor) VALUES
 (current_setting('teste.empresa_a')::bigint,'FORN COMPRA A'),
 (current_setting('teste.empresa_a')::bigint,'FORN COMPRA A2'),
 (current_setting('teste.empresa_b')::bigint,'FORN COMPRA B');
SELECT set_config('teste.forn_a',cd_fornecedor::text,true) FROM revenda.fornecedor WHERE nm_fornecedor='FORN COMPRA A';
SELECT set_config('teste.forn_a2',cd_fornecedor::text,true) FROM revenda.fornecedor WHERE nm_fornecedor='FORN COMPRA A2';
SELECT set_config('teste.forn_b',cd_fornecedor::text,true) FROM revenda.fornecedor WHERE nm_fornecedor='FORN COMPRA B';

INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO COMPRA A1' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO COMPRA A2' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO COMPRA B' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod_a1',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO COMPRA A1';
SELECT set_config('teste.prod_a2',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO COMPRA A2';
SELECT set_config('teste.prod_b',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO COMPRA B';
INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta) VALUES
 (current_setting('teste.empresa_a')::bigint,'CONTA COMPRA A','BANCO'),
 (current_setting('teste.empresa_b')::bigint,'CONTA COMPRA B','BANCO');
SELECT set_config('teste.conta_a',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='CONTA COMPRA A';
SELECT set_config('teste.conta_b',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='CONTA COMPRA B';
SELECT set_config('teste.forma_a',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento
WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='PIX';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000052',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000052","role":"authenticated"}',true);

DO $$
DECLARE
    a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
    f bigint:=current_setting('teste.forn_a')::bigint; p1 bigint:=current_setting('teste.prod_a1')::bigint;
    p2 bigint:=current_setting('teste.prod_a2')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; parcelas jsonb; c bigint; ci1 bigint; ci2 bigint; parc1 bigint; parc2 bigint; parc3 bigint;
    op uuid:=gen_random_uuid(); conta bigint:=current_setting('teste.conta_a')::bigint;
    forma bigint:=current_setting('teste.forma_a')::bigint; pag bigint; op_pag uuid:=gen_random_uuid();
BEGIN
    IF auth.uid() IS DISTINCT FROM '00000000-0000-4000-8000-000000000052'::uuid THEN RAISE EXCEPTION 'Identidade incorreta'; END IF;
    itens:=jsonb_build_array(jsonb_build_object('cd_produto',p1,'qt_produto',3,'vl_unitario',100),
                            jsonb_build_object('cd_produto',p2,'qt_produto',2,'vl_unitario',150));
    parcelas:=jsonb_build_array(jsonb_build_object('dt_vencimento',d-10,'vl_parcela',150),
        jsonb_build_object('dt_vencimento',d+2,'vl_parcela',150),
        jsonb_build_object('dt_vencimento',d+32,'vl_parcela',150),
        jsonb_build_object('dt_vencimento',d+62,'vl_parcela',150));
    c:=revenda.fn_registrar_compra(a,f,d-10,itens,parcelas,op,'PERCENTUAL',10,30,30);
    PERFORM set_config('teste.compra',c::text,true);
    IF NOT EXISTS(SELECT 1 FROM revenda.compra WHERE cd_compra=c AND vl_bruto=600 AND vl_desconto=60 AND vl_total=600
        AND nr_pedido IS NULL AND nr_nota_fiscal IS NULL) THEN RAISE EXCEPTION 'TESTE 01 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Operador cadastra compra retroativa, pedido e NF opcionais';
    IF (SELECT count(*) FROM revenda.compra_item WHERE cd_compra=c)<>2 OR
        EXISTS(SELECT 1 FROM revenda.produto_fornecedor WHERE cd_empresa=a AND cd_fornecedor=f) THEN RAISE EXCEPTION 'TESTE 02 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Produto sem vinculo com fornecedor permitido';
    IF (SELECT sum(vl_custo_total) FROM revenda.compra_item WHERE cd_compra=c) IS DISTINCT FROM 570::numeric
        OR (SELECT sum(vl_desconto_rateado) FROM revenda.compra_item WHERE cd_compra=c) IS DISTINCT FROM 60::numeric
        OR (SELECT sum(vl_frete_rateado) FROM revenda.compra_item WHERE cd_compra=c) IS DISTINCT FROM 30::numeric
        THEN RAISE EXCEPTION 'TESTE 03 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 03 OK - Rateio de desconto e frete; juros fora do custo';
    IF (SELECT count(*) FROM revenda.compra_parcela WHERE cd_compra=c)<>4
        OR (SELECT vl_saldo_a_pagar FROM revenda.vw_compra_resumo WHERE cd_compra=c) IS DISTINCT FROM 600::numeric
        OR EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a) THEN RAISE EXCEPTION 'TESTE 04 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 04 OK - Parcelamento sem presumir pagamento ou despesa';

    SELECT cd_compra_item INTO ci1 FROM revenda.compra_item WHERE cd_compra=c AND nr_item=1;
    SELECT cd_compra_item INTO ci2 FROM revenda.compra_item WHERE cd_compra=c AND nr_item=2;
    SELECT cd_compra_parcela INTO parc1 FROM revenda.compra_parcela WHERE cd_compra=c AND nr_parcela=1;
    SELECT cd_compra_parcela INTO parc2 FROM revenda.compra_parcela WHERE cd_compra=c AND nr_parcela=2;
    SELECT cd_compra_parcela INTO parc3 FROM revenda.compra_parcela WHERE cd_compra=c AND nr_parcela=3;
    PERFORM set_config('teste.parc1',parc1::text,true);
    PERFORM set_config('teste.parc2',parc2::text,true);

    IF (SELECT tp_situacao FROM revenda.vw_compra_parcela_saldo WHERE cd_compra_parcela=parc1) IS DISTINCT FROM 'VENCIDA' THEN RAISE EXCEPTION 'TESTE 05 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 05 OK - Identificacao de parcela vencida';
    BEGIN
        PERFORM revenda.fn_registrar_compra(a,f,d-10,itens,parcelas,op,'PERCENTUAL',10,30,30);
        RAISE EXCEPTION 'TESTE 06 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 06 OK - Compra duplicada bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_compra(a,f,d-10,itens,jsonb_build_array(jsonb_build_object('dt_vencimento',d,'vl_parcela',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 07 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 07 OK - Soma de parcelas divergente bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_compra(a,f,d,itens,parcelas,gen_random_uuid(),'PERCENTUAL',101);
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 08 OK - Desconto invalido bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_compra(a,f,d,jsonb_build_array(jsonb_build_object('cd_produto',p1,'qt_produto',1.5,'vl_unitario',100)),parcelas,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 09 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 09 OK - Quantidade fracionaria bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_compra(a,current_setting('teste.forn_b')::bigint,d,itens,parcelas,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 10 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 10 OK - Fornecedor de outra empresa bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_compra(a,f,d,jsonb_build_array(jsonb_build_object('cd_produto',pb,'qt_produto',1,'vl_unitario',100)),parcelas,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 11 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 11 OK - Produto de outra empresa bloqueado'; END;

    PERFORM revenda.fn_registrar_recebimento_compra(a,c,d-1,jsonb_build_array(jsonb_build_object('cd_compra_item',ci1,'qt_recebida',1)),gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_compra_item_recebimento WHERE cd_compra_item=ci1 AND qt_recebida=1 AND qt_pendente=2 AND vl_custo_recebido=95)
        OR (SELECT tp_recebimento FROM revenda.vw_compra_resumo WHERE cd_compra=c) IS DISTINCT FROM 'RECEBIDA_PARCIAL'
        THEN RAISE EXCEPTION 'TESTE 12 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 12 OK - Recebimento parcial independente do pagamento';
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_compra(a,c,d,jsonb_build_array(jsonb_build_object('cd_compra_item',ci1,'qt_recebida',3)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 13 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 13 OK - Recebimento acima da quantidade bloqueado'; END;
    PERFORM revenda.fn_registrar_recebimento_compra(a,c,d,jsonb_build_array(jsonb_build_object('cd_compra_item',ci1,'qt_recebida',2),
        jsonb_build_object('cd_compra_item',ci2,'qt_recebida',2)),gen_random_uuid());
    IF (SELECT tp_recebimento FROM revenda.vw_compra_resumo WHERE cd_compra=c) IS DISTINCT FROM 'RECEBIDA'
        OR (SELECT sum(vl_custo_recebido) FROM revenda.compra_recebimento_item WHERE cd_compra=c) IS DISTINCT FROM 570::numeric
        THEN RAISE EXCEPTION 'TESTE 14 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 14 OK - Recebimentos fecham quantidade e custo';

    PERFORM revenda.fn_registrar_pagamento_fornecedor(a,f,conta,forma,d-10,jsonb_build_array(jsonb_build_object('cd_compra_parcela',parc1,'vl_baixa',150)),gen_random_uuid());
    IF (SELECT tp_situacao FROM revenda.vw_compra_parcela_saldo WHERE cd_compra_parcela=parc1) IS DISTINCT FROM 'PAGA'
        OR (SELECT vl_saldo_a_pagar FROM revenda.vw_compra_resumo WHERE cd_compra=c) IS DISTINCT FROM 450::numeric
        THEN RAISE EXCEPTION 'TESTE 15 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 15 OK - Entrada paga e restante parcelado';

    pag:=revenda.fn_registrar_pagamento_fornecedor(a,f,conta,forma,d,jsonb_build_array(
        jsonb_build_object('cd_compra_parcela',parc2,'vl_baixa',100,'vl_acrescimo',2),
        jsonb_build_object('cd_compra_parcela',parc3,'vl_baixa',50,'vl_desconto',1)),op_pag);
    PERFORM set_config('teste.pagamento',pag::text,true);
    PERFORM set_config('teste.op_pagamento',op_pag::text,true);
    IF (SELECT vl_saldo_a_pagar FROM revenda.vw_compra_resumo WHERE cd_compra=c) IS DISTINCT FROM 300::numeric
        OR (SELECT vl_pagamento FROM revenda.pagamento WHERE cd_pagamento=pag) IS DISTINCT FROM 151::numeric
        OR (SELECT tp_situacao FROM revenda.vw_compra_parcela_saldo WHERE cd_compra_parcela=parc2) IS DISTINCT FROM 'PARCIAL'
        THEN RAISE EXCEPTION 'TESTE 16 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 16 OK - Pagamento parcial de multiplas parcelas com juros e desconto';
    IF (SELECT sum(vl_movimento) FROM revenda.caixa_movimento WHERE cd_empresa=a AND tp_movimento='PAGAMENTO_FORNECEDOR') IS DISTINCT FROM -301::numeric
        OR EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a AND tp_movimento='DESPESA_AVULSA') THEN RAISE EXCEPTION 'TESTE 17 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 17 OK - Caixa integrado sem despesa avulsa';
    BEGIN
        PERFORM revenda.fn_registrar_pagamento_fornecedor(a,f,conta,forma,d,jsonb_build_array(jsonb_build_object('cd_compra_parcela',parc2,'vl_baixa',51)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 18 OK - Baixa superior ao saldo bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_pagamento_fornecedor(a,f,conta,forma,d,jsonb_build_array(
            jsonb_build_object('cd_compra_parcela',parc2,'vl_baixa',1),jsonb_build_object('cd_compra_parcela',parc2,'vl_baixa',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 19 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 19 OK - Parcela duplicada no pagamento bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_pagamento_fornecedor(a,f,conta,forma,d,jsonb_build_array(jsonb_build_object('cd_compra_parcela',parc2,'vl_baixa',1)),op_pag);
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 20 OK - Repeticao da chave de pagamento bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_pagamento_fornecedor(a,current_setting('teste.forn_a2')::bigint,conta,forma,d,
            jsonb_build_array(jsonb_build_object('cd_compra_parcela',parc2,'vl_baixa',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 21 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 21 OK - Parcela de outro fornecedor bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_pagamento_fornecedor(a,f,current_setting('teste.conta_b')::bigint,forma,d,
            jsonb_build_array(jsonb_build_object('cd_compra_parcela',parc2,'vl_baixa',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 22 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 22 OK - Conta de outra empresa bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_estornar_pagamento_fornecedor(a,pag,gen_random_uuid(),d,'Operador');
        RAISE EXCEPTION 'TESTE 23 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 23 OK - Operador nao estorna pagamentos'; END;
    BEGIN
        PERFORM revenda.fn_cancelar_compra(a,c,'Operador');
        RAISE EXCEPTION 'TESTE 24 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 24 OK - Operador nao cancela compras'; END;
    BEGIN
        UPDATE revenda.compra_parcela SET vl_parcela=1 WHERE cd_compra_parcela=parc2;
        RAISE EXCEPTION 'TESTE 25 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 25 OK - Alteracao direta de parcelas bloqueada'; END;
END;
$$;

-- ADMIN A: estornos coordenados com as parcelas e cancelamento protegido.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000051',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000051","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    f bigint:=current_setting('teste.forn_a')::bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
    c bigint:=current_setting('teste.compra')::bigint; pag bigint:=current_setting('teste.pagamento')::bigint;
    conta bigint:=current_setting('teste.conta_a')::bigint; forma bigint:=current_setting('teste.forma_a')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; c2 bigint; parc bigint; pag2 bigint;
    c3 bigint; ci bigint;
BEGIN
    BEGIN
        PERFORM revenda.fn_estornar_operacao_caixa(a,current_setting('teste.op_pagamento')::uuid,gen_random_uuid(),d,'Estorno generico indevido');
        RAISE EXCEPTION 'TESTE 26 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 26 OK - Estorno generico nao permite estornar fornecedor'; END;
    PERFORM revenda.fn_estornar_pagamento_fornecedor(a,pag,gen_random_uuid(),d,'Estorno de fornecedor');
    IF (SELECT vl_saldo_a_pagar FROM revenda.vw_compra_resumo WHERE cd_compra=c) IS DISTINCT FROM 450::numeric
        OR (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=conta) IS DISTINCT FROM -150::numeric
        THEN RAISE EXCEPTION 'TESTE 27 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 27 OK - Estorno reabre parcelas e restaura caixa';
    BEGIN
        PERFORM revenda.fn_estornar_pagamento_fornecedor(a,pag,gen_random_uuid(),d,'Repetido');
        RAISE EXCEPTION 'TESTE 28 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 28 OK - Segundo estorno bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_cancelar_compra(a,c,'Ja recebeu');
        RAISE EXCEPTION 'TESTE 29 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 29 OK - Compra recebida nao pode ser cancelada'; END;

    c2:=revenda.fn_registrar_compra(a,f,d,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'vl_unitario',100)),
        jsonb_build_array(jsonb_build_object('dt_vencimento',d,'vl_parcela',90)),gen_random_uuid(),'REAIS',10);
    SELECT cd_compra_parcela INTO parc FROM revenda.compra_parcela WHERE cd_compra=c2;
    pag2:=revenda.fn_registrar_pagamento_fornecedor(a,f,conta,forma,d,jsonb_build_array(jsonb_build_object('cd_compra_parcela',parc,'vl_baixa',90)),gen_random_uuid());
    IF (SELECT vl_saldo_a_pagar FROM revenda.vw_compra_resumo WHERE cd_compra=c2) IS DISTINCT FROM 0::numeric THEN RAISE EXCEPTION 'TESTE 30 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 30 OK - Compra a vista e desconto em reais';
    BEGIN
        PERFORM revenda.fn_cancelar_compra(a,c2,'Com pagamento');
        RAISE EXCEPTION 'TESTE 31 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 31 OK - Compra paga so cancela apos estorno'; END;
    PERFORM revenda.fn_estornar_pagamento_fornecedor(a,pag2,gen_random_uuid(),d,'Estorno total');
    PERFORM revenda.fn_cancelar_compra(a,c2,'Cancelamento autorizado');
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_compra_resumo WHERE cd_compra=c2 AND tp_recebimento='CANCELADA' AND vl_saldo_a_pagar=0 AND qt_pendente=0)
        OR NOT EXISTS(SELECT 1 FROM revenda.compra_parcela WHERE cd_compra=c2) THEN RAISE EXCEPTION 'TESTE 32 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 32 OK - Cancelamento preserva historico e zera obrigacao';
    BEGIN
        PERFORM revenda.fn_registrar_pagamento_fornecedor(a,f,conta,forma,d,jsonb_build_array(jsonb_build_object('cd_compra_parcela',parc,'vl_baixa',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 33 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 33 OK - Pagamento de compra cancelada bloqueado'; END;

    c3:=revenda.fn_registrar_compra(a,f,d,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',3,'vl_unitario',33.3333)),
        jsonb_build_array(jsonb_build_object('dt_vencimento',d,'vl_parcela',100.01)),gen_random_uuid(),'REAIS',0,0.01);
    SELECT cd_compra_item INTO ci FROM revenda.compra_item WHERE cd_compra=c3;
    PERFORM revenda.fn_registrar_recebimento_compra(a,c3,d,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',1)),gen_random_uuid());
    PERFORM revenda.fn_registrar_recebimento_compra(a,c3,d,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',2)),gen_random_uuid());
    IF (SELECT sum(vl_custo_recebido) FROM revenda.compra_recebimento_item WHERE cd_compra_item=ci) IS DISTINCT FROM 100.01::numeric THEN RAISE EXCEPTION 'TESTE 34 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 34 OK - Entregas parciais fecham os centavos do custo';
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000053',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000053","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    c bigint:=current_setting('teste.compra')::bigint;
BEGIN
    IF (SELECT vl_saldo_a_pagar FROM revenda.vw_compra_resumo WHERE cd_compra=c) IS DISTINCT FROM 450::numeric THEN RAISE EXCEPTION 'TESTE 35 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 35 OK - Consulta visualiza contas a pagar';
    BEGIN
        PERFORM revenda.fn_cancelar_compra(a,c,'Consulta');
        RAISE EXCEPTION 'TESTE 36 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 36 OK - Consulta nao altera compras'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000054',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000054","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    c bigint:=current_setting('teste.compra')::bigint;
BEGIN
    IF EXISTS(SELECT 1 FROM revenda.compra WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.compra_item WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.compra_parcela WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.pagamento WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.pagamento_item WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.compra_recebimento WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.compra_recebimento_item WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.vw_compra_resumo WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.vw_compra_parcela_saldo WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.vw_compra_item_recebimento WHERE cd_empresa=a)
       THEN RAISE EXCEPTION 'TESTE 37 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 37 OK - Isolamento das sete tabelas e tres views';
    BEGIN
        PERFORM revenda.fn_cancelar_compra(a,c,'Outra empresa');
        RAISE EXCEPTION 'TESTE 38 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 38 OK - RPC impede acesso a outra empresa'; END;
END;
$$;

RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$
BEGIN
    BEGIN
        PERFORM 1 FROM revenda.vw_compra_resumo;
        RAISE EXCEPTION 'TESTE 39 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 39 OK - Anonimo nao consulta compras'; END;
    BEGIN
        PERFORM revenda.fn_cancelar_compra(1,1,'Anonimo');
        RAISE EXCEPTION 'TESTE 40 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 40 OK - Anonimo nao invoca RPC'; END;
END;
$$;
RESET ROLE;
DO $$
BEGIN
    BEGIN
        DELETE FROM revenda.compra_item WHERE cd_empresa=current_setting('teste.empresa_a')::bigint;
        RAISE EXCEPTION 'TESTE 41 FALHOU';
    EXCEPTION WHEN insufficient_privilege OR foreign_key_violation THEN RAISE NOTICE 'TESTE 41 OK - Historico nao pode ser excluido'; END;
    BEGIN
        UPDATE revenda.compra_item
SET vl_unitario = vl_unitario + 0.01
WHERE cd_empresa = current_setting('teste.empresa_a')::bigint;
        RAISE EXCEPTION 'TESTE 42 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 42 OK - Trigger impede alteracao do historico'; END;
END;
$$;
SELECT 'APROVADO' AS resultado,42 AS qt_testes_aprovados,'COMPRAS E CONTAS A PAGAR VALIDADAS' AS mensagem;
ROLLBACK;
