-- Requer migration 014: movimentacao manual exclusiva de ADMIN; OPERADOR realiza recebimento comercial.
/* MINHA REVENDA - Teste 014: Auditoria e rastreabilidade.
 DEV como postgres em uma unica sessao. Em erro interrompa e execute ROLLBACK.
 Dados ficticios revertidos; sequences podem avancar. */
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000121','authenticated','authenticated','auditoria-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000122','authenticated','authenticated','auditoria-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000123','authenticated','authenticated','auditoria-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000124','authenticated','authenticated','auditoria-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000121','ADMIN AUDITORIA A'),
 ('00000000-0000-4000-8000-000000000122','OPERADOR AUDITORIA A'),
 ('00000000-0000-4000-8000-000000000123','CONSULTA AUDITORIA A'),
 ('00000000-0000-4000-8000-000000000124','ADMIN AUDITORIA B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA AUDITORIA A'),('EMPRESA AUDITORIA B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA AUDITORIA A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA AUDITORIA B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000121',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000122',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000123',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000124',current_setting('teste.empresa_b')::bigint,'ADMIN');

INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES
 (current_setting('teste.empresa_a')::bigint,'CLIENTE AUD LIVRE'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE AUD LIM'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE AUD ZERO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE AUD VENCIDO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE AUD CANCELAR'),
 (current_setting('teste.empresa_b')::bigint,'CLIENTE AUD B');
SELECT set_config('teste.cli_livre',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE AUD LIVRE';
SELECT set_config('teste.cli_lim',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE AUD LIM';
SELECT set_config('teste.cli_zero',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE AUD ZERO';
SELECT set_config('teste.cli_vencido',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE AUD VENCIDO';
SELECT set_config('teste.cli_cancelar',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE AUD CANCELAR';
SELECT set_config('teste.cli_b',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE AUD B';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO AUD A' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO AUD B' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod_a',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO AUD A';
SELECT set_config('teste.prod_b',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO AUD B';

INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta) VALUES
 (current_setting('teste.empresa_a')::bigint,'CAIXA AUD A','DINHEIRO'),
 (current_setting('teste.empresa_a')::bigint,'BANCO AUD A','BANCO'),
 (current_setting('teste.empresa_b')::bigint,'BANCO AUD B','BANCO');
SELECT set_config('teste.cash',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='CAIXA AUD A';
SELECT set_config('teste.bank',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='BANCO AUD A';
SELECT set_config('teste.bank_b',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='BANCO AUD B';
SELECT set_config('teste.pix',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='PIX';
SELECT set_config('teste.din',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='DINHEIRO';
SELECT set_config('teste.card',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='CARTAO_CREDITO';
SELECT set_config('teste.pix_b',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND tp_forma_pagamento='PIX';
INSERT INTO revenda.fornecedor(cd_empresa,nm_fornecedor) VALUES (current_setting('teste.empresa_a')::bigint,'FORNECEDOR AUD A');
SELECT set_config('teste.forn_a',cd_fornecedor::text,true) FROM revenda.fornecedor WHERE nm_fornecedor='FORNECEDOR AUD A';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000121',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000121","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
    u uuid:='00000000-0000-4000-8000-000000000121';
    cli bigint:=current_setting('teste.cli_livre')::bigint; p bigint:=current_setting('teste.prod_a')::bigint;
    ba bigint:=current_setting('teste.bank')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    forn bigint:=current_setting('teste.forn_a')::bigint; d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; vi bigint; en bigint; ei bigint; t bigint; r bigint; dv bigint; c bigint; ci bigint; parc bigint; pr bigint;
    op uuid; n0 bigint; tmp bigint; ant numeric; j jsonb; ev bigint;
BEGIN
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='empresa' AND tp_acao='INSERT' AND tp_origem='BANCO' AND cd_usuario IS NULL AND js_chave @> jsonb_build_object('cd_empresa',a))),false) THEN RAISE EXCEPTION 'TESTE 01 FALHOU - Criacao de empresa auditada como operacao do banco'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Criacao de empresa auditada como operacao do banco';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='usuario_empresa' AND tp_acao='INSERT' AND js_chave @> jsonb_build_object('cd_usuario',u,'cd_empresa',a) AND js_depois->>'tp_perfil'='ADMIN')),false) THEN RAISE EXCEPTION 'TESTE 02 FALHOU - Vinculo e perfil inicial registrados com chave composta'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Vinculo e perfil inicial registrados com chave composta';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='cliente' AND tp_acao='INSERT' AND js_chave @> jsonb_build_object('cd_cliente',cli) AND js_antes IS NULL AND js_depois IS NOT NULL) AND NOT EXISTS (SELECT 1 FROM revenda.auditoria_evento WHERE nm_tabela='usuario')),false) THEN RAISE EXCEPTION 'TESTE 03 FALHOU - Cadastro auditado sem replicar perfil global'; END IF;
    RAISE NOTICE 'TESTE 03 OK - Cadastro auditado sem replicar perfil global';
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa<>a)),false) THEN RAISE EXCEPTION 'TESTE 04 FALHOU - ADMIN ve somente registros da propria empresa'; END IF;
    RAISE NOTICE 'TESTE 04 OK - ADMIN ve somente registros da propria empresa';
UPDATE revenda.cliente SET vl_limite_credito=420 WHERE cd_empresa=a AND cd_cliente=cli;
UPDATE revenda.cliente SET vl_limite_credito=450 WHERE cd_empresa=a AND cd_cliente=cli;
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='cliente' AND tp_acao='UPDATE' AND cd_usuario=u AND tp_origem='AUTENTICADO' AND nm_role_bd='authenticated' AND js_chave @> jsonb_build_object('cd_cliente',cli) AND js_antes @> '{"vl_limite_credito":420}'::jsonb AND js_depois @> '{"vl_limite_credito":450}'::jsonb AND 'vl_limite_credito'=ANY(ar_campos_alterados))),false) THEN RAISE EXCEPTION 'TESTE 05 FALHOU - Alteracao de limite com valores anteriores e novos e usuario real'; END IF;
    RAISE NOTICE 'TESTE 05 OK - Alteracao de limite com valores anteriores e novos e usuario real';
SELECT count(*) INTO n0 FROM revenda.auditoria_evento;
    UPDATE revenda.cliente SET vl_limite_credito=450 WHERE cd_empresa=a AND cd_cliente=cli;
IF NOT coalesce(((SELECT count(*) FROM revenda.auditoria_evento)=n0),false) THEN RAISE EXCEPTION 'TESTE 06 FALHOU - Sem evento falso quando nenhum dado comercial muda'; END IF;
    RAISE NOTICE 'TESTE 06 OK - Sem evento falso quando nenhum dado comercial muda';
UPDATE revenda.cliente SET nm_cliente='NOME_PRIVADO_AUD_012',ds_email='privado-aud-012@example.invalid',ds_observacao='NOTA_PRIVADA_AUD_012' WHERE cd_empresa=a AND cd_cliente=cli;
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='cliente' AND tp_acao='UPDATE' AND js_chave @> jsonb_build_object('cd_cliente',cli) AND ar_campos_alterados @> ARRAY['nm_cliente','ds_email','ds_observacao']::text[] AND js_antes='{}'::jsonb AND js_depois='{}'::jsonb) AND NOT EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE js_antes::text LIKE '%PRIVAD%_AUD_012%' OR js_depois::text LIKE '%PRIVAD%_AUD_012%' OR js_depois::text LIKE '%privado-aud-012%')),false) THEN RAISE EXCEPTION 'TESTE 07 FALHOU - Alteracoes pessoais identificadas sem copiar valores'; END IF;
    RAISE NOTICE 'TESTE 07 OK - Alteracoes pessoais identificadas sem copiar valores';
UPDATE revenda.produto SET qt_estoque_minimo=4,vl_preco_sugerido=60 WHERE cd_empresa=a AND cd_produto=p;
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='produto' AND tp_acao='UPDATE' AND js_chave @> jsonb_build_object('cd_produto',p) AND js_depois @> '{"qt_estoque_minimo":4,"vl_preco_sugerido":60}'::jsonb)),false) THEN RAISE EXCEPTION 'TESTE 08 FALHOU - Parametros comerciais de produto auditados'; END IF;
    RAISE NOTICE 'TESTE 08 OK - Parametros comerciais de produto auditados';
INSERT INTO revenda.produto_preco(cd_empresa,cd_produto,tp_preco,vl_preco,dt_inicio,dt_fim)
    VALUES(a,p,'PROMOCIONAL',25,clock_timestamp()+interval '1 day',clock_timestamp()+interval '2 days') RETURNING cd_produto_preco INTO pr;
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='produto_preco' AND tp_acao='INSERT' AND cd_usuario=u AND js_chave @> jsonb_build_object('cd_produto_preco',pr) AND js_depois @> '{"vl_preco":25,"tp_preco":"PROMOCIONAL"}'::jsonb)),false) THEN RAISE EXCEPTION 'TESTE 09 FALHOU - Novo preco auditado sem alterar historico anterior'; END IF;
    RAISE NOTICE 'TESTE 09 OK - Novo preco auditado sem alterar historico anterior';
UPDATE revenda.produto_preco SET dt_cancelamento=clock_timestamp() WHERE cd_empresa=a AND cd_produto_preco=pr;
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='produto_preco' AND tp_acao='UPDATE' AND js_chave @> jsonb_build_object('cd_produto_preco',pr) AND 'dt_cancelamento'=ANY(ar_campos_alterados) AND js_antes->'dt_cancelamento'='null'::jsonb AND js_depois->>'dt_cancelamento' IS NOT NULL)),false) THEN RAISE EXCEPTION 'TESTE 10 FALHOU - Cancelamento de preco registrado com usuario'; END IF;
    RAISE NOTICE 'TESTE 10 OK - Cancelamento de preco registrado com usuario';
SELECT count(*) INTO n0 FROM revenda.auditoria_evento;
    BEGIN
        INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES(a,'CLIENTE ROLLBACK AUD 012') RETURNING cd_cliente INTO tmp;
        RAISE SQLSTATE 'P1234' USING MESSAGE='Rollback proposital de teste';
    EXCEPTION WHEN SQLSTATE 'P1234' THEN NULL;
    END;
IF NOT coalesce(((SELECT count(*) FROM revenda.auditoria_evento)=n0 AND NOT EXISTS(SELECT 1 FROM revenda.cliente WHERE cd_cliente=tmp)),false) THEN RAISE EXCEPTION 'TESTE 11 FALHOU - Rollback remove cadastro e evento de auditoria atomicamente'; END IF;
    RAISE NOTICE 'TESTE 11 OK - Rollback remove cadastro e evento de auditoria atomicamente';
SELECT count(*) INTO n0 FROM revenda.auditoria_evento;
    PERFORM 1 FROM revenda.auditoria_evento WHERE cd_empresa=a;
IF NOT coalesce(((SELECT count(*) FROM revenda.auditoria_evento)=n0),false) THEN RAISE EXCEPTION 'TESTE 12 FALHOU - Consulta nao gera operacao de escrita'; END IF;
    RAISE NOTICE 'TESTE 12 OK - Consulta nao gera operacao de escrita';
op:=gen_random_uuid();
    PERFORM revenda.fn_registrar_movimento_caixa(a,ba,'SALDO_INICIAL',500,d,'INICIAL PRIVADO AUD 012',op);
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='caixa_movimento' AND tp_acao='INSERT' AND cd_usuario=u AND cd_operacao=op AND js_depois='{}'::jsonb AND nr_transacao=txid_current())),false) THEN RAISE EXCEPTION 'TESTE 13 FALHOU - RPC SECURITY DEFINER preserva usuario e chave de operacao'; END IF;
    RAISE NOTICE 'TESTE 13 OK - RPC SECURITY DEFINER preserva usuario e chave de operacao';
SELECT count(*) INTO n0 FROM revenda.auditoria_evento;
BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,ba,'RECEITA_AVULSA',10,d,'Duplicado',op);
        RAISE EXCEPTION 'TESTE 14 FALHOU - Duplicacao de chave de operacao continua bloqueada';
    EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'TESTE 14 OK - Duplicacao de chave de operacao continua bloqueada'; END;
IF NOT coalesce(((SELECT count(*) FROM revenda.auditoria_evento)=n0),false) THEN RAISE EXCEPTION 'TESTE 15 FALHOU - Operacao financeira rejeitada nao gera auditoria orfa'; END IF;
    RAISE NOTICE 'TESTE 15 OK - Operacao financeira rejeitada nao gera auditoria orfa';
PERFORM revenda.fn_registrar_movimento_estoque(a,p,'SALDO_INICIAL',10,d,gen_random_uuid(),'Estoque inicial',100);
    c:=revenda.fn_registrar_compra(a,forn,d,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',2,'vl_unitario',10)),jsonb_build_array(jsonb_build_object('dt_vencimento',d+30,'vl_parcela',20)),gen_random_uuid());
    SELECT cd_compra_item INTO ci FROM revenda.compra_item WHERE cd_empresa=a AND cd_compra=c;
    PERFORM revenda.fn_registrar_recebimento_compra(a,c,d,jsonb_build_array(jsonb_build_object('cd_compra_item',ci,'qt_recebida',2)),gen_random_uuid());
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='compra' AND tp_acao='INSERT' AND js_chave @> jsonb_build_object('cd_compra',c) AND cd_usuario=u) AND EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='compra_item' AND tp_acao='INSERT' AND js_chave @> jsonb_build_object('cd_compra_item',ci) AND cd_usuario=u)),false) THEN RAISE EXCEPTION 'TESTE 16 FALHOU - Compra e itens auditados sem exigir despesas'; END IF;
    RAISE NOTICE 'TESTE 16 OK - Compra e itens auditados sem exigir despesas';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='compra_recebimento_item' AND tp_acao='INSERT' AND cd_usuario=u) AND EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='estoque_saldo' AND tp_acao='UPDATE' AND js_chave @> jsonb_build_object('cd_empresa',a,'cd_produto',p) AND cd_usuario=u)),false) THEN RAISE EXCEPTION 'TESTE 17 FALHOU - Recebimento e atualizacao de estoque capturados inclusive trigger interno'; END IF;
    RAISE NOTICE 'TESTE 17 OK - Recebimento e atualizacao de estoque capturados inclusive trigger interno';
v:=revenda.fn_registrar_venda_financeira(a,cli,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',30)),gen_random_uuid());
    SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    en:=revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
    SELECT cd_conta_receber INTO t FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_venda=v;
    r:=revenda.fn_registrar_recebimento_cliente(a,cli,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t,'vl_baixa',30)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',30)),gen_random_uuid());
    dv:=revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Retorno');
    PERFORM revenda.fn_registrar_reembolso_cliente(a,dv,ba,pix,30,d,gen_random_uuid(),'Reembolso');
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='venda' AND tp_acao='INSERT' AND js_chave @> jsonb_build_object('cd_venda',v) AND cd_usuario=u) AND EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='venda_entrega_item' AND tp_acao='INSERT' AND js_chave @> jsonb_build_object('cd_venda_entrega_item',ei) AND cd_usuario=u)),false) THEN RAISE EXCEPTION 'TESTE 18 FALHOU - Venda e entrega auditadas'; END IF;
    RAISE NOTICE 'TESTE 18 OK - Venda e entrega auditadas';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='recebimento_cliente' AND tp_acao='INSERT' AND js_chave @> jsonb_build_object('cd_recebimento',r) AND cd_usuario=u) AND EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='recebimento_liquidacao' AND tp_acao='INSERT' AND cd_usuario=u)),false) THEN RAISE EXCEPTION 'TESTE 19 FALHOU - Recebimento e liquidacao auditados'; END IF;
    RAISE NOTICE 'TESTE 19 OK - Recebimento e liquidacao auditados';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='devolucao_venda' AND tp_acao='INSERT' AND js_chave @> jsonb_build_object('cd_devolucao',dv) AND cd_usuario=u) AND EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='devolucao_credito_movimento' AND tp_acao='INSERT' AND cd_usuario=u)),false) THEN RAISE EXCEPTION 'TESTE 20 FALHOU - Devolucao e reembolso auditados'; END IF;
    RAISE NOTICE 'TESTE 20 OK - Devolucao e reembolso auditados';
IF NOT coalesce(((SELECT qt_fisico FROM revenda.estoque_saldo WHERE cd_empresa=a AND cd_produto=p)=12 AND (SELECT vl_saldo FROM revenda.vw_conta_financeira_saldo WHERE cd_empresa=a AND cd_conta_financeira=ba)=500 AND NOT EXISTS(SELECT 1 FROM revenda.caixa_movimento WHERE cd_empresa=a AND tp_movimento='DESPESA_AVULSA')),false) THEN RAISE EXCEPTION 'TESTE 21 FALHOU - Auditoria nao interfere em caixa estoque nem obriga despesas'; END IF;
    RAISE NOTICE 'TESTE 21 OK - Auditoria nao interfere em caixa estoque nem obriga despesas';
j:=revenda.fn_dashboard_gerencial(a,d,d);
IF NOT coalesce(((j#>>'{resultado,vl_receita_produtos}')::numeric=0 AND (j#>>'{financeiro_atual,vl_a_pagar}')::numeric=20 AND (j#>>'{financeiro_atual,vl_a_receber}')::numeric=0),false) THEN RAISE EXCEPTION 'TESTE 22 FALHOU - Dashboard continua conciliando operacoes apos auditoria'; END IF;
    RAISE NOTICE 'TESTE 22 OK - Dashboard continua conciliando operacoes apos auditoria';
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND (nr_transacao<>txid_current() OR dt_evento IS NULL))),false) THEN RAISE EXCEPTION 'TESTE 23 FALHOU - Eventos desta transacao correlacionaveis'; END IF;
    RAISE NOTICE 'TESTE 23 OK - Eventos desta transacao correlacionaveis';
BEGIN
        INSERT INTO revenda.auditoria_evento DEFAULT VALUES;
        RAISE EXCEPTION 'TESTE 24 FALHOU - ADMIN nao consegue forjar evento';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 24 OK - ADMIN nao consegue forjar evento'; END;
BEGIN
        UPDATE revenda.auditoria_evento SET nm_tabela='alterado' WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 25 FALHOU - ADMIN nao altera trilha';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 25 OK - ADMIN nao altera trilha'; END;
BEGIN
        DELETE FROM revenda.auditoria_evento WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 26 FALHOU - ADMIN nao exclui trilha';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 26 OK - ADMIN nao exclui trilha'; END;
BEGIN
        TRUNCATE revenda.auditoria_evento;
        RAISE EXCEPTION 'TESTE 27 FALHOU - ADMIN nao trunca trilha';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 27 OK - ADMIN nao trunca trilha'; END;
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000122',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000122","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
    u uuid:='00000000-0000-4000-8000-000000000122'; d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    cli bigint:=current_setting('teste.cli_livre')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    pix bigint:=current_setting('teste.pix')::bigint;
    op uuid:=gen_random_uuid();
    v bigint; vi bigint; t bigint;
BEGIN
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.auditoria_evento)),false) THEN RAISE EXCEPTION 'TESTE 28 FALHOU - OPERADOR nao consulta auditoria'; END IF;
    RAISE NOTICE 'TESTE 28 OK - OPERADOR nao consulta auditoria';
-- Apos migration 014, o operador movimenta caixa pelo recebimento operacional.
    v:=revenda.fn_registrar_venda_financeira(a,cli,d,'AVISTA',
        jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',30)),
        gen_random_uuid());
    SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
    SELECT cd_conta_receber INTO t FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=a AND cd_venda=v;
    PERFORM revenda.fn_registrar_recebimento_cliente(a,cli,d,
        jsonb_build_array(jsonb_build_object('cd_conta_receber',t,'vl_baixa',30)),
        jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',30)),op);
    SELECT cd_operacao INTO op FROM revenda.caixa_movimento
        WHERE cd_empresa=a AND cd_usuario_cadastro=u AND tp_movimento='RECEBIMENTO_CLIENTE'
        ORDER BY cd_caixa_movimento DESC LIMIT 1;
    IF op IS NULL THEN RAISE EXCEPTION 'Recebimento operacional nao gerou movimento'; END IF;
    PERFORM set_config('teste.op_operador',op::text,true);
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.auditoria_evento)),false) THEN RAISE EXCEPTION 'TESTE 29 FALHOU - OPERADOR movimenta sem receber permissao de ler trilha'; END IF;
    RAISE NOTICE 'TESTE 29 OK - OPERADOR movimenta sem receber permissao de ler trilha';
BEGIN
        INSERT INTO revenda.auditoria_evento DEFAULT VALUES;
        RAISE EXCEPTION 'TESTE 30 FALHOU - OPERADOR nao insere auditoria diretamente';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 30 OK - OPERADOR nao insere auditoria diretamente'; END;
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000123',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000123","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
    u uuid:='00000000-0000-4000-8000-000000000123'; d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    cli bigint:=current_setting('teste.cli_livre')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    pix bigint:=current_setting('teste.pix')::bigint;

BEGIN
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.auditoria_evento)),false) THEN RAISE EXCEPTION 'TESTE 31 FALHOU - CONSULTA nao acessa trilha administrativa'; END IF;
    RAISE NOTICE 'TESTE 31 OK - CONSULTA nao acessa trilha administrativa';
IF NOT coalesce((revenda.fn_dashboard_gerencial(a,d,d) IS NOT NULL),false) THEN RAISE EXCEPTION 'TESTE 32 FALHOU - Perfil CONSULTA mantem dashboard anterior'; END IF;
    RAISE NOTICE 'TESTE 32 OK - Perfil CONSULTA mantem dashboard anterior';
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000124',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000124","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
    u uuid:='00000000-0000-4000-8000-000000000124'; d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    cli bigint:=current_setting('teste.cli_livre')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    pix bigint:=current_setting('teste.pix')::bigint;

BEGIN
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=b) AND NOT EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 33 FALHOU - ADMIN da empresa B nao recebe eventos da A'; END IF;
    RAISE NOTICE 'TESTE 33 OK - ADMIN da empresa B nao recebe eventos da A';
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000121',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000121","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
    u uuid:='00000000-0000-4000-8000-000000000121'; d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    cli bigint:=current_setting('teste.cli_livre')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    pix bigint:=current_setting('teste.pix')::bigint;

BEGIN
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='caixa_movimento' AND cd_operacao=current_setting('teste.op_operador')::uuid AND cd_usuario='00000000-0000-4000-8000-000000000122'::uuid AND tp_origem='AUTENTICADO')),false) THEN RAISE EXCEPTION 'TESTE 34 FALHOU - ADMIN identifica OPERADOR real na operacao de caixa'; END IF;
    RAISE NOTICE 'TESTE 34 OK - ADMIN identifica OPERADOR real na operacao de caixa';
END; $$;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$ BEGIN
BEGIN
        PERFORM 1 FROM revenda.auditoria_evento;
        RAISE EXCEPTION 'TESTE 35 FALHOU - Anonimo nao consulta auditoria';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 35 OK - Anonimo nao consulta auditoria'; END;
END; $$; RESET ROLE; SET LOCAL ROLE service_role; DO $$ BEGIN
BEGIN
        PERFORM 1 FROM revenda.auditoria_evento;
        RAISE EXCEPTION 'TESTE 36 FALHOU - Service role nao consulta auditoria diretamente';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 36 OK - Service role nao consulta auditoria diretamente'; END;
END; $$; RESET ROLE;
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; n0 bigint; tmp bigint;
    op_user uuid:='00000000-0000-4000-8000-000000000122';
BEGIN
UPDATE revenda.usuario_empresa SET tp_perfil='CONSULTA' WHERE cd_empresa=a AND cd_usuario=op_user;
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE cd_empresa=a AND nm_tabela='usuario_empresa' AND tp_acao='UPDATE' AND js_chave @> jsonb_build_object('cd_empresa',a,'cd_usuario',op_user) AND js_antes @> '{"tp_perfil":"OPERADOR"}'::jsonb AND js_depois @> '{"tp_perfil":"CONSULTA"}'::jsonb AND cd_usuario IS NULL AND tp_origem='BANCO')),false) THEN RAISE EXCEPTION 'TESTE 37 FALHOU - Alteracao administrativa de perfil auditada'; END IF;
    RAISE NOTICE 'TESTE 37 OK - Alteracao administrativa de perfil auditada';
BEGIN
        UPDATE revenda.auditoria_evento SET nm_tabela='alterado' WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 38 FALHOU - Trigger protege alteracao direta inclusive postgres';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 38 OK - Trigger protege alteracao direta inclusive postgres'; END;
BEGIN
        DELETE FROM revenda.auditoria_evento WHERE cd_empresa=a;
        RAISE EXCEPTION 'TESTE 39 FALHOU - Trigger protege exclusao direta inclusive postgres';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 39 OK - Trigger protege exclusao direta inclusive postgres'; END;
BEGIN
        TRUNCATE revenda.auditoria_evento;
        RAISE EXCEPTION 'TESTE 40 FALHOU - Trigger protege truncate inclusive postgres';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 40 OK - Trigger protege truncate inclusive postgres'; END;
BEGIN
        INSERT INTO revenda.auditoria_evento DEFAULT VALUES;
        RAISE EXCEPTION 'TESTE 41 FALHOU - Trigger protege insercao direta inclusive postgres';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 41 OK - Trigger protege insercao direta inclusive postgres'; END;
IF NOT coalesce(((SELECT count(*) FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE ns.nspname='revenda' AND t.tgname='trg_auditoria_capturar_012' AND t.tgenabled IN ('O','A') AND t.tgtype=29)=49),false) THEN RAISE EXCEPTION 'TESTE 42 FALHOU - Cobertura das 49 tabelas por empresa'; END IF;
    RAISE NOTICE 'TESTE 42 OK - Cobertura das 49 tabelas por empresa';
IF NOT coalesce(((SELECT count(*) FROM pg_tables WHERE schemaname='revenda')=51 AND NOT EXISTS(SELECT 1 FROM pg_tables WHERE schemaname='revenda' AND NOT rowsecurity)),false) THEN RAISE EXCEPTION 'TESTE 43 FALHOU - Todas as 51 tabelas mantem RLS'; END IF;
    RAISE NOTICE 'TESTE 43 OK - Todas as 51 tabelas mantem RLS';
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM pg_proc f JOIN pg_namespace ns ON ns.oid=f.pronamespace WHERE ns.nspname='revenda_privado' AND f.proname IN ('fn_auditoria_capturar_012','fn_auditoria_proteger_012') AND (has_function_privilege('anon',f.oid,'EXECUTE') OR has_function_privilege('authenticated',f.oid,'EXECUTE') OR has_function_privilege('service_role',f.oid,'EXECUTE')))),false) THEN RAISE EXCEPTION 'TESTE 44 FALHOU - Funcoes de captura e protecao nao expostas ao aplicativo'; END IF;
    RAISE NOTICE 'TESTE 44 OK - Funcoes de captura e protecao nao expostas ao aplicativo';
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.auditoria_evento WHERE nm_tabela IN ('usuario','auditoria_evento'))),false) THEN RAISE EXCEPTION 'TESTE 45 FALHOU - Sem log global de usuario ou recursao'; END IF;
    RAISE NOTICE 'TESTE 45 OK - Sem log global de usuario ou recursao';
END; $$;
SELECT 'APROVADO' AS resultado,45 AS qt_testes_aprovados,'AUDITORIA E RASTREABILIDADE VALIDADAS' AS mensagem;
ROLLBACK;
