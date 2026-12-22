/* MINHA REVENDA - Teste 013: Gestao financeira e dashboard.
 DEV como postgres em uma unica sessao. Em erro interrompa e execute ROLLBACK.
 Dados ficticios revertidos; sequences podem avancar. */
BEGIN;
INSERT INTO auth.users(id,aud,role,email,created_at,updated_at) VALUES
 ('00000000-0000-4000-8000-000000000111','authenticated','authenticated','dashboard-admin-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000112','authenticated','authenticated','dashboard-operador-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000113','authenticated','authenticated','dashboard-consulta-a@example.invalid',now(),now()),
 ('00000000-0000-4000-8000-000000000114','authenticated','authenticated','dashboard-admin-b@example.invalid',now(),now());
INSERT INTO revenda.usuario(cd_usuario,nm_usuario) VALUES
 ('00000000-0000-4000-8000-000000000111','ADMIN DASHBOARD A'),
 ('00000000-0000-4000-8000-000000000112','OPERADOR DASHBOARD A'),
 ('00000000-0000-4000-8000-000000000113','CONSULTA DASHBOARD A'),
 ('00000000-0000-4000-8000-000000000114','ADMIN DASHBOARD B');
INSERT INTO revenda.empresa(nm_empresa) VALUES ('EMPRESA DASHBOARD A'),('EMPRESA DASHBOARD B');
SELECT set_config('teste.empresa_a',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA DASHBOARD A';
SELECT set_config('teste.empresa_b',cd_empresa::text,true) FROM revenda.empresa WHERE nm_empresa='EMPRESA DASHBOARD B';
INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil) VALUES
 ('00000000-0000-4000-8000-000000000111',current_setting('teste.empresa_a')::bigint,'ADMIN'),
 ('00000000-0000-4000-8000-000000000112',current_setting('teste.empresa_a')::bigint,'OPERADOR'),
 ('00000000-0000-4000-8000-000000000113',current_setting('teste.empresa_a')::bigint,'CONSULTA'),
 ('00000000-0000-4000-8000-000000000114',current_setting('teste.empresa_b')::bigint,'ADMIN');

INSERT INTO revenda.cliente(cd_empresa,nm_cliente) VALUES
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DASH LIVRE'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DASH LIM'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DASH ZERO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DASH VENCIDO'),
 (current_setting('teste.empresa_a')::bigint,'CLIENTE DASH CANCELAR'),
 (current_setting('teste.empresa_b')::bigint,'CLIENTE DASH B');
SELECT set_config('teste.cli_livre',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DASH LIVRE';
SELECT set_config('teste.cli_lim',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DASH LIM';
SELECT set_config('teste.cli_zero',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DASH ZERO';
SELECT set_config('teste.cli_vencido',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DASH VENCIDO';
SELECT set_config('teste.cli_cancelar',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DASH CANCELAR';
SELECT set_config('teste.cli_b',cd_cliente::text,true) FROM revenda.cliente WHERE nm_cliente='CLIENTE DASH B';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO DASH A' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND nm_marca='Eudora';
INSERT INTO revenda.produto(cd_empresa,cd_marca,nm_produto)
SELECT cd_empresa,cd_marca,'PRODUTO DASH B' FROM revenda.marca WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND nm_marca='Eudora';
SELECT set_config('teste.prod_a',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO DASH A';
SELECT set_config('teste.prod_b',cd_produto::text,true) FROM revenda.produto WHERE nm_produto='PRODUTO DASH B';

INSERT INTO revenda.conta_financeira(cd_empresa,nm_conta_financeira,tp_conta) VALUES
 (current_setting('teste.empresa_a')::bigint,'CAIXA DASH A','DINHEIRO'),
 (current_setting('teste.empresa_a')::bigint,'BANCO DASH A','BANCO'),
 (current_setting('teste.empresa_b')::bigint,'BANCO DASH B','BANCO');
SELECT set_config('teste.cash',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='CAIXA DASH A';
SELECT set_config('teste.bank',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='BANCO DASH A';
SELECT set_config('teste.bank_b',cd_conta_financeira::text,true) FROM revenda.conta_financeira WHERE nm_conta_financeira='BANCO DASH B';
SELECT set_config('teste.pix',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='PIX';
SELECT set_config('teste.din',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='DINHEIRO';
SELECT set_config('teste.card',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_a')::bigint AND tp_forma_pagamento='CARTAO_CREDITO';
SELECT set_config('teste.pix_b',cd_forma_pagamento::text,true) FROM revenda.forma_pagamento WHERE cd_empresa=current_setting('teste.empresa_b')::bigint AND tp_forma_pagamento='PIX';
INSERT INTO revenda.fornecedor(cd_empresa,nm_fornecedor) VALUES (current_setting('teste.empresa_a')::bigint,'FORNECEDOR DASH A');
SELECT set_config('teste.forn_a',cd_fornecedor::text,true) FROM revenda.fornecedor WHERE nm_fornecedor='FORNECEDOR DASH A';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000111',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000111","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
    cli bigint:=current_setting('teste.cli_livre')::bigint; cli2 bigint:=current_setting('teste.cli_lim')::bigint;
    p bigint:=current_setting('teste.prod_a')::bigint; ba bigint:=current_setting('teste.bank')::bigint;
    ca bigint:=current_setting('teste.cash')::bigint; pix bigint:=current_setting('teste.pix')::bigint;
    card bigint:=current_setting('teste.card')::bigint; forn bigint:=current_setting('teste.forn_a')::bigint;
    d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    v bigint; vi bigint; en bigint; ei bigint; t1 bigint; t2 bigint; r bigint; f bigint; dv bigint;
    cat bigint; c bigint; parc bigint; pag bigint; nova bigint; tn bigint;
    op uuid; j jsonb;
BEGIN
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{resultado,vl_resultado_gerencial}')::numeric=0 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=0 AND (j#>>'{financeiro_atual,vl_a_receber}')::numeric=0),false) THEN RAISE EXCEPTION 'TESTE 01 FALHOU - Empresa vazia possui indicadores financeiros zerados'; END IF;
    RAISE NOTICE 'TESTE 01 OK - Empresa vazia possui indicadores financeiros zerados';
IF NOT coalesce((j->'top_produtos'='[]'::jsonb AND j->'top_clientes'='[]'::jsonb AND j#>'{resultado,pc_margem_bruta}'='null'::jsonb),false) THEN RAISE EXCEPTION 'TESTE 02 FALHOU - Rankings vazios e margem indefinida sem receita'; END IF;
    RAISE NOTICE 'TESTE 02 OK - Rankings vazios e margem indefinida sem receita';
BEGIN
        PERFORM revenda.fn_dashboard_gerencial(a,d,d-1);
        RAISE EXCEPTION 'TESTE 03 FALHOU - Datas invertidas bloqueadas';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 03 OK - Datas invertidas bloqueadas'; END;
BEGIN
        PERFORM revenda.fn_dashboard_operacional(a,d,d+1);
        RAISE EXCEPTION 'TESTE 04 FALHOU - Periodo futuro bloqueado';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 04 OK - Periodo futuro bloqueado'; END;
BEGIN
        PERFORM revenda.fn_dashboard_gerencial(a,d-366,d);
        RAISE EXCEPTION 'TESTE 05 FALHOU - Periodo acima de 366 dias bloqueado';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 05 OK - Periodo acima de 366 dias bloqueado'; END;
BEGIN
        PERFORM revenda.fn_dashboard_gerencial(a,NULL,d);
        RAISE EXCEPTION 'TESTE 06 FALHOU - Data nula bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 06 OK - Data nula bloqueada'; END;
BEGIN
        PERFORM revenda.fn_dashboard_gerencial(a,'infinity'::date,d);
        RAISE EXCEPTION 'TESTE 07 FALHOU - Data infinita bloqueada';
    EXCEPTION WHEN check_violation THEN RAISE NOTICE 'TESTE 07 OK - Data infinita bloqueada'; END;
BEGIN
        PERFORM revenda.fn_dashboard_gerencial(b,d,d);
        RAISE EXCEPTION 'TESTE 08 FALHOU - ADMIN nao consulta dashboard de outra empresa';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 08 OK - ADMIN nao consulta dashboard de outra empresa'; END;
UPDATE revenda.cliente SET vl_limite_credito=1000 WHERE cd_cliente=cli;
    UPDATE revenda.cliente SET vl_limite_credito=1000 WHERE cd_cliente=cli2;
    UPDATE revenda.forma_pagamento SET pc_taxa_referencia=2,qt_dias_liquidacao=30 WHERE cd_forma_pagamento=card;
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'SALDO_INICIAL',20,d-2,gen_random_uuid(),'Inicial',200);
    PERFORM revenda.fn_registrar_movimento_caixa(a,ba,'SALDO_INICIAL',500,d-2,'Inicial',gen_random_uuid());
    v:=revenda.fn_registrar_venda_financeira(a,cli,d-1,'PARCELADO',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',3,'tp_atendimento','ESTOQUE','vl_preco_unitario',100)),gen_random_uuid(),p_acrescimo=>30,p_qt_parcelas=>2,p_periodicidade=>'MENSAL',p_primeiro_vencimento=>d+30);
    SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=v;
    SELECT cd_conta_receber INTO t1 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=1;
    SELECT cd_conta_receber INTO t2 FROM revenda.vw_conta_receber_saldo WHERE cd_venda=v AND nr_parcela=2;
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{vendas,qt_vendas_registradas}')::numeric=1 AND (j#>>'{vendas,vl_vendas_registradas}')::numeric=330 AND (j#>>'{resultado,vl_receita_produtos}')::numeric=0 AND (j#>>'{financeiro_atual,vl_a_receber}')::numeric=330 AND (j#>>'{posicao_atual,qt_unidades_pendentes}')::numeric=3),false) THEN RAISE EXCEPTION 'TESTE 09 FALHOU - Venda registrada nao representa entrega nem lucro'; END IF;
    RAISE NOTICE 'TESTE 09 OK - Venda registrada nao representa entrega nem lucro';
IF NOT coalesce(((j#>>'{caixa,vl_saldo_abertura}')::numeric=500 AND (j#>>'{caixa,vl_variacao_caixa}')::numeric=0 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=0),false) THEN RAISE EXCEPTION 'TESTE 10 FALHOU - Saldo inicial anterior ao periodo nao representa receita'; END IF;
    RAISE NOTICE 'TESTE 10 OK - Saldo inicial anterior ao periodo nao representa receita';
en:=revenda.fn_registrar_entrega_venda(a,v,d-1,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',2)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
j:=revenda.fn_dashboard_gerencial(a,d-1,d-1);
IF NOT coalesce(((j#>>'{resultado,vl_receita_produtos}')::numeric=200 AND (j#>>'{resultado,vl_custo_produtos}')::numeric=20 AND (j#>>'{resultado,vl_lucro_bruto}')::numeric=180 AND (j#>>'{resultado,vl_resultado_financeiro}')::numeric=20 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=200),false) THEN RAISE EXCEPTION 'TESTE 11 FALHOU - Entrega parcial reconhece receita custo e acrescimo proporcional'; END IF;
    RAISE NOTICE 'TESTE 11 OK - Entrega parcial reconhece receita custo e acrescimo proporcional';
IF NOT coalesce(((j#>>'{caixa,vl_variacao_caixa}')::numeric=0 AND (j#>>'{resultado,pc_margem_bruta}')::numeric=90 AND (j#>>'{posicao_atual,qt_unidades_pendentes}')::numeric=1),false) THEN RAISE EXCEPTION 'TESTE 12 FALHOU - Venda lucrativa nao presume dinheiro em caixa'; END IF;
    RAISE NOTICE 'TESTE 12 OK - Venda lucrativa nao presume dinheiro em caixa';
r:=revenda.fn_registrar_recebimento_cliente(a,cli,d-1,jsonb_build_array(jsonb_build_object('cd_conta_receber',t1,'vl_baixa',100,'vl_acrescimo',5,'vl_desconto',2)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',103)),gen_random_uuid());
    SELECT cd_categoria_despesa INTO cat FROM revenda.categoria_despesa WHERE cd_empresa=a AND nm_categoria_despesa='Embalagens';
    op:=gen_random_uuid();
    PERFORM revenda.fn_registrar_movimento_caixa(a,ba,'DESPESA_AVULSA',15,d-1,'Embalagem',op,NULL,cat);
j:=revenda.fn_dashboard_gerencial(a,d-1,d-1);
IF NOT coalesce(((j#>>'{resultado,vl_receita_produtos}')::numeric=200 AND (j#>>'{resultado,vl_resultado_financeiro}')::numeric=23 AND (j#>>'{caixa,vl_recebimentos_liquidos}')::numeric=103 AND (j#>>'{financeiro_atual,vl_a_receber}')::numeric=230),false) THEN RAISE EXCEPTION 'TESTE 13 FALHOU - Recebimento principal nao duplica receita e encargos entram uma vez'; END IF;
    RAISE NOTICE 'TESTE 13 OK - Recebimento principal nao duplica receita e encargos entram uma vez';
IF NOT coalesce(((j#>>'{resultado,vl_despesas}')::numeric=15 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=188 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=588 AND (j#>>'{resultado,vl_lucro_bruto}')::numeric=180),false) THEN RAISE EXCEPTION 'TESTE 14 FALHOU - Despesa opcional reduz resultado e caixa sem alterar margem bruta'; END IF;
    RAISE NOTICE 'TESTE 14 OK - Despesa opcional reduz resultado e caixa sem alterar margem bruta';
PERFORM revenda.fn_registrar_entrega_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
    PERFORM revenda.fn_estornar_operacao_caixa(a,op,gen_random_uuid(),d,'Estorno embalagem');
    PERFORM revenda.fn_registrar_movimento_caixa(a,ba,'DESPESA_AVULSA',5,d,'Sem categoria',gen_random_uuid());
    PERFORM revenda.fn_registrar_movimento_caixa(a,ba,'RECEITA_AVULSA',40,d,'Aporte',gen_random_uuid());
    PERFORM revenda.fn_registrar_movimento_caixa(a,ba,'TRANSFERENCIA',50,d,'Transferencia',gen_random_uuid(),NULL,NULL,ca);
    dv:=revenda.fn_registrar_devolucao_venda(a,v,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Retorno');
    PERFORM revenda.fn_registrar_movimento_estoque(a,p,'PERDA',1,d,gen_random_uuid(),'Perda');
j:=revenda.fn_dashboard_gerencial(a,d,d);
IF NOT coalesce(((j#>>'{resultado,vl_receita_produtos}')::numeric=0 AND (j#>>'{resultado,vl_custo_produtos}')::numeric=0 AND (j#>>'{resultado,vl_lucro_bruto}')::numeric=0 AND (j#>>'{resultado,vl_resultado_financeiro}')::numeric=0),false) THEN RAISE EXCEPTION 'TESTE 15 FALHOU - Entrega e devolucao em datas proprias fecham resultado comercial'; END IF;
    RAISE NOTICE 'TESTE 15 OK - Entrega e devolucao em datas proprias fecham resultado comercial';
IF NOT coalesce(((j#>>'{resultado,vl_despesas}')::numeric=-10 AND (j#>>'{resultado,vl_ajustes_estoque}')::numeric=-10 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=0),false) THEN RAISE EXCEPTION 'TESTE 16 FALHOU - Estorno de despesa na data efetiva e perda de estoque'; END IF;
    RAISE NOTICE 'TESTE 16 OK - Estorno de despesa na data efetiva e perda de estoque';
IF NOT coalesce(((j#>>'{caixa,vl_transferencias_liquidas}')::numeric=0 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=638 AND (j#>>'{resultado,vl_receitas_avulsas_nao_classificadas}')::numeric=40),false) THEN RAISE EXCEPTION 'TESTE 17 FALHOU - Transferencia nao altera caixa consolidado e aporte fica separado'; END IF;
    RAISE NOTICE 'TESTE 17 OK - Transferencia nao altera caixa consolidado e aporte fica separado';
IF NOT coalesce(((j#>>'{financeiro_atual,vl_a_receber}')::numeric=120 AND (j#>>'{financeiro_atual,vl_custo_estoque_atual}')::numeric=170 AND (j#>>'{financeiro_atual,vl_saldo_caixa_atual}')::numeric=638),false) THEN RAISE EXCEPTION 'TESTE 18 FALHOU - Agenda nao duplica valor devolvido e estoque concilia'; END IF;
    RAISE NOTICE 'TESTE 18 OK - Agenda nao duplica valor devolvido e estoque concilia';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_despesa_categoria_diaria WHERE cd_empresa=a AND dt_movimento=d AND cd_categoria_despesa=cat AND vl_estornos=15 AND vl_despesa_liquida=-15) AND EXISTS(SELECT 1 FROM revenda.vw_despesa_categoria_diaria WHERE cd_empresa=a AND dt_movimento=d AND cd_categoria_despesa IS NULL AND vl_despesa_liquida=5)),false) THEN RAISE EXCEPTION 'TESTE 19 FALHOU - Categoria opcional e estorno preservam classificacao original'; END IF;
    RAISE NOTICE 'TESTE 19 OK - Categoria opcional e estorno preservam classificacao original';
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{resultado,vl_receita_produtos}')::numeric=200 AND (j#>>'{resultado,vl_custo_produtos}')::numeric=20 AND (j#>>'{resultado,vl_lucro_bruto}')::numeric=180 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=188 AND (j#>>'{resultado,vl_despesas}')::numeric=5),false) THEN RAISE EXCEPTION 'TESTE 20 FALHOU - Periodo completo concilia vendas liquidas e resultado'; END IF;
    RAISE NOTICE 'TESTE 20 OK - Periodo completo concilia vendas liquidas e resultado';
IF NOT coalesce(((j#>>'{desempenho,qt_entregue}')::numeric=3 AND (j#>>'{desempenho,qt_devolvida}')::numeric=1 AND (j#>>'{desempenho,qt_liquida}')::numeric=2),false) THEN RAISE EXCEPTION 'TESTE 21 FALHOU - Ranking produto desconta devolucao'; END IF;
    RAISE NOTICE 'TESTE 21 OK - Ranking produto desconta devolucao';
IF NOT coalesce(((j#>>'{top_produtos,0,vl_receita_liquida}')::numeric=200 AND (j#>>'{top_clientes,0,vl_receita_liquida}')::numeric=200),false) THEN RAISE EXCEPTION 'TESTE 22 FALHOU - Rankings comerciais por receita entregue liquida'; END IF;
    RAISE NOTICE 'TESTE 22 OK - Rankings comerciais por receita entregue liquida';
r:=revenda.fn_registrar_recebimento_cliente(a,cli,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',t2,'vl_baixa',50)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',card,'cd_conta_financeira',ba,'vl_recebido',50)),gen_random_uuid());
    SELECT cd_recebimento_forma INTO f FROM revenda.recebimento_forma WHERE cd_empresa=a AND cd_recebimento=r;
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{financeiro_atual,vl_a_receber}')::numeric=70 AND (j#>>'{financeiro_atual,vl_liquidacoes_pendentes_liquido_previsto}')::numeric=49 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=638 AND (j#>>'{resultado,vl_taxas}')::numeric=0),false) THEN RAISE EXCEPTION 'TESTE 23 FALHOU - Cartao pendente baixa cliente mas nao entra no caixa e taxa prevista nao e despesa'; END IF;
    RAISE NOTICE 'TESTE 23 OK - Cartao pendente baixa cliente mas nao entra no caixa e taxa prevista nao e despesa';
PERFORM revenda.fn_liquidar_recebimento_cliente(a,f,gen_random_uuid(),d,2);
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{financeiro_atual,vl_liquidacoes_pendentes_liquido_previsto}')::numeric=0 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=686 AND (j#>>'{caixa,vl_recebimentos_liquidos}')::numeric=151 AND (j#>>'{resultado,vl_taxas}')::numeric=2 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=186),false) THEN RAISE EXCEPTION 'TESTE 24 FALHOU - Liquidacao efetiva contabiliza taxa real e valor liquido'; END IF;
    RAISE NOTICE 'TESTE 24 OK - Liquidacao efetiva contabiliza taxa real e valor liquido';
c:=revenda.fn_registrar_compra(a,forn,d,jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',2,'vl_unitario',15)),jsonb_build_array(jsonb_build_object('dt_vencimento',d+30,'vl_parcela',40)),gen_random_uuid(),p_frete=>4,p_acrescimo=>6);
    SELECT cd_compra_parcela INTO parc FROM revenda.compra_parcela WHERE cd_empresa=a AND cd_compra=c;
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{financeiro_atual,vl_a_pagar}')::numeric=40 AND (j#>>'{financeiro_atual,vl_custo_estoque_atual}')::numeric=170 AND (j#>>'{resultado,vl_resultado_financeiro}')::numeric=17 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=180),false) THEN RAISE EXCEPTION 'TESTE 25 FALHOU - Compra pendente cria obrigacao sem criar estoque ou duplicar custo'; END IF;
    RAISE NOTICE 'TESTE 25 OK - Compra pendente cria obrigacao sem criar estoque ou duplicar custo';
pag:=revenda.fn_registrar_pagamento_fornecedor(a,forn,ba,pix,d,jsonb_build_array(jsonb_build_object('cd_compra_parcela',parc,'vl_baixa',20,'vl_acrescimo',2,'vl_desconto',1)),gen_random_uuid());
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{financeiro_atual,vl_a_pagar}')::numeric=20 AND (j#>>'{caixa,vl_pagamentos_fornecedor}')::numeric=21 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=665 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=179),false) THEN RAISE EXCEPTION 'TESTE 26 FALHOU - Pagamento fornecedor separa principal e encargos'; END IF;
    RAISE NOTICE 'TESTE 26 OK - Pagamento fornecedor separa principal e encargos';
PERFORM revenda.fn_estornar_pagamento_fornecedor(a,pag,gen_random_uuid(),d,'Estorno fornecedor');
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{financeiro_atual,vl_a_pagar}')::numeric=40 AND (j#>>'{caixa,vl_pagamentos_fornecedor}')::numeric=0 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=686 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=180),false) THEN RAISE EXCEPTION 'TESTE 27 FALHOU - Estorno fornecedor reabre obrigacao e reverte caixa e encargos'; END IF;
    RAISE NOTICE 'TESTE 27 OK - Estorno fornecedor reabre obrigacao e reverte caixa e encargos';
nova:=revenda.fn_registrar_venda_financeira(a,cli2,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ESTOQUE','vl_preco_unitario',20)),gen_random_uuid());
    SELECT cd_venda_item INTO vi FROM revenda.venda_item WHERE cd_empresa=a AND cd_venda=nova;
    SELECT cd_conta_receber INTO tn FROM revenda.vw_conta_receber_saldo WHERE cd_venda=nova;
    PERFORM revenda.fn_registrar_recebimento_cliente(a,cli2,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',tn,'vl_baixa',20)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',pix,'cd_conta_financeira',ba,'vl_recebido',20)),gen_random_uuid());
    en:=revenda.fn_registrar_entrega_venda(a,nova,d,jsonb_build_array(jsonb_build_object('cd_venda_item',vi,'qt_entregue',1)),gen_random_uuid());
    SELECT cd_venda_entrega_item INTO ei FROM revenda.venda_entrega_item WHERE cd_empresa=a AND cd_venda_entrega=en;
    dv:=revenda.fn_registrar_devolucao_venda(a,nova,d,jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',ei,'qt_devolvida',1,'tp_condicao','REVENDA')),gen_random_uuid(),'Devolucao paga');
    PERFORM revenda.fn_registrar_reembolso_cliente(a,dv,ba,pix,10,d,gen_random_uuid(),'Reembolso parcial');
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{financeiro_atual,vl_creditos_clientes}')::numeric=10 AND (j#>>'{caixa,vl_reembolsos}')::numeric=10 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=696 AND (j#>>'{resultado,vl_receita_produtos}')::numeric=200 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=180),false) THEN RAISE EXCEPTION 'TESTE 28 FALHOU - Devolucao paga cria credito e reembolso nao reduz lucro duas vezes'; END IF;
    RAISE NOTICE 'TESTE 28 OK - Devolucao paga cria credito e reembolso nao reduz lucro duas vezes';
IF NOT coalesce((EXISTS(SELECT 1 FROM revenda.vw_agenda_financeira WHERE cd_empresa=a AND tp_origem='CREDITO_DEVOLUCAO' AND cd_origem=dv AND tp_prazo='SEM_DATA' AND vl_previsto=-10)),false) THEN RAISE EXCEPTION 'TESTE 29 FALHOU - Credito do cliente aparece como obrigacao sem data'; END IF;
    RAISE NOTICE 'TESTE 29 OK - Credito do cliente aparece como obrigacao sem data';
nova:=revenda.fn_registrar_venda_financeira(a,cli2,d,'AVISTA',jsonb_build_array(jsonb_build_object('cd_produto',p,'qt_produto',1,'tp_atendimento','ENCOMENDA','vl_preco_unitario',50)),gen_random_uuid());
    SELECT cd_conta_receber INTO tn FROM revenda.vw_conta_receber_saldo WHERE cd_venda=nova;
    r:=revenda.fn_registrar_recebimento_cliente(a,cli2,d,jsonb_build_array(jsonb_build_object('cd_conta_receber',tn,'vl_baixa',50,'vl_acrescimo',3,'vl_desconto',1)),jsonb_build_array(jsonb_build_object('cd_forma_pagamento',card,'cd_conta_financeira',ba,'vl_recebido',52)),gen_random_uuid());
    SELECT cd_recebimento_forma INTO f FROM revenda.recebimento_forma WHERE cd_empresa=a AND cd_recebimento=r;
    PERFORM revenda.fn_liquidar_recebimento_cliente(a,f,gen_random_uuid(),d,1);
    PERFORM revenda.fn_estornar_recebimento_cliente(a,r,gen_random_uuid(),d,'Estorno tecnico');
    PERFORM revenda.fn_cancelar_venda(a,nova,'Cancelar encomenda');
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{resultado,vl_taxas}')::numeric=2 AND (j#>>'{resultado,vl_resultado_gerencial}')::numeric=180 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=696 AND (j#>>'{vendas,qt_vendas_canceladas}')::numeric=1 AND (j#>>'{financeiro_atual,vl_a_receber}')::numeric=70),false) THEN RAISE EXCEPTION 'TESTE 30 FALHOU - Estorno de recebimento reverte encargos taxa e caixa; cancelamento sem receita'; END IF;
    RAISE NOTICE 'TESTE 30 OK - Estorno de recebimento reverte encargos taxa e caixa; cancelamento sem receita';
IF NOT coalesce((j#>>'{financeiro_atual,dt_posicao}'=d::text AND j#>>'{posicao_atual,dt_posicao}'=d::text),false) THEN RAISE EXCEPTION 'TESTE 31 FALHOU - Posicao atual explicitamente datada'; END IF;
    RAISE NOTICE 'TESTE 31 OK - Posicao atual explicitamente datada';
j:=revenda.fn_dashboard_gerencial(a,d-1,d-1);
IF NOT coalesce(((j#>>'{resultado,vl_resultado_gerencial}')::numeric=188 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=588 AND (j#>>'{financeiro_atual,vl_saldo_caixa_atual}')::numeric=696),false) THEN RAISE EXCEPTION 'TESTE 32 FALHOU - Relatorio historico nao reescreve resultado ou caixa anterior'; END IF;
    RAISE NOTICE 'TESTE 32 OK - Relatorio historico nao reescreve resultado ou caixa anterior';
IF NOT coalesce(((SELECT sum(vl_movimento) FROM revenda.caixa_movimento WHERE cd_empresa=a)=(SELECT sum(vl_variacao_caixa) FROM revenda.vw_fluxo_caixa_diario WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 33 FALHOU - Fluxo diario concilia com livro de caixa'; END IF;
    RAISE NOTICE 'TESTE 33 OK - Fluxo diario concilia com livro de caixa';
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000112',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000112","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
 d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; j jsonb;
BEGIN
j:=revenda.fn_dashboard_operacional(a,d-1,d);
IF NOT coalesce(((j#>>'{desempenho,vl_receita_produtos}')::numeric=200),false) THEN RAISE EXCEPTION 'TESTE 34 FALHOU - Operador consulta desempenho comercial sem custos'; END IF;
    RAISE NOTICE 'TESTE 34 OK - Operador consulta desempenho comercial sem custos';
IF NOT coalesce((NOT (j ? 'resultado' OR j ? 'caixa' OR j ? 'financeiro_atual')),false) THEN RAISE EXCEPTION 'TESTE 35 FALHOU - JSON operacional nao revela resultado financeiro'; END IF;
    RAISE NOTICE 'TESTE 35 OK - JSON operacional nao revela resultado financeiro';
BEGIN
        PERFORM revenda.fn_dashboard_gerencial(a,d,d);
        RAISE EXCEPTION 'TESTE 36 FALHOU - Operador nao acessa dashboard gerencial';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 36 OK - Operador nao acessa dashboard gerencial'; END;
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.vw_resultado_evento) AND NOT EXISTS(SELECT 1 FROM revenda.vw_resultado_diario) AND NOT EXISTS(SELECT 1 FROM revenda.vw_caixa_movimento_classificado) AND NOT EXISTS(SELECT 1 FROM revenda.vw_fluxo_caixa_diario) AND NOT EXISTS(SELECT 1 FROM revenda.vw_despesa_categoria_diaria) AND NOT EXISTS(SELECT 1 FROM revenda.vw_agenda_financeira)),false) THEN RAISE EXCEPTION 'TESTE 37 FALHOU - Operador nao acessa views financeiras mesmo diretamente'; END IF;
    RAISE NOTICE 'TESTE 37 OK - Operador nao acessa views financeiras mesmo diretamente';
BEGIN
        PERFORM revenda.fn_dashboard_operacional(b,d,d);
        RAISE EXCEPTION 'TESTE 38 FALHOU - Operador nao acessa outra empresa';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 38 OK - Operador nao acessa outra empresa'; END;
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000113',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000113","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
 d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; j jsonb;
BEGIN
j:=revenda.fn_dashboard_gerencial(a,d-1,d);
IF NOT coalesce(((j#>>'{resultado,vl_resultado_gerencial}')::numeric=180 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=696),false) THEN RAISE EXCEPTION 'TESTE 39 FALHOU - CONSULTA visualiza mesmo resultado gerencial do ADMIN'; END IF;
    RAISE NOTICE 'TESTE 39 OK - CONSULTA visualiza mesmo resultado gerencial do ADMIN';
BEGIN
        PERFORM revenda.fn_registrar_movimento_caixa(a,1,'RECEITA_AVULSA',1,d,'Consulta',gen_random_uuid());
        RAISE EXCEPTION 'TESTE 40 FALHOU - CONSULTA continua sem permissao de movimentar';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 40 OK - CONSULTA continua sem permissao de movimentar'; END;
END; $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000114',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000114","role":"authenticated"}',true);
DO $$
DECLARE a bigint:=current_setting('teste.empresa_a')::bigint; b bigint:=current_setting('teste.empresa_b')::bigint;
 d date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; j jsonb;
BEGIN
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM revenda.vw_resultado_diario WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_fluxo_caixa_diario WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_despesa_categoria_diaria WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_agenda_financeira WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_desempenho_produto_diario WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_desempenho_cliente_diario WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_resultado_evento WHERE cd_empresa=a) AND NOT EXISTS(SELECT 1 FROM revenda.vw_caixa_movimento_classificado WHERE cd_empresa=a)),false) THEN RAISE EXCEPTION 'TESTE 41 FALHOU - Isolamento multiempresa nas oito views'; END IF;
    RAISE NOTICE 'TESTE 41 OK - Isolamento multiempresa nas oito views';
BEGIN
        PERFORM revenda.fn_dashboard_operacional(a,d,d);
        RAISE EXCEPTION 'TESTE 42 FALHOU - RPC bloqueia empresa alheia';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 42 OK - RPC bloqueia empresa alheia'; END;
j:=revenda.fn_dashboard_gerencial(b,d-1,d);
IF NOT coalesce(((j#>>'{resultado,vl_receita_produtos}')::numeric=0 AND (j#>>'{caixa,vl_saldo_fechamento}')::numeric=0 AND (j#>>'{financeiro_atual,vl_a_receber}')::numeric=0),false) THEN RAISE EXCEPTION 'TESTE 43 FALHOU - Empresa B permanece sem dados da empresa A'; END IF;
    RAISE NOTICE 'TESTE 43 OK - Empresa B permanece sem dados da empresa A';
END; $$;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','',true);
SELECT set_config('request.jwt.claims','{}',true);
SET LOCAL ROLE anon;
DO $$ BEGIN
BEGIN
        PERFORM 1 FROM revenda.vw_resultado_diario;
        RAISE EXCEPTION 'TESTE 44 FALHOU - Anonimo nao consulta relatorio';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 44 OK - Anonimo nao consulta relatorio'; END;
BEGIN
        PERFORM revenda.fn_dashboard_operacional(1,current_date,current_date);
        RAISE EXCEPTION 'TESTE 45 FALHOU - Anonimo nao executa RPC';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'TESTE 45 OK - Anonimo nao executa RPC'; END;
END; $$;
RESET ROLE;
DO $$ BEGIN
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace ns ON ns.oid=c.relnamespace WHERE ns.nspname='revenda' AND c.relkind='r' AND NOT c.relrowsecurity)),false) THEN RAISE EXCEPTION 'TESTE 46 FALHOU - Todas as tabelas mantem RLS'; END IF;
    RAISE NOTICE 'TESTE 46 OK - Todas as tabelas mantem RLS';
IF NOT coalesce((NOT EXISTS(SELECT 1 FROM pg_proc f JOIN pg_namespace ns ON ns.oid=f.pronamespace WHERE ns.nspname='revenda' AND f.proname IN ('fn_dashboard_gerencial','fn_dashboard_operacional') AND (f.prosecdef OR has_function_privilege('anon',f.oid,'EXECUTE') OR has_function_privilege('service_role',f.oid,'EXECUTE') OR NOT has_function_privilege('authenticated',f.oid,'EXECUTE')))),false) THEN RAISE EXCEPTION 'TESTE 47 FALHOU - RPCs invoker sem acesso anonimo ou service role'; END IF;
    RAISE NOTICE 'TESTE 47 OK - RPCs invoker sem acesso anonimo ou service role';
END; $$;
SELECT 'APROVADO' AS resultado,47 AS qt_testes_aprovados,'GESTAO FINANCEIRA E DASHBOARD VALIDADOS' AS mensagem;
ROLLBACK;
