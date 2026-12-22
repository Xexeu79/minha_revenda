/*
 MINHA REVENDA - Teste 008: Estoque e custo medio
 DEV como postgres em uma unica sessao. Em erro, interrompa e execute ROLLBACK.
 Dados ficticios revertidos; sequences podem avancar.
*/
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000061','authenticated','authenticated','estoque-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000062','authenticated','authenticated','estoque-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000063','authenticated','authenticated','estoque-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000064','authenticated','authenticated','estoque-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000061','ADMIN ESTOQUE A'),
 ('00000000-0000-4000-8000-000000000062','OPERADOR ESTOQUE A'),
 ('00000000-0000-4000-8000-000000000063','CONSULTA ESTOQUE A'),
 ('00000000-0000-4000-8000-000000000064','ADMIN ESTOQUE B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA ESTOQUE A'),('EMPRESA ESTOQUE B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA ESTOQUE A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA ESTOQUE B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000061',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000062',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000063',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000064',current_setting('teste.empresa_b')::bigint,'ADMIN');
INSERT INTO revenda.fornecedor(cd_empresa,nm_fornecedor) VALUES(current_setting('teste.empresa_a')::bigint,'FORN ESTOQUE A');
SELECT set_config('teste.forn_a',cd_fornecedor::text,true) FROM revenda.fornecedor WHERE nm_fornecedor='FORN ESTOQUE A';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto,qt_estoque_minimo)
SELECT cd_empresa,cd_marca,'PRODUTO ESTOQUE A1',12 FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO ESTOQUE A2' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO ESTOQUE B' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod_a1',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO ESTOQUE A1';
SELECT set_config('teste.prod_a2',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO ESTOQUE A2';
SELECT set_config('teste.prod_b',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO ESTOQUE B';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000061',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000061","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
    p2 bigint:=current_setting('teste.prod_a2')::bigint; pb bigint:=current_setting('teste.prod_b')::bigint;
    f bigint:=current_setting('teste.forn_a')::bigint; d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    c bigint; ci bigint; op uuid:=gen_random_uuid();
BEGIN
    IF auth.uid() IS DISTINCT FROM '00000000-0000-4000-8000-000000000061'::uuid THEN RAISE EXCEPTION 'Identidade incorreta'; END IF;
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_fisico=0 AND qt_disponivel=0)
        OR (SELECT vl_custo_medio FROM revenda.vw_estoque_custo WHERE cd_produto=p) IS NOT NULL THEN RAISE EXCEPTION 'TESTE 01 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Produto sem estoque inicia zerado';
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'SALDO_INICIAL',10,d-2,op,'Estoque inicial',500);
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=10 AND vl_custo_total=500 AND vl_custo_medio=50)
        THEN RAISE EXCEPTION 'TESTE 02 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Estoque inicial a custo documentado';
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,p,'SALDO_INICIAL',1,d-2,gen_random_uuid(),'Duplicado',50);
        RAISE EXCEPTION 'TESTE 03 FALHOU';
    EXCEPTION WHEN check_violation OR unique_violation THEN RAISE NOTICE 'TESTE 03 OK - Segundo saldo inicial bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,p,'BONIFICACAO',1,d-2,op,'Repetido');
        RAISE EXCEPTION 'TESTE 04 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 04 OK - Chave duplicada bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,pb,'SALDO_INICIAL',1,d-2,gen_random_uuid(),'Outra empresa',50);
        RAISE EXCEPTION 'TESTE 05 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 05 OK - Produto de outra empresa bloqueado'; END;
    c:=revenda.fn_registrar_compra(a,f,d-2,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',5,'vl_unitario',65)),
        jsonb_build_array(jsonb_build_object('dt_vencimento',d,'vl_parcela',325)),gen_random_uuid());
    SELECT cd_compra_item INTO ci FROM revenda.compra_item WHERE cd_compra=c;
    PERFORM set_config('teste.compra',c::text,true); PERFORM set_config('teste.ci',ci::text,true);
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_fisico=10 AND qt_em_compra=5)
        THEN RAISE EXCEPTION 'TESTE 06 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 06 OK - Compra nao recebida nao aumenta estoque fisico';
END;
$$;

-- Operador recebe compra, mas nao consulta custo medio nem realiza ajuste.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000062',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000062","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
    c bigint:=current_setting('teste.compra')::bigint; ci bigint:=current_setting('teste.ci')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; op uuid:=gen_random_uuid();
BEGIN
    PERFORM revenda.fn_registrar_recebimento_compra(a,c,d-1,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',2)),op);
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_fisico=12 AND qt_em_compra=3)
        THEN RAISE EXCEPTION 'TESTE 07 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 07 OK - Recebimento parcial entra automaticamente no estoque';
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_compra(a,c,d-1,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',2)),op);
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 08 OK - Recebimento duplicado bloqueado'; END;
    PERFORM revenda.fn_registrar_recebimento_compra(a,c,d,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',3)),gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_fisico=15 AND qt_em_compra=0)
        THEN RAISE EXCEPTION 'TESTE 09 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 09 OK - Recebimento integral fecha quantidade pendente';
    IF EXISTS(SELECT 1 FROM revenda.estoque_saldo WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.estoque_movimento WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_empresa=a) THEN RAISE EXCEPTION 'TESTE 10 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 10 OK - Operador consulta quantidade, nao o custo medio';
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,p,'PERDA',1,d,gen_random_uuid(),'Operador');
        RAISE EXCEPTION 'TESTE 11 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 11 OK - Operador nao realiza ajuste'; END;
    BEGIN
        PERFORM revenda.fn_registrar_inventario(a,d,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_contada',15)),gen_random_uuid(),'Operador');
        RAISE EXCEPTION 'TESTE 12 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 12 OK - Operador nao finaliza inventario'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000061',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000061","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
    c bigint:=current_setting('teste.compra')::bigint; f bigint:=current_setting('teste.forn_a')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; r bigint; c2 bigint; ci bigint;
BEGIN
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=15 AND vl_custo_total=825 AND vl_custo_medio=55)
        THEN RAISE EXCEPTION 'TESTE 13 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 13 OK - Media ponderada 500 mais 325 divididos por 15 = 55';
    IF (SELECT count(*) FROM revenda.estoque_movimento WHERE cd_produto=p AND tp_movimento='ENTRADA_COMPRA')<>2
        OR (SELECT sum(vl_custo_movimento) FROM revenda.estoque_movimento WHERE cd_produto=p AND tp_movimento='ENTRADA_COMPRA') IS DISTINCT FROM 325::numeric
        THEN RAISE EXCEPTION 'TESTE 14 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 14 OK - Cada item recebido tem uma unica entrada e custo correto';

    r:=revenda.fn_reservar_estoque(a,p,3,gen_random_uuid(),NULL,NULL,'Reserva ADMIN');
    PERFORM set_config('teste.reserva_admin',r::text,true);
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_fisico=15 AND qt_reservada=3 AND qt_disponivel=12 AND sn_alerta_reposicao)
        THEN RAISE EXCEPTION 'TESTE 15 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 15 OK - Reserva nao reduz fisico e alerta considera disponivel';
    BEGIN
        PERFORM revenda.fn_reservar_estoque(a,p,13,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 16 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 16 OK - Reserva acima do disponivel bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,p,'PERDA',16,d,gen_random_uuid(),'Negativo');
        RAISE EXCEPTION 'TESTE 17 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 17 OK - Estoque fisico negativo bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,p,'AVARIA',13,d,gen_random_uuid(),'Reserva');
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 18 OK - Saida nao compromete reservas'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,p,'BONIFICACAO',1,d-1,gen_random_uuid(),'Retroativo anterior');
        RAISE EXCEPTION 'TESTE 19 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 19 OK - Retroativo anterior ao ultimo movimento bloqueado'; END;

    c2:=revenda.fn_registrar_compra(a,f,d-5,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'vl_unitario',10)),
        jsonb_build_array(jsonb_build_object('dt_vencimento',d,'vl_parcela',10)),gen_random_uuid());
    SELECT cd_compra_item INTO ci FROM revenda.compra_item WHERE cd_compra=c2;
    BEGIN
        PERFORM revenda.fn_registrar_recebimento_compra(a,c2,d-3,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',1)),gen_random_uuid());
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    EXCEPTION WHEN check_violation THEN
        IF EXISTS(SELECT 1 FROM revenda.compra_recebimento WHERE cd_compra=c2) THEN RAISE EXCEPTION 'TESTE 20 FALHOU - recebimento nao revertido'; END IF;
        RAISE NOTICE 'TESTE 20 OK - Falha do estoque reverte recebimento integralmente';
    END;
END;
$$;

-- Reserva vencida simulada historicamente para testar expiracao sem agendamentos/espera.
RESET ROLE;
INSERT INTO revenda.estoque_reserva(cd_empresa,cd_produto,cd_operacao,qt_reservada,dt_cadastro,dt_validade,cd_usuario_cadastro)
VALUES(current_setting('teste.empresa_a')::bigint,current_setting('teste.prod_a1')::bigint,gen_random_uuid(),1,
    clock_timestamp()-interval '2 days',clock_timestamp()-interval '1 day','00000000-0000-4000-8000-000000000061');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000062',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000062","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
    r bigint; adm bigint:=current_setting('teste.reserva_admin')::bigint;
BEGIN
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_reservada=3 AND qt_disponivel=12)
        OR EXISTS(SELECT 1 FROM revenda.estoque_reserva WHERE cd_estoque_reserva=adm) THEN RAISE EXCEPTION 'TESTE 21 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 21 OK - Reserva vencida ignorada e operador ve total sem acessar reserva alheia';
    BEGIN
        PERFORM revenda.fn_liberar_reserva_estoque(a,adm,'Reserva de outro usuario');
        RAISE EXCEPTION 'TESTE 22 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 22 OK - Operador nao libera reserva alheia'; END;
    r:=revenda.fn_reservar_estoque(a,p,4,gen_random_uuid(),NULL,statement_timestamp()+interval '1 day','Reserva operador');
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_reservada=7 AND qt_disponivel=8)
        THEN RAISE EXCEPTION 'TESTE 23 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 23 OK - Operador registra reserva com vencimento';
    PERFORM revenda.fn_liberar_reserva_estoque(a,r,'Cliente desistiu');
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_produto=p AND qt_reservada=3 AND qt_disponivel=12)
        OR NOT EXISTS(SELECT 1 FROM revenda.estoque_reserva WHERE cd_estoque_reserva=r AND dt_liberacao IS NOT NULL)
        THEN RAISE EXCEPTION 'TESTE 24 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 24 OK - Liberacao restaura disponivel e preserva reserva';
    BEGIN
        PERFORM revenda.fn_reservar_estoque(a,p,1,gen_random_uuid(),NULL,statement_timestamp()-interval '1 day');
        RAISE EXCEPTION 'TESTE 25 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 25 OK - Reserva com vencimento passado bloqueada'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000061',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000061","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
    p2 bigint:=current_setting('teste.prod_a2')::bigint; r bigint:=current_setting('teste.reserva_admin')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; inv bigint;
BEGIN
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'BRINDE',2,d,gen_random_uuid(),'Brinde a cliente');
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=13 AND vl_custo_total=715 AND vl_custo_medio=55)
        THEN RAISE EXCEPTION 'TESTE 26 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 26 OK - Brinde sai pelo custo medio sem alterar media';
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'BONIFICACAO',2,d,gen_random_uuid(),'Produtos gratuitos');
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=15 AND vl_custo_total=715 AND vl_custo_medio=47.66666667)
        THEN RAISE EXCEPTION 'TESTE 27 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 27 OK - Bonificacao aumenta quantidade e recalcula media';
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,p,'AJUSTE_ENTRADA',1,d,gen_random_uuid(),'Custo manual',100);
        RAISE EXCEPTION 'TESTE 28 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 28 OK - Custo manual de ajuste com estoque bloqueado'; END;
    inv:=revenda.fn_registrar_inventario(a,d,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_contada',13),
        jsonb_build_object('cd_produto',p2,'qt_contada',0)),gen_random_uuid(),'Conferencia fisica');
    IF NOT EXISTS(SELECT 1 FROM revenda.inventario_item WHERE cd_inventario=inv AND cd_produto=p AND qt_diferenca=-2)
        OR NOT EXISTS(SELECT 1 FROM revenda.inventario_item WHERE cd_inventario=inv AND cd_produto=p2 AND qt_diferenca=0)
        OR NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=13 AND vl_custo_total=619.67)
        THEN RAISE EXCEPTION 'TESTE 29 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 29 OK - Inventario aplica apenas divergencias ao custo medio';
    BEGIN
        PERFORM revenda.fn_registrar_inventario(a,d,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_contada',2)),gen_random_uuid(),'Contagem abaixo da reserva');
        RAISE EXCEPTION 'TESTE 30 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 30 OK - Inventario abaixo das reservas exige liberacao'; END;
    PERFORM revenda.fn_liberar_reserva_estoque(a,r,'Liberar para ajuste');
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'AJUSTE_SAIDA',13,d,gen_random_uuid(),'Zerar saldo');
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=0 AND vl_custo_total=0 AND vl_custo_medio IS NULL)
        THEN RAISE EXCEPTION 'TESTE 31 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 31 OK - Ultima saida zera quantidade e centavos do custo';
    BEGIN
        PERFORM revenda.fn_registrar_movimento_estoque(a,p,'AJUSTE_ENTRADA',2,d,gen_random_uuid(),'Sem custo');
        RAISE EXCEPTION 'TESTE 32 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 32 OK - Ganho sem saldo anterior exige custo documentado'; END;
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'AJUSTE_ENTRADA',2,d,gen_random_uuid(),'Ganho documentado',20);
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=2 AND vl_custo_total=20 AND vl_custo_medio=10)
        THEN RAISE EXCEPTION 'TESTE 33 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 33 OK - Novo ganho documentado estabelece custo';
    BEGIN
        UPDATE revenda.estoque_saldo SET qt_fisico=99 WHERE cd_produto=p;
        RAISE EXCEPTION 'TESTE 34 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 34 OK - Alteracao direta do saldo bloqueada'; END;
    IF (SELECT sum(qt_movimento) FROM revenda.estoque_movimento WHERE cd_produto=p) IS DISTINCT FROM 2::numeric
        OR (SELECT sum(vl_custo_movimento) FROM revenda.estoque_movimento WHERE cd_produto=p) IS DISTINCT FROM 20::numeric
        THEN RAISE EXCEPTION 'TESTE 35 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 35 OK - Saldo confere integralmente com movimentos';
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000063',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000063","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
BEGIN
    IF NOT EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_produto=p AND qt_fisico=2 AND vl_custo_medio=10)
        THEN RAISE EXCEPTION 'TESTE 36 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 36 OK - Consulta ve custos de estoque';
    BEGIN
        PERFORM revenda.fn_reservar_estoque(a,p,1,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 37 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 37 OK - Consulta nao reserva'; END;
END;
$$;

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000064',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000064","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; p bigint:=current_setting('teste.prod_a1')::bigint;
BEGIN
    IF EXISTS(SELECT 1 FROM revenda.estoque_saldo WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.estoque_movimento WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.estoque_reserva WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.inventario WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.inventario_item WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.vw_estoque_disponivel WHERE cd_empresa=a)
       OR EXISTS(SELECT 1 FROM revenda.vw_estoque_custo WHERE cd_empresa=a) THEN RAISE EXCEPTION 'TESTE 38 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 38 OK - Isolamento das cinco tabelas e duas views';
    BEGIN
        PERFORM revenda.fn_reservar_estoque(a,p,1,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 39 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 39 OK - RPC bloqueia acesso a outra empresa'; END;
END;
$$;

RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$
BEGIN
    BEGIN
        PERFORM 1 FROM revenda.vw_estoque_disponivel;
        RAISE EXCEPTION 'TESTE 40 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 40 OK - Anonimo nao consulta estoque'; END;
    BEGIN
        PERFORM revenda.fn_reservar_estoque(1,1,1,gen_random_uuid());
        RAISE EXCEPTION 'TESTE 41 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 41 OK - Anonimo nao executa RPC'; END;
END;
$$;
RESET ROLE;
DO $$
BEGIN
    BEGIN
        UPDATE revenda.estoque_movimento SET ds_movimento=ds_movimento||' alterado'
        WHERE cd_empresa=current_setting('teste.empresa_a')::bigint;
        RAISE EXCEPTION 'TESTE 42 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 42 OK - Trigger impede alteracao do historico'; END;
    BEGIN
        DELETE FROM revenda.estoque_movimento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint;
        RAISE EXCEPTION 'TESTE 43 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 43 OK - Trigger impede exclusao do historico'; END;
END;
$$;
SELECT 'APROVADO' AS resultado,43 AS qt_testes_aprovados,'ESTOQUE E CUSTO MEDIO VALIDADOS' AS mensagem;
ROLLBACK;
