/*
 MINHA REVENDA - Teste 006: Estrutura financeira
 Requer migration 014 (movimentos manuais somente ADMIN).
 Executar exclusivamente no DEV, como postgres, em uma unica sessao.
 Interromper ao primeiro erro e executar ROLLBACK se necessario.
 Dados ficticios revertidos ao final; sequences podem avancar.
*/
BEGIN;
INSERT INTO auth.users (id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000041','authenticated','authenticated','fin-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000042','authenticated','authenticated','fin-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000043','authenticated','authenticated','fin-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000044','authenticated','authenticated','fin-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000041','ADMIN FIN A'),
 ('00000000-0000-4000-8000-000000000042','OPERADOR FIN A'),
 ('00000000-0000-4000-8000-000000000043','CONSULTA FIN A'),
 ('00000000-0000-4000-8000-000000000044','ADMIN FIN B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA FIN A'),('EMPRESA FIN B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA FIN A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA FIN B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000041',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000042',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000043',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000044',current_setting('teste.empresa_b')::bigint,'ADMIN');

INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta)
VALUES(current_setting('teste.empresa_b')::bigint,'BANCO B','BANCO');
SELECT set_config('teste.conta_b',cd_conta_financeira::text,true) FROM revenda.conta_financeira
WHERE cd_empresa=current_setting('teste.empresa_b')::bigint;
SELECT set_config('teste.forma_b',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento
WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND tp_forma_pagamento='PIX';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000041',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000041","role":"authenticated"}',true);
DO $$
DECLARE
    a bigint:=current_setting('teste.empresa_a')::bigint;
    b bigint:=current_setting('teste.empresa_b')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    ca bigint; cb bigint; cat bigint; f bigint;
    op uuid:=gen_random_uuid();
BEGIN
    IF auth.uid() IS DISTINCT FROM '00000000-0000-4000-8000-000000000041'::uuid THEN RAISE EXCEPTION 'Identidade incorreta'; END IF;
    IF (SELECT count(*) FROM revenda.forma_pagamento WHERE cd_empresa=a)<>7
        OR (SELECT count(*) FROM revenda.categoria_despesa WHERE cd_empresa=a)<>11 THEN RAISE EXCEPTION 'TESTE 01 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Cadastros iniciais automaticos';
    IF EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a) THEN RAISE EXCEPTION 'TESTE 02 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Nenhuma despesa ou movimento obrigatorio';

    INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta)
    VALUES(a,'DINHEIRO A','DINHEIRO') RETURNING cd_conta_financeira INTO ca;
    INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta)
    VALUES(a,'BANCO A','BANCO') RETURNING cd_conta_financeira INTO cb;
    PERFORM set_config('teste.conta_a',ca::text,true);
    PERFORM set_config('teste.conta_a2',cb::text,true);
    IF (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca) IS DISTINCT FROM 0::numeric THEN RAISE EXCEPTION 'TESTE 03 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 03 OK - Conta sem saldo inicial inicia em zero';

    BEGIN
        INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta) VALUES(a,' dinheiro a ','BANCO');
        RAISE EXCEPTION 'TESTE 04 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 04 OK - Cadastro duplicado bloqueado'; END;
    BEGIN
        INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta) VALUES(b,'INVASAO','BANCO');
        RAISE EXCEPTION 'TESTE 05 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 05 OK - Cadastro em outra empresa bloqueado'; END;

    INSERT INTO revenda.forma_pagamento(cd_empresa,nm_forma_pagamento,tp_forma_pagamento,pc_taxa_referencia,qt_dias_liquidacao)
    VALUES(a,'Cartao personalizado','CARTAO_CREDITO',2.50,30) RETURNING cd_forma_pagamento INTO f;
    IF NOT EXISTS(SELECT 1 FROM revenda.forma_pagamento WHERE cd_forma_pagamento=f AND pc_taxa_referencia=2.50 AND qt_dias_liquidacao=30)
        THEN RAISE EXCEPTION 'TESTE 06 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 06 OK - Forma personalizada e parametros de cartao';

    PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'SALDO_INICIAL',500,d-1,'Saldo inicial',op);
    IF (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca) IS DISTINCT FROM 500::numeric THEN RAISE EXCEPTION 'TESTE 07 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 07 OK - Saldo inicial e data retroativa';
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'SALDO_INICIAL',100,d,'Duplicado',gen_random_uuid());
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 08 OK - Segundo saldo inicial bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'RECEITA_AVULSA',10,d,'Repeticao',op);
        RAISE EXCEPTION 'TESTE 09 FALHOU';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 09 OK - Chave repetida nao duplica movimento'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'RECEITA_AVULSA',10.001,d,'Fracao',gen_random_uuid());
        RAISE EXCEPTION 'TESTE 10 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 10 OK - Fracao de centavo bloqueada'; END;

    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'TRANSFERENCIA',10,d,'Outra empresa',gen_random_uuid(),
            NULL,NULL,current_setting('teste.conta_b')::bigint);
        RAISE EXCEPTION 'TESTE 11 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 11 OK - Transferencia entre empresas bloqueada'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'RECEITA_AVULSA',10,d,'Forma externa',gen_random_uuid(),
            current_setting('teste.forma_b')::bigint);
        RAISE EXCEPTION 'TESTE 12 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 12 OK - Forma de outra empresa bloqueada'; END;

    BEGIN
        INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_operacao,nr_item,tp_movimento,vl_movimento,dt_movimento,ds_movimento,cd_usuario_cadastro)
        VALUES(a,ca,gen_random_uuid(),1,'RECEITA_AVULSA',10,d,'Direto',auth.uid());
        RAISE EXCEPTION 'TESTE 13 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 13 OK - INSERT direto bloqueado inclusive para ADMIN'; END;
END;
$$;

-- ADMIN A: movimentacao manual (regra da migration 014).
DO $$
DECLARE
    a bigint:=current_setting('teste.empresa_a')::bigint;
    ca bigint:=current_setting('teste.conta_a')::bigint;
    cb bigint:=current_setting('teste.conta_a2')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    op uuid:=gen_random_uuid();
    desp uuid:=gen_random_uuid();
BEGIN
    PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'RECEITA_AVULSA',150,d,'Receita sem despesa',gen_random_uuid());
    IF NOT EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a AND tp_movimento='RECEITA_AVULSA' AND vl_movimento=150)
        OR EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a AND tp_movimento='DESPESA_AVULSA') THEN RAISE EXCEPTION 'TESTE 14 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 14 OK - Receita independente de despesa';

    PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'DESPESA_AVULSA',25,d,'Frete sem categoria',desp);
    IF NOT EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_operacao=desp AND vl_movimento=-25 AND cd_categoria_despesa IS NULL)
        THEN RAISE EXCEPTION 'TESTE 15 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 15 OK - Despesa avulsa com categoria opcional';

    PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'TRANSFERENCIA',700,d,'Transferencia',op,NULL,NULL,cb);
    PERFORM set_config('teste.transferencia',op::text,true);
    IF (SELECT count(*) FROM revenda.caixa_movimento WHERE cd_operacao=op)<>2
        OR (SELECT sum(vl_movimento) FROM revenda.caixa_movimento WHERE cd_operacao=op) IS DISTINCT FROM 0::numeric
        THEN RAISE EXCEPTION 'TESTE 16 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 16 OK - Transferencia tem duas pernas e soma zero';

END;
$$;

-- OPERADOR A: nao pode movimentar manualmente nem ver saldos gerais.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000042',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000042","role":"authenticated"}',true);
DO $$
DECLARE
    a bigint:=current_setting('teste.empresa_a')::bigint;
    ca bigint:=current_setting('teste.conta_a')::bigint;
    cb bigint:=current_setting('teste.conta_a2')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    op uuid:=current_setting('teste.transferencia')::uuid;
BEGIN
    IF EXISTS(SELECT 1 FROM revenda.vw_conta_financeira_saldo)
        OR EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_usuario_cadastro<>auth.uid()) THEN RAISE EXCEPTION 'TESTE 17 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 17 OK - Operador ve apenas seus movimentos, sem saldo global';
    BEGIN
        PERFORM revenda.fn_estornar_operacao_caixa(a,op,gen_random_uuid(),d,'Estorno indevido');
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 18 OK - Operador nao estorna'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,cb,'SALDO_INICIAL',5,d,'Inicial indevido',gen_random_uuid());
        RAISE EXCEPTION 'TESTE 19 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 19 OK - Operador nao cadastra saldo inicial'; END;
    BEGIN
        INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta) VALUES(a,'OPERADOR','BANCO');
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 20 OK - Operador nao administra contas'; END;
END;
$$;

-- ADMIN A: saldo negativo permitido e estorno integral de transferencia.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000041',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000041","role":"authenticated"}',true);
DO $$
DECLARE
    a bigint:=current_setting('teste.empresa_a')::bigint;
    ca bigint:=current_setting('teste.conta_a')::bigint;
    cb bigint:=current_setting('teste.conta_a2')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    op uuid:=current_setting('teste.transferencia')::uuid;
    est uuid:=gen_random_uuid();
BEGIN
    IF (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca) IS DISTINCT FROM -75::numeric
        OR (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=cb) IS DISTINCT FROM 700::numeric THEN RAISE EXCEPTION 'TESTE 21 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 21 OK - Saldo negativo permitido';
    PERFORM revenda.fn_estornar_operacao_caixa(a,op,est,d,'Cancelar transferencia');
    IF (SELECT count(*) FROM revenda.caixa_movimento WHERE cd_operacao=est AND cd_movimento_origem IS NOT NULL)<>2
        OR (SELECT count(*) FROM revenda.caixa_movimento WHERE cd_operacao=op)<>2
        OR (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca) IS DISTINCT FROM 625::numeric
        OR (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=cb) IS DISTINCT FROM 0::numeric THEN RAISE EXCEPTION 'TESTE 22 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 22 OK - Estorno conserva historico e restaura saldos';
    BEGIN
        PERFORM revenda.fn_estornar_operacao_caixa(a,op,gen_random_uuid(),d,'Duplicado');
        RAISE EXCEPTION 'TESTE 23 FALHOU';
    EXCEPTION WHEN check_violation OR unique_violation THEN RAISE NOTICE 'TESTE 23 OK - Duplo estorno bloqueado'; END;
    BEGIN
        PERFORM revenda.fn_estornar_operacao_caixa(a,est,gen_random_uuid(),d,'Estorno do estorno');
        RAISE EXCEPTION 'TESTE 24 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 24 OK - Estorno do estorno bloqueado'; END;
    BEGIN
        UPDATE revenda.caixa_movimento SET vl_movimento=999 WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 25 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 25 OK - UPDATE direto bloqueado'; END;
    BEGIN
        DELETE FROM revenda.caixa_movimento WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 26 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 26 OK - DELETE direto bloqueado'; END;
    UPDATE revenda.conta_financeira SET sn_ativo=false WHERE cd_conta_financeira=cb;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,cb,'RECEITA_AVULSA',5,d,'Conta inativa',gen_random_uuid());
        RAISE EXCEPTION 'TESTE 27 FALHOU';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 27 OK - Conta inativa nao recebe novos movimentos'; END;
END;
$$;

-- CONSULTA A: pode consultar saldo, nao pode lancar.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000043',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000043","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    ca bigint:=current_setting('teste.conta_a')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
    IF (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_conta_financeira=ca) IS DISTINCT FROM 625::numeric THEN RAISE EXCEPTION 'TESTE 28 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 28 OK - Consulta ve saldo';
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'RECEITA_AVULSA',5,d,'Consulta',gen_random_uuid());
        RAISE EXCEPTION 'TESTE 29 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 29 OK - Consulta nao movimenta'; END;
END;
$$;

-- ADMIN B: isolamento de empresas.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000044',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000044","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint;
    ca bigint:=current_setting('teste.conta_a')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
    IF EXISTS(SELECT 1 FROM revenda.conta_financeira WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.forma_pagamento WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.categoria_despesa WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a)
        OR EXISTS(SELECT 1 FROM revenda.vw_conta_financeira_saldo WHERE cd_empresa=a)
        THEN RAISE EXCEPTION 'TESTE 30 FALHOU'; END IF;
    RAISE NOTICE 'TESTE 30 OK - Isolamento de cadastros, movimentos e saldo';
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,ca,'RECEITA_AVULSA',5,d,'Outra empresa',gen_random_uuid());
        RAISE EXCEPTION 'TESTE 31 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 31 OK - RPC bloqueia outra empresa'; END;
END;
$$;

RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$
BEGIN
    BEGIN
        PERFORM 1 FROM revenda.vw_conta_financeira_saldo;
        RAISE EXCEPTION 'TESTE 32 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 32 OK - Anonimo nao consulta saldos'; END;
    BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(1,1,'RECEITA_AVULSA',1,current_date,'Anonimo',gen_random_uuid());
        RAISE EXCEPTION 'TESTE 33 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 33 OK - Anonimo nao executa RPC'; END;
END;
$$;
RESET ROLE;

-- Defesa adicional contra UPDATE indevido mesmo por postgres.
DO $$
BEGIN
    BEGIN
        UPDATE revenda.caixa_movimento SET ds_movimento='Alteracao' WHERE cd_empresa=current_setting('teste.empresa_a')::bigint;
        RAISE EXCEPTION 'TESTE 34 FALHOU';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 34 OK - Trigger protege historico'; END;
END;
$$;
SELECT 'APROVADO' AS resultado,34 AS qt_testes_aprovados,'ESTRUTURA FINANCEIRA VALIDADA' AS mensagem;
ROLLBACK;
