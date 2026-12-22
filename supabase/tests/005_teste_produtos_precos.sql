/*
 MINHA REVENDA - Teste 005: Produtos e precos (migration 003)
 Executar exclusivamente no DEV, como postgres, em uma unica sessao.
 Interromper ao primeiro erro; executar ROLLBACK se necessario.
 Os registros ficticios sao revertidos; sequences podem avancar.
*/
BEGIN;

INSERT INTO auth.users (id, aud, role, email, created_at, updated_at)
VALUES
 ('00000000-0000-4000-8000-000000000031','authenticated','authenticated','produto-admin@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000032','authenticated','authenticated','produto-operador@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000033','authenticated','authenticated','produto-consulta@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000034','authenticated','authenticated','produto-admin-b@example.invalid',now(),now());

INSERT INTO revenda.usuario (cd_usuario,nm_usuario)
VALUES
 ('00000000-0000-4000-8000-000000000031','ADMIN PRODUTO A'),
 ('00000000-0000-4000-8000-000000000032','OPERADOR PRODUTO A'),
 ('00000000-0000-4000-8000-000000000033','CONSULTA PRODUTO A'),
 ('00000000-0000-4000-8000-000000000034','ADMIN PRODUTO B');

INSERT INTO revenda.empresa (nm_empresa) VALUES ('EMPRESA PRODUTO A'),('EMPRESA PRODUTO B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA PRODUTO A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA PRODUTO B';

INSERT INTO revenda.usuario_empresa (cd_usuario,cd_empresa,tp_perfil)
VALUES
 ('00000000-0000-4000-8000-000000000031',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000032',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000033',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000034',current_setting('teste.empresa_b')::bigint,'ADMIN');

INSERT INTO revenda.fornecedor (cd_empresa,nm_fornecedor)
VALUES
 (current_setting('teste.empresa_a')::bigint,'FORN PROD A1'),
 (current_setting('teste.empresa_a')::bigint,'FORN PROD A2'),
 (current_setting('teste.empresa_b')::bigint,'FORN PROD B1');

SELECT set_config('teste.marca_a',cd_marca::text,true) FROM revenda.marca
WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.marca_b',cd_marca::text,true) FROM revenda.marca
WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.forn_a1',cd_fornecedor::text,true) FROM revenda.fornecedor
WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_fornecedor='FORN PROD A1';
SELECT set_config('teste.forn_a2',cd_fornecedor::text,true) FROM revenda.fornecedor
WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_fornecedor='FORN PROD A2';
SELECT set_config('teste.forn_b1',cd_fornecedor::text,true) FROM revenda.fornecedor
WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_fornecedor='FORN PROD B1';

-- OPERADOR A
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000032',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000032","role":"authenticated"}',true);

DO $$
DECLARE
    a bigint := current_setting('teste.empresa_a')::bigint;
    b bigint := current_setting('teste.empresa_b')::bigint;
    ma bigint := current_setting('teste.marca_a')::bigint;
    mb bigint := current_setting('teste.marca_b')::bigint;
    p bigint;
    promo bigint;
    qt bigint;
BEGIN
    IF current_user <> 'authenticated' OR auth.uid() IS DISTINCT FROM '00000000-0000-4000-8000-000000000032'::uuid THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    INSERT INTO revenda.produto (cd_empresa,cd_marca,nm_produto,cd_referencia,nr_codigo_barras,qt_estoque_minimo,vl_preco_sugerido)
    VALUES (a,ma,'PERFUME TESTE','REF-01','0012345678901',2,159.90) RETURNING cd_produto INTO p;
    PERFORM set_config('teste.produto_a',p::text,true);
    IF NOT EXISTS (SELECT 1 FROM revenda.produto WHERE cd_produto=p AND cd_categoria IS NULL) THEN
        RAISE EXCEPTION 'TESTE 01 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 01 OK - OPERADOR cadastra produto, categoria opcional';

    BEGIN
        INSERT INTO revenda.produto (cd_empresa,nm_produto) VALUES (a,'SEM MARCA');
        RAISE EXCEPTION 'TESTE 02 FALHOU';
    EXCEPTION WHEN not_null_violation THEN
        RAISE NOTICE 'TESTE 02 OK - Marca obrigatoria';
    END;

    BEGIN
        INSERT INTO revenda.produto (cd_empresa,cd_marca,nm_produto) VALUES (a,mb,'MARCA OUTRA EMPRESA');
        RAISE EXCEPTION 'TESTE 03 FALHOU';
    EXCEPTION WHEN foreign_key_violation THEN
        RAISE NOTICE 'TESTE 03 OK - Marca de outra empresa bloqueada';
    END;

    BEGIN
        INSERT INTO revenda.produto (cd_empresa,cd_marca,nm_produto) VALUES (b,mb,'PRODUTO OUTRA EMPRESA');
        RAISE EXCEPTION 'TESTE 04 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'TESTE 04 OK - INSERT em outra empresa bloqueado';
    END;

    BEGIN
        INSERT INTO revenda.produto (cd_empresa,cd_marca,nm_produto,cd_referencia) VALUES (a,ma,'REF DUPLICADA',' ref-01 ');
        RAISE EXCEPTION 'TESTE 05 FALHOU';
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE 'TESTE 05 OK - Referencia duplicada bloqueada';
    END;

    BEGIN
        INSERT INTO revenda.produto (cd_empresa,cd_marca,nm_produto,nr_codigo_barras) VALUES (a,ma,'BARRAS DUPLICADO','0012345678901');
        RAISE EXCEPTION 'TESTE 06 FALHOU';
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE 'TESTE 06 OK - Codigo de barras duplicado bloqueado';
    END;

    BEGIN
        UPDATE revenda.produto SET qt_estoque_minimo=-1 WHERE cd_produto=p;
        RAISE EXCEPTION 'TESTE 07 FALHOU';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'TESTE 07 OK - Estoque minimo negativo bloqueado';
    END;

    INSERT INTO revenda.produto_fornecedor (cd_empresa,cd_produto,cd_fornecedor,cd_referencia_fornecedor)
    VALUES (a,p,current_setting('teste.forn_a1')::bigint,'CAT-1'),
           (a,p,current_setting('teste.forn_a2')::bigint,'CAT-2');
    IF (SELECT count(*) FROM revenda.produto_fornecedor WHERE cd_produto=p) <> 2 THEN
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 08 OK - Dois fornecedores no mesmo produto';

    BEGIN
        INSERT INTO revenda.produto_fornecedor (cd_empresa,cd_produto,cd_fornecedor)
        VALUES (a,p,current_setting('teste.forn_b1')::bigint);
        RAISE EXCEPTION 'TESTE 09 FALHOU';
    EXCEPTION WHEN foreign_key_violation THEN
        RAISE NOTICE 'TESTE 09 OK - Fornecedor de outra empresa bloqueado';
    END;

    INSERT INTO revenda.produto_preco (cd_empresa,cd_produto,tp_preco,vl_preco,dt_inicio)
    VALUES (a,p,'NORMAL',139.90,now()-interval '2 days'),
           (a,p,'NORMAL',129.90,now()-interval '1 day'),
           (a,p,'NORMAL',199.90,now()+interval '1 day');
    IF NOT EXISTS (SELECT 1 FROM revenda.vw_produto_preco_vigente WHERE cd_produto=p AND vl_preco_vigente=129.90 AND tp_preco='NORMAL') THEN
        RAISE EXCEPTION 'TESTE 10 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 10 OK - Historico normal e preco futuro';

    INSERT INTO revenda.produto_preco (cd_empresa,cd_produto,tp_preco,vl_preco,dt_inicio,dt_fim)
    VALUES (a,p,'PROMOCIONAL',99.90,now()-interval '4 days',now()-interval '3 days'),
           (a,p,'PROMOCIONAL',89.90,now()+interval '1 day',now()+interval '2 days');
    IF NOT EXISTS (SELECT 1 FROM revenda.vw_produto_preco_vigente WHERE cd_produto=p AND vl_preco_vigente=129.90 AND tp_preco='NORMAL') THEN
        RAISE EXCEPTION 'TESTE 11 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 11 OK - Promocoes encerradas e futuras ignoradas';

    INSERT INTO revenda.produto_preco (cd_empresa,cd_produto,tp_preco,vl_preco,dt_inicio,dt_fim)
    VALUES (a,p,'PROMOCIONAL',119.90,now()-interval '1 hour',now()+interval '1 hour')
    RETURNING cd_produto_preco INTO promo;
    IF NOT EXISTS (SELECT 1 FROM revenda.vw_produto_preco_vigente WHERE cd_produto=p AND vl_preco_vigente=119.90 AND tp_preco='PROMOCIONAL') THEN
        RAISE EXCEPTION 'TESTE 12 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 12 OK - Promocao vigente tem prioridade';

    BEGIN
        INSERT INTO revenda.produto_preco (cd_empresa,cd_produto,tp_preco,vl_preco,dt_inicio,dt_fim)
        VALUES (a,p,'PROMOCIONAL',70,now(),now()-interval '1 day');
        RAISE EXCEPTION 'TESTE 13 FALHOU';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'TESTE 13 OK - Vigencia invalida bloqueada';
    END;

    BEGIN
        INSERT INTO revenda.produto_preco (cd_empresa,cd_produto,vl_preco) VALUES (a,p,-1);
        RAISE EXCEPTION 'TESTE 14 FALHOU';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'TESTE 14 OK - Preco negativo bloqueado';
    END;

    BEGIN
        UPDATE revenda.produto_preco SET vl_preco=1 WHERE cd_produto_preco=promo;
        RAISE EXCEPTION 'TESTE 15 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'TESTE 15 OK - Historico de preco imutavel';
    END;

    UPDATE revenda.produto_preco SET dt_cancelamento=now() WHERE cd_produto_preco=promo;
    IF NOT EXISTS (SELECT 1 FROM revenda.produto_preco WHERE cd_produto_preco=promo AND dt_cancelamento IS NOT NULL AND cd_usuario_cancelamento=auth.uid())
       OR NOT EXISTS (SELECT 1 FROM revenda.vw_produto_preco_vigente WHERE cd_produto=p AND vl_preco_vigente=129.90) THEN
        RAISE EXCEPTION 'TESTE 16 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 16 OK - Cancelamento auditado e retorno ao preco normal';

    BEGIN
        INSERT INTO revenda.produto_foto (cd_empresa,cd_produto,ds_caminho) VALUES (a,p,'teste.jpg');
        RAISE EXCEPTION 'TESTE 17 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'TESTE 17 OK - Inclusao de foto bloqueada';
    END;

    BEGIN
        UPDATE revenda.produto SET sn_ativo=false WHERE cd_produto=p;
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'TESTE 18 OK - OPERADOR nao inativa produto';
    END;

    BEGIN
        DELETE FROM revenda.produto_preco WHERE cd_produto_preco=promo;
        RAISE EXCEPTION 'TESTE 19 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'TESTE 19 OK - Exclusao do historico bloqueada';
    END;
END;
$$;

-- CONSULTA A
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000033',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000033","role":"authenticated"}',true);
DO $$
DECLARE
    p bigint := current_setting('teste.produto_a')::bigint;
    a bigint := current_setting('teste.empresa_a')::bigint;
    qt bigint;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM revenda.vw_produto_preco_vigente WHERE cd_produto=p AND vl_preco_vigente=129.90) THEN
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 20 OK - CONSULTA acessa preco vigente';

    BEGIN
        INSERT INTO revenda.produto_preco (cd_empresa,cd_produto,vl_preco) VALUES (a,p,10);
        RAISE EXCEPTION 'TESTE 21 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'TESTE 21 OK - CONSULTA nao cadastra preco';
    END;
    UPDATE revenda.produto SET nm_produto='NAO AUTORIZADO' WHERE cd_produto=p;
    GET DIAGNOSTICS qt=ROW_COUNT;
    IF qt <> 0 THEN RAISE EXCEPTION 'TESTE 22 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 22 OK - CONSULTA nao altera produto';
END;
$$;

-- ADMIN B
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000034',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000034","role":"authenticated"}',true);
DO $$
DECLARE
    b bigint := current_setting('teste.empresa_b')::bigint;
    mb bigint := current_setting('teste.marca_b')::bigint;
    p bigint;
BEGIN
    IF EXISTS (SELECT 1 FROM revenda.produto)
       OR EXISTS (SELECT 1 FROM revenda.produto_fornecedor)
       OR EXISTS (SELECT 1 FROM revenda.produto_preco)
       OR EXISTS (SELECT 1 FROM revenda.vw_produto_preco_vigente) THEN
        RAISE EXCEPTION 'TESTE 23 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 23 OK - Isolamento das tabelas e da view';

    INSERT INTO revenda.produto (cd_empresa,cd_marca,nm_produto,cd_referencia,nr_codigo_barras)
    VALUES (b,mb,'PRODUTO B','REF-01','0012345678901') RETURNING cd_produto INTO p;
    IF NOT EXISTS (SELECT 1 FROM revenda.vw_produto_preco_vigente WHERE cd_produto=p AND vl_preco_vigente IS NULL) THEN
        RAISE EXCEPTION 'TESTE 24 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 24 OK - Referencias independentes e produto sem preco';

    UPDATE revenda.produto SET sn_ativo=false WHERE cd_produto=p;
    IF NOT EXISTS (SELECT 1 FROM revenda.produto WHERE cd_produto=p AND NOT sn_ativo) THEN
        RAISE EXCEPTION 'TESTE 25 FALHOU';
    END IF;
    RAISE NOTICE 'TESTE 25 OK - ADMIN inativa produto';
END;
$$;

RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$
BEGIN
    BEGIN
        PERFORM 1 FROM revenda.vw_produto_preco_vigente;
        RAISE EXCEPTION 'TESTE 26 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'TESTE 26 OK - Acesso anonimo bloqueado';
    END;
END;
$$;
RESET ROLE;

SELECT 'APROVADO' AS resultado, 26 AS qt_testes_aprovados, 'PRODUTOS E PRECOS VALIDADOS' AS mensagem;
ROLLBACK;
