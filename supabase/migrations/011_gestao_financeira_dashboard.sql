/*
 MINHA REVENDA - Migration 011: Gestao financeira e dashboard
 PostgreSQL 17 / Supabase | DEV | migrations 001 a 010
 Views e RPC exclusivamente de leitura; despesas ja existem na 004.
 Resultado gerencial misto: mercadorias por entrega/devolucao, ajustes
 financeiros na data do evento, despesas avulsas quando movimentadas.
 Nao e demonstracao contabil/fiscal. Receita avulsa fica separada, pois pode
 representar aporte e nao existe classificacao contabil dessa entrada na 004.
*/
BEGIN;

-- Estorno contabilizado na data de ocorrencia, com classificacao do original.
-- Visibilidade completa exclusivamente ADMIN e CONSULTA (inclusive agregados).
CREATE VIEW revenda.vw_caixa_movimento_classificado WITH (security_invoker=true) AS
SELECT m.cd_empresa,m.cd_caixa_movimento,m.cd_conta_financeira,m.dt_movimento,
    m.cd_operacao,m.nr_item,m.tp_movimento,m.cd_movimento_origem,
    CASE WHEN m.tp_movimento='ESTORNO' THEN o.tp_movimento ELSE m.tp_movimento END AS tp_classificacao,
    CASE WHEN m.tp_movimento='ESTORNO' THEN o.cd_categoria_despesa ELSE m.cd_categoria_despesa END AS cd_categoria_despesa,
    m.vl_movimento,m.ds_movimento,m.cd_usuario_cadastro,
    greatest(m.vl_movimento,0::numeric) AS vl_entrada,
    greatest(-m.vl_movimento,0::numeric) AS vl_saida
FROM revenda.caixa_movimento m LEFT JOIN revenda.caixa_movimento o
    ON o.cd_empresa=m.cd_empresa AND o.cd_caixa_movimento=m.cd_movimento_origem
WHERE revenda_privado.fn_usuario_tem_perfil(m.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[]);

CREATE VIEW revenda.vw_fluxo_caixa_diario WITH (security_invoker=true) AS
SELECT cd_empresa,cd_conta_financeira,dt_movimento,
    sum(vl_entrada) AS vl_entradas_brutas,sum(vl_saida) AS vl_saidas_brutas,
    coalesce(sum(vl_movimento) FILTER (WHERE tp_classificacao='SALDO_INICIAL'),0) AS vl_saldo_inicial_lancado,
    coalesce(sum(vl_movimento) FILTER (WHERE tp_classificacao='RECEBIMENTO_CLIENTE'),0) AS vl_recebimentos_liquidos,
    -coalesce(sum(vl_movimento) FILTER (WHERE tp_classificacao='PAGAMENTO_FORNECEDOR'),0) AS vl_pagamentos_fornecedor,
    -coalesce(sum(vl_movimento) FILTER (WHERE tp_classificacao='REEMBOLSO_CLIENTE'),0) AS vl_reembolsos,
    coalesce(sum(vl_movimento) FILTER (WHERE tp_classificacao='RECEITA_AVULSA'),0) AS vl_receitas_avulsas,
    -coalesce(sum(vl_movimento) FILTER (WHERE tp_classificacao='DESPESA_AVULSA'),0) AS vl_despesas_avulsas,
    coalesce(sum(vl_movimento) FILTER (WHERE tp_classificacao='TRANSFERENCIA'),0) AS vl_transferencias_liquidas,
    sum(vl_movimento) AS vl_variacao_caixa
FROM revenda.vw_caixa_movimento_classificado GROUP BY cd_empresa,cd_conta_financeira,dt_movimento;

CREATE VIEW revenda.vw_despesa_categoria_diaria WITH (security_invoker=true) AS
SELECT m.cd_empresa,m.dt_movimento,m.cd_categoria_despesa,
    coalesce(c.nm_categoria_despesa,'Sem categoria') AS nm_categoria_despesa,
    coalesce(sum(-m.vl_movimento) FILTER (WHERE m.tp_movimento<>'ESTORNO'),0) AS vl_despesas,
    coalesce(sum(m.vl_movimento) FILTER (WHERE m.tp_movimento='ESTORNO'),0) AS vl_estornos,
    -sum(m.vl_movimento) AS vl_despesa_liquida
FROM revenda.vw_caixa_movimento_classificado m LEFT JOIN revenda.categoria_despesa c
    ON c.cd_empresa=m.cd_empresa AND c.cd_categoria_despesa=m.cd_categoria_despesa
WHERE m.tp_classificacao='DESPESA_AVULSA'
GROUP BY m.cd_empresa,m.dt_movimento,m.cd_categoria_despesa,c.nm_categoria_despesa;

-- Nucleo de resultado em eventos, valores com sinal. Uma linha por origem/tipo.
-- Custo: saida de venda positiva, retorno ao estoque negativo; perda por avaria
-- devolvida ja permanece no custo da venda. Nao cobrar novamente como despesa.
CREATE VIEW revenda.vw_resultado_evento WITH (security_invoker=true) AS
WITH entregas AS (
    SELECT e.cd_empresa,e.cd_venda,e.cd_venda_entrega,e.dt_entrega,
        sum(i.vl_receita_liquida) AS receita,sum(-m.vl_custo_movimento) AS custo,
        v.vl_liquido_produtos,v.vl_acrescimo_financeiro
    FROM revenda.venda_entrega e
    JOIN revenda.venda_entrega_item i USING(cd_empresa,cd_venda_entrega)
    JOIN revenda.estoque_movimento m ON m.cd_empresa=i.cd_empresa AND m.cd_venda_entrega_item=i.cd_venda_entrega_item
    JOIN revenda.venda v ON v.cd_empresa=e.cd_empresa AND v.cd_venda=e.cd_venda
    GROUP BY e.cd_empresa,e.cd_venda,e.cd_venda_entrega,e.dt_entrega,v.vl_liquido_produtos,v.vl_acrescimo_financeiro
), entregas_rateadas AS (
    SELECT e.*,sum(receita) OVER (PARTITION BY cd_empresa,cd_venda ORDER BY dt_entrega,cd_venda_entrega ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS receita_acumulada
    FROM entregas e
), movimentos AS (
    SELECT e.cd_empresa,e.dt_entrega AS dt_evento,'ENTREGA_VENDA'::text AS tp_evento,e.cd_venda_entrega AS cd_origem,
        e.receita AS vl_receita_produtos,e.custo AS vl_custo_produtos,
        round(e.vl_acrescimo_financeiro*e.receita_acumulada/e.vl_liquido_produtos,2)
          -round(e.vl_acrescimo_financeiro*(e.receita_acumulada-e.receita)/e.vl_liquido_produtos,2) AS vl_resultado_financeiro,
        0::numeric AS vl_taxas,0::numeric AS vl_despesas,0::numeric AS vl_ajustes_estoque,0::numeric AS vl_receitas_avulsas
    FROM entregas_rateadas e
    UNION ALL
    SELECT d.cd_empresa,d.dt_devolucao,'DEVOLUCAO_VENDA',d.cd_devolucao,-d.vl_produtos,-coalesce(c.custo,0),
        -d.vl_acrescimo_financeiro+d.vl_desconto_revertido,0,0,0,0
    FROM revenda.devolucao_venda d LEFT JOIN (
        SELECT i.cd_empresa,i.cd_devolucao,sum(c.vl_custo_reintegrado) AS custo
        FROM revenda.devolucao_venda_item i JOIN revenda.devolucao_venda_custo c USING(cd_empresa,cd_devolucao_item)
        GROUP BY i.cd_empresa,i.cd_devolucao) c USING(cd_empresa,cd_devolucao)
    UNION ALL
    -- Juros/multa menos desconto concedido em recebimento, independente de liquidacao.
    SELECT r.cd_empresa,r.dt_recebimento,'ENCARGOS_RECEBIMENTO',r.cd_recebimento,0,0,r.vl_acrescimo-r.vl_desconto,0,0,0,0
    FROM revenda.recebimento_cliente r
    UNION ALL
    SELECT e.cd_empresa,e.dt_estorno,'ESTORNO_ENCARGOS_RECEBIMENTO',e.cd_recebimento_estorno,0,0,-r.vl_acrescimo+r.vl_desconto,0,0,0,0
    FROM revenda.recebimento_estorno e JOIN revenda.recebimento_cliente r USING(cd_empresa,cd_recebimento)
    UNION ALL
    -- Taxa prevista nao entra no resultado; somente taxa efetiva liquidada.
    SELECT l.cd_empresa,l.dt_liquidacao,'TAXA_LIQUIDACAO',l.cd_recebimento_liquidacao,0,0,0,l.vl_taxa,0,0,0
    FROM revenda.recebimento_liquidacao l
    UNION ALL
    SELECT e.cd_empresa,e.dt_estorno,'ESTORNO_TAXA_LIQUIDACAO',i.cd_recebimento_estorno_item,0,0,0,-l.vl_taxa,0,0,0
    FROM revenda.recebimento_estorno_item i JOIN revenda.recebimento_estorno e USING(cd_empresa,cd_recebimento_estorno)
    JOIN revenda.recebimento_liquidacao l USING(cd_empresa,cd_recebimento_liquidacao)
    UNION ALL
    SELECT r.cd_empresa,r.dt_renegociacao,'ENCARGOS_RENEGOCIACAO',r.cd_renegociacao,0,0,r.vl_acrescimo-r.vl_desconto,0,0,0,0
    FROM revenda.renegociacao_cliente r
    UNION ALL
    -- Frete e descontos de compra ja compoem o custo de aquisicao.
    -- Acrescimo financeiro da compra fica fora do estoque e entra no resultado.
    SELECT c.cd_empresa,c.dt_compra,'ENCARGOS_COMPRA',c.cd_compra,0,0,-c.vl_acrescimo_financeiro,0,0,0,0
    FROM revenda.compra c
    UNION ALL
    SELECT c.cd_empresa,(c.dt_cancelamento AT TIME ZONE 'America/Sao_Paulo')::date,'CANCELAMENTO_ENCARGOS_COMPRA',c.cd_compra,0,0,c.vl_acrescimo_financeiro,0,0,0,0
    FROM revenda.compra c WHERE c.dt_cancelamento IS NOT NULL
    UNION ALL
    SELECT p.cd_empresa,p.dt_pagamento,'ENCARGOS_PAGAMENTO',p.cd_pagamento,0,0,p.vl_desconto-p.vl_acrescimo,0,0,0,0
    FROM revenda.pagamento p
    UNION ALL
    SELECT p.cd_empresa,m.dt_movimento,'ESTORNO_ENCARGOS_PAGAMENTO',p.cd_pagamento,0,0,p.vl_acrescimo-p.vl_desconto,0,0,0,0
    FROM revenda.pagamento p JOIN revenda.caixa_movimento m
        ON m.cd_empresa=p.cd_empresa AND m.cd_caixa_movimento=p.cd_caixa_movimento_estorno
    UNION ALL
    -- Ajustes e perdas fora da venda. Saldo inicial, compra, bonificacao,
    -- saida de venda e retorno de venda nao entram novamente.
    SELECT m.cd_empresa,m.dt_movimento,'AJUSTE_ESTOQUE',m.cd_estoque_movimento,0,0,0,0,0,m.vl_custo_movimento,0
    FROM revenda.estoque_movimento m
    WHERE m.tp_movimento IN ('AJUSTE_ENTRADA','AJUSTE_SAIDA','INVENTARIO_ENTRADA','INVENTARIO_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE')
    UNION ALL
    SELECT m.cd_empresa,m.dt_movimento,'DESPESA_AVULSA',m.cd_caixa_movimento,0,0,0,0,-m.vl_movimento,0,0
    FROM revenda.vw_caixa_movimento_classificado m WHERE tp_classificacao='DESPESA_AVULSA'
    UNION ALL
    SELECT m.cd_empresa,m.dt_movimento,'RECEITA_AVULSA_NAO_CLASSIFICADA',m.cd_caixa_movimento,0,0,0,0,0,0,m.vl_movimento
    FROM revenda.vw_caixa_movimento_classificado m WHERE tp_classificacao='RECEITA_AVULSA'
)
SELECT m.*,
    vl_receita_produtos-vl_custo_produtos AS vl_lucro_bruto,
    vl_receita_produtos-vl_custo_produtos+vl_resultado_financeiro-vl_taxas-vl_despesas+vl_ajustes_estoque AS vl_resultado_gerencial
FROM movimentos m
WHERE revenda_privado.fn_usuario_tem_perfil(m.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[]);

CREATE VIEW revenda.vw_resultado_diario WITH (security_invoker=true) AS
SELECT cd_empresa,dt_evento,
    sum(vl_receita_produtos) AS vl_receita_produtos,sum(vl_custo_produtos) AS vl_custo_produtos,
    sum(vl_lucro_bruto) AS vl_lucro_bruto,sum(vl_resultado_financeiro) AS vl_resultado_financeiro,
    sum(vl_taxas) AS vl_taxas,sum(vl_despesas) AS vl_despesas,sum(vl_ajustes_estoque) AS vl_ajustes_estoque,
    sum(vl_receitas_avulsas) AS vl_receitas_avulsas,sum(vl_resultado_gerencial) AS vl_resultado_gerencial
FROM revenda.vw_resultado_evento GROUP BY cd_empresa,dt_evento;
COMMENT ON VIEW revenda.vw_resultado_diario IS
'Resultado gerencial: mercadoria pela entrega/devolucao; despesas avulsas, taxas e encargos na data do evento. Receitas avulsas sem classificacao excluidas; nao confundir com saldo de caixa ou DRE contabil.';

-- Rankings comerciais sem custos; operador pode consultar sua empresa.
CREATE VIEW revenda.vw_desempenho_produto_diario WITH (security_invoker=true) AS
WITH eventos AS (
    SELECT i.cd_empresa,vi.cd_produto,e.dt_entrega AS dt_evento,i.qt_entregue::bigint AS qt_entregue,
        0::bigint AS qt_devolvida,i.vl_receita_liquida AS vl_entregue,0::numeric AS vl_devolvido
    FROM revenda.venda_entrega_item i JOIN revenda.venda_entrega e USING(cd_empresa,cd_venda_entrega)
    JOIN revenda.venda_item vi ON vi.cd_empresa=i.cd_empresa AND vi.cd_venda_item=i.cd_venda_item
    UNION ALL
    SELECT i.cd_empresa,vi.cd_produto,d.dt_devolucao,0,i.qt_devolvida,0,i.vl_produtos
    FROM revenda.devolucao_venda_item i JOIN revenda.devolucao_venda d USING(cd_empresa,cd_devolucao)
    JOIN revenda.venda_entrega_item e USING(cd_empresa,cd_venda_entrega_item)
    JOIN revenda.venda_item vi ON vi.cd_empresa=e.cd_empresa AND vi.cd_venda_item=e.cd_venda_item
)
SELECT e.cd_empresa,e.cd_produto,p.nm_produto,e.dt_evento,sum(qt_entregue) AS qt_entregue,
    sum(qt_devolvida) AS qt_devolvida,sum(qt_entregue-qt_devolvida) AS qt_liquida,
    sum(vl_entregue) AS vl_entregue,sum(vl_devolvido) AS vl_devolvido,
    sum(vl_entregue-vl_devolvido) AS vl_receita_liquida
FROM eventos e JOIN revenda.produto p ON p.cd_empresa=e.cd_empresa AND p.cd_produto=e.cd_produto
WHERE revenda_privado.fn_usuario_tem_acesso(e.cd_empresa)
GROUP BY e.cd_empresa,e.cd_produto,p.nm_produto,e.dt_evento;

CREATE VIEW revenda.vw_desempenho_cliente_diario WITH (security_invoker=true) AS
WITH eventos AS (
    SELECT e.cd_empresa,v.cd_cliente,e.dt_entrega AS dt_evento,i.vl_receita_liquida AS vl_entregue,0::numeric AS vl_devolvido
    FROM revenda.venda_entrega_item i JOIN revenda.venda_entrega e USING(cd_empresa,cd_venda_entrega)
    JOIN revenda.venda v ON v.cd_empresa=e.cd_empresa AND v.cd_venda=e.cd_venda
    UNION ALL
    SELECT d.cd_empresa,d.cd_cliente,d.dt_devolucao,0,d.vl_produtos FROM revenda.devolucao_venda d
)
SELECT e.cd_empresa,e.cd_cliente,coalesce(c.nm_cliente,'Venda sem cliente') AS nm_cliente,e.dt_evento,
    sum(vl_entregue) AS vl_entregue,sum(vl_devolvido) AS vl_devolvido,sum(vl_entregue-vl_devolvido) AS vl_receita_liquida
FROM eventos e LEFT JOIN revenda.cliente c ON c.cd_empresa=e.cd_empresa AND c.cd_cliente=e.cd_cliente
WHERE revenda_privado.fn_usuario_tem_acesso(e.cd_empresa)
GROUP BY e.cd_empresa,e.cd_cliente,c.nm_cliente,e.dt_evento;

-- Agenda de valores hoje ainda pendentes (nao e uma posicao historica).
-- Contas a receber nao incluem titulos ja quitados por cartao a liquidar.
CREATE VIEW revenda.vw_agenda_financeira WITH (security_invoker=true) AS
WITH eventos AS (
    SELECT s.cd_empresa,'CLIENTE'::text AS tp_origem,s.cd_conta_receber AS cd_origem,s.dt_vencimento AS dt_prevista,
        s.vl_saldo AS vl_previsto,s.cd_cliente,NULL::bigint AS cd_fornecedor,NULL::bigint AS cd_conta_financeira
    FROM revenda.vw_conta_receber_saldo s WHERE vl_saldo>0
    UNION ALL
    SELECT s.cd_empresa,'FORNECEDOR',s.cd_compra_parcela,s.dt_vencimento,-s.vl_saldo,NULL,c.cd_fornecedor,NULL
    FROM revenda.vw_compra_parcela_saldo s JOIN revenda.compra c USING(cd_empresa,cd_compra) WHERE s.vl_saldo>0
    UNION ALL
    SELECT f.cd_empresa,'LIQUIDACAO',f.cd_recebimento_forma,f.dt_prevista,f.vl_recebido-f.vl_taxa_prevista,r.cd_cliente,NULL,f.cd_conta_financeira
    FROM revenda.vw_recebimento_forma_liquidacao f JOIN revenda.recebimento_cliente r USING(cd_empresa,cd_recebimento)
    WHERE f.tp_liquidacao='PENDENTE'
    UNION ALL
    -- Credito e passivo com cliente, eventual reembolso; sem data confirmada.
    SELECT d.cd_empresa,'CREDITO_DEVOLUCAO',d.cd_devolucao,NULL::date,-d.vl_saldo_credito,d.cd_cliente,NULL,NULL
    FROM revenda.vw_devolucao_credito_saldo d WHERE d.vl_saldo_credito>0
)
SELECT e.*,CASE WHEN dt_prevista IS NULL THEN 'SEM_DATA'
    WHEN dt_prevista<(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date THEN 'ATRASADO'
    WHEN dt_prevista=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date THEN 'HOJE' ELSE 'A_VENCER' END AS tp_prazo
FROM eventos e WHERE revenda_privado.fn_usuario_tem_perfil(e.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[]);

-- Restricao explicita das novas views, sem conceder DML.
REVOKE ALL ON revenda.vw_caixa_movimento_classificado,revenda.vw_fluxo_caixa_diario,revenda.vw_despesa_categoria_diaria,
    revenda.vw_resultado_evento,revenda.vw_resultado_diario,revenda.vw_desempenho_produto_diario,
    revenda.vw_desempenho_cliente_diario,revenda.vw_agenda_financeira
FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.vw_caixa_movimento_classificado,revenda.vw_fluxo_caixa_diario,revenda.vw_despesa_categoria_diaria,
    revenda.vw_resultado_evento,revenda.vw_resultado_diario,revenda.vw_desempenho_produto_diario,
    revenda.vw_desempenho_cliente_diario,revenda.vw_agenda_financeira TO authenticated;

-- Apenas indices de data para as consultas periodicas; nenhuma tabela ou politica nova.
CREATE INDEX idx_caixa_relatorio_data_011 ON revenda.caixa_movimento(cd_empresa,dt_movimento);
CREATE INDEX idx_venda_entrega_data_011 ON revenda.venda_entrega(cd_empresa,dt_entrega);
CREATE INDEX idx_devolucao_data_011 ON revenda.devolucao_venda(cd_empresa,dt_devolucao);
CREATE INDEX idx_estoque_movimento_data_011 ON revenda.estoque_movimento(cd_empresa,dt_movimento);
CREATE INDEX idx_pagamento_data_011 ON revenda.pagamento(cd_empresa,dt_pagamento);
CREATE INDEX idx_recebimento_data_011 ON revenda.recebimento_cliente(cd_empresa,dt_recebimento);
CREATE INDEX idx_liquidacao_data_011 ON revenda.recebimento_liquidacao(cd_empresa,dt_liquidacao);

-- Periodo inclusivo de ate 366 dias; evita consultas acidentais gigantes.
CREATE FUNCTION revenda_privado.fn_validar_periodo_dashboard_011(p_inicio date,p_fim date)
RETURNS void LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
BEGIN
    IF p_inicio IS NULL OR p_fim IS NULL OR NOT isfinite(p_inicio) OR NOT isfinite(p_fim) THEN
        RAISE EXCEPTION 'Informe datas validas' USING ERRCODE='23514'; END IF;
    IF p_inicio>p_fim OR p_fim>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date THEN
        RAISE EXCEPTION 'Periodo invertido ou futuro' USING ERRCODE='23514'; END IF;
    IF p_fim-p_inicio>365 THEN RAISE EXCEPTION 'Periodo maximo de 366 dias' USING ERRCODE='23514'; END IF;
END;
$$;
-- SECURITY INVOKER exige EXECUTE da validacao para os chamadores autenticados.
REVOKE ALL ON FUNCTION revenda_privado.fn_validar_periodo_dashboard_011(date,date) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda_privado.fn_validar_periodo_dashboard_011(date,date) TO authenticated;

CREATE FUNCTION revenda.fn_dashboard_operacional(p_empresa bigint,p_inicio date,p_fim date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE hoje date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date; vendas jsonb; desempenho jsonb;
    posicao jsonb; produtos jsonb; clientes jsonb;
BEGIN
    IF auth.uid() IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR','CONSULTA']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso ao dashboard operacional negado' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_validar_periodo_dashboard_011(p_inicio,p_fim);
    SELECT to_jsonb(x) INTO vendas FROM (
        SELECT count(*) FILTER (WHERE dt_venda BETWEEN p_inicio AND p_fim) AS qt_vendas_registradas,
            coalesce(sum(vl_total) FILTER (WHERE dt_venda BETWEEN p_inicio AND p_fim),0) AS vl_vendas_registradas,
            count(*) FILTER (WHERE (dt_cancelamento AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN p_inicio AND p_fim) AS qt_vendas_canceladas,
            coalesce(sum(vl_total) FILTER (WHERE (dt_cancelamento AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN p_inicio AND p_fim),0) AS vl_vendas_canceladas
        FROM revenda.venda WHERE cd_empresa=p_empresa AND (dt_venda BETWEEN p_inicio AND p_fim OR
            (dt_cancelamento AT TIME ZONE 'America/Sao_Paulo')::date BETWEEN p_inicio AND p_fim)
    ) x;
    SELECT to_jsonb(x) INTO desempenho FROM (
        SELECT coalesce(sum(qt_entregue),0) AS qt_entregue,coalesce(sum(qt_devolvida),0) AS qt_devolvida,
            coalesce(sum(qt_liquida),0) AS qt_liquida,coalesce(sum(vl_entregue),0) AS vl_mercadorias_entregues,
            coalesce(sum(vl_devolvido),0) AS vl_mercadorias_devolvidas,coalesce(sum(vl_receita_liquida),0) AS vl_receita_produtos
        FROM revenda.vw_desempenho_produto_diario WHERE cd_empresa=p_empresa AND dt_evento BETWEEN p_inicio AND p_fim
    ) x;
    SELECT jsonb_build_object(
        'dt_posicao',hoje,
        'qt_vendas_pendentes',(SELECT count(*) FROM revenda.vw_venda_resumo WHERE cd_empresa=p_empresa AND qt_pendente>0),
        'qt_unidades_pendentes',(SELECT coalesce(sum(qt_pendente),0) FROM revenda.vw_venda_resumo WHERE cd_empresa=p_empresa),
        'qt_produtos_reposicao',(SELECT count(*) FROM revenda.vw_estoque_disponivel WHERE cd_empresa=p_empresa AND sn_alerta_reposicao),
        'qt_clientes_ativos',(SELECT count(*) FROM revenda.cliente WHERE cd_empresa=p_empresa AND sn_ativo),
        'qt_produtos_ativos',(SELECT count(*) FROM revenda.produto WHERE cd_empresa=p_empresa AND sn_ativo)
    ) INTO posicao;
    SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.vl_receita_liquida DESC,x.cd_produto),'[]'::jsonb) INTO produtos FROM (
        SELECT cd_produto,nm_produto,sum(qt_liquida) AS qt_liquida,sum(vl_receita_liquida) AS vl_receita_liquida
        FROM revenda.vw_desempenho_produto_diario WHERE cd_empresa=p_empresa AND dt_evento BETWEEN p_inicio AND p_fim
        GROUP BY cd_produto,nm_produto ORDER BY vl_receita_liquida DESC,cd_produto LIMIT 5
    ) x;
    SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.vl_receita_liquida DESC,x.cd_cliente),'[]'::jsonb) INTO clientes FROM (
        SELECT cd_cliente,nm_cliente,sum(vl_receita_liquida) AS vl_receita_liquida
        FROM revenda.vw_desempenho_cliente_diario WHERE cd_empresa=p_empresa AND dt_evento BETWEEN p_inicio AND p_fim AND cd_cliente IS NOT NULL
        GROUP BY cd_cliente,nm_cliente ORDER BY vl_receita_liquida DESC,cd_cliente LIMIT 5
    ) x;
    RETURN jsonb_build_object('cd_empresa',p_empresa,'dt_inicio',p_inicio,'dt_fim',p_fim,
        'vendas',vendas,'desempenho',desempenho,'posicao_atual',posicao,'top_produtos',produtos,'top_clientes',clientes);
END;
$$;

CREATE FUNCTION revenda.fn_dashboard_gerencial(p_empresa bigint,p_inicio date,p_fim date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE hoje date:=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date;
    operacional jsonb; resultado jsonb; caixa jsonb; posicao jsonb; categorias jsonb;
    abertura numeric; variacao numeric; receita numeric; lucro numeric;
BEGIN
    IF auth.uid() IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','CONSULTA']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso ao dashboard gerencial negado' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_validar_periodo_dashboard_011(p_inicio,p_fim);
    operacional:=revenda.fn_dashboard_operacional(p_empresa,p_inicio,p_fim);
    SELECT to_jsonb(x),x.vl_receita_produtos,x.vl_lucro_bruto INTO resultado,receita,lucro FROM (
        SELECT coalesce(sum(vl_receita_produtos),0) AS vl_receita_produtos,
            coalesce(sum(vl_custo_produtos),0) AS vl_custo_produtos,coalesce(sum(vl_lucro_bruto),0) AS vl_lucro_bruto,
            coalesce(sum(vl_resultado_financeiro),0) AS vl_resultado_financeiro,coalesce(sum(vl_taxas),0) AS vl_taxas,
            coalesce(sum(vl_despesas),0) AS vl_despesas,coalesce(sum(vl_ajustes_estoque),0) AS vl_ajustes_estoque,
            coalesce(sum(vl_receitas_avulsas),0) AS vl_receitas_avulsas_nao_classificadas,
            coalesce(sum(vl_resultado_gerencial),0) AS vl_resultado_gerencial
        FROM revenda.vw_resultado_diario WHERE cd_empresa=p_empresa AND dt_evento BETWEEN p_inicio AND p_fim
    ) x;
    resultado:=resultado||jsonb_build_object('pc_margem_bruta',CASE WHEN receita>0 THEN round(100*lucro/receita,2) ELSE NULL END);
    SELECT coalesce(sum(vl_movimento),0) INTO abertura FROM revenda.vw_caixa_movimento_classificado
        WHERE cd_empresa=p_empresa AND dt_movimento<p_inicio;
    SELECT to_jsonb(x),x.vl_variacao_caixa INTO caixa,variacao FROM (
        SELECT coalesce(sum(vl_entradas_brutas),0) AS vl_entradas_brutas,
            coalesce(sum(vl_saidas_brutas),0) AS vl_saidas_brutas,
            coalesce(sum(vl_saldo_inicial_lancado),0) AS vl_saldo_inicial_lancado,
            coalesce(sum(vl_recebimentos_liquidos),0) AS vl_recebimentos_liquidos,
            coalesce(sum(vl_pagamentos_fornecedor),0) AS vl_pagamentos_fornecedor,
            coalesce(sum(vl_reembolsos),0) AS vl_reembolsos,
            coalesce(sum(vl_receitas_avulsas),0) AS vl_receitas_avulsas,
            coalesce(sum(vl_despesas_avulsas),0) AS vl_despesas_avulsas,
            coalesce(sum(vl_transferencias_liquidas),0) AS vl_transferencias_liquidas,
            coalesce(sum(vl_variacao_caixa),0) AS vl_variacao_caixa
        FROM revenda.vw_fluxo_caixa_diario WHERE cd_empresa=p_empresa AND dt_movimento BETWEEN p_inicio AND p_fim
    ) x;
    caixa:=caixa||jsonb_build_object('vl_saldo_abertura',abertura,'vl_saldo_fechamento',abertura+variacao);
    SELECT to_jsonb(x) INTO posicao FROM (
        SELECT hoje AS dt_posicao,
            coalesce(sum(vl_previsto) FILTER (WHERE tp_origem='CLIENTE'),0) AS vl_a_receber,
            coalesce(sum(vl_previsto) FILTER (WHERE tp_origem='CLIENTE' AND tp_prazo='ATRASADO'),0) AS vl_receber_vencido,
            coalesce(sum(vl_previsto) FILTER (WHERE tp_origem='CLIENTE' AND tp_prazo='SEM_DATA'),0) AS vl_receber_sem_vencimento,
            -coalesce(sum(vl_previsto) FILTER (WHERE tp_origem='FORNECEDOR'),0) AS vl_a_pagar,
            -coalesce(sum(vl_previsto) FILTER (WHERE tp_origem='FORNECEDOR' AND tp_prazo='ATRASADO'),0) AS vl_pagar_vencido,
            coalesce(sum(vl_previsto) FILTER (WHERE tp_origem='LIQUIDACAO'),0) AS vl_liquidacoes_pendentes_liquido_previsto,
            -coalesce(sum(vl_previsto) FILTER (WHERE tp_origem='CREDITO_DEVOLUCAO'),0) AS vl_creditos_clientes,
            (SELECT coalesce(sum(vl_saldo),0) FROM revenda.vw_conta_financeira_saldo WHERE cd_empresa=p_empresa) AS vl_saldo_caixa_atual,
            (SELECT coalesce(sum(vl_custo_total),0) FROM revenda.vw_estoque_custo WHERE cd_empresa=p_empresa) AS vl_custo_estoque_atual
        FROM revenda.vw_agenda_financeira WHERE cd_empresa=p_empresa
    ) x;
    SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.vl_despesa_liquida DESC,x.cd_categoria_despesa NULLS LAST),'[]'::jsonb) INTO categorias FROM (
        SELECT cd_categoria_despesa,nm_categoria_despesa,sum(vl_despesas) AS vl_despesas,
            sum(vl_estornos) AS vl_estornos,sum(vl_despesa_liquida) AS vl_despesa_liquida
        FROM revenda.vw_despesa_categoria_diaria WHERE cd_empresa=p_empresa AND dt_movimento BETWEEN p_inicio AND p_fim
        GROUP BY cd_categoria_despesa,nm_categoria_despesa
    ) x;
    RETURN operacional||jsonb_build_object('resultado',resultado,'caixa',caixa,'financeiro_atual',posicao,'despesas_por_categoria',categorias);
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_dashboard_operacional(bigint,date,date),revenda.fn_dashboard_gerencial(bigint,date,date)
FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_dashboard_operacional(bigint,date,date),revenda.fn_dashboard_gerencial(bigint,date,date) TO authenticated;
COMMIT;
