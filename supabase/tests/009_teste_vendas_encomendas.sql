/*
 MINHA REVENDA - Teste 009: Vendas e encomendas
 DEV como postgres em uma unica sessao. Em erro interrompa e execute ROLLBACK.
 Registros ficticios revertidos; sequences podem avancar.
*/
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000071','authenticated','authenticated','venda-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000072','authenticated','authenticated','venda-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000073','authenticated','authenticated','venda-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000074','authenticated','authenticated','venda-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000071','ADMIN VENDA A'),
 ('00000000-0000-4000-8000-000000000072','OPERADOR VENDA A'),
 ('00000000-0000-4000-8000-000000000073','CONSULTA VENDA A'),
 ('00000000-0000-4000-8000-000000000074','ADMIN VENDA B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA VENDA A'),('EMPRESA VENDA B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA VENDA A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA VENDA B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000071',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000072',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000073',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000074',current_setting('teste.empresa_b')::bigint,'ADMIN');
INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES
 (current_setting('teste.empresa_a')::bigint,'CLIENTE VENDA A'),
 (current_setting('teste.empresa_b')::bigint,'CLIENTE VENDA B');
SELECT set_config('teste.cli_a',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE VENDA A';
SELECT set_config('teste.cli_b',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE VENDA B';
INSERT INTO revenda.fornecedor(cd_empresa,nm_fornecedor) VALUES(current_setting('teste.empresa_a')::bigint,'FORN VENDA A');
SELECT set_config('teste.forn_a',cd_fornecedor::text,true) FROM revenda.fornecedor WHERE nm_fornecedor='FORN VENDA A';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO VENDA A1' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO VENDA A2' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto,sn_permite_encomenda)
SELECT cd_empresa,cd_marca,'PRODUTO VENDA A3',false FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO VENDA B' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod_a1',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO VENDA A1';
SELECT set_config('teste.prod_a2',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO VENDA A2';
SELECT set_config('teste.prod_a3',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO VENDA A3';
SELECT set_config('teste.prod_b',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO VENDA B';
INSERT INTO revenda.produto_preco(cd_empresa,cd_produto,tp_preco,vl_preco,dt_inicio,dt_fim) VALUES
 (current_setting('teste.empresa_a')::bigint,current_setting('teste.prod_a1')::bigint,'NORMAL',100,now()-interval '2 days',NULL),
 (current_setting('teste.empresa_a')::bigint,current_setting('teste.prod_a1')::bigint,'PROMOCIONAL',90,now()-interval '1 day',now()+interval '1 day');

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000071',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000071","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;p bigint:=current_setting('teste.prod_a1')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'SALDO_INICIAL',10,d-1,gen_random_uuid(),'Inicial',500);
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000072',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000072","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; cli bigint:=current_setting('teste.cli_a')::bigint;
    p bigint:=current_setting('teste.prod_a1')::bigint;p2 bigint:=current_setting('teste.prod_a2')::bigint;
    p3 bigint:=current_setting('teste.prod_a3')::bigint;pb bigint:=current_setting('teste.prod_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    itens jsonb; v bigint; i1 bigint;i2 bigint;op uuid:=gen_random_uuid(); r bigint; av bigint; ent uuid:=gen_random_uuid();
BEGIN
    itens:=jsonb_build_array(
        jsonb_build_object('cd_produto',p,'qt_produto',2,'tp_atendimento','ESTOQUE','tp_desconto','PERCENTUAL','vl_desconto',10),
        jsonb_build_object('cd_produto',p2,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',130,'vl_desconto',10));
    v:=revenda.fn_registrar_venda(a,cli,d,'PARCELADO',itens,op,'REAIS',2,20);
    PERFORM set_config('teste.venda',v::text,true);
    SELECT cd_venda_item INTO i1 FROM revenda.venda_item WHERE cd_venda=v AND nr_item=1;
    SELECT cd_venda_item INTO i2 FROM revenda.venda_item WHERE cd_venda=v AND nr_item=2;
    PERFORM set_config('teste.vi1',i1::text,true); PERFORM set_config('teste.vi2',i2::text,true);
    IF NOT EXISTS(SELECT 1 FROM revenda.venda WHERE cd_venda=v AND vl_bruto=310 AND vl_desconto_itens=28 AND vl_desconto=2 AND vl_liquido_produtos=280 AND vl_total=300)
        THEN RAISE EXCEPTION 'TESTE 01 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Venda mista, descontos por item e global, acrescimo';
    IF NOT EXISTS(SELECT 1 FROM revenda.venda_item WHERE cd_venda_item=i1 AND vl_preco_unitario=90 AND NOT sn_preco_manual AND vl_liquido=160.85)
        THEN RAISE EXCEPTION 'TESTE 02 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Preco promocional automatico';
    IF NOT EXISTS(SELECT 1 FROM revenda.venda_item WHERE cd_venda_item=i2 AND vl_preco_unitario=130 AND sn_preco_manual AND vl_liquido=119.15)
        THEN RAISE EXCEPTION 'TESTE 03 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 03 OK - Preco manual e rateio de desconto fecham centavos';
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_fisico=10 AND qt_reservada=2 AND qt_disponivel=8)
        OR NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p2 AND qt_fisico=0 AND qt_reservada=0)
        THEN RAISE EXCEPTION 'TESTE 04 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 04 OK - Estoque reservado, encomenda nao reserva sem estoque';
    BEGIN
        PERFORM revenda.fn_registrar_venda(a,cli,d,'PARCELADO',itens,op,'REAIS',2,20);
        RAISE EXCEPTION 'TESTE 05 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 05 OK - Venda duplicada bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda(a,NULL,d,'FIADO',itens,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 06 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 06 OK - Fiado exige cliente'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda(a,NULL,d,'AVISTA',itens,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 07 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 07 OK - Encomenda exige cliente'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda(a,current_setting('teste.cli_b')::bigint,d,'AVISTA',itens,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 08 OK - Cliente de outra empresa bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda(a,cli,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',pb,'qt_produto',1,
            'tp_atendimento','ESTOQUE','vl_preco_unitario',100)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 09 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 09 OK - Produto de outra empresa bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda(a,cli,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p3,'qt_produto',1,
            'tp_atendimento','ENCOMENDA','vl_preco_unitario',100)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 10 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 10 OK - Produto sem permissao de encomenda bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_venda(a,cli,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',9,
            'tp_atendimento','ESTOQUE')),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 11 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 11 OK - Venda de estoque acima do disponivel bloqueada'; END;
    av:=revenda.fn_registrar_venda(a,NULL,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE')),gen_random_uuid());
    PERFORM set_config('teste.vista',av::text,true);
    IF NOT EXISTS(SELECT 1 FROM revenda.venda WHERE cd_venda=av AND cd_cliente IS NULL) THEN RAISE EXCEPTION 'TESTE 12 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 12 OK - Venda a vista sem cliente permitida';
    SELECT cd_estoque_reserva INTO r FROM revenda.estoque_reserva WHERE cd_venda_item=i1 AND dt_liberacao IS NULL;
    BEGIN
        PERFORM revenda.fn_liberar_reserva_estoque(a,r,'Liberacao manual indevida');
        RAISE EXCEPTION 'TESTE 13 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 13 OK - Reserva de venda so libera por entrega ou cancelamento'; END;
    BEGIN
        PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',i2,'qt_entregue',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 14 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 14 OK - Encomenda sem estoque nao entrega'; END;

    PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',i1,'qt_entregue',1)),ent);
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_item_resumo WHERE cd_venda_item=i1 AND qt_entregue=1 AND qt_pendente=1 AND qt_reservada=1 AND vl_entregue=80.43)
        OR NOT EXISTS(SELECT 1 FROM revenda.vw_venda_resumo WHERE cd_venda=v AND tp_entrega='ENTREGA_PARCIAL') THEN RAISE EXCEPTION 'TESTE 15 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 15 OK - Entrega parcial baixa estoque e conserva reserva restante';
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_fisico=9 AND qt_reservada=2 AND qt_disponivel=7)
        THEN RAISE EXCEPTION 'TESTE 16 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 16 OK - Baixa somente na entrega';
    BEGIN
        PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',i1,'qt_entregue',1)),ent);
        RAISE EXCEPTION 'TESTE 17 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 17 OK - Entrega duplicada bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',i1,'qt_entregue',2)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 18 OK - Entrega acima do pendente bloqueada'; END;
    PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',i1,'qt_entregue',1)),gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_item_resumo WHERE cd_venda_item=i1 AND qt_pendente=0 AND qt_reservada=0 AND vl_entregue=160.85)
        THEN RAISE EXCEPTION 'TESTE 19 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 19 OK - Entregas parciais fecham os centavos';
    IF EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.vw_venda_item_lucro WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.venda_autorizacao WHERE cd_empresa=a) THEN RAISE EXCEPTION 'TESTE 20 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 20 OK - Operador nao acessa custos/lucro das vendas';
    BEGIN
        PERFORM revenda.fn_cancelar_venda(a,av,'Operador');
        RAISE EXCEPTION 'TESTE 21 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 21 OK - Operador nao cancela vendas'; END;
END;
$$;

-- Encomenda chega do fornecedor, passa por reserva e entrega.
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; p2 bigint:=current_setting('teste.prod_a2')::bigint;
    f bigint:=current_setting('teste.forn_a')::bigint; v bigint:=current_setting('teste.venda')::bigint;
    i2 bigint:=current_setting('teste.vi2')::bigint; d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    c bigint; ci bigint; r bigint; v_baixo bigint; vi bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
BEGIN
    c:=revenda.fn_registrar_compra(a,f,d,jsonb_build_array(jsonb_build_object('cd_produto',p2,'qt_produto',1,'vl_unitario',60)),
        jsonb_build_array(jsonb_build_object('dt_vencimento',d,'vl_parcela',60)),gen_random_uuid());
    SELECT cd_compra_item INTO ci FROM revenda.compra_item WHERE cd_compra=c;
    PERFORM revenda.fn_registrar_recebimento_compra(a,c,d,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',1)),gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p2 AND qt_fisico=1 AND qt_disponivel=1)
        THEN RAISE EXCEPTION 'TESTE 22 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 22 OK - Compra e recebimento continuam integrados ao estoque';
    r:=revenda.fn_reservar_estoque(a,p2,1,gen_random_uuid());
    BEGIN
        PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',i2,'qt_entregue',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 23 FALHOU';
    EXCEPTION WHEN check_violation THEN
        IF EXISTS(SELECT 1 FROM revenda.venda_entrega_item WHERE cd_venda_item=i2) THEN RAISE EXCEPTION 'TESTE 23 FALHOU - entrega nao revertida'; END IF;
        RAISE NOTICE 'TESTE 23 OK - Entrega nao consome reserva de outro fim e reverte integralmente';
    END;
    PERFORM revenda.fn_liberar_reserva_estoque(a,r,'Liberar para encomenda');
    PERFORM revenda.fn_reservar_item_venda(a,i2,1);
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_item_resumo WHERE cd_venda_item=i2 AND qt_reservada=1)
        THEN RAISE EXCEPTION 'TESTE 24 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 24 OK - Encomenda pode reservar produto apos a chegada';
    PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',i2,'qt_entregue',1)),gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_resumo WHERE cd_venda=v AND tp_entrega='ENTREGUE' AND qt_pendente=0 AND vl_entregue=280)
        THEN RAISE EXCEPTION 'TESTE 25 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 25 OK - Venda mista integralmente entregue';

    v_baixo:=revenda.fn_registrar_venda(a,NULL,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',2,
        'tp_atendimento','ESTOQUE','vl_preco_unitario',30)),gen_random_uuid());
    SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_venda=v_baixo;
    PERFORM set_config('teste.venda_baixa',v_baixo::text,true);PERFORM set_config('teste.vi_baixo',vi::text,true);
    IF NOT EXISTS(SELECT 1 FROM revenda.venda_item WHERE cd_venda_item=vi AND sn_requer_autorizacao_inicial)
        THEN RAISE EXCEPTION 'TESTE 26 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 26 OK - Preco abaixo do custo sinalizado no cadastro pendente';
    BEGIN
        PERFORM revenda.fn_registrar_entrega_venda(a,v_baixo,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 27 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 27 OK - Entrega abaixo do custo sem autorizacao bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_autorizar_item_venda(a,vi,1,gen_random_uuid(),'Operador');
        RAISE EXCEPTION 'TESTE 28 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 28 OK - Operador nao autoriza venda abaixo do custo'; END;
END;
$$;

-- ADMIN valida lucro, cancela a venda nao entregue e autoriza uma entrega abaixo do custo.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000071',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000071","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;v bigint:=current_setting('teste.venda')::bigint;
    va bigint:=current_setting('teste.vista')::bigint; vi bigint:=current_setting('teste.vi_baixo')::bigint;
    p bigint:=current_setting('teste.prod_a1')::bigint; f bigint:=current_setting('teste.forn_a')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; aut bigint; c bigint; ci bigint; v_baixo bigint;
BEGIN
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_venda=v AND vl_receita_liquida=280 AND vl_custo=160 AND vl_lucro_bruto=120)
        THEN RAISE EXCEPTION 'TESTE 29 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 29 OK - Lucro bruto pelos custos efetivos, sem acrescimos financeiros';
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_item_lucro WHERE cd_venda_item=current_setting('teste.vi1')::bigint AND vl_custo=100 AND vl_lucro_bruto=60.85)
        OR NOT EXISTS(SELECT 1 FROM revenda.vw_venda_item_lucro WHERE cd_venda_item=current_setting('teste.vi2')::bigint AND vl_custo=60 AND vl_lucro_bruto=59.15)
        THEN RAISE EXCEPTION 'TESTE 30 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 30 OK - Lucro por produto e entrega';
    BEGIN
        PERFORM revenda.fn_cancelar_venda(a,v,'Ja entregue');
        RAISE EXCEPTION 'TESTE 31 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 31 OK - Venda entregue nao pode ser cancelada'; END;
    PERFORM revenda.fn_cancelar_venda(a,va,'Cliente desistiu');
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_resumo WHERE cd_venda=va AND tp_entrega='CANCELADA' AND qt_pendente=0 AND qt_reservada=0)
        THEN RAISE EXCEPTION 'TESTE 32 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 32 OK - Cancelamento sem entrega preserva historico e libera reserva';

    aut:=revenda.fn_autorizar_item_venda(a,vi,1,gen_random_uuid(),'Autorizacao limitada');
    PERFORM set_config('teste.aut_antiga',aut::text,true);
    c:=revenda.fn_registrar_compra(a,f,d,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'vl_unitario',140)),
        jsonb_build_array(jsonb_build_object('dt_vencimento',d,'vl_parcela',140)),gen_random_uuid());
    SELECT cd_compra_item INTO ci FROM revenda.compra_item WHERE cd_compra=c;
    PERFORM revenda.fn_registrar_recebimento_compra(a,c,d,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',1)),gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=9 AND vl_custo_medio=60)
        OR NOT EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_venda=v AND vl_custo=160 AND vl_lucro_bruto=120)
        THEN RAISE EXCEPTION 'TESTE 33 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 33 OK - Novo custo medio nao altera lucro historico';
    v_baixo:=current_setting('teste.venda_baixa')::bigint;
    BEGIN
        PERFORM revenda.fn_registrar_entrega_venda(a,v_baixo,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1,'cd_venda_autorizacao',aut)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 34 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 34 OK - Aumento de custo exige nova autorizacao'; END;
    aut:=revenda.fn_autorizar_item_venda(a,vi,1,gen_random_uuid(),'Autorizacao atualizada');
    PERFORM set_config('teste.aut_nova',aut::text,true);
    IF NOT EXISTS(SELECT 1 FROM revenda.venda_autorizacao WHERE cd_venda_autorizacao=aut AND vl_custo_maximo=60 AND vl_receita_liquida=30)
        THEN RAISE EXCEPTION 'TESTE 35 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 35 OK - Autorizacao vinculada a quantidade, receita e custo maximo';
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000072',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000072","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; v bigint:=current_setting('teste.venda_baixa')::bigint;
    vi bigint:=current_setting('teste.vi_baixo')::bigint; aut bigint:=current_setting('teste.aut_nova')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_autorizacao_disponivel WHERE cd_venda_autorizacao=aut AND NOT sn_utilizada)
        OR EXISTS(SELECT 1 FROM revenda.venda_autorizacao WHERE cd_venda_autorizacao=aut) THEN RAISE EXCEPTION 'TESTE 36 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 36 OK - Operador ve autorizacao sem o valor do custo';
    PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1,'cd_venda_autorizacao',aut)),gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_autorizacao_disponivel WHERE cd_venda_autorizacao=aut AND sn_utilizada)
        OR NOT EXISTS(SELECT 1 FROM revenda.vw_venda_item_resumo WHERE cd_venda_item=vi AND qt_pendente=1 AND qt_reservada=1) THEN RAISE EXCEPTION 'TESTE 37 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 37 OK - Operador entrega com autorizacao ADMIN valida';
    BEGIN
        PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1,'cd_venda_autorizacao',aut)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 38 FALHOU';
    EXCEPTION WHEN check_violation OR unique_violation THEN RAISE NOTICE 'TESTE 38 OK - Autorizacao nao pode ser reutilizada'; END;
    BEGIN
        UPDATE revenda.venda_item SET vl_preco_unitario=100 WHERE cd_venda_item=vi;
        RAISE EXCEPTION 'TESTE 39 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 39 OK - Alteracao direta de venda bloqueada'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000073',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000073","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; v bigint:=current_setting('teste.venda_baixa')::bigint;
BEGIN
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_venda=v AND vl_receita_liquida=30 AND vl_custo=60 AND vl_lucro_bruto=-30)
        THEN RAISE EXCEPTION 'TESTE 40 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 40 OK - Consulta ve prejuizo autorizado por entrega';
    BEGIN
        PERFORM revenda.fn_cancelar_venda(a,v,'Consulta');
        RAISE EXCEPTION 'TESTE 41 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 41 OK - Consulta nao cancela vendas'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000074',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000074","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; v bigint:=current_setting('teste.venda')::bigint;
BEGIN
    IF EXISTS(SELECT 1 FROM revenda.venda WHERE cd_empresa=a) OR EXISTS(SELECT 1 FROM revenda.venda_item WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.venda_entrega WHERE cd_empresa=a) OR EXISTS(SELECT 1 FROM revenda.venda_entrega_item WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.venda_autorizacao WHERE cd_empresa=a) OR EXISTS(SELECT 1 FROM revenda.vw_venda_resumo WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.vw_venda_item_resumo WHERE cd_empresa=a) OR EXISTS(SELECT 1 FROM revenda.vw_venda_autorizacao_disponivel WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.vw_venda_item_lucro WHERE cd_empresa=a) OR EXISTS(SELECT 1 FROM revenda.vw_venda_lucro WHERE cd_empresa=a)
        THEN RAISE EXCEPTION 'TESTE 42 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 42 OK - Isolamento das cinco tabelas e cinco views';
    BEGIN
        PERFORM revenda.fn_cancelar_venda(a,v,'Outra empresa');
        RAISE EXCEPTION 'TESTE 43 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 43 OK - RPC bloqueia outra empresa'; END;
END;
$$;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$
BEGIN
    BEGIN
        PERFORM 1 FROM revenda.vw_venda_resumo;
        RAISE EXCEPTION 'TESTE 44 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 44 OK - Anonimo nao consulta vendas'; END;
    BEGIN
        PERFORM revenda.fn_cancelar_venda(1,1,'Anonimo');
        RAISE EXCEPTION 'TESTE 45 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 45 OK - Anonimo nao executa RPC'; END;
END;
$$;
RESET ROLE;
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
BEGIN
    BEGIN
        UPDATE revenda.venda SET ds_observacao='Alteracao indevida' WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 46 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 46 OK - Trigger impede alteracao do historico'; END;
    IF EXISTS(SELECT 1 FROM revenda.venda_entrega_item e
        LEFT JOIN revenda.estoque_movimento m ON m.cd_empresa=e.cd_empresa AND m.cd_venda_entrega_item=e.cd_venda_entrega_item
        WHERE e.cd_empresa=a AND (m.cd_estoque_movimento IS NULL OR m.qt_movimento<>-e.qt_entregue))
        OR EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a) THEN RAISE EXCEPTION 'TESTE 47 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 47 OK - Toda entrega vira uma baixa e nao presume recebimento financeiro';
END;
$$;
SELECT 'APROVADO' AS resultado,47 AS qt_testes_aprovados,'VENDAS E ENCOMENDAS VALIDADAS' AS mensagem;
ROLLBACK;
