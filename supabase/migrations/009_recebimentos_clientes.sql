/*
 MINHA REVENDA - Migration 009: Recebimentos de clientes e liquidacoes
 PostgreSQL 17 / Supabase | DEV | migrations 001 a 008
 Baixa de principal separada de acrescimos, descontos e taxa da operadora.
 Recebimento do cliente nao presume liquidacao financeira.
 Estorno tecnico integral do recebimento, com reversao do caixa ja liquidado.
 Devolucoes comerciais e reembolsos de produtos na 010.
*/
BEGIN;

CREATE TABLE revenda.recebimento_cliente (
    cd_recebimento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL REFERENCES revenda.empresa(cd_empresa) ON DELETE RESTRICT,
    cd_cliente bigint,
    cd_operacao uuid NOT NULL,
    dt_recebimento date NOT NULL CHECK (isfinite(dt_recebimento)),
    vl_baixa numeric(14,2) NOT NULL CHECK (vl_baixa>0),
    vl_acrescimo numeric(14,2) NOT NULL CHECK (vl_acrescimo>=0),
    vl_desconto numeric(14,2) NOT NULL CHECK (vl_desconto>=0),
    vl_recebido numeric(14,2) GENERATED ALWAYS AS (vl_baixa+vl_acrescimo-vl_desconto) STORED,
    ds_observacao text,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_recebimento), UNIQUE(cd_empresa,cd_operacao),
    FOREIGN KEY(cd_empresa,cd_cliente) REFERENCES revenda.cliente(cd_empresa,cd_cliente) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (vl_recebido>0)
);
CREATE INDEX idx_recebimento_cliente ON revenda.recebimento_cliente(cd_empresa,cd_cliente,dt_recebimento);

CREATE TABLE revenda.recebimento_cliente_item (
    cd_recebimento_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_recebimento bigint NOT NULL,
    cd_conta_receber bigint NOT NULL,
    vl_baixa numeric(14,2) NOT NULL CHECK (vl_baixa>0),
    vl_acrescimo numeric(14,2) NOT NULL CHECK (vl_acrescimo>=0),
    vl_desconto numeric(14,2) NOT NULL CHECK (vl_desconto>=0),
    vl_recebido numeric(14,2) GENERATED ALWAYS AS (vl_baixa+vl_acrescimo-vl_desconto) STORED,
    UNIQUE(cd_empresa,cd_recebimento,cd_conta_receber),
    FOREIGN KEY(cd_empresa,cd_recebimento) REFERENCES revenda.recebimento_cliente(cd_empresa,cd_recebimento) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_conta_receber) REFERENCES revenda.conta_receber(cd_empresa,cd_conta_receber) ON DELETE RESTRICT,
    CHECK (vl_recebido>0)
);
CREATE INDEX idx_recebimento_item_titulo ON revenda.recebimento_cliente_item(cd_empresa,cd_conta_receber);

-- Uma ou varias formas por recebimento; cada forma tem a propria conta e taxa.
CREATE TABLE revenda.recebimento_forma (
    cd_recebimento_forma bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_recebimento bigint NOT NULL,
    nr_item integer NOT NULL CHECK (nr_item BETWEEN 1 AND 50),
    cd_forma_pagamento bigint NOT NULL,
    cd_conta_financeira bigint NOT NULL,
    vl_recebido numeric(14,2) NOT NULL CHECK (vl_recebido>0),
    vl_taxa_prevista numeric(14,2) NOT NULL CHECK (vl_taxa_prevista>=0 AND vl_taxa_prevista<vl_recebido),
    dt_prevista date NOT NULL CHECK (isfinite(dt_prevista)),
    UNIQUE(cd_empresa,cd_recebimento_forma), UNIQUE(cd_empresa,cd_recebimento,nr_item),
    FOREIGN KEY(cd_empresa,cd_recebimento) REFERENCES revenda.recebimento_cliente(cd_empresa,cd_recebimento) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_forma_pagamento) REFERENCES revenda.forma_pagamento(cd_empresa,cd_forma_pagamento) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_conta_financeira) REFERENCES revenda.conta_financeira(cd_empresa,cd_conta_financeira) ON DELETE RESTRICT
);
CREATE INDEX idx_recebimento_forma_conta ON revenda.recebimento_forma(cd_empresa,cd_conta_financeira,dt_prevista);

-- Liquidacao efetiva da forma: taxa real pode diferir da prevista.
CREATE TABLE revenda.recebimento_liquidacao (
    cd_recebimento_liquidacao bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_recebimento_forma bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    dt_liquidacao date NOT NULL CHECK (isfinite(dt_liquidacao)),
    vl_bruto numeric(14,2) NOT NULL CHECK (vl_bruto>0),
    vl_taxa numeric(14,2) NOT NULL CHECK (vl_taxa>=0 AND vl_taxa<vl_bruto),
    vl_liquido numeric(14,2) GENERATED ALWAYS AS (vl_bruto-vl_taxa) STORED,
    cd_caixa_movimento bigint NOT NULL,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_recebimento_liquidacao), UNIQUE(cd_empresa,cd_recebimento_forma),
    UNIQUE(cd_empresa,cd_operacao), UNIQUE(cd_empresa,cd_caixa_movimento),
    FOREIGN KEY(cd_empresa,cd_recebimento_forma) REFERENCES revenda.recebimento_forma(cd_empresa,cd_recebimento_forma) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_caixa_movimento) REFERENCES revenda.caixa_movimento(cd_empresa,cd_caixa_movimento) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT
);

CREATE TABLE revenda.recebimento_estorno (
    cd_recebimento_estorno bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_recebimento bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    dt_estorno date NOT NULL CHECK (isfinite(dt_estorno)),
    ds_motivo text NOT NULL CHECK (btrim(ds_motivo)<>''),
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_recebimento_estorno), UNIQUE(cd_empresa,cd_recebimento), UNIQUE(cd_empresa,cd_operacao),
    FOREIGN KEY(cd_empresa,cd_recebimento) REFERENCES revenda.recebimento_cliente(cd_empresa,cd_recebimento) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT
);
CREATE TABLE revenda.recebimento_estorno_item (
    cd_recebimento_estorno_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_recebimento_estorno bigint NOT NULL,
    cd_recebimento_liquidacao bigint NOT NULL,
    cd_caixa_movimento bigint NOT NULL,
    UNIQUE(cd_empresa,cd_recebimento_liquidacao), UNIQUE(cd_empresa,cd_caixa_movimento),
    FOREIGN KEY(cd_empresa,cd_recebimento_estorno) REFERENCES revenda.recebimento_estorno(cd_empresa,cd_recebimento_estorno) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_recebimento_liquidacao) REFERENCES revenda.recebimento_liquidacao(cd_empresa,cd_recebimento_liquidacao) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_caixa_movimento) REFERENCES revenda.caixa_movimento(cd_empresa,cd_caixa_movimento) ON DELETE RESTRICT
);
CREATE INDEX idx_recebimento_estorno_item ON revenda.recebimento_estorno_item(cd_empresa,cd_recebimento_estorno);

-- Liga a reversao tecnica ao novo recebimento corrigido, sem apagar original.
CREATE TABLE revenda.recebimento_correcao (
    cd_recebimento_correcao bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_recebimento_estorno bigint NOT NULL,
    cd_recebimento_novo bigint NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_recebimento_estorno), UNIQUE(cd_empresa,cd_recebimento_novo),
    FOREIGN KEY(cd_empresa,cd_recebimento_estorno) REFERENCES revenda.recebimento_estorno(cd_empresa,cd_recebimento_estorno) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_recebimento_novo) REFERENCES revenda.recebimento_cliente(cd_empresa,cd_recebimento) ON DELETE RESTRICT
);

DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['recebimento_cliente','recebimento_cliente_item','recebimento_forma',
        'recebimento_liquidacao','recebimento_estorno','recebimento_estorno_item','recebimento_correcao'] LOOP
        EXECUTE format('ALTER TABLE revenda.%I ENABLE ROW LEVEL SECURITY',t);
        EXECUTE format('REVOKE ALL ON TABLE revenda.%I FROM PUBLIC,anon,authenticated,service_role',t);
        EXECUTE format('GRANT SELECT ON TABLE revenda.%I TO authenticated',t);
        EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_acesso(cd_empresa))','pol_'||t||'_select',t);
        EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE OR DELETE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_financeiro_receber_imutavel_008()','trg_'||t||'_historico',t);
    END LOOP;
END;
$$;

-- Uma liquidacao por movimento (nr_item=1); multiplas formas recebem UUIDs
-- independentes para manter regras de transferencia e estorno da 004/005.
ALTER TABLE revenda.caixa_movimento
    DROP CONSTRAINT ck_caixa_movimento_tipo_005,
    DROP CONSTRAINT ck_caixa_movimento_forma_005,
    DROP CONSTRAINT ck_caixa_movimento_sinal_005,
    ADD CONSTRAINT ck_caixa_movimento_tipo_009 CHECK (tp_movimento IN
        ('SALDO_INICIAL','RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA','ESTORNO','PAGAMENTO_FORNECEDOR','RECEBIMENTO_CLIENTE')),
    ADD CONSTRAINT ck_caixa_movimento_forma_009 CHECK
        (cd_forma_pagamento IS NULL OR tp_movimento IN ('RECEITA_AVULSA','DESPESA_AVULSA','PAGAMENTO_FORNECEDOR','RECEBIMENTO_CLIENTE')),
    ADD CONSTRAINT ck_caixa_movimento_sinal_009 CHECK (
        (tp_movimento='SALDO_INICIAL' AND nr_item=1)
        OR (tp_movimento IN ('RECEITA_AVULSA','RECEBIMENTO_CLIENTE') AND nr_item=1 AND vl_movimento>0)
        OR (tp_movimento IN ('DESPESA_AVULSA','PAGAMENTO_FORNECEDOR') AND nr_item=1 AND vl_movimento<0)
        OR (tp_movimento='TRANSFERENCIA' AND ((nr_item=1 AND vl_movimento<0) OR (nr_item=2 AND vl_movimento>0)))
        OR tp_movimento='ESTORNO'
    );
ALTER POLICY pol_caixa_movimento_select ON revenda.caixa_movimento USING (
    revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['ADMIN','CONSULTA']::text[])
    OR (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['OPERADOR']::text[])
        AND cd_usuario_cadastro=(SELECT auth.uid())
        AND tp_movimento IN ('RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA','PAGAMENTO_FORNECEDOR','RECEBIMENTO_CLIENTE'))
);

CREATE VIEW revenda.vw_recebimento_forma_liquidacao WITH (security_invoker=true) AS
SELECT f.cd_empresa,f.cd_recebimento,f.cd_recebimento_forma,f.nr_item,f.cd_forma_pagamento,f.cd_conta_financeira,
    f.vl_recebido,f.vl_taxa_prevista,f.dt_prevista,l.cd_recebimento_liquidacao,l.dt_liquidacao,l.vl_taxa,l.vl_liquido,
    l.cd_caixa_movimento,e.cd_recebimento_estorno,
    CASE WHEN e.cd_recebimento_estorno IS NOT NULL THEN 'ESTORNADA'
         WHEN l.cd_recebimento_liquidacao IS NOT NULL THEN 'LIQUIDADA' ELSE 'PENDENTE' END AS tp_liquidacao
FROM revenda.recebimento_forma f
LEFT JOIN revenda.recebimento_liquidacao l ON l.cd_empresa=f.cd_empresa AND l.cd_recebimento_forma=f.cd_recebimento_forma
LEFT JOIN revenda.recebimento_estorno e ON e.cd_empresa=f.cd_empresa AND e.cd_recebimento=f.cd_recebimento;

CREATE VIEW revenda.vw_recebimento_cliente_resumo WITH (security_invoker=true) AS
SELECT r.cd_empresa,r.cd_recebimento,r.cd_cliente,r.dt_recebimento,r.vl_baixa,r.vl_acrescimo,r.vl_desconto,r.vl_recebido,
    e.cd_recebimento_estorno,e.dt_estorno,
    coalesce(f.vl_liquidado,0::numeric) AS vl_liquidado,
    coalesce(f.vl_taxas,0::numeric) AS vl_taxas,
    coalesce(f.vl_pendente,0::numeric) AS vl_pendente_liquidacao,
    CASE WHEN e.cd_recebimento_estorno IS NOT NULL THEN 'ESTORNADO'
         WHEN coalesce(f.qt_liquidadas,0)=0 THEN 'PENDENTE'
         WHEN coalesce(f.qt_pendentes,0)>0 THEN 'PARCIAL' ELSE 'LIQUIDADO' END AS tp_status
FROM revenda.recebimento_cliente r
LEFT JOIN revenda.recebimento_estorno e ON e.cd_empresa=r.cd_empresa AND e.cd_recebimento=r.cd_recebimento
LEFT JOIN (SELECT cd_empresa,cd_recebimento,
    sum(vl_liquido) FILTER (WHERE tp_liquidacao='LIQUIDADA') AS vl_liquidado,
    sum(vl_taxa) FILTER (WHERE tp_liquidacao='LIQUIDADA') AS vl_taxas,
    sum(vl_recebido) FILTER (WHERE tp_liquidacao='PENDENTE') AS vl_pendente,
    count(*) FILTER (WHERE tp_liquidacao='LIQUIDADA') AS qt_liquidadas,
    count(*) FILTER (WHERE tp_liquidacao='PENDENTE') AS qt_pendentes
    FROM revenda.vw_recebimento_forma_liquidacao GROUP BY cd_empresa,cd_recebimento) f
 ON f.cd_empresa=r.cd_empresa AND f.cd_recebimento=r.cd_recebimento;

-- Substitui o ponto de saldo 008 mantendo tipos, nomes e ordem anteriores.
-- vl_recebido = valor efetivamente pago pelo cliente (antes da taxa do meio).
-- vl_baixado = principal quitado; desconto e acrescimos nao distorcem saldo.
CREATE OR REPLACE VIEW revenda.vw_conta_receber_saldo WITH (security_invoker=true) AS
WITH base AS (
    SELECT c.*,p.cd_venda,v.dt_cancelamento,ri.cd_renegociacao AS cd_renegociacao_destino,
        coalesce(b.vl_baixado,0::numeric) AS vl_baixado,
        coalesce(b.vl_recebido,0::numeric) AS vl_recebido,
        coalesce(b.vl_acrescimo,0::numeric) AS vl_acrescimo,
        coalesce(b.vl_desconto,0::numeric) AS vl_desconto,
        CASE WHEN v.dt_cancelamento IS NOT NULL OR ri.cd_renegociacao IS NOT NULL THEN 0::numeric
             ELSE c.vl_parcela-coalesce(b.vl_baixado,0) END AS vl_saldo,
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
)
SELECT cd_empresa,cd_conta_receber,cd_cliente,cd_venda_plano,cd_venda,cd_renegociacao,cd_renegociacao_destino,
    nr_parcela,tp_parcela,dt_emissao,dt_vencimento,vl_parcela,vl_recebido,
    vl_saldo,pc_juros_mensal,pc_multa,
    CASE WHEN dt_cancelamento IS NOT NULL THEN 'CANCELADA'
         WHEN cd_renegociacao_destino IS NOT NULL THEN 'RENEGOCIADA'
         WHEN vl_saldo=0 THEN 'QUITADA'
         WHEN dt_vencimento IS NULL THEN 'SEM_VENCIMENTO'
         WHEN dt_vencimento<hoje THEN 'VENCIDA'
         WHEN vl_baixado>0 THEN 'PARCIAL' ELSE 'ABERTA' END AS tp_status,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN hoje-dt_vencimento ELSE 0 END AS qt_dias_atraso,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN round(vl_saldo*pc_juros_mensal/100*(hoje-dt_vencimento)/30,2) ELSE 0::numeric END AS vl_juros_sugerido,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN round(vl_saldo*pc_multa/100,2) ELSE 0::numeric END AS vl_multa_sugerida,
    vl_baixado,vl_acrescimo AS vl_acrescimo_recebido,vl_desconto AS vl_desconto_concedido
FROM base;
COMMENT ON VIEW revenda.vw_conta_receber_saldo IS
    'Saldo pelo principal baixado vigente. Recebido inclui acrescimos menos descontos; taxas da operadora pertencem a liquidacao. Juros e multa sugeridos nao alteram principal.';

CREATE OR REPLACE VIEW revenda.vw_venda_financeiro WITH (security_invoker=true) AS
SELECT v.cd_empresa,v.cd_venda,v.cd_cliente,v.vl_total,p.vl_entrada_prevista,p.qt_parcelas,p.tp_periodicidade,
    coalesce(s.vl_recebido,0::numeric) AS vl_recebido,
    coalesce(s.vl_saldo,0::numeric) AS vl_saldo,
    coalesce(s.vl_renegociado,0::numeric) AS vl_renegociado,
    CASE WHEN v.dt_cancelamento IS NOT NULL THEN 'CANCELADA'
         WHEN coalesce(s.vl_saldo,0)>0 AND coalesce(s.vl_baixado,0)>0 THEN 'PARCIAL'
         WHEN coalesce(s.vl_saldo,0)>0 THEN 'ABERTA'
         WHEN coalesce(s.vl_renegociado,0)>0 THEN 'RENEGOCIADA' ELSE 'QUITADA' END AS tp_financeiro,
    coalesce(s.vl_baixado,0::numeric) AS vl_baixado
FROM revenda.venda v JOIN revenda.venda_plano p ON p.cd_empresa=v.cd_empresa AND p.cd_venda=v.cd_venda
LEFT JOIN (SELECT cd_empresa,cd_venda_plano,sum(vl_recebido) AS vl_recebido,sum(vl_saldo) AS vl_saldo,
    sum(vl_parcela-vl_baixado) FILTER (WHERE tp_status='RENEGOCIADA') AS vl_renegociado,
    sum(vl_baixado) AS vl_baixado
    FROM revenda.vw_conta_receber_saldo GROUP BY cd_empresa,cd_venda_plano) s
 ON s.cd_empresa=p.cd_empresa AND s.cd_venda_plano=p.cd_venda_plano;

REVOKE ALL ON revenda.vw_recebimento_forma_liquidacao,revenda.vw_recebimento_cliente_resumo FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.vw_recebimento_forma_liquidacao,revenda.vw_recebimento_cliente_resumo TO authenticated;

-- Com locks de linha e snapshots frescos, duas baixas do mesmo cliente
-- serializam a leitura do saldo. API Supabase usa READ COMMITTED.
CREATE FUNCTION revenda_privado.fn_isolamento_receber_009()
RETURNS void LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
    IF current_setting('transaction_isolation') NOT IN ('read committed','read uncommitted') THEN
        RAISE EXCEPTION 'Operacao financeira exige isolamento READ COMMITTED' USING ERRCODE='40001';
    END IF;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_isolamento_receber_009() FROM PUBLIC,anon,authenticated,service_role;

-- Liquidacao privada reutilizada pelo recebimento imediato e pela RPC do ADMIN.
CREATE FUNCTION revenda_privado.fn_liquidar_recebimento_009(
    p_empresa bigint,p_recebimento_forma bigint,p_operacao uuid,p_data date,p_taxa numeric,p_usuario uuid
) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE f revenda.recebimento_forma%ROWTYPE; r revenda.recebimento_cliente%ROWTYPE; taxa numeric; caixa bigint; liq bigint;
BEGIN
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date THEN
        RAISE EXCEPTION 'Dados de liquidacao invalidos' USING ERRCODE='23514'; END IF;
    SELECT * INTO f FROM revenda.recebimento_forma WHERE cd_empresa=p_empresa AND cd_recebimento_forma=p_recebimento_forma;
    IF NOT FOUND THEN RAISE EXCEPTION 'Forma de recebimento indisponivel' USING ERRCODE='23514'; END IF;
    SELECT * INTO r FROM revenda.recebimento_cliente WHERE cd_empresa=p_empresa AND cd_recebimento=f.cd_recebimento FOR UPDATE;
    IF NOT FOUND OR p_data<r.dt_recebimento OR EXISTS(SELECT 1 FROM revenda.recebimento_estorno WHERE cd_empresa=p_empresa AND cd_recebimento=r.cd_recebimento)
        OR EXISTS(SELECT 1 FROM revenda.recebimento_liquidacao WHERE cd_empresa=p_empresa AND cd_recebimento_forma=p_recebimento_forma) THEN
        RAISE EXCEPTION 'Recebimento estornado, ja liquidado ou data invalida' USING ERRCODE='23514'; END IF;
    taxa:=coalesce(p_taxa,f.vl_taxa_prevista);
    IF NOT revenda_privado.fn_valor_monetario_005(taxa) OR taxa>=f.vl_recebido THEN
        RAISE EXCEPTION 'Taxa efetiva invalida' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.conta_financeira WHERE cd_empresa=p_empresa AND cd_conta_financeira=f.cd_conta_financeira AND sn_ativo FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Conta financeira indisponivel' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_forma_pagamento,cd_operacao,nr_item,
        tp_movimento,vl_movimento,dt_movimento,ds_movimento,cd_usuario_cadastro)
    VALUES(p_empresa,f.cd_conta_financeira,f.cd_forma_pagamento,p_operacao,1,'RECEBIMENTO_CLIENTE',f.vl_recebido-taxa,
        p_data,'Liquidacao de recebimento de cliente',p_usuario)
    RETURNING cd_caixa_movimento INTO caixa;
    INSERT INTO revenda.recebimento_liquidacao(cd_empresa,cd_recebimento_forma,cd_operacao,dt_liquidacao,vl_bruto,vl_taxa,
        cd_caixa_movimento,cd_usuario_cadastro)
    VALUES(p_empresa,p_recebimento_forma,p_operacao,p_data,f.vl_recebido,taxa,caixa,p_usuario)
    RETURNING cd_recebimento_liquidacao INTO liq;
    RETURN liq;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_liquidar_recebimento_009(bigint,bigint,uuid,date,numeric,uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION revenda.fn_liquidar_recebimento_cliente(
    p_empresa bigint,p_recebimento_forma bigint,p_operacao uuid,p_data date,p_taxa numeric DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid();
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN confirma liquidacao posterior' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    RETURN revenda_privado.fn_liquidar_recebimento_009(p_empresa,p_recebimento_forma,p_operacao,p_data,p_taxa,u);
END;
$$;

-- p_itens: [{cd_conta_receber,vl_baixa,vl_acrescimo?,vl_desconto?}]
-- p_formas: [{cd_forma_pagamento,cd_conta_financeira,vl_recebido,
--             vl_taxa_prevista?,dt_prevista?,sn_liquidar_agora?,vl_taxa_efetiva?}]
-- Cartoes ficam pendentes por padrao, mesmo que prazo de referencia seja zero.
CREATE FUNCTION revenda.fn_registrar_recebimento_cliente(
    p_empresa bigint,p_cliente bigint,p_data date,p_itens jsonb,p_formas jsonb,p_operacao uuid,p_obs text DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); i record; f record; t record; fp revenda.forma_pagamento%ROWTYPE;
    n integer; n_vendas integer; v_anon bigint; b numeric:=0; ac numeric:=0; dc numeric:=0; total numeric; soma_formas numeric:=0;
    r bigint; rf bigint; taxa numeric; prevista date; agora boolean; seq integer:=0;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso a recebimentos negado' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR jsonb_typeof(p_itens) IS DISTINCT FROM 'array' OR jsonb_typeof(p_formas) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Dados de recebimento invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 OR jsonb_array_length(p_formas) NOT BETWEEN 1 AND 50 THEN
        RAISE EXCEPTION 'Informe titulos e formas de recebimento' USING ERRCODE='23514'; END IF;
    SELECT count(DISTINCT cd_conta_receber) INTO n FROM jsonb_to_recordset(p_itens) AS x(cd_conta_receber bigint);
    IF n<>jsonb_array_length(p_itens) THEN RAISE EXCEPTION 'Titulo repetido ou nulo' USING ERRCODE='23514'; END IF;

    -- Cliente inativo ainda pode quitar suas dividas. Mesmo lock da 008.
    IF p_cliente IS NOT NULL THEN
        PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente FOR UPDATE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Cliente indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    END IF;
    SELECT count(*),count(DISTINCT s.cd_venda),min(s.cd_venda) INTO n,n_vendas,v_anon
    FROM revenda.vw_conta_receber_saldo s JOIN jsonb_to_recordset(p_itens) AS x(cd_conta_receber bigint)
      ON x.cd_conta_receber=s.cd_conta_receber
    WHERE s.cd_empresa=p_empresa AND s.cd_cliente IS NOT DISTINCT FROM p_cliente;
    IF n<>jsonb_array_length(p_itens) OR (p_cliente IS NULL AND (n_vendas<>1 OR v_anon IS NULL)) THEN
        RAISE EXCEPTION 'Titulos de outro cliente/empresa ou vendas anonimas misturadas' USING ERRCODE='23514'; END IF;
    -- Vendas anonimas nao possuem lock de cliente: serializar pela venda.
    PERFORM v.cd_venda FROM revenda.venda v WHERE v.cd_empresa=p_empresa AND v.cd_venda IN (
        SELECT s.cd_venda FROM revenda.vw_conta_receber_saldo s JOIN jsonb_to_recordset(p_itens) AS x(cd_conta_receber bigint)
          ON x.cd_conta_receber=s.cd_conta_receber WHERE s.cd_empresa=p_empresa)
        ORDER BY v.cd_venda FOR UPDATE;

    FOR i IN SELECT x.cd_conta_receber,x.vl_baixa,coalesce(x.vl_acrescimo,0) AS vl_acrescimo,
        coalesce(x.vl_desconto,0) AS vl_desconto
        FROM jsonb_to_recordset(p_itens) AS x(cd_conta_receber bigint,vl_baixa numeric,vl_acrescimo numeric,vl_desconto numeric)
    LOOP
        IF NOT revenda_privado.fn_valor_monetario_005(i.vl_baixa) OR i.vl_baixa<=0
            OR NOT revenda_privado.fn_valor_monetario_005(i.vl_acrescimo) OR NOT revenda_privado.fn_valor_monetario_005(i.vl_desconto)
            OR NOT revenda_privado.fn_valor_monetario_005(i.vl_baixa+i.vl_acrescimo-i.vl_desconto)
            OR i.vl_baixa+i.vl_acrescimo-i.vl_desconto<=0 THEN
            RAISE EXCEPTION 'Valores de recebimento invalidos' USING ERRCODE='23514'; END IF;
        SELECT vl_saldo,dt_emissao,tp_status INTO t FROM revenda.vw_conta_receber_saldo
        WHERE cd_empresa=p_empresa AND cd_conta_receber=i.cd_conta_receber AND cd_cliente IS NOT DISTINCT FROM p_cliente;
        IF NOT FOUND OR i.vl_baixa>t.vl_saldo OR p_data<t.dt_emissao OR t.tp_status IN ('CANCELADA','RENEGOCIADA','QUITADA') THEN
            RAISE EXCEPTION 'Titulo encerrado, data invalida ou baixa superior ao saldo' USING ERRCODE='23514'; END IF;
        -- Evita baixa retroativa anterior a outro recebimento vigente.
        IF EXISTS(SELECT 1 FROM revenda.recebimento_cliente_item ri JOIN revenda.recebimento_cliente rc
            ON rc.cd_empresa=ri.cd_empresa AND rc.cd_recebimento=ri.cd_recebimento
            LEFT JOIN revenda.recebimento_estorno re ON re.cd_empresa=rc.cd_empresa AND re.cd_recebimento=rc.cd_recebimento
            WHERE ri.cd_empresa=p_empresa AND ri.cd_conta_receber=i.cd_conta_receber AND re.cd_recebimento_estorno IS NULL AND rc.dt_recebimento>p_data) THEN
            RAISE EXCEPTION 'Recebimento anterior a baixa ja registrada' USING ERRCODE='23514'; END IF;
        b:=b+i.vl_baixa; ac:=ac+i.vl_acrescimo; dc:=dc+i.vl_desconto;
    END LOOP;
    total:=b+ac-dc;
    IF NOT revenda_privado.fn_valor_monetario_005(b) OR NOT revenda_privado.fn_valor_monetario_005(ac)
        OR NOT revenda_privado.fn_valor_monetario_005(dc) OR NOT revenda_privado.fn_valor_monetario_005(total) OR total<=0 THEN
        RAISE EXCEPTION 'Total invalido' USING ERRCODE='23514'; END IF;

    -- Trava contas pela mesma ordem para qualquer combinacao de formas.
    PERFORM c.cd_conta_financeira FROM revenda.conta_financeira c
    WHERE c.cd_empresa=p_empresa AND c.sn_ativo AND c.cd_conta_financeira IN
        (SELECT cd_conta_financeira FROM jsonb_to_recordset(p_formas) AS x(cd_conta_financeira bigint))
    ORDER BY c.cd_conta_financeira FOR UPDATE;
    INSERT INTO revenda.recebimento_cliente(cd_empresa,cd_cliente,cd_operacao,dt_recebimento,vl_baixa,vl_acrescimo,vl_desconto,
        ds_observacao,cd_usuario_cadastro)
    VALUES(p_empresa,p_cliente,p_operacao,p_data,b,ac,dc,p_obs,u) RETURNING cd_recebimento INTO r;
    INSERT INTO revenda.recebimento_cliente_item(cd_empresa,cd_recebimento,cd_conta_receber,vl_baixa,vl_acrescimo,vl_desconto)
    SELECT p_empresa,r,cd_conta_receber,vl_baixa,coalesce(vl_acrescimo,0),coalesce(vl_desconto,0)
    FROM jsonb_to_recordset(p_itens) AS x(cd_conta_receber bigint,vl_baixa numeric,vl_acrescimo numeric,vl_desconto numeric);
    FOR f IN SELECT x.* FROM jsonb_array_elements(p_formas) WITH ORDINALITY AS y(j,ord)
        CROSS JOIN LATERAL jsonb_to_record(y.j) AS x(cd_forma_pagamento bigint,cd_conta_financeira bigint,vl_recebido numeric,
            vl_taxa_prevista numeric,dt_prevista date,sn_liquidar_agora boolean,vl_taxa_efetiva numeric) ORDER BY y.ord
    LOOP
        IF NOT revenda_privado.fn_valor_monetario_005(f.vl_recebido) OR f.vl_recebido<=0 THEN
            RAISE EXCEPTION 'Valor da forma invalido' USING ERRCODE='23514'; END IF;
        SELECT * INTO fp FROM revenda.forma_pagamento WHERE cd_empresa=p_empresa AND cd_forma_pagamento=f.cd_forma_pagamento AND sn_ativo FOR SHARE;
        IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM revenda.conta_financeira WHERE cd_empresa=p_empresa AND cd_conta_financeira=f.cd_conta_financeira AND sn_ativo) THEN
            RAISE EXCEPTION 'Forma ou conta indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
        taxa:=coalesce(f.vl_taxa_prevista,round(f.vl_recebido*fp.pc_taxa_referencia/100,2));
        prevista:=coalesce(f.dt_prevista,p_data+fp.qt_dias_liquidacao);
        agora:=coalesce(f.sn_liquidar_agora,prevista=p_data AND fp.tp_forma_pagamento NOT IN ('CARTAO_CREDITO','CARTAO_DEBITO'));
        IF NOT revenda_privado.fn_valor_monetario_005(taxa) OR taxa>=f.vl_recebido OR NOT isfinite(prevista) OR prevista<p_data
            OR (NOT agora AND f.vl_taxa_efetiva IS NOT NULL) OR (agora AND prevista>p_data) THEN
            RAISE EXCEPTION 'Taxa, prazo ou indicador de liquidacao invalido' USING ERRCODE='23514'; END IF;
        seq:=seq+1; soma_formas:=soma_formas+f.vl_recebido;
        INSERT INTO revenda.recebimento_forma(cd_empresa,cd_recebimento,nr_item,cd_forma_pagamento,cd_conta_financeira,
            vl_recebido,vl_taxa_prevista,dt_prevista)
        VALUES(p_empresa,r,seq,f.cd_forma_pagamento,f.cd_conta_financeira,f.vl_recebido,taxa,prevista)
        RETURNING cd_recebimento_forma INTO rf;
        IF agora THEN PERFORM revenda_privado.fn_liquidar_recebimento_009(p_empresa,rf,gen_random_uuid(),p_data,f.vl_taxa_efetiva,u); END IF;
    END LOOP;
    IF soma_formas<>total THEN RAISE EXCEPTION 'Soma das formas diferente do valor recebido' USING ERRCODE='23514'; END IF;
    RETURN r;
END;
$$;

-- Estorno tecnico integral, somente ADMIN. Estorno de uma baixa parcial
-- reabre apenas o principal daquela baixa; nao altera as demais baixas.
CREATE FUNCTION revenda.fn_estornar_recebimento_cliente(
    p_empresa bigint,p_recebimento bigint,p_operacao uuid,p_data date,p_motivo text
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); r revenda.recebimento_cliente%ROWTYPE; e bigint; x record; caixa bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN estorna recebimento' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_motivo IS NULL OR btrim(p_motivo)='' THEN RAISE EXCEPTION 'Dados do estorno invalidos' USING ERRCODE='23514'; END IF;
    SELECT * INTO r FROM revenda.recebimento_cliente WHERE cd_empresa=p_empresa AND cd_recebimento=p_recebimento;
    IF NOT FOUND THEN RAISE EXCEPTION 'Recebimento indisponivel' USING ERRCODE='23514'; END IF;
    IF r.cd_cliente IS NOT NULL THEN PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=r.cd_cliente FOR UPDATE; END IF;
    PERFORM v.cd_venda FROM revenda.venda v WHERE v.cd_empresa=p_empresa AND v.cd_venda IN (
        SELECT s.cd_venda FROM revenda.vw_conta_receber_saldo s JOIN revenda.recebimento_cliente_item i
          ON i.cd_empresa=s.cd_empresa AND i.cd_conta_receber=s.cd_conta_receber
        WHERE i.cd_empresa=p_empresa AND i.cd_recebimento=p_recebimento) ORDER BY v.cd_venda FOR UPDATE;
    PERFORM 1 FROM revenda.recebimento_cliente WHERE cd_empresa=p_empresa AND cd_recebimento=p_recebimento FOR UPDATE;
    IF p_data<r.dt_recebimento OR EXISTS(SELECT 1 FROM revenda.recebimento_estorno WHERE cd_empresa=p_empresa AND cd_recebimento=p_recebimento)
        OR EXISTS(SELECT 1 FROM revenda.recebimento_cliente_item i JOIN revenda.renegociacao_cliente_item ri
            ON ri.cd_empresa=i.cd_empresa AND ri.cd_conta_receber=i.cd_conta_receber
            WHERE i.cd_empresa=p_empresa AND i.cd_recebimento=p_recebimento) THEN
        RAISE EXCEPTION 'Recebimento ja estornado, renegociado ou data invalida' USING ERRCODE='23514'; END IF;
    PERFORM c.cd_conta_financeira FROM revenda.conta_financeira c WHERE c.cd_empresa=p_empresa AND c.cd_conta_financeira IN
        (SELECT cd_conta_financeira FROM revenda.recebimento_forma WHERE cd_empresa=p_empresa AND cd_recebimento=p_recebimento)
        ORDER BY c.cd_conta_financeira FOR UPDATE;
    INSERT INTO revenda.recebimento_estorno(cd_empresa,cd_recebimento,cd_operacao,dt_estorno,ds_motivo,cd_usuario_cadastro)
    VALUES(p_empresa,p_recebimento,p_operacao,p_data,btrim(p_motivo),u) RETURNING cd_recebimento_estorno INTO e;
    FOR x IN SELECT l.*,f.cd_conta_financeira FROM revenda.recebimento_forma f JOIN revenda.recebimento_liquidacao l
        ON l.cd_empresa=f.cd_empresa AND l.cd_recebimento_forma=f.cd_recebimento_forma
        WHERE f.cd_empresa=p_empresa AND f.cd_recebimento=p_recebimento ORDER BY f.nr_item
    LOOP
        IF p_data<x.dt_liquidacao THEN RAISE EXCEPTION 'Estorno anterior a liquidacao' USING ERRCODE='23514'; END IF;
        INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_operacao,nr_item,tp_movimento,
            vl_movimento,dt_movimento,ds_movimento,cd_movimento_origem,cd_usuario_cadastro)
        VALUES(p_empresa,x.cd_conta_financeira,gen_random_uuid(),1,'ESTORNO',-x.vl_liquido,p_data,btrim(p_motivo),x.cd_caixa_movimento,u)
        RETURNING cd_caixa_movimento INTO caixa;
        INSERT INTO revenda.recebimento_estorno_item(cd_empresa,cd_recebimento_estorno,cd_recebimento_liquidacao,cd_caixa_movimento)
        VALUES(p_empresa,e,x.cd_recebimento_liquidacao,caixa);
    END LOOP;
    RETURN e;
END;
$$;

-- Cancelamento financeiro exige estorno previo de recebimentos ativos,
-- inclusive cartoes ainda pendentes de liquidacao.
ALTER FUNCTION revenda.fn_cancelar_venda(bigint,bigint,text) SET SCHEMA revenda_privado;
ALTER FUNCTION revenda_privado.fn_cancelar_venda(bigint,bigint,text) RENAME TO fn_cancelar_venda_financeira_008;
REVOKE ALL ON FUNCTION revenda_privado.fn_cancelar_venda_financeira_008(bigint,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
CREATE FUNCTION revenda.fn_cancelar_venda(p_empresa bigint,p_venda bigint,p_motivo text)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); cli bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN cancela venda' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    SELECT cd_cliente INTO cli FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda;
    IF NOT FOUND THEN RAISE EXCEPTION 'Venda indisponivel' USING ERRCODE='23514'; END IF;
    IF cli IS NOT NULL THEN PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=cli FOR UPDATE; END IF;
    PERFORM 1 FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda FOR UPDATE;
    IF EXISTS(SELECT 1 FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=p_empresa AND cd_venda=p_venda AND vl_baixado>0) THEN
        RAISE EXCEPTION 'Estorne os recebimentos ativos antes de cancelar a venda' USING ERRCODE='23514'; END IF;
    RETURN revenda_privado.fn_cancelar_venda_financeira_008(p_empresa,p_venda,p_motivo);
END;
$$;

-- Nucleo financeiro 009: venda com credito calculado pelo saldo que realmente
-- restara apos entrada paga na mesma transacao. Nao expor nucleo via API.
CREATE FUNCTION revenda_privado.fn_registrar_venda_financeira_009(
    p_empresa bigint,p_cliente bigint,p_data date,p_condicao text,p_itens jsonb,p_operacao uuid,
    p_tp_desconto text DEFAULT 'REAIS',p_desconto numeric DEFAULT 0,p_acrescimo numeric DEFAULT 0,p_obs text DEFAULT NULL,
    p_entrada numeric DEFAULT 0,p_qt_parcelas integer DEFAULT 1,p_periodicidade text DEFAULT 'AVISTA',
    p_primeiro_vencimento date DEFAULT NULL,p_datas date[] DEFAULT NULL,
    p_pc_juros numeric DEFAULT 0,p_pc_multa numeric DEFAULT 0,p_autorizacao bigint DEFAULT NULL,p_baixa_imediata numeric DEFAULT 0
) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); v bigint; plano bigint; total numeric; saldo numeric:=0; vencido numeric:=0; limite numeric;
    exige boolean:=false; a revenda.credito_autorizacao%ROWTYPE;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso a vendas negado' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    -- Desconto de exposicao somente pelo caminho privado de venda + baixa atomica.
    IF NOT revenda_privado.fn_valor_monetario_005(p_baixa_imediata) OR p_baixa_imediata>p_entrada THEN
        RAISE EXCEPTION 'Baixa imediata invalida' USING ERRCODE='23514'; END IF;
    IF p_pc_juros IS NULL OR NOT (p_pc_juros BETWEEN 0 AND 100) OR p_pc_juros<>round(p_pc_juros,4)
        OR p_pc_multa IS NULL OR NOT (p_pc_multa BETWEEN 0 AND 100) OR p_pc_multa<>round(p_pc_multa,4) THEN
        RAISE EXCEPTION 'Taxa opcional invalida' USING ERRCODE='23514'; END IF;
    -- Serializa todas as operacoes que aumentam/reclassificam credito do cliente.
    IF p_cliente IS NOT NULL THEN
        PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente AND sn_ativo FOR UPDATE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Cliente indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
        SELECT vl_saldo_devedor,vl_vencido,vl_limite_credito INTO saldo,vencido,limite
            FROM revenda.vw_cliente_credito WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente;
    END IF;
    v:=revenda_privado.fn_registrar_venda_comercial_008(p_empresa,p_cliente,p_data,p_condicao,p_itens,p_operacao,
        p_tp_desconto,p_desconto,p_acrescimo,p_obs);
    SELECT vl_total INTO total FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=v;
    exige:=p_condicao<>'AVISTA' AND (vencido>0 OR (limite IS NOT NULL AND saldo+total-p_baixa_imediata>limite));
    IF exige AND p_autorizacao IS NULL THEN
        RAISE EXCEPTION 'Credito excedido ou cliente inadimplente: autorizacao ADMIN obrigatoria' USING ERRCODE='23514';
    END IF;
    IF p_autorizacao IS NOT NULL THEN
        SELECT * INTO a FROM revenda.credito_autorizacao WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente
            AND cd_credito_autorizacao=p_autorizacao AND cd_operacao_venda=p_operacao;
        IF NOT FOUND OR p_condicao='AVISTA' OR a.dt_validade<=clock_timestamp() OR a.vl_venda_maximo<total
            OR a.vl_exposicao_maxima<saldo+total-p_baixa_imediata OR a.vl_vencido_maximo<vencido
            OR EXISTS(SELECT 1 FROM revenda.venda_plano WHERE cd_empresa=p_empresa AND cd_credito_autorizacao=p_autorizacao) THEN
            RAISE EXCEPTION 'Autorizacao de credito invalida, vencida ou superada' USING ERRCODE='23514'; END IF;
    END IF;
    INSERT INTO revenda.venda_plano(cd_empresa,cd_venda,cd_cliente,cd_credito_autorizacao,tp_periodicidade,qt_parcelas,
        vl_entrada_prevista,vl_total,pc_juros_mensal,pc_multa,cd_usuario_cadastro)
    VALUES(p_empresa,v,p_cliente,p_autorizacao,p_periodicidade,p_qt_parcelas,p_entrada,total,p_pc_juros,p_pc_multa,u)
    RETURNING cd_venda_plano INTO plano;
    INSERT INTO revenda.conta_receber(cd_empresa,cd_cliente,cd_venda_plano,nr_parcela,tp_parcela,dt_emissao,dt_vencimento,vl_parcela,pc_juros_mensal,pc_multa)
    SELECT p_empresa,p_cliente,plano,x.nr_parcela,x.tp_parcela,p_data,x.dt_vencimento,x.vl_parcela,p_pc_juros,p_pc_multa
    FROM revenda_privado.fn_cronograma_008(total,p_data,p_condicao,p_entrada,p_qt_parcelas,p_periodicidade,p_primeiro_vencimento,p_datas) x;
    RETURN v;
END;
$$;

REVOKE ALL ON FUNCTION revenda_privado.fn_registrar_venda_financeira_009(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text,numeric,integer,text,date,date[],numeric,numeric,bigint,numeric) FROM PUBLIC,anon,authenticated,service_role;
CREATE OR REPLACE FUNCTION revenda.fn_registrar_venda_financeira(
    p_empresa bigint,p_cliente bigint,p_data date,p_condicao text,p_itens jsonb,p_operacao uuid,
    p_tp_desconto text DEFAULT 'REAIS',p_desconto numeric DEFAULT 0,p_acrescimo numeric DEFAULT 0,p_obs text DEFAULT NULL,
    p_entrada numeric DEFAULT 0,p_qt_parcelas integer DEFAULT 1,p_periodicidade text DEFAULT 'AVISTA',
    p_primeiro_vencimento date DEFAULT NULL,p_datas date[] DEFAULT NULL,
    p_pc_juros numeric DEFAULT 0,p_pc_multa numeric DEFAULT 0,p_autorizacao bigint DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
    RETURN revenda_privado.fn_registrar_venda_financeira_009(p_empresa,p_cliente,p_data,p_condicao,p_itens,p_operacao,
        p_tp_desconto,p_desconto,p_acrescimo,p_obs,p_entrada,p_qt_parcelas,p_periodicidade,p_primeiro_vencimento,p_datas,
        p_pc_juros,p_pc_multa,p_autorizacao,0);
END;
$$;

CREATE OR REPLACE FUNCTION revenda.fn_autorizar_credito_venda(
    p_empresa bigint,p_cliente bigint,p_operacao_venda uuid,p_valor_maximo numeric,p_motivo text
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); saldo numeric; vencido numeric; r bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN autoriza credito' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    IF p_operacao_venda IS NULL OR NOT revenda_privado.fn_valor_monetario_005(p_valor_maximo) OR p_valor_maximo<=0
        OR p_motivo IS NULL OR btrim(p_motivo)='' THEN RAISE EXCEPTION 'Dados de autorizacao invalidos' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente AND sn_ativo FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Cliente indisponivel' USING ERRCODE='23514'; END IF;
    IF EXISTS(SELECT 1 FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_operacao=p_operacao_venda) THEN
        RAISE EXCEPTION 'Venda ja registrada' USING ERRCODE='23514'; END IF;
    SELECT vl_saldo_devedor,vl_vencido INTO saldo,vencido FROM revenda.vw_cliente_credito WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente;
    INSERT INTO revenda.credito_autorizacao(cd_empresa,cd_cliente,cd_operacao_venda,vl_venda_maximo,
        vl_exposicao_maxima,vl_vencido_maximo,ds_motivo,cd_usuario_autorizacao,dt_validade)
    VALUES(p_empresa,p_cliente,p_operacao_venda,p_valor_maximo,saldo+p_valor_maximo,vencido,btrim(p_motivo),u,clock_timestamp()+interval '24 hours')
    RETURNING cd_credito_autorizacao INTO r;
    RETURN r;
END;
$$;

CREATE OR REPLACE FUNCTION revenda.fn_renegociar_cliente(
    p_empresa bigint,p_cliente bigint,p_data date,p_titulos bigint[],p_operacao uuid,p_motivo text,
    p_qt_parcelas integer,p_periodicidade text,p_primeiro date DEFAULT NULL,p_datas date[] DEFAULT NULL,
    p_desconto numeric DEFAULT 0,p_acrescimo numeric DEFAULT 0,p_pc_juros numeric DEFAULT 0,p_pc_multa numeric DEFAULT 0
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); n integer; orig numeric; total numeric; r bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN renegocia dividas' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    IF p_data IS NULL OR NOT isfinite(p_data) OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_operacao IS NULL OR p_motivo IS NULL OR btrim(p_motivo)='' OR p_titulos IS NULL
        OR array_ndims(p_titulos)<>1 OR cardinality(p_titulos) NOT BETWEEN 1 AND 500
        OR NOT revenda_privado.fn_valor_monetario_005(p_desconto) OR NOT revenda_privado.fn_valor_monetario_005(p_acrescimo)
        OR p_pc_juros IS NULL OR NOT (p_pc_juros BETWEEN 0 AND 100) OR p_pc_juros<>round(p_pc_juros,4)
        OR p_pc_multa IS NULL OR NOT (p_pc_multa BETWEEN 0 AND 100) OR p_pc_multa<>round(p_pc_multa,4) THEN
        RAISE EXCEPTION 'Dados de renegociacao invalidos' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente AND sn_ativo FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Cliente indisponivel' USING ERRCODE='23514'; END IF;
    SELECT count(*),sum(vl_saldo) INTO n,orig FROM revenda.vw_conta_receber_saldo
        WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente AND cd_conta_receber=ANY(p_titulos)
          AND vl_saldo>0 AND dt_emissao<=p_data;
    IF n<>cardinality(p_titulos) OR NOT revenda_privado.fn_valor_monetario_005(orig) OR p_desconto>orig THEN
        RAISE EXCEPTION 'Titulos invalidos, duplicados, encerrados ou de outro cliente' USING ERRCODE='23514'; END IF;
    IF EXISTS(SELECT 1 FROM revenda.recebimento_cliente_item i JOIN revenda.recebimento_cliente rc
        ON rc.cd_empresa=i.cd_empresa AND rc.cd_recebimento=i.cd_recebimento
        LEFT JOIN revenda.recebimento_estorno e ON e.cd_empresa=rc.cd_empresa AND e.cd_recebimento=rc.cd_recebimento
        WHERE i.cd_empresa=p_empresa AND i.cd_conta_receber=ANY(p_titulos) AND rc.dt_recebimento>p_data AND e.cd_recebimento_estorno IS NULL) THEN
        RAISE EXCEPTION 'Renegociacao anterior a recebimento vigente' USING ERRCODE='23514'; END IF;
    total:=orig-p_desconto+p_acrescimo;
    IF total<=0 OR NOT revenda_privado.fn_valor_monetario_005(total) THEN
        RAISE EXCEPTION 'Total da renegociacao invalido' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.renegociacao_cliente(cd_empresa,cd_cliente,cd_operacao,dt_renegociacao,vl_divida_original,vl_desconto,
        vl_acrescimo,ds_motivo,cd_usuario_cadastro)
    VALUES(p_empresa,p_cliente,p_operacao,p_data,orig,p_desconto,p_acrescimo,btrim(p_motivo),u) RETURNING cd_renegociacao INTO r;
    INSERT INTO revenda.renegociacao_cliente_item(cd_empresa,cd_cliente,cd_renegociacao,cd_conta_receber,vl_saldo_original)
    SELECT p_empresa,p_cliente,r,cd_conta_receber,vl_saldo FROM revenda.vw_conta_receber_saldo
    WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente AND cd_conta_receber=ANY(p_titulos);
    INSERT INTO revenda.conta_receber(cd_empresa,cd_cliente,cd_renegociacao,nr_parcela,tp_parcela,dt_emissao,
        dt_vencimento,vl_parcela,pc_juros_mensal,pc_multa)
    SELECT p_empresa,p_cliente,r,x.nr_parcela,'RENEGOCIACAO',p_data,x.dt_vencimento,x.vl_parcela,p_pc_juros,p_pc_multa
        FROM revenda_privado.fn_cronograma_008(total,p_data,'PARCELADO',0,p_qt_parcelas,p_periodicidade,p_primeiro,p_datas) x;
    RETURN r;
END;
$$;

-- Venda e pagamento integral (AVISTA) ou entrada (parcelado/fiado) atomicos.
-- Nenhum operador pode informar uma entrada ficticia para reduzir o credito.
CREATE FUNCTION revenda.fn_registrar_venda_com_recebimento(
    p_empresa bigint,p_cliente bigint,p_data date,p_condicao text,p_itens jsonb,p_operacao uuid,
    p_formas jsonb,p_operacao_recebimento uuid,
    p_tp_desconto text DEFAULT 'REAIS',p_desconto numeric DEFAULT 0,p_acrescimo numeric DEFAULT 0,p_obs text DEFAULT NULL,
    p_entrada numeric DEFAULT 0,p_qt_parcelas integer DEFAULT 1,p_periodicidade text DEFAULT 'AVISTA',
    p_primeiro_vencimento date DEFAULT NULL,p_datas date[] DEFAULT NULL,
    p_pc_juros numeric DEFAULT 0,p_pc_multa numeric DEFAULT 0,p_autorizacao bigint DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); v bigint; titulo bigint; valor numeric;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso a vendas negado' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    IF p_operacao_recebimento IS NULL OR NOT revenda_privado.fn_valor_monetario_005(p_entrada)
        OR (p_condicao<>'AVISTA' AND p_entrada<=0) THEN
        RAISE EXCEPTION 'Venda com recebimento exige pagamento integral ou entrada positiva' USING ERRCODE='23514'; END IF;
    v:=revenda_privado.fn_registrar_venda_financeira_009(p_empresa,p_cliente,p_data,p_condicao,p_itens,p_operacao,
        p_tp_desconto,p_desconto,p_acrescimo,p_obs,p_entrada,p_qt_parcelas,p_periodicidade,p_primeiro_vencimento,p_datas,
        p_pc_juros,p_pc_multa,p_autorizacao,p_entrada);
    SELECT cd_conta_receber,vl_parcela INTO titulo,valor FROM revenda.vw_conta_receber_saldo WHERE cd_empresa=p_empresa
        AND cd_venda=v AND tp_parcela=CASE WHEN p_condicao='AVISTA' THEN 'AVISTA' ELSE 'ENTRADA' END;
    IF NOT FOUND THEN RAISE EXCEPTION 'Titulo de pagamento imediato nao encontrado' USING ERRCODE='23514'; END IF;
    PERFORM revenda.fn_registrar_recebimento_cliente(p_empresa,p_cliente,p_data,
        jsonb_build_array(jsonb_build_object('cd_conta_receber',titulo,'vl_baixa',valor)),p_formas,p_operacao_recebimento,p_obs);
    RETURN v;
END;
$$;

-- Correcao parcial de recebimento: reversao integral + regravacao do remanescente
-- na mesma transacao. Nao efetua reembolso externo; preserve comprovantes.
-- Deve ser um subconjunto dos titulos e valores anteriores.
CREATE FUNCTION revenda.fn_corrigir_recebimento_cliente(
    p_empresa bigint,p_recebimento bigint,p_operacao_estorno uuid,p_operacao_novo uuid,
    p_data date,p_motivo text,p_itens jsonb,p_formas jsonb
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); r revenda.recebimento_cliente%ROWTYPE; i record; n bigint; e bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN corrige recebimentos' USING ERRCODE='42501'; END IF;
    PERFORM revenda_privado.fn_isolamento_receber_009();
    SELECT * INTO r FROM revenda.recebimento_cliente WHERE cd_empresa=p_empresa AND cd_recebimento=p_recebimento;
    IF NOT FOUND OR jsonb_typeof(p_itens) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Recebimento ou itens invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 THEN RAISE EXCEPTION 'Informe saldo a preservar' USING ERRCODE='23514'; END IF;
    FOR i IN SELECT cd_conta_receber,vl_baixa,coalesce(vl_acrescimo,0) AS vl_acrescimo,coalesce(vl_desconto,0) AS vl_desconto
        FROM jsonb_to_recordset(p_itens) AS x(cd_conta_receber bigint,vl_baixa numeric,vl_acrescimo numeric,vl_desconto numeric)
    LOOP
        IF NOT EXISTS (SELECT 1 FROM revenda.recebimento_cliente_item x WHERE x.cd_empresa=p_empresa AND x.cd_recebimento=p_recebimento
            AND x.cd_conta_receber=i.cd_conta_receber AND i.vl_baixa<=x.vl_baixa AND i.vl_acrescimo<=x.vl_acrescimo
            AND i.vl_desconto<=x.vl_desconto AND i.vl_baixa+i.vl_acrescimo-i.vl_desconto<=x.vl_recebido) THEN
            RAISE EXCEPTION 'Correcao deve manter apenas titulos e valores parciais originais' USING ERRCODE='23514'; END IF;
    END LOOP;
    e:=revenda.fn_estornar_recebimento_cliente(p_empresa,p_recebimento,p_operacao_estorno,p_data,p_motivo);
    n:=revenda.fn_registrar_recebimento_cliente(p_empresa,r.cd_cliente,p_data,p_itens,p_formas,p_operacao_novo,'Correcao: '||p_motivo);
    INSERT INTO revenda.recebimento_correcao(cd_empresa,cd_recebimento_estorno,cd_recebimento_novo) VALUES(p_empresa,e,n);
    RETURN n;
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_registrar_recebimento_cliente(bigint,bigint,date,jsonb,jsonb,uuid,text),
    revenda.fn_liquidar_recebimento_cliente(bigint,bigint,uuid,date,numeric),
    revenda.fn_estornar_recebimento_cliente(bigint,bigint,uuid,date,text),
    revenda.fn_corrigir_recebimento_cliente(bigint,bigint,uuid,uuid,date,text,jsonb,jsonb),
    revenda.fn_registrar_venda_com_recebimento(bigint,bigint,date,text,jsonb,uuid,jsonb,uuid,text,numeric,numeric,text,numeric,integer,text,date,date[],numeric,numeric,bigint),
    revenda.fn_cancelar_venda(bigint,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_registrar_recebimento_cliente(bigint,bigint,date,jsonb,jsonb,uuid,text),
    revenda.fn_liquidar_recebimento_cliente(bigint,bigint,uuid,date,numeric),
    revenda.fn_estornar_recebimento_cliente(bigint,bigint,uuid,date,text),
    revenda.fn_corrigir_recebimento_cliente(bigint,bigint,uuid,uuid,date,text,jsonb,jsonb),
    revenda.fn_registrar_venda_com_recebimento(bigint,bigint,date,text,jsonb,uuid,jsonb,uuid,text,numeric,numeric,text,numeric,integer,text,date,date[],numeric,numeric,bigint),
    revenda.fn_cancelar_venda(bigint,bigint,text) TO authenticated;
COMMIT;
