/*
 MINHA REVENDA - Migration 010: Devolucoes, creditos e reembolsos
 PostgreSQL 17 / Supabase | DEV | migrations 001 a 009
 Historico imutavel. Reembolso e registro de saida efetivamente realizada,
 nao uma ordem bancaria. Credito comercial pode quitar outra divida do cliente.
 Devolucao comercial nao e estorno tecnico de recebimento.
*/
BEGIN;

CREATE TABLE revenda.devolucao_venda (
    cd_devolucao bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_venda bigint NOT NULL,
    cd_cliente bigint,
    cd_venda_troca bigint,
    cd_operacao uuid NOT NULL,
    dt_devolucao date NOT NULL CHECK (isfinite(dt_devolucao)),
    ds_motivo text NOT NULL CHECK (btrim(ds_motivo)<>''),
    vl_produtos numeric(14,2) NOT NULL CHECK (vl_produtos>=0),
    vl_acrescimo_financeiro numeric(14,2) NOT NULL CHECK (vl_acrescimo_financeiro>=0),
    vl_total numeric(14,2) GENERATED ALWAYS AS (vl_produtos+vl_acrescimo_financeiro) STORED,
    vl_abatimento numeric(14,2) NOT NULL CHECK (vl_abatimento>=0),
    vl_credito_gerado numeric(14,2) NOT NULL CHECK (vl_credito_gerado>=0),
    vl_desconto_revertido numeric(14,2) NOT NULL CHECK (vl_desconto_revertido>=0),
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_devolucao), UNIQUE(cd_empresa,cd_operacao),
    FOREIGN KEY(cd_empresa,cd_venda) REFERENCES revenda.venda(cd_empresa,cd_venda) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_venda_troca) REFERENCES revenda.venda(cd_empresa,cd_venda) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_cliente) REFERENCES revenda.cliente(cd_empresa,cd_cliente) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (vl_total=vl_abatimento+vl_credito_gerado+vl_desconto_revertido),
    CHECK (cd_venda_troca IS NULL OR (cd_venda_troca<>cd_venda AND cd_cliente IS NOT NULL))
);
CREATE INDEX idx_devolucao_venda_venda ON revenda.devolucao_venda(cd_empresa,cd_venda);
CREATE INDEX idx_devolucao_venda_cliente ON revenda.devolucao_venda(cd_empresa,cd_cliente);

CREATE TABLE revenda.devolucao_venda_item (
    cd_devolucao_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_devolucao bigint NOT NULL,
    cd_venda_entrega_item bigint NOT NULL,
    qt_devolvida integer NOT NULL CHECK (qt_devolvida>0),
    tp_condicao text NOT NULL CHECK (tp_condicao IN ('REVENDA','AVARIA')),
    vl_produtos numeric(14,2) NOT NULL CHECK (vl_produtos>=0),
    UNIQUE(cd_empresa,cd_devolucao_item), UNIQUE(cd_empresa,cd_devolucao,cd_venda_entrega_item),
    FOREIGN KEY(cd_empresa,cd_devolucao) REFERENCES revenda.devolucao_venda(cd_empresa,cd_devolucao) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_venda_entrega_item) REFERENCES revenda.venda_entrega_item(cd_empresa,cd_venda_entrega_item) ON DELETE RESTRICT
);
CREATE INDEX idx_devolucao_item_entrega ON revenda.devolucao_venda_item(cd_empresa,cd_venda_entrega_item);

-- Custo separado para nao expor margem ao OPERADOR.
CREATE TABLE revenda.devolucao_venda_custo (
    cd_empresa bigint NOT NULL,
    cd_devolucao_item bigint NOT NULL,
    vl_custo_original numeric(20,2) NOT NULL CHECK (vl_custo_original>=0),
    vl_custo_reintegrado numeric(20,2) NOT NULL CHECK (vl_custo_reintegrado BETWEEN 0 AND vl_custo_original),
    PRIMARY KEY(cd_empresa,cd_devolucao_item),
    FOREIGN KEY(cd_empresa,cd_devolucao_item) REFERENCES revenda.devolucao_venda_item(cd_empresa,cd_devolucao_item) ON DELETE RESTRICT
);

CREATE TABLE revenda.devolucao_abatimento (
    cd_devolucao_abatimento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_devolucao bigint NOT NULL,
    cd_conta_receber bigint NOT NULL,
    vl_abatimento numeric(14,2) NOT NULL CHECK (vl_abatimento>0),
    UNIQUE(cd_empresa,cd_devolucao,cd_conta_receber),
    FOREIGN KEY(cd_empresa,cd_devolucao) REFERENCES revenda.devolucao_venda(cd_empresa,cd_devolucao) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_conta_receber) REFERENCES revenda.conta_receber(cd_empresa,cd_conta_receber) ON DELETE RESTRICT
);
CREATE INDEX idx_devolucao_abatimento_titulo ON revenda.devolucao_abatimento(cd_empresa,cd_conta_receber);

-- Uma devolucao gera saldo credor. Saidas: aplicacao a titulo de mesmo cliente
-- ou reembolso efetivo em conta financeira, inclusive em venda anonima.
CREATE TABLE revenda.devolucao_credito_movimento (
    cd_devolucao_credito_movimento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_devolucao bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    tp_movimento text NOT NULL CHECK (tp_movimento IN ('APLICACAO','REEMBOLSO')),
    dt_movimento date NOT NULL CHECK (isfinite(dt_movimento)),
    vl_movimento numeric(14,2) NOT NULL CHECK (vl_movimento>0),
    cd_conta_receber bigint,
    cd_caixa_movimento bigint,
    ds_motivo text NOT NULL CHECK (btrim(ds_motivo)<>''),
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_operacao), UNIQUE(cd_empresa,cd_caixa_movimento),
    FOREIGN KEY(cd_empresa,cd_devolucao) REFERENCES revenda.devolucao_venda(cd_empresa,cd_devolucao) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_conta_receber) REFERENCES revenda.conta_receber(cd_empresa,cd_conta_receber) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_caixa_movimento) REFERENCES revenda.caixa_movimento(cd_empresa,cd_caixa_movimento) ON DELETE RESTRICT,
    CHECK ((tp_movimento='APLICACAO' AND cd_conta_receber IS NOT NULL AND cd_caixa_movimento IS NULL)
        OR (tp_movimento='REEMBOLSO' AND cd_conta_receber IS NULL AND cd_caixa_movimento IS NOT NULL))
);
CREATE INDEX idx_devolucao_credito_mov_devolucao ON revenda.devolucao_credito_movimento(cd_empresa,cd_devolucao);
CREATE INDEX idx_devolucao_credito_mov_titulo ON revenda.devolucao_credito_movimento(cd_empresa,cd_conta_receber);

DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['devolucao_venda','devolucao_venda_item','devolucao_venda_custo','devolucao_abatimento','devolucao_credito_movimento'] LOOP
        EXECUTE format('ALTER TABLE revenda.%I ENABLE ROW LEVEL SECURITY',t);
        EXECUTE format('REVOKE ALL ON TABLE revenda.%I FROM PUBLIC,anon,authenticated,service_role',t);
        EXECUTE format('GRANT SELECT ON TABLE revenda.%I TO authenticated',t);
        IF t='devolucao_venda_custo' THEN
            EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''ADMIN'',''CONSULTA'']::text[]))','pol_'||t||'_select',t);
        ELSE
            EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_acesso(cd_empresa))','pol_'||t||'_select',t);
        END IF;
        EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE OR DELETE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_financeiro_receber_imutavel_008()','trg_'||t||'_historico',t);
    END LOOP;
END;
$$;

ALTER TABLE revenda.estoque_movimento
    DROP CONSTRAINT ck_estoque_movimento_tipo_007,
    DROP CONSTRAINT ck_estoque_movimento_sinal_007,
    ADD COLUMN cd_devolucao_item bigint,
    ADD CONSTRAINT fk_estoque_movimento_devolucao_item FOREIGN KEY(cd_empresa,cd_devolucao_item)
        REFERENCES revenda.devolucao_venda_item(cd_empresa,cd_devolucao_item) ON DELETE RESTRICT,
    ADD CONSTRAINT uk_estoque_movimento_devolucao_item UNIQUE(cd_empresa,cd_devolucao_item),
    ADD CONSTRAINT ck_estoque_movimento_origem_devolucao CHECK ((tp_movimento='ENTRADA_DEVOLUCAO')=(cd_devolucao_item IS NOT NULL)),
    ADD CONSTRAINT ck_estoque_movimento_tipo_010 CHECK (tp_movimento IN
        ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA','AJUSTE_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE',
         'INVENTARIO_ENTRADA','INVENTARIO_SAIDA','SAIDA_VENDA','ENTRADA_DEVOLUCAO')),
    ADD CONSTRAINT ck_estoque_movimento_sinal_010 CHECK (
        (tp_movimento IN ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA','INVENTARIO_ENTRADA','ENTRADA_DEVOLUCAO')
            AND qt_movimento>0 AND vl_custo_movimento>=0)
        OR (tp_movimento IN ('AJUSTE_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE','INVENTARIO_SAIDA','SAIDA_VENDA')
            AND qt_movimento<0 AND vl_custo_movimento<=0)
    );

ALTER TABLE revenda.caixa_movimento
    DROP CONSTRAINT ck_caixa_movimento_tipo_009,
    DROP CONSTRAINT ck_caixa_movimento_forma_009,
    DROP CONSTRAINT ck_caixa_movimento_sinal_009,
    ADD CONSTRAINT ck_caixa_movimento_tipo_010 CHECK (tp_movimento IN
        ('SALDO_INICIAL','RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA','ESTORNO','PAGAMENTO_FORNECEDOR','RECEBIMENTO_CLIENTE','REEMBOLSO_CLIENTE')),
    ADD CONSTRAINT ck_caixa_movimento_forma_010 CHECK
        (cd_forma_pagamento IS NULL OR tp_movimento IN ('RECEITA_AVULSA','DESPESA_AVULSA','PAGAMENTO_FORNECEDOR','RECEBIMENTO_CLIENTE','REEMBOLSO_CLIENTE')),
    ADD CONSTRAINT ck_caixa_movimento_sinal_010 CHECK (
        (tp_movimento='SALDO_INICIAL' AND nr_item=1)
        OR (tp_movimento IN ('RECEITA_AVULSA','RECEBIMENTO_CLIENTE') AND nr_item=1 AND vl_movimento>0)
        OR (tp_movimento IN ('DESPESA_AVULSA','PAGAMENTO_FORNECEDOR','REEMBOLSO_CLIENTE') AND nr_item=1 AND vl_movimento<0)
        OR (tp_movimento='TRANSFERENCIA' AND ((nr_item=1 AND vl_movimento<0) OR (nr_item=2 AND vl_movimento>0)))
        OR tp_movimento='ESTORNO'
    );

-- Saldo do credito: caixa e abatimento de outro titulo nunca sao presumidos.
CREATE VIEW revenda.vw_devolucao_credito_saldo WITH (security_invoker=true) AS
SELECT d.cd_empresa,d.cd_devolucao,d.cd_venda,d.cd_cliente,d.dt_devolucao,d.vl_credito_gerado,
    coalesce(m.vl_aplicado,0::numeric) AS vl_aplicado,coalesce(m.vl_reembolsado,0::numeric) AS vl_reembolsado,
    d.vl_credito_gerado-coalesce(m.vl_aplicado,0)-coalesce(m.vl_reembolsado,0) AS vl_saldo_credito
FROM revenda.devolucao_venda d LEFT JOIN (
    SELECT cd_empresa,cd_devolucao,sum(vl_movimento) FILTER (WHERE tp_movimento='APLICACAO') AS vl_aplicado,
        sum(vl_movimento) FILTER (WHERE tp_movimento='REEMBOLSO') AS vl_reembolsado
    FROM revenda.devolucao_credito_movimento GROUP BY cd_empresa,cd_devolucao
) m ON m.cd_empresa=d.cd_empresa AND m.cd_devolucao=d.cd_devolucao;
CREATE VIEW revenda.vw_cliente_credito_devolucao WITH (security_invoker=true) AS
SELECT cd_empresa,cd_cliente,sum(vl_saldo_credito) AS vl_credito_disponivel
FROM revenda.vw_devolucao_credito_saldo WHERE cd_cliente IS NOT NULL GROUP BY cd_empresa,cd_cliente;

CREATE OR REPLACE VIEW revenda.vw_conta_receber_saldo WITH (security_invoker=true) AS
WITH base AS (
    SELECT c.*,p.cd_venda,v.dt_cancelamento,ri.cd_renegociacao AS cd_renegociacao_destino,
        coalesce(b.vl_baixado,0::numeric) AS vl_baixado,
        coalesce(b.vl_recebido,0::numeric) AS vl_recebido,
        coalesce(b.vl_acrescimo,0::numeric) AS vl_acrescimo,
        coalesce(b.vl_desconto,0::numeric) AS vl_desconto,
        coalesce(a.vl_abatido,0::numeric) AS vl_abatido_devolucao,
        coalesce(k.vl_aplicado,0::numeric) AS vl_credito_utilizado,
        CASE WHEN v.dt_cancelamento IS NOT NULL OR ri.cd_renegociacao IS NOT NULL THEN 0::numeric
             ELSE c.vl_parcela-coalesce(b.vl_baixado,0)-coalesce(a.vl_abatido,0)-coalesce(k.vl_aplicado,0) END AS vl_saldo,
        (statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date AS hoje
    FROM revenda.conta_receber c
    LEFT JOIN revenda.venda_plano p ON p.cd_empresa=c.cd_empresa AND p.cd_venda_plano=c.cd_venda_plano
    LEFT JOIN revenda.venda v ON v.cd_empresa=p.cd_empresa AND v.cd_venda=p.cd_venda
    LEFT JOIN revenda.renegociacao_cliente_item ri ON ri.cd_empresa=c.cd_empresa AND ri.cd_conta_receber=c.cd_conta_receber
    LEFT JOIN (SELECT i.cd_empresa,i.cd_conta_receber,sum(i.vl_baixa) AS vl_baixado,sum(i.vl_recebido) AS vl_recebido,
        sum(i.vl_acrescimo) AS vl_acrescimo,sum(i.vl_desconto) AS vl_desconto
        FROM revenda.recebimento_cliente_item i
        LEFT JOIN revenda.recebimento_estorno e ON e.cd_empresa=i.cd_empresa AND e.cd_recebimento=i.cd_recebimento
        WHERE e.cd_recebimento_estorno IS NULL GROUP BY i.cd_empresa,i.cd_conta_receber) b
      ON b.cd_empresa=c.cd_empresa AND b.cd_conta_receber=c.cd_conta_receber
    LEFT JOIN (SELECT cd_empresa,cd_conta_receber,sum(vl_abatimento) AS vl_abatido
        FROM revenda.devolucao_abatimento GROUP BY cd_empresa,cd_conta_receber) a
      ON a.cd_empresa=c.cd_empresa AND a.cd_conta_receber=c.cd_conta_receber
    LEFT JOIN (SELECT cd_empresa,cd_conta_receber,sum(vl_movimento) AS vl_aplicado
        FROM revenda.devolucao_credito_movimento WHERE tp_movimento='APLICACAO' GROUP BY cd_empresa,cd_conta_receber) k
      ON k.cd_empresa=c.cd_empresa AND k.cd_conta_receber=c.cd_conta_receber
)
SELECT cd_empresa,cd_conta_receber,cd_cliente,cd_venda_plano,cd_venda,cd_renegociacao,cd_renegociacao_destino,
    nr_parcela,tp_parcela,dt_emissao,dt_vencimento,vl_parcela,vl_recebido,
    vl_saldo,pc_juros_mensal,pc_multa,
    CASE WHEN dt_cancelamento IS NOT NULL THEN 'CANCELADA'
         WHEN cd_renegociacao_destino IS NOT NULL THEN 'RENEGOCIADA'
         WHEN vl_saldo=0 THEN 'QUITADA'
         WHEN dt_vencimento IS NULL THEN 'SEM_VENCIMENTO'
         WHEN dt_vencimento<hoje THEN 'VENCIDA'
         WHEN vl_baixado+vl_abatido_devolucao+vl_credito_utilizado>0 THEN 'PARCIAL' ELSE 'ABERTA' END AS tp_status,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN hoje-dt_vencimento ELSE 0 END AS qt_dias_atraso,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN round(vl_saldo*pc_juros_mensal/100*(hoje-dt_vencimento)/30,2) ELSE 0::numeric END AS vl_juros_sugerido,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN round(vl_saldo*pc_multa/100,2) ELSE 0::numeric END AS vl_multa_sugerida,
    vl_baixado,vl_acrescimo AS vl_acrescimo_recebido,vl_desconto AS vl_desconto_concedido,vl_abatido_devolucao,vl_credito_utilizado
FROM base;
COMMENT ON VIEW revenda.vw_conta_receber_saldo IS
    'Saldo pelo principal baixado, abatimento de devolucao e credito aplicado. Recebido inclui acrescimos menos descontos; taxas da operadora pertencem a liquidacao. Juros e multa sugeridos nao alteram principal.';

CREATE OR REPLACE VIEW revenda.vw_venda_financeiro WITH (security_invoker=true) AS
SELECT v.cd_empresa,v.cd_venda,v.cd_cliente,v.vl_total,p.vl_entrada_prevista,p.qt_parcelas,p.tp_periodicidade,
    coalesce(s.vl_recebido,0::numeric) AS vl_recebido,
    coalesce(s.vl_saldo,0::numeric) AS vl_saldo,
    coalesce(s.vl_renegociado,0::numeric) AS vl_renegociado,
    CASE WHEN v.dt_cancelamento IS NOT NULL THEN 'CANCELADA'
         WHEN coalesce(s.vl_saldo,0)>0 AND coalesce(s.vl_baixado,0)+coalesce(s.vl_abatido,0)+coalesce(s.vl_credito,0)>0 THEN 'PARCIAL'
         WHEN coalesce(s.vl_saldo,0)>0 THEN 'ABERTA'
         WHEN coalesce(s.vl_renegociado,0)>0 THEN 'RENEGOCIADA' ELSE 'QUITADA' END AS tp_financeiro,
    coalesce(s.vl_baixado,0::numeric) AS vl_baixado,
    coalesce(s.vl_abatido,0::numeric) AS vl_abatido_devolucao,
    coalesce(s.vl_credito,0::numeric) AS vl_credito_utilizado,
    coalesce(d.vl_devolvido,0::numeric) AS vl_devolvido,
    v.vl_total-coalesce(d.vl_devolvido,0) AS vl_total_apos_devolucao,
    coalesce(d.vl_credito_gerado,0::numeric) AS vl_credito_gerado
FROM revenda.venda v JOIN revenda.venda_plano p ON p.cd_empresa=v.cd_empresa AND p.cd_venda=v.cd_venda
LEFT JOIN (SELECT cd_empresa,cd_venda_plano,sum(vl_recebido) AS vl_recebido,sum(vl_saldo) AS vl_saldo,
    sum(vl_parcela-vl_baixado-vl_abatido_devolucao-vl_credito_utilizado) FILTER (WHERE tp_status='RENEGOCIADA') AS vl_renegociado,
    sum(vl_baixado) AS vl_baixado,sum(vl_abatido_devolucao) AS vl_abatido,sum(vl_credito_utilizado) AS vl_credito
    FROM revenda.vw_conta_receber_saldo GROUP BY cd_empresa,cd_venda_plano) s
 ON s.cd_empresa=p.cd_empresa AND s.cd_venda_plano=p.cd_venda_plano
LEFT JOIN (SELECT cd_empresa,cd_venda,sum(vl_total) AS vl_devolvido,sum(vl_credito_gerado) AS vl_credito_gerado
    FROM revenda.devolucao_venda GROUP BY cd_empresa,cd_venda) d
 ON d.cd_empresa=v.cd_empresa AND d.cd_venda=v.cd_venda;

-- Quantidade entregue historica mantida; devolucao nao reabre entrega/reserva.
CREATE VIEW revenda.vw_venda_devolucao_resumo WITH (security_invoker=true) AS
SELECT v.cd_empresa,v.cd_venda,v.cd_cliente,v.qt_entregue,v.qt_pendente,
    coalesce(i.qt_devolvida,0::numeric) AS qt_devolvida,
    v.qt_entregue-coalesce(i.qt_devolvida,0) AS qt_entregue_liquida,
    coalesce(i.qt_avaria,0::numeric) AS qt_avaria,
    coalesce(d.vl_total,0::numeric) AS vl_devolvido,
    coalesce(d.vl_abatimento,0::numeric) AS vl_abatimento,
    coalesce(d.vl_credito,0::numeric) AS vl_credito_gerado
FROM revenda.vw_venda_resumo v
LEFT JOIN (SELECT cd_empresa,cd_venda,sum(vl_total) AS vl_total,sum(vl_abatimento) AS vl_abatimento,sum(vl_credito_gerado) AS vl_credito
    FROM revenda.devolucao_venda GROUP BY cd_empresa,cd_venda) d ON d.cd_empresa=v.cd_empresa AND d.cd_venda=v.cd_venda
LEFT JOIN (SELECT d.cd_empresa,d.cd_venda,sum(i.qt_devolvida)::numeric AS qt_devolvida,
    (sum(i.qt_devolvida) FILTER (WHERE i.tp_condicao='AVARIA'))::numeric AS qt_avaria
    FROM revenda.devolucao_venda d JOIN revenda.devolucao_venda_item i USING(cd_empresa,cd_devolucao)
    GROUP BY d.cd_empresa,d.cd_venda) i ON i.cd_empresa=v.cd_empresa AND i.cd_venda=v.cd_venda;

CREATE OR REPLACE VIEW revenda.vw_venda_item_lucro WITH (security_invoker=true) AS
SELECT i.cd_empresa,i.cd_venda,i.cd_venda_item,i.cd_produto,
    coalesce(x.qt_entregue,0::bigint) AS qt_entregue,
    coalesce(x.vl_receita,0::numeric)-coalesce(d.vl_produtos,0::numeric) AS vl_receita_liquida,
    coalesce(x.vl_custo,0::numeric)-coalesce(d.vl_custo_reintegrado,0::numeric) AS vl_custo,
    coalesce(x.vl_receita,0::numeric)-coalesce(d.vl_produtos,0::numeric)
        -coalesce(x.vl_custo,0::numeric)+coalesce(d.vl_custo_reintegrado,0::numeric) AS vl_lucro_bruto,
    coalesce(d.qt_devolvida,0::bigint) AS qt_devolvida,
    coalesce(d.vl_custo_original,0::numeric)-coalesce(d.vl_custo_reintegrado,0::numeric) AS vl_custo_avaria
FROM revenda.venda_item i LEFT JOIN (
    SELECT e.cd_empresa,e.cd_venda_item,sum(e.qt_entregue) AS qt_entregue,
        sum(e.vl_receita_liquida) AS vl_receita,sum(-m.vl_custo_movimento) AS vl_custo
    FROM revenda.venda_entrega_item e JOIN revenda.estoque_movimento m
        ON m.cd_empresa=e.cd_empresa AND m.cd_venda_entrega_item=e.cd_venda_entrega_item
    GROUP BY e.cd_empresa,e.cd_venda_item
) x ON x.cd_empresa=i.cd_empresa AND x.cd_venda_item=i.cd_venda_item
LEFT JOIN (SELECT di.cd_empresa,e.cd_venda_item,sum(di.qt_devolvida) AS qt_devolvida,sum(di.vl_produtos) AS vl_produtos,
    sum(c.vl_custo_original) AS vl_custo_original,sum(c.vl_custo_reintegrado) AS vl_custo_reintegrado
    FROM revenda.devolucao_venda_item di JOIN revenda.venda_entrega_item e USING(cd_empresa,cd_venda_entrega_item)
    JOIN revenda.devolucao_venda_custo c USING(cd_empresa,cd_devolucao_item)
    GROUP BY di.cd_empresa,e.cd_venda_item
) d ON d.cd_empresa=i.cd_empresa AND d.cd_venda_item=i.cd_venda_item
WHERE revenda_privado.fn_usuario_tem_perfil(i.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[]);

CREATE OR REPLACE VIEW revenda.vw_venda_lucro WITH (security_invoker=true) AS
SELECT cd_empresa,cd_venda,sum(qt_entregue) AS qt_entregue,sum(vl_receita_liquida) AS vl_receita_liquida,
    sum(vl_custo) AS vl_custo,sum(vl_lucro_bruto) AS vl_lucro_bruto,
    sum(qt_devolvida) AS qt_devolvida,sum(vl_custo_avaria) AS vl_custo_avaria
FROM revenda.vw_venda_item_lucro GROUP BY cd_empresa,cd_venda;

REVOKE ALL ON revenda.vw_devolucao_credito_saldo,revenda.vw_cliente_credito_devolucao,revenda.vw_venda_devolucao_resumo FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.vw_devolucao_credito_saldo,revenda.vw_cliente_credito_devolucao,revenda.vw_venda_devolucao_resumo TO authenticated;

-- Entrada especial usa custo historico rateado, nao custo medio atual.
-- Mesma ordem de locks do motor 007: produto, saldo.
CREATE FUNCTION revenda_privado.fn_entrada_devolucao_010(p_empresa bigint,p_item bigint)
RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE x record; s revenda.estoque_saldo%ROWTYPE; q bigint; val numeric; m bigint;
BEGIN
    SELECT i.*,d.dt_devolucao,d.cd_usuario_cadastro,vi.cd_produto,c.vl_custo_reintegrado INTO x
    FROM revenda.devolucao_venda_item i JOIN revenda.devolucao_venda d USING(cd_empresa,cd_devolucao)
    JOIN revenda.venda_entrega_item e USING(cd_empresa,cd_venda_entrega_item)
    JOIN revenda.venda_item vi ON vi.cd_empresa=e.cd_empresa AND vi.cd_venda_item=e.cd_venda_item
    JOIN revenda.devolucao_venda_custo c ON c.cd_empresa=i.cd_empresa AND c.cd_devolucao_item=i.cd_devolucao_item
    WHERE i.cd_empresa=p_empresa AND i.cd_devolucao_item=p_item AND i.tp_condicao='REVENDA';
    IF NOT FOUND THEN RAISE EXCEPTION 'Item de devolucao invalido' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=x.cd_produto FOR UPDATE;
    SELECT * INTO s FROM revenda.estoque_saldo WHERE cd_empresa=p_empresa AND cd_produto=x.cd_produto FOR UPDATE;
    IF NOT FOUND OR x.dt_devolucao<s.dt_ultimo_movimento OR EXISTS(
        SELECT 1 FROM revenda.inventario_item ii JOIN revenda.inventario iv USING(cd_empresa,cd_inventario)
        WHERE ii.cd_empresa=p_empresa AND ii.cd_produto=x.cd_produto AND iv.dt_inventario>x.dt_devolucao)
        THEN RAISE EXCEPTION 'Devolucao anterior ao estoque ou inventario' USING ERRCODE='23514'; END IF;
    q:=s.qt_fisico+x.qt_devolvida; val:=s.vl_custo_total+x.vl_custo_reintegrado;
    IF q>2147483647 OR val>999999999999999999.99 THEN RAISE EXCEPTION 'Saldo de estoque acima do limite' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.estoque_movimento(cd_empresa,cd_produto,cd_operacao,tp_movimento,qt_movimento,vl_custo_movimento,
        qt_saldo_anterior,qt_saldo_posterior,vl_custo_anterior,vl_custo_posterior,cd_devolucao_item,
        dt_movimento,ds_movimento,cd_usuario_cadastro)
    VALUES(p_empresa,x.cd_produto,gen_random_uuid(),'ENTRADA_DEVOLUCAO',x.qt_devolvida,x.vl_custo_reintegrado,
        s.qt_fisico,q,s.vl_custo_total,val,p_item,x.dt_devolucao,'Retorno de mercadoria',x.cd_usuario_cadastro)
    RETURNING cd_estoque_movimento INTO m;
    UPDATE revenda.estoque_saldo SET qt_fisico=q,vl_custo_total=val,dt_ultimo_movimento=x.dt_devolucao,
        dt_alteracao=clock_timestamp() WHERE cd_empresa=p_empresa AND cd_produto=x.cd_produto;
    RETURN m;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_entrada_devolucao_010(bigint,bigint) FROM PUBLIC,anon,authenticated,service_role;

-- JSON: [{cd_venda_entrega_item, qt_devolvida, tp_condicao:'REVENDA'|'AVARIA'}].
-- Posicao entregue historica, sem reabrir encomenda. Abate titulos abertos
-- pela data de vencimento mais antiga (sem vencimento por ultimo).
CREATE FUNCTION revenda.fn_registrar_devolucao_venda(
    p_empresa bigint,p_venda bigint,p_data date,p_itens jsonb,p_operacao uuid,p_motivo text,
    p_venda_troca bigint DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); v revenda.venda%ROWTYPE; x record; e record; t record;
    cli bigint; n integer; devol bigint; di bigint; quant bigint;
    receita numeric; custo numeric; produtos numeric:=0; anterior numeric; acresc numeric; total numeric;
    saldo numeric; abat numeric; falta numeric; baixa numeric; cap numeric; credito numeric; desconto numeric;
    linhas jsonb:='[]'::jsonb;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN registra devolucao' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_motivo IS NULL OR btrim(p_motivo)='' OR jsonb_typeof(p_itens) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Dados da devolucao invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 THEN
        RAISE EXCEPTION 'Informe itens da entrega' USING ERRCODE='23514'; END IF;
    SELECT count(DISTINCT cd_venda_entrega_item) INTO n FROM jsonb_to_recordset(p_itens) AS j(cd_venda_entrega_item bigint);
    IF n<>jsonb_array_length(p_itens) THEN RAISE EXCEPTION 'Item de entrega repetido ou nulo' USING ERRCODE='23514'; END IF;
    SELECT cd_cliente INTO cli FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda;
    IF NOT FOUND THEN RAISE EXCEPTION 'Venda indisponivel' USING ERRCODE='23514'; END IF;
    IF cli IS NOT NULL THEN PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=cli FOR UPDATE; END IF;
    SELECT * INTO v FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda FOR UPDATE;
    IF v.dt_cancelamento IS NOT NULL OR p_data<v.dt_venda OR NOT EXISTS(
        SELECT 1 FROM revenda.venda_plano WHERE cd_empresa=p_empresa AND cd_venda=p_venda) THEN
        RAISE EXCEPTION 'Venda cancelada, sem plano ou data invalida' USING ERRCODE='23514'; END IF;
    IF p_venda_troca IS NOT NULL THEN
        IF cli IS NULL OR p_venda_troca=p_venda THEN RAISE EXCEPTION 'Troca exige outra venda do mesmo cliente' USING ERRCODE='23514'; END IF;
        PERFORM 1 FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda_troca AND cd_cliente=cli
            AND dt_cancelamento IS NULL AND dt_venda>=v.dt_venda AND dt_venda<=p_data FOR SHARE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Venda de troca indisponivel' USING ERRCODE='23514'; END IF;
    END IF;
    -- Nao realocar uma divida consolidada em varias vendas sem conhecer o rateio.
    IF EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=p_empresa AND cd_venda=p_venda
        AND tp_status='RENEGOCIADA') THEN
        RAISE EXCEPTION 'Venda com divida renegociada exige conciliacao especifica antes da devolucao' USING ERRCODE='23514'; END IF;
    IF EXISTS(SELECT 1 FROM revenda.devolucao_venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda AND dt_devolucao>p_data)
        OR EXISTS(SELECT 1 FROM revenda.recebimento_cliente_item i JOIN revenda.recebimento_cliente r USING(cd_empresa,cd_recebimento)
            JOIN revenda.vw_conta_receber_saldo s ON s.cd_empresa=i.cd_empresa AND s.cd_conta_receber=i.cd_conta_receber
            LEFT JOIN revenda.recebimento_estorno er ON er.cd_empresa=r.cd_empresa AND er.cd_recebimento=r.cd_recebimento
            WHERE s.cd_empresa=p_empresa AND s.cd_venda=p_venda AND er.cd_recebimento_estorno IS NULL AND r.dt_recebimento>p_data)
        OR EXISTS(SELECT 1 FROM revenda.devolucao_credito_movimento k JOIN revenda.vw_conta_receber_saldo s
            ON s.cd_empresa=k.cd_empresa AND s.cd_conta_receber=k.cd_conta_receber
            WHERE s.cd_empresa=p_empresa AND s.cd_venda=p_venda AND k.dt_movimento>p_data) THEN
        RAISE EXCEPTION 'Devolucao anterior a evento financeiro da venda' USING ERRCODE='23514'; END IF;
    -- Produto antes do saldo, mesma ordem do estoque e das entregas.
    PERFORM p.cd_produto FROM revenda.produto p WHERE p.cd_empresa=p_empresa AND p.cd_produto IN (
        SELECT vi.cd_produto FROM revenda.venda_entrega_item ei
        JOIN revenda.venda_item vi ON vi.cd_empresa=ei.cd_empresa AND vi.cd_venda_item=ei.cd_venda_item
        JOIN jsonb_to_recordset(p_itens) AS j(cd_venda_entrega_item bigint) ON j.cd_venda_entrega_item=ei.cd_venda_entrega_item
        WHERE ei.cd_empresa=p_empresa AND ei.cd_venda=p_venda) ORDER BY p.cd_produto FOR UPDATE;
    FOR x IN SELECT * FROM jsonb_to_recordset(p_itens) AS j(cd_venda_entrega_item bigint,qt_devolvida numeric,tp_condicao text)
        ORDER BY cd_venda_entrega_item
    LOOP
        IF x.qt_devolvida IS NULL OR NOT (x.qt_devolvida BETWEEN 1 AND 2147483647) OR x.qt_devolvida<>trunc(x.qt_devolvida)
            OR x.tp_condicao IS NULL OR x.tp_condicao NOT IN ('REVENDA','AVARIA') THEN
            RAISE EXCEPTION 'Quantidade ou condicao invalida' USING ERRCODE='23514'; END IF;
        SELECT ei.qt_entregue,ei.vl_receita_liquida,ent.dt_entrega,-m.vl_custo_movimento AS vl_custo INTO e
        FROM revenda.venda_entrega_item ei JOIN revenda.venda_entrega ent
            ON ent.cd_empresa=ei.cd_empresa AND ent.cd_venda_entrega=ei.cd_venda_entrega
        JOIN revenda.estoque_movimento m ON m.cd_empresa=ei.cd_empresa AND m.cd_venda_entrega_item=ei.cd_venda_entrega_item
        WHERE ei.cd_empresa=p_empresa AND ei.cd_venda=p_venda AND ei.cd_venda_entrega_item=x.cd_venda_entrega_item;
        IF NOT FOUND OR p_data<e.dt_entrega THEN RAISE EXCEPTION 'Item nao entregue nesta venda ou data invalida' USING ERRCODE='23514'; END IF;
        SELECT coalesce(sum(qt_devolvida),0) INTO quant FROM revenda.devolucao_venda_item
            WHERE cd_empresa=p_empresa AND cd_venda_entrega_item=x.cd_venda_entrega_item;
        IF quant+x.qt_devolvida>e.qt_entregue THEN
            RAISE EXCEPTION 'Devolucao superior a quantidade entregue ainda nao devolvida' USING ERRCODE='23514'; END IF;
        receita:=round(e.vl_receita_liquida*(quant+x.qt_devolvida)/e.qt_entregue,2)-round(e.vl_receita_liquida*quant/e.qt_entregue,2);
        custo:=round(e.vl_custo*(quant+x.qt_devolvida)/e.qt_entregue,2)-round(e.vl_custo*quant/e.qt_entregue,2);
        produtos:=produtos+receita;
        linhas:=linhas||jsonb_build_array(jsonb_build_object('cd_venda_entrega_item',x.cd_venda_entrega_item,
            'qt_devolvida',x.qt_devolvida,'tp_condicao',x.tp_condicao,'vl_produtos',receita,'vl_custo',custo));
    END LOOP;
    SELECT coalesce(sum(vl_produtos),0) INTO anterior FROM revenda.devolucao_venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda;
    -- Acrescimo do parcelamento devolvido proporcionalmente ao valor comercial
    -- liquido original. Diferenca acumulada garante fechamento dos centavos.
    acresc:=round(v.vl_acrescimo_financeiro*(anterior+produtos)/v.vl_liquido_produtos,2)
        -round(v.vl_acrescimo_financeiro*anterior/v.vl_liquido_produtos,2);
    total:=produtos+acresc;
    SELECT coalesce(sum(vl_saldo),0) INTO saldo FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=p_empresa AND cd_venda=p_venda;
    abat:=least(saldo,total);
    -- Limite monetario: principal realmente pago, sem juros de atraso e sem
    -- descontos no recebimento que nunca entraram. Credito aplicado tambem
    -- vale como pagamento de principal; nao contar pagamento estornado.
    SELECT coalesce(sum(least(i.vl_baixa,i.vl_recebido)),0) INTO cap
        FROM revenda.recebimento_cliente_item i
        JOIN revenda.vw_conta_receber_saldo s ON s.cd_empresa=i.cd_empresa AND s.cd_conta_receber=i.cd_conta_receber
        LEFT JOIN revenda.recebimento_estorno er ON er.cd_empresa=i.cd_empresa AND er.cd_recebimento=i.cd_recebimento
        WHERE s.cd_empresa=p_empresa AND s.cd_venda=p_venda AND er.cd_recebimento_estorno IS NULL;
    cap:=cap+coalesce((SELECT sum(vl_credito_utilizado) FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=p_empresa AND cd_venda=p_venda),0)
        -coalesce((SELECT sum(vl_credito_gerado) FROM revenda.devolucao_venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda),0);
    credito:=least(total-abat,greatest(cap,0)); desconto:=total-abat-credito;
    INSERT INTO revenda.devolucao_venda(cd_empresa,cd_venda,cd_cliente,cd_venda_troca,cd_operacao,dt_devolucao,ds_motivo,
        vl_produtos,vl_acrescimo_financeiro,vl_abatimento,vl_credito_gerado,vl_desconto_revertido,cd_usuario_cadastro)
    VALUES(p_empresa,p_venda,cli,p_venda_troca,p_operacao,p_data,btrim(p_motivo),produtos,acresc,abat,credito,desconto,u)
    RETURNING cd_devolucao INTO devol;
    FOR x IN SELECT * FROM jsonb_to_recordset(linhas) AS j(cd_venda_entrega_item bigint,qt_devolvida integer,tp_condicao text,
        vl_produtos numeric,vl_custo numeric)
    LOOP
        INSERT INTO revenda.devolucao_venda_item(cd_empresa,cd_devolucao,cd_venda_entrega_item,qt_devolvida,tp_condicao,vl_produtos)
        VALUES(p_empresa,devol,x.cd_venda_entrega_item,x.qt_devolvida,x.tp_condicao,x.vl_produtos)
        RETURNING cd_devolucao_item INTO di;
        INSERT INTO revenda.devolucao_venda_custo(cd_empresa,cd_devolucao_item,vl_custo_original,vl_custo_reintegrado)
        VALUES(p_empresa,di,x.vl_custo,CASE WHEN x.tp_condicao='REVENDA' THEN x.vl_custo ELSE 0 END);
        IF x.tp_condicao='REVENDA' THEN PERFORM revenda_privado.fn_entrada_devolucao_010(p_empresa,di); END IF;
    END LOOP;
    falta:=abat;
    FOR t IN SELECT cd_conta_receber,vl_saldo FROM revenda.vw_conta_receber_saldo
        WHERE cd_empresa=p_empresa AND cd_venda=p_venda AND vl_saldo>0
        ORDER BY dt_vencimento NULLS LAST,nr_parcela,cd_conta_receber
    LOOP
        EXIT WHEN falta=0;
        baixa:=least(falta,t.vl_saldo);
        INSERT INTO revenda.devolucao_abatimento(cd_empresa,cd_devolucao,cd_conta_receber,vl_abatimento)
        VALUES(p_empresa,devol,t.cd_conta_receber,baixa);
        falta:=falta-baixa;
    END LOOP;
    IF falta<>0 THEN RAISE EXCEPTION 'Abatimentos nao conciliados'; END IF;
    RETURN devol;
END;
$$;

-- Aplicacao sem caixa. Somente mesmo cliente; nao aceita titulo encerrado.
-- Reembolso somente se houve efetiva saida da conta; pode ser parcial.
CREATE FUNCTION revenda_privado.fn_consumir_credito_devolucao_010(
    p_empresa bigint,p_devolucao bigint,p_tipo text,p_valor numeric,p_data date,p_operacao uuid,
    p_motivo text,p_titulo bigint,p_conta bigint,p_forma bigint
) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); d revenda.devolucao_venda%ROWTYPE; t record; saldo numeric; caixa bigint; m bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN movimenta credito de devolucao' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    IF p_tipo IS NULL OR p_tipo NOT IN ('APLICACAO','REEMBOLSO') OR NOT revenda_privado.fn_valor_monetario_005(p_valor) OR p_valor<=0
        OR p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_motivo IS NULL OR btrim(p_motivo)='' THEN RAISE EXCEPTION 'Dados de credito invalidos' USING ERRCODE='23514'; END IF;
    SELECT * INTO d FROM revenda.devolucao_venda WHERE cd_empresa=p_empresa AND cd_devolucao=p_devolucao;
    IF NOT FOUND THEN RAISE EXCEPTION 'Devolucao indisponivel' USING ERRCODE='23514'; END IF;
    IF d.cd_cliente IS NOT NULL THEN
        PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=d.cd_cliente FOR UPDATE;
    ELSE
        PERFORM 1 FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=d.cd_venda FOR UPDATE;
    END IF;
    PERFORM 1 FROM revenda.devolucao_venda WHERE cd_empresa=p_empresa AND cd_devolucao=p_devolucao FOR UPDATE;
    SELECT vl_saldo_credito INTO saldo FROM revenda.vw_devolucao_credito_saldo WHERE cd_empresa=p_empresa AND cd_devolucao=p_devolucao;
    IF p_valor>saldo OR p_data<d.dt_devolucao OR EXISTS(
        SELECT 1 FROM revenda.devolucao_credito_movimento WHERE cd_empresa=p_empresa AND cd_devolucao=p_devolucao AND dt_movimento>p_data)
        THEN RAISE EXCEPTION 'Credito insuficiente ou data invalida' USING ERRCODE='23514'; END IF;
    IF p_tipo='APLICACAO' THEN
        IF d.cd_cliente IS NULL OR p_titulo IS NULL OR p_conta IS NOT NULL OR p_forma IS NOT NULL THEN
            RAISE EXCEPTION 'Aplicacao exige cliente identificado e titulo' USING ERRCODE='23514'; END IF;
        SELECT * INTO t FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=p_empresa AND cd_conta_receber=p_titulo AND cd_cliente=d.cd_cliente;
        IF NOT FOUND OR t.cd_venda IS NOT DISTINCT FROM d.cd_venda OR t.vl_saldo<p_valor OR p_data<t.dt_emissao
            OR EXISTS(SELECT 1 FROM revenda.devolucao_abatimento a JOIN revenda.devolucao_venda dv USING(cd_empresa,cd_devolucao)
                WHERE a.cd_empresa=p_empresa AND a.cd_conta_receber=p_titulo AND dv.dt_devolucao>p_data)
            OR EXISTS(SELECT 1 FROM revenda.devolucao_credito_movimento WHERE cd_empresa=p_empresa AND cd_conta_receber=p_titulo AND dt_movimento>p_data)
            OR EXISTS(SELECT 1 FROM revenda.recebimento_cliente_item i JOIN revenda.recebimento_cliente r USING(cd_empresa,cd_recebimento)
                LEFT JOIN revenda.recebimento_estorno er ON er.cd_empresa=r.cd_empresa AND er.cd_recebimento=r.cd_recebimento
                WHERE i.cd_empresa=p_empresa AND i.cd_conta_receber=p_titulo AND r.dt_recebimento>p_data AND er.cd_recebimento_estorno IS NULL)
            THEN RAISE EXCEPTION 'Titulo invalido, de outro cliente, sem saldo ou data invalida' USING ERRCODE='23514'; END IF;
        IF t.cd_venda IS NOT NULL THEN PERFORM 1 FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=t.cd_venda FOR UPDATE; END IF;
    ELSE
        IF p_titulo IS NOT NULL OR p_conta IS NULL OR p_forma IS NULL THEN
            RAISE EXCEPTION 'Reembolso exige conta e forma de pagamento' USING ERRCODE='23514'; END IF;
        PERFORM 1 FROM revenda.conta_financeira WHERE cd_empresa=p_empresa AND cd_conta_financeira=p_conta AND sn_ativo FOR UPDATE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Conta de reembolso indisponivel' USING ERRCODE='23514'; END IF;
        PERFORM 1 FROM revenda.forma_pagamento WHERE cd_empresa=p_empresa AND cd_forma_pagamento=p_forma AND sn_ativo FOR SHARE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Forma de reembolso indisponivel' USING ERRCODE='23514'; END IF;
        INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_forma_pagamento,cd_operacao,nr_item,
            tp_movimento,vl_movimento,dt_movimento,ds_movimento,cd_usuario_cadastro)
        VALUES(p_empresa,p_conta,p_forma,p_operacao,1,'REEMBOLSO_CLIENTE',-p_valor,p_data,btrim(p_motivo),u)
        RETURNING cd_caixa_movimento INTO caixa;
    END IF;
    INSERT INTO revenda.devolucao_credito_movimento(cd_empresa,cd_devolucao,cd_operacao,tp_movimento,dt_movimento,
        vl_movimento,cd_conta_receber,cd_caixa_movimento,ds_motivo,cd_usuario_cadastro)
    VALUES(p_empresa,p_devolucao,p_operacao,p_tipo,p_data,p_valor,p_titulo,caixa,btrim(p_motivo),u)
    RETURNING cd_devolucao_credito_movimento INTO m;
    RETURN m;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_consumir_credito_devolucao_010(bigint,bigint,text,numeric,date,uuid,text,bigint,bigint,bigint) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION revenda.fn_aplicar_credito_devolucao(
    p_empresa bigint,p_devolucao bigint,p_titulo bigint,p_valor numeric,p_data date,p_operacao uuid,p_motivo text
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
    RETURN revenda_privado.fn_consumir_credito_devolucao_010(p_empresa,p_devolucao,'APLICACAO',p_valor,p_data,p_operacao,p_motivo,p_titulo,NULL,NULL);
END;
$$;

CREATE FUNCTION revenda.fn_registrar_reembolso_cliente(
    p_empresa bigint,p_devolucao bigint,p_conta bigint,p_forma bigint,p_valor numeric,p_data date,p_operacao uuid,p_motivo text
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
    RETURN revenda_privado.fn_consumir_credito_devolucao_010(p_empresa,p_devolucao,'REEMBOLSO',p_valor,p_data,p_operacao,p_motivo,NULL,p_conta,p_forma);
END;
$$;

-- Integridade entre modulos. As RPCs antigas ja serializam por cliente/venda.
-- Estorno tecnico apos devolucao pode invalidar credito emitido: bloquear.
-- Cancelar venda que consumiu credito reembolsavel exige reversao especifica.
-- Operacoes retroativas nao podem preceder ajustes do titulo.
CREATE FUNCTION revenda_privado.fn_proteger_devolucao_010()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE data_evento date; titulo bigint;
BEGIN
    IF TG_TABLE_NAME='recebimento_estorno' THEN
        IF EXISTS(SELECT 1 FROM revenda.recebimento_cliente_item i
            JOIN revenda.vw_conta_receber_saldo s ON s.cd_empresa=i.cd_empresa AND s.cd_conta_receber=i.cd_conta_receber
            JOIN revenda.devolucao_venda d ON d.cd_empresa=s.cd_empresa AND d.cd_venda=s.cd_venda
            WHERE i.cd_empresa=NEW.cd_empresa AND i.cd_recebimento=NEW.cd_recebimento) THEN
            RAISE EXCEPTION 'Recebimento de venda com devolucao exige conciliacao especifica' USING ERRCODE='23514'; END IF;
        RETURN NEW;
    ELSIF TG_TABLE_NAME='venda' THEN
        IF OLD.dt_cancelamento IS NULL AND NEW.dt_cancelamento IS NOT NULL AND EXISTS(
            SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=NEW.cd_empresa AND cd_venda=NEW.cd_venda AND vl_credito_utilizado>0) THEN
            RAISE EXCEPTION 'Venda com credito de devolucao aplicado nao pode ser cancelada diretamente' USING ERRCODE='23514'; END IF;
        RETURN NEW;
    ELSIF TG_TABLE_NAME='recebimento_cliente_item' THEN
        SELECT dt_recebimento INTO data_evento FROM revenda.recebimento_cliente WHERE cd_empresa=NEW.cd_empresa AND cd_recebimento=NEW.cd_recebimento;
        titulo:=NEW.cd_conta_receber;
    ELSIF TG_TABLE_NAME='renegociacao_cliente_item' THEN
        SELECT dt_renegociacao INTO data_evento FROM revenda.renegociacao_cliente WHERE cd_empresa=NEW.cd_empresa AND cd_renegociacao=NEW.cd_renegociacao;
        titulo:=NEW.cd_conta_receber;
    ELSE RAISE EXCEPTION 'Trigger em tabela inesperada'; END IF;
    IF EXISTS(SELECT 1 FROM revenda.devolucao_abatimento a JOIN revenda.devolucao_venda d USING(cd_empresa,cd_devolucao)
        WHERE a.cd_empresa=NEW.cd_empresa AND a.cd_conta_receber=titulo AND d.dt_devolucao>data_evento)
        OR EXISTS(SELECT 1 FROM revenda.devolucao_credito_movimento WHERE cd_empresa=NEW.cd_empresa AND cd_conta_receber=titulo AND dt_movimento>data_evento) THEN
        RAISE EXCEPTION 'Operacao anterior a abatimento ou credito aplicado' USING ERRCODE='23514'; END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_proteger_devolucao_010() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER trg_recebimento_estorno_devolucao BEFORE INSERT ON revenda.recebimento_estorno
FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_proteger_devolucao_010();
CREATE TRIGGER trg_venda_cancelamento_credito_010 BEFORE UPDATE ON revenda.venda
FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_proteger_devolucao_010();
CREATE TRIGGER trg_recebimento_item_data_devolucao BEFORE INSERT ON revenda.recebimento_cliente_item
FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_proteger_devolucao_010();
CREATE TRIGGER trg_renegociacao_item_data_devolucao BEFORE INSERT ON revenda.renegociacao_cliente_item
FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_proteger_devolucao_010();

REVOKE ALL ON FUNCTION revenda.fn_registrar_devolucao_venda(bigint,bigint,date,jsonb,uuid,text,bigint),
    revenda.fn_aplicar_credito_devolucao(bigint,bigint,bigint,numeric,date,uuid,text),
    revenda.fn_registrar_reembolso_cliente(bigint,bigint,bigint,bigint,numeric,date,uuid,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_registrar_devolucao_venda(bigint,bigint,date,jsonb,uuid,text,bigint),
    revenda.fn_aplicar_credito_devolucao(bigint,bigint,bigint,numeric,date,uuid,text),
    revenda.fn_registrar_reembolso_cliente(bigint,bigint,bigint,bigint,numeric,date,uuid,text) TO authenticated;
COMMIT;
