/* MINHA REVENDA - Teste 012: Devolucoes e reembolsos.
 DEV como postgres em uma unica sessao. Em erro interrompa e execute ROLLBACK.
 Dados ficticios revertidos; sequences podem avancar. */
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000101','authenticated','authenticated','devolucao-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000102','authenticated','authenticated','devolucao-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000103','authenticated','authenticated','devolucao-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000104','authenticated','authenticated','devolucao-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000101','ADMIN DEVOLUCAO A'),
 ('00000000-0000-4000-8000-000000000102','OPERADOR DEVOLUCAO A'),
 ('00000000-0000-4000-8000-000000000103','CONSULTA DEVOLUCAO A'),
 ('00000000-0000-4000-8000-000000000104','ADMIN DEVOLUCAO B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA DEVOLUCAO A'),('EMPRESA DEVOLUCAO B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA DEVOLUCAO A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA DEVOLUCAO B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000101',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000102',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000103',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000104',current_setting('teste.empresa_b')::bigint,'ADMIN');

INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DEV LIVRE'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DEV LIM'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DEV ZERO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DEV VENCIDO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DEV CANCELAR'),
 (current_setting('teste.empresa_b')::bigint,'CLIENTE DEV B');
SELECT set_config('teste.cli_livre',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DEV LIVRE';
SELECT set_config('teste.cli_lim',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DEV LIM';
SELECT set_config('teste.cli_zero',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DEV ZERO';
SELECT set_config('teste.cli_vencido',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DEV VENCIDO';
SELECT set_config('teste.cli_cancelar',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DEV CANCELAR';
SELECT set_config('teste.cli_b',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DEV B';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO DEV A' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO DEV B' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod_a',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO DEV A';
SELECT set_config('teste.prod_b',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO DEV B';

INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta) VALUES
 (current_setting('teste.empresa_a')::bigint,'CAIXA DEV A','DINHEIRO'),
 (current_setting('teste.empresa_a')::bigint,'BANCO DEV A','BANCO'),
 (current_setting('teste.empresa_b')::bigint,'BANCO DEV B','BANCO');
SELECT set_config('teste.cash',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='CAIXA DEV A';
SELECT set_config('teste.bank',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='BANCO DEV A';
SELECT set_config('teste.bank_b',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='BANCO DEV B';
SELECT set_config('teste.pix',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='PIX';
SELECT set_config('teste.din',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='DINHEIRO';
SELECT set_config('teste.card',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='CARTAO_CREDITO';
SELECT set_config('teste.pix_b',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND tp_forma_pagamento='PIX';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000101',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000101","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
  cli bigint:=current_setting('teste.cli_livre')::bigint; cli2 bigint:=current_setting('teste.cli_lim')::bigint;
  p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
  bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
  pixb bigint:=current_setting('teste.pix_b')::bigint;
  d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
  v bigint; vi bigint; en bigint; ei bigint; t1 bigint; t2 bigint; r bigint; dv bigint; dv2 bigint; dv3 bigint;
  nova bigint; tn bigint; outro bigint; to2 bigint; op uuid; re bigint; c0 numeric; q0 bigint; m0 bigint;
  itens jsonb; ret jsonb; formas jsonb;
BEGIN
PERFORM revenda.fn_registrar_movimento_estoque(a,p,'SALDO_INICIAL',20,d-1,gen_random_uuid(),'Inicial',200);
    UPDATE revenda.cliente SET vl_limite_credito=500 WHERE cd_cliente=cli;
    v:=revenda.fn_registrar_venda_financeira(a,cli,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',3,'tp_atendimento','ESTOQUE','vl_preco_unitario',100)),gen_random_uuid(),p_qt_parcelas=>2,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
    SELECT cd_conta_receber INTO t1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=1;
    SELECT cd_conta_receber INTO t2 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=2;
    r:=revenda.fn_registrar_recebimento_cliente(a,cli,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',100)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',100)),gen_random_uuid());
    SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    en:=revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',3)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'BONIFICACAO',3,d,gen_random_uuid(),'Bonificacao');
    op:=gen_random_uuid();
IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_venda_financeiro WHERE cd_venda=v)=200 AND (SELECT qt_fisico FROM revenda.estoque_saldo WHERE cd_empresa=a AND cd_produto=p)=20),false) THEN RAISE EXCEPTION 'TESTE 01 FALHOU - Venda parcialmente paga e custo medio alterado'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Venda parcialmente paga e custo medio alterado';
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',4,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
        RAISE EXCEPTION 'TESTE 02 FALHOU - Devolucao acima da quantidade entregue bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 02 OK - Devolucao acima da quantidade entregue bloqueada'; END;
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',0.5,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
        RAISE EXCEPTION 'TESTE 03 FALHOU - Quantidade fracionaria bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 03 OK - Quantidade fracionaria bloqueada'; END;
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','ERRO')),gen_random_uuid(),'Motivo');
        RAISE EXCEPTION 'TESTE 04 FALHOU - Condicao de mercadoria invalida bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 04 OK - Condicao de mercadoria invalida bloqueada'; END;
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'');
        RAISE EXCEPTION 'TESTE 05 FALHOU - Motivo obrigatorio';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 05 OK - Motivo obrigatorio'; END;
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d-1,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
        RAISE EXCEPTION 'TESTE 06 FALHOU - Data anterior a entrega bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 06 OK - Data anterior a entrega bloqueada'; END;
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d+1,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
        RAISE EXCEPTION 'TESTE 07 FALHOU - Data futura bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 07 OK - Data futura bloqueada'; END;
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA'))||jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Repetido');
        RAISE EXCEPTION 'TESTE 08 FALHOU - Item repetido bloqueado';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 08 OK - Item repetido bloqueado'; END;
dv:=revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),op,'Motivo');
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.devolucao_venda WHERE cd_devolucao=dv AND vl_total=100 AND vl_abatimento=100 AND vl_credito_gerado=0)),false) THEN RAISE EXCEPTION 'TESTE 09 FALHOU - Devolucao reduz divida antes de emitir credito'; END IF;
    RAISE NOTICE 'TESTE 09 OK - Devolucao reduz divida antes de emitir credito';
IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t1)=0 AND (SELECT vl_saldo FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=t2)=100),false) THEN RAISE EXCEPTION 'TESTE 10 FALHOU - Abatimento usa vencimentos mais antigos'; END IF;
    RAISE NOTICE 'TESTE 10 OK - Abatimento usa vencimentos mais antigos';
IF NOT coalesce(((SELECT vl_recebido FROM revenda.vw_venda_financeiro WHERE cd_venda=v)=100 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=100),false) THEN RAISE EXCEPTION 'TESTE 11 FALHOU - Abatimento nao presume caixa'; END IF;
    RAISE NOTICE 'TESTE 11 OK - Abatimento nao presume caixa';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.estoque_saldo WHERE cd_empresa=a AND cd_produto=p AND qt_fisico=21 AND vl_custo_total=180)),false) THEN RAISE EXCEPTION 'TESTE 12 FALHOU - Retorno pelo custo historico e atualizacao do custo medio'; END IF;
    RAISE NOTICE 'TESTE 12 OK - Retorno pelo custo historico e atualizacao do custo medio';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_venda=v AND vl_receita_liquida=200 AND vl_custo=20 AND vl_lucro_bruto=180)),false) THEN RAISE EXCEPTION 'TESTE 13 FALHOU - Lucro liquido de devolucao comercial preserva custo original'; END IF;
    RAISE NOTICE 'TESTE 13 OK - Lucro liquido de devolucao comercial preserva custo original';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_venda_devolucao_resumo WHERE cd_venda=v AND qt_entregue=3 AND qt_devolvida=1 AND qt_pendente=0)),false) THEN RAISE EXCEPTION 'TESTE 14 FALHOU - Devolucao nao reabre entrega'; END IF;
    RAISE NOTICE 'TESTE 14 OK - Devolucao nao reabre entrega';
IF NOT coalesce(((SELECT vl_credito_disponivel FROM revenda.vw_cliente_credito WHERE cd_cliente=cli)=400),false) THEN RAISE EXCEPTION 'TESTE 15 FALHOU - Abatimento libera limite de credito'; END IF;
    RAISE NOTICE 'TESTE 15 OK - Abatimento libera limite de credito';
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),op,'Motivo');
        RAISE EXCEPTION 'TESTE 16 FALHOU - Chave de devolucao repetida bloqueada';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 16 OK - Chave de devolucao repetida bloqueada'; END;
BEGIN
        PERFORM revenda.fn_estornar_recebimento_cliente(a,r,gen_random_uuid(),d,'Estorno');
        RAISE EXCEPTION 'TESTE 17 FALHOU - Estorno de recebimento com devolucao bloqueado';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 17 OK - Estorno de recebimento com devolucao bloqueado'; END;
dv2:=revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','AVARIA')),gen_random_uuid(),'Motivo');
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_venda_financeiro WHERE cd_venda=v AND vl_saldo=0 AND vl_recebido=100 AND vl_total_apos_devolucao=100)),false) THEN RAISE EXCEPTION 'TESTE 18 FALHOU - Devolucao sucessiva quita saldo'; END IF;
    RAISE NOTICE 'TESTE 18 OK - Devolucao sucessiva quita saldo';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.estoque_saldo WHERE cd_empresa=a AND cd_produto=p AND qt_fisico=21 AND vl_custo_total=180)),false) THEN RAISE EXCEPTION 'TESTE 19 FALHOU - Avaria nao retorna ao estoque'; END IF;
    RAISE NOTICE 'TESTE 19 OK - Avaria nao retorna ao estoque';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_venda=v AND vl_receita_liquida=100 AND vl_custo=20 AND vl_custo_avaria=10 AND vl_lucro_bruto=80)),false) THEN RAISE EXCEPTION 'TESTE 20 FALHOU - Avaria conserva custo como perda comercial'; END IF;
    RAISE NOTICE 'TESTE 20 OK - Avaria conserva custo como perda comercial';
dv3:=revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_devolucao_credito_saldo WHERE cd_devolucao=dv3 AND vl_saldo_credito=100)),false) THEN RAISE EXCEPTION 'TESTE 21 FALHOU - Devolucao integral do entregavel gera credito sobre principal pago'; END IF;
    RAISE NOTICE 'TESTE 21 OK - Devolucao integral do entregavel gera credito sobre principal pago';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_venda=v AND vl_receita_liquida=0 AND vl_custo=10 AND vl_lucro_bruto=-10)),false) THEN RAISE EXCEPTION 'TESTE 22 FALHOU - Lucro final registra somente o custo perdido'; END IF;
    RAISE NOTICE 'TESTE 22 OK - Lucro final registra somente o custo perdido';
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
        RAISE EXCEPTION 'TESTE 23 FALHOU - Nova devolucao acima do saldo entregue bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 23 OK - Nova devolucao acima do saldo entregue bloqueada'; END;
BEGIN
        PERFORM revenda.fn_registrar_reembolso_cliente(a,dv3,bb,pix,20,d,gen_random_uuid(),'Conta externa');
        RAISE EXCEPTION 'TESTE 24 FALHOU - Conta de outra empresa bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 24 OK - Conta de outra empresa bloqueada'; END;
BEGIN
        PERFORM revenda.fn_registrar_reembolso_cliente(a,dv3,ba,pixb,20,d,gen_random_uuid(),'Forma externa');
        RAISE EXCEPTION 'TESTE 25 FALHOU - Forma de outra empresa bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 25 OK - Forma de outra empresa bloqueada'; END;
BEGIN
        PERFORM revenda.fn_registrar_reembolso_cliente(a,dv3,ba,pix,101,d,gen_random_uuid(),'Excesso');
        RAISE EXCEPTION 'TESTE 26 FALHOU - Reembolso superior ao credito bloqueado';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 26 OK - Reembolso superior ao credito bloqueado'; END;
op:=gen_random_uuid();
    re:=revenda.fn_registrar_reembolso_cliente(a,dv3,ba,pix,40,d,op,'Reembolso realizado');
IF NOT coalesce(((SELECT vl_saldo_credito FROM revenda.vw_devolucao_credito_saldo WHERE cd_devolucao=dv3)=60 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=60),false) THEN RAISE EXCEPTION 'TESTE 27 FALHOU - Reembolso parcial baixa saldo credor e caixa'; END IF;
    RAISE NOTICE 'TESTE 27 OK - Reembolso parcial baixa saldo credor e caixa';
BEGIN
        PERFORM revenda.fn_registrar_reembolso_cliente(a,dv3,ba,pix,1,d,op,'Duplicado');
        RAISE EXCEPTION 'TESTE 28 FALHOU - Chave de reembolso duplicada bloqueada';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 28 OK - Chave de reembolso duplicada bloqueada'; END;
BEGIN
        PERFORM revenda.fn_estornar_operacao_caixa(a,op,gen_random_uuid(),d,'Estorno indevido');
        RAISE EXCEPTION 'TESTE 29 FALHOU - Estorno generico nao altera reembolso comercial';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 29 OK - Estorno generico nao altera reembolso comercial'; END;
nova:=revenda.fn_registrar_venda_financeira(a,cli,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',100)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
outro:=revenda.fn_registrar_venda_financeira(a,cli2,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',100)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
SELECT cd_conta_receber INTO tn FROM revenda.vw_conta_receber_saldo WHERE cd_venda=nova;
    SELECT cd_conta_receber INTO to2 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=outro;
BEGIN
        PERFORM revenda.fn_aplicar_credito_devolucao(a,dv3,to2,10,d,gen_random_uuid(),'Outro cliente');
        RAISE EXCEPTION 'TESTE 30 FALHOU - Credito nao pertence a outro cliente';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 30 OK - Credito nao pertence a outro cliente'; END;
PERFORM revenda.fn_aplicar_credito_devolucao(a,dv3,tn,60,d,gen_random_uuid(),'Troca por nova venda');
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_conta_receber=tn AND vl_saldo=40 AND vl_credito_utilizado=60 AND vl_recebido=0) AND (SELECT vl_saldo_credito FROM revenda.vw_devolucao_credito_saldo WHERE cd_devolucao=dv3)=0),false) THEN RAISE EXCEPTION 'TESTE 31 FALHOU - Aplicacao quita parte de outra venda sem criar dinheiro'; END IF;
    RAISE NOTICE 'TESTE 31 OK - Aplicacao quita parte de outra venda sem criar dinheiro';
IF NOT coalesce(((SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ba)=60),false) THEN RAISE EXCEPTION 'TESTE 32 FALHOU - Credito aplicado nao movimenta caixa'; END IF;
    RAISE NOTICE 'TESTE 32 OK - Credito aplicado nao movimenta caixa';
BEGIN
        PERFORM revenda.fn_cancelar_venda(a,nova,'Cancelar credito');
        RAISE EXCEPTION 'TESTE 33 FALHOU - Cancelamento de venda com credito aplicado bloqueado';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 33 OK - Cancelamento de venda com credito aplicado bloqueado'; END;
BEGIN
        PERFORM revenda.fn_registrar_reembolso_cliente(a,dv3,ba,pix,1,d,gen_random_uuid(),'Excesso');
        RAISE EXCEPTION 'TESTE 34 FALHOU - Credito consumido nao pode ser reutilizado';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 34 OK - Credito consumido nao pode ser reutilizado'; END;
PERFORM set_config('teste.dv',dv3::text,true);
    PERFORM set_config('teste.venda',v::text,true);
    PERFORM set_config('teste.ei',ei::text,true);
v:=revenda.fn_registrar_venda_financeira(a,cli,d,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',3,'tp_atendimento','ESTOQUE','vl_preco_unitario',20)),gen_random_uuid(),p_desconto=>1,p_acrescimo=>1,p_qt_parcelas=>2,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    en:=revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',3)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
    PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
    PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
IF NOT coalesce(((SELECT sum(vl_produtos) FROM revenda.devolucao_venda WHERE cd_venda=v)=59 AND (SELECT sum(vl_acrescimo_financeiro) FROM revenda.devolucao_venda WHERE cd_venda=v)=1 AND (SELECT vl_saldo FROM revenda.vw_venda_financeiro WHERE cd_venda=v)=0),false) THEN RAISE EXCEPTION 'TESTE 35 FALHOU - Devolucoes sucessivas fecham desconto e acrescimo nos centavos'; END IF;
    RAISE NOTICE 'TESTE 35 OK - Devolucoes sucessivas fecham desconto e acrescimo nos centavos';
v:=revenda.fn_registrar_venda_financeira(a,cli,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',100)),gen_random_uuid());
SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    en:=revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
SELECT cd_conta_receber INTO t1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v;
PERFORM revenda.fn_registrar_recebimento_cliente(a,cli,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',100,'vl_desconto',10)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',90)),gen_random_uuid());
dv:=revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.devolucao_venda WHERE cd_devolucao=dv AND vl_credito_gerado=90 AND vl_desconto_revertido=10)),false) THEN RAISE EXCEPTION 'TESTE 36 FALHOU - Devolucao nao reembolsa desconto que nunca foi pago'; END IF;
    RAISE NOTICE 'TESTE 36 OK - Devolucao nao reembolsa desconto que nunca foi pago';
v:=revenda.fn_registrar_venda_com_recebimento(a,NULL,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',30)),gen_random_uuid(),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',30)),gen_random_uuid());
SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    en:=revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
dv:=revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
BEGIN
        PERFORM revenda.fn_aplicar_credito_devolucao(a,dv,tn,10,d,gen_random_uuid(),'Anonimo');
        RAISE EXCEPTION 'TESTE 37 FALHOU - Venda anonima nao transfere credito para cliente';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 37 OK - Venda anonima nao transfere credito para cliente'; END;
PERFORM revenda.fn_registrar_reembolso_cliente(a,dv,ba,pix,30,d,gen_random_uuid(),'Anonimo reembolsado');
IF NOT coalesce(((SELECT vl_saldo_credito FROM revenda.vw_devolucao_credito_saldo WHERE cd_devolucao=dv)=0),false) THEN RAISE EXCEPTION 'TESTE 38 FALHOU - Venda anonima permite reembolso'; END IF;
    RAISE NOTICE 'TESTE 38 OK - Venda anonima permite reembolso';
v:=revenda.fn_registrar_venda_financeira(a,cli,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',50)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    en:=revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Troca',outro);
        RAISE EXCEPTION 'TESTE 39 FALHOU - Troca nao pode vincular venda de outro cliente';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 39 OK - Troca nao pode vincular venda de outro cliente'; END;
dv:=revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Troca',nova);
IF NOT coalesce(((SELECT cd_venda_troca FROM revenda.devolucao_venda WHERE cd_devolucao=dv)=nova),false) THEN RAISE EXCEPTION 'TESTE 40 FALHOU - Vinculo auditavel de troca com outra venda'; END IF;
    RAISE NOTICE 'TESTE 40 OK - Vinculo auditavel de troca com outra venda';
v:=revenda.fn_registrar_venda_financeira(a,cli,d,'FIADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',50)),gen_random_uuid(),p_periodicidade=>'SEM_VENCIMENTO');
SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    en:=revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
SELECT cd_conta_receber INTO t1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v;
PERFORM revenda.fn_renegociar_cliente(a,cli,d,ARRAY[t1],gen_random_uuid(),'Renegociar',1,'MENSAL',d+30);
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
        RAISE EXCEPTION 'TESTE 41 FALHOU - Devolucao de divida consolidada exige conciliacao especifica';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 41 OK - Devolucao de divida consolidada exige conciliacao especifica'; END;
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND vl_saldo<0) AND NOT EXISTS(SELECT 1 FROM revenda.vw_devolucao_credito_saldo WHERE cd_empresa=a AND vl_saldo_credito<0)),false) THEN RAISE EXCEPTION 'TESTE 42 FALHOU - Saldos devedores e credores conciliados sem negativos'; END IF;
    RAISE NOTICE 'TESTE 42 OK - Saldos devedores e credores conciliados sem negativos';
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a AND tp_movimento='DESPESA_AVULSA')),false) THEN RAISE EXCEPTION 'TESTE 43 FALHOU - Nenhuma despesa obrigatoria'; END IF;
    RAISE NOTICE 'TESTE 43 OK - Nenhuma despesa obrigatoria';
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000102',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000102","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
  cli bigint:=current_setting('teste.cli_livre')::bigint; cli2 bigint:=current_setting('teste.cli_lim')::bigint;
  p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
  bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
  pixb bigint:=current_setting('teste.pix_b')::bigint;
  d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
  v bigint; vi bigint; en bigint; ei bigint; t1 bigint; t2 bigint; r bigint; dv bigint; dv2 bigint; dv3 bigint;
  nova bigint; tn bigint; outro bigint; to2 bigint; op uuid; re bigint; c0 numeric; q0 bigint; m0 bigint;
  itens jsonb; ret jsonb; formas jsonb;
BEGIN
dv:=current_setting('teste.dv')::bigint; v:=current_setting('teste.venda')::bigint; ei:=current_setting('teste.ei')::bigint;
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.devolucao_venda WHERE cd_devolucao=dv) AND NOT EXISTS(SELECT 1 FROM revenda.devolucao_venda_custo WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 44 FALHOU - Operador consulta devolucoes sem revelar custos'; END IF;
    RAISE NOTICE 'TESTE 44 OK - Operador consulta devolucoes sem revelar custos';
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Motivo');
        RAISE EXCEPTION 'TESTE 45 FALHOU - Operador nao registra devolucao';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 45 OK - Operador nao registra devolucao'; END;
BEGIN
        PERFORM revenda.fn_registrar_reembolso_cliente(a,dv,ba,pix,1,d,gen_random_uuid(),'Operador');
        RAISE EXCEPTION 'TESTE 46 FALHOU - Operador nao reembolsa';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 46 OK - Operador nao reembolsa'; END;
BEGIN
        UPDATE revenda.devolucao_venda SET ds_motivo='Alterado' WHERE cd_devolucao=dv;
        RAISE EXCEPTION 'TESTE 47 FALHOU - Alteracao direta bloqueada';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 47 OK - Alteracao direta bloqueada'; END;
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000103',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000103","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
  cli bigint:=current_setting('teste.cli_livre')::bigint; cli2 bigint:=current_setting('teste.cli_lim')::bigint;
  p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
  bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
  pixb bigint:=current_setting('teste.pix_b')::bigint;
  d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
  v bigint; vi bigint; en bigint; ei bigint; t1 bigint; t2 bigint; r bigint; dv bigint; dv2 bigint; dv3 bigint;
  nova bigint; tn bigint; outro bigint; to2 bigint; op uuid; re bigint; c0 numeric; q0 bigint; m0 bigint;
  itens jsonb; ret jsonb; formas jsonb;
BEGIN
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.devolucao_venda_custo WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 48 FALHOU - Consulta visualiza custos'; END IF;
    RAISE NOTICE 'TESTE 48 OK - Consulta visualiza custos';
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,1,d,'[]'::jsonb,gen_random_uuid(),'Consulta');
        RAISE EXCEPTION 'TESTE 49 FALHOU - Consulta nao registra devolucao';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 49 OK - Consulta nao registra devolucao'; END;
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000104',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000104","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
  cli bigint:=current_setting('teste.cli_livre')::bigint; cli2 bigint:=current_setting('teste.cli_lim')::bigint;
  p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
  bb bigint:=current_setting('teste.bank_b')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
  pixb bigint:=current_setting('teste.pix_b')::bigint;
  d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
  v bigint; vi bigint; en bigint; ei bigint; t1 bigint; t2 bigint; r bigint; dv bigint; dv2 bigint; dv3 bigint;
  nova bigint; tn bigint; outro bigint; to2 bigint; op uuid; re bigint; c0 numeric; q0 bigint; m0 bigint;
  itens jsonb; ret jsonb; formas jsonb;
BEGIN
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.devolucao_venda WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.devolucao_venda_item WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.devolucao_venda_custo WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.devolucao_abatimento WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.devolucao_credito_movimento WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_devolucao_credito_saldo WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_cliente_credito_devolucao WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_venda_devolucao_resumo WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 50 FALHOU - Isolamento multiempresa em cinco tabelas e tres views'; END IF;
    RAISE NOTICE 'TESTE 50 OK - Isolamento multiempresa em cinco tabelas e tres views';
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(a,1,d,'[]'::jsonb,gen_random_uuid(),'Outra empresa');
        RAISE EXCEPTION 'TESTE 51 FALHOU - RPC bloqueia outra empresa';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 51 OK - RPC bloqueia outra empresa'; END;
END; $$;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$ BEGIN
BEGIN
        PERFORM 1 FROM revenda.vw_devolucao_credito_saldo;
        RAISE EXCEPTION 'TESTE 52 FALHOU - Anonimo nao consulta creditos';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 52 OK - Anonimo nao consulta creditos'; END;
BEGIN
        PERFORM revenda.fn_registrar_devolucao_venda(1,1,current_date,'[]'::jsonb,gen_random_uuid(),'Anonimo');
        RAISE EXCEPTION 'TESTE 53 FALHOU - Anonimo nao executa RPC';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 53 OK - Anonimo nao executa RPC'; END;
END; $$; RESET ROLE;
DO $$ BEGIN
BEGIN
        UPDATE revenda.devolucao_venda SET ds_motivo='Alterado' WHERE cd_empresa=current_setting('teste.empresa_a')::bigint;
        RAISE EXCEPTION 'TESTE 54 FALHOU - Historico imutavel inclusive postgres';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 54 OK - Historico imutavel inclusive postgres'; END;
BEGIN
        DELETE FROM revenda.devolucao_credito_movimento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint;
        RAISE EXCEPTION 'TESTE 55 FALHOU - Historico de credito nao pode ser excluido';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 55 OK - Historico de credito nao pode ser excluido'; END;
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.estoque_saldo s LEFT JOIN (SELECT cd_empresa,cd_produto,sum(qt_movimento) q,sum(vl_custo_movimento) val FROM revenda.estoque_movimento GROUP BY cd_empresa,cd_produto) m USING(cd_empresa,cd_produto) WHERE s.qt_fisico<>coalesce(m.q,0) OR s.vl_custo_total<>coalesce(m.val,0))),false) THEN RAISE EXCEPTION 'TESTE 56 FALHOU - Saldo de estoque concilia com livro de movimentos'; END IF;
    RAISE NOTICE 'TESTE 56 OK - Saldo de estoque concilia com livro de movimentos';
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.devolucao_credito_movimento k LEFT JOIN revenda.caixa_movimento m USING(cd_empresa,cd_caixa_movimento) WHERE k.tp_movimento='REEMBOLSO' AND (m.cd_caixa_movimento IS NULL OR m.vl_movimento<>-k.vl_movimento OR m.tp_movimento<>'REEMBOLSO_CLIENTE'))),false) THEN RAISE EXCEPTION 'TESTE 57 FALHOU - Reembolsos conciliam integralmente com caixa'; END IF;
    RAISE NOTICE 'TESTE 57 OK - Reembolsos conciliam integralmente com caixa';
END; $$;
SELECT 'APROVADO' AS resultado,57 AS qt_testes_aprovados,'DEVOLUCOES E REEMBOLSOS VALIDADOS' AS mensagem;
ROLLBACK;
