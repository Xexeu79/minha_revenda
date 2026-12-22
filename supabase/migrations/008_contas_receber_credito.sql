/*
 MINHA REVENDA - Migration 008: Contas a receber e credito
 PostgreSQL 17 / Supabase | DEV | pre-requisito: migrations 001 a 007
 Integra venda, cronograma, analise de credito e renegociacao numa transacao.
 Entrada e AVISTA sao valores a receber, NAO pagamentos. Baixas na 009.
 Executar integralmente como postgres; nao repetir apos COMMIT.
*/
BEGIN;
-- O ambiente validado ainda nao possui vendas reais. Nao inventar cronogramas
-- para vendas antigas: interromper caso existam e tratar migracao especificamente.
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM revenda.venda) THEN
        RAISE EXCEPTION 'Migration 008 exige parametrizacao das vendas preexistentes; nenhuma alteracao realizada';
    END IF;
END;
$$;

CREATE TABLE revenda.credito_autorizacao (
    cd_credito_autorizacao bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_cliente bigint NOT NULL,
    cd_operacao_venda uuid NOT NULL,
    vl_venda_maximo numeric(14,2) NOT NULL CHECK (vl_venda_maximo>0),
    vl_exposicao_maxima numeric NOT NULL CHECK (vl_exposicao_maxima>=vl_venda_maximo),
    vl_vencido_maximo numeric NOT NULL CHECK (vl_vencido_maximo>=0),
    ds_motivo text NOT NULL CHECK (btrim(ds_motivo)<>''),
    cd_usuario_autorizacao uuid NOT NULL,
    dt_autorizacao timestamptz NOT NULL DEFAULT clock_timestamp(),
    dt_validade timestamptz NOT NULL,
    UNIQUE(cd_empresa,cd_credito_autorizacao),
    UNIQUE(cd_empresa,cd_cliente,cd_credito_autorizacao),
    FOREIGN KEY(cd_empresa,cd_cliente) REFERENCES revenda.cliente(cd_empresa,cd_cliente) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_autorizacao,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (dt_validade>dt_autorizacao)
);

CREATE INDEX idx_credito_autorizacao_operacao ON revenda.credito_autorizacao(cd_empresa,cd_operacao_venda);

CREATE TABLE revenda.venda_plano (
    cd_venda_plano bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_venda bigint NOT NULL,
    cd_cliente bigint,
    cd_credito_autorizacao bigint,
    tp_periodicidade text NOT NULL CHECK (tp_periodicidade IN ('AVISTA','SEM_VENCIMENTO','SEMANAL','QUINZENAL','MENSAL','PERSONALIZADA')),
    qt_parcelas integer NOT NULL CHECK (qt_parcelas BETWEEN 1 AND 360),
    vl_entrada_prevista numeric(14,2) NOT NULL CHECK (vl_entrada_prevista>=0),
    vl_total numeric(14,2) NOT NULL CHECK (vl_total>0 AND vl_total>vl_entrada_prevista),
    pc_juros_mensal numeric(7,4) NOT NULL CHECK (pc_juros_mensal BETWEEN 0 AND 100),
    pc_multa numeric(7,4) NOT NULL CHECK (pc_multa BETWEEN 0 AND 100),
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_venda_plano), UNIQUE(cd_empresa,cd_venda), UNIQUE(cd_empresa,cd_credito_autorizacao),
    FOREIGN KEY(cd_empresa,cd_venda) REFERENCES revenda.venda(cd_empresa,cd_venda) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_cliente) REFERENCES revenda.cliente(cd_empresa,cd_cliente) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_cliente,cd_credito_autorizacao) REFERENCES revenda.credito_autorizacao(cd_empresa,cd_cliente,cd_credito_autorizacao) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (cd_credito_autorizacao IS NULL OR cd_cliente IS NOT NULL)
);

CREATE TABLE revenda.renegociacao_cliente (
    cd_renegociacao bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_cliente bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    dt_renegociacao date NOT NULL CHECK (isfinite(dt_renegociacao)),
    vl_divida_original numeric(14,2) NOT NULL CHECK (vl_divida_original>0),
    vl_desconto numeric(14,2) NOT NULL CHECK (vl_desconto>=0 AND vl_desconto<=vl_divida_original),
    vl_acrescimo numeric(14,2) NOT NULL CHECK (vl_acrescimo>=0),
    vl_total numeric(14,2) GENERATED ALWAYS AS (vl_divida_original-vl_desconto+vl_acrescimo) STORED,
    ds_motivo text NOT NULL CHECK (btrim(ds_motivo)<>''),
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_renegociacao), UNIQUE(cd_empresa,cd_cliente,cd_renegociacao), UNIQUE(cd_empresa,cd_operacao),
    FOREIGN KEY(cd_empresa,cd_cliente) REFERENCES revenda.cliente(cd_empresa,cd_cliente) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (vl_total>0)
);

CREATE TABLE revenda.conta_receber (
    cd_conta_receber bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_cliente bigint,
    cd_venda_plano bigint,
    cd_renegociacao bigint,
    nr_parcela integer NOT NULL CHECK (nr_parcela BETWEEN 0 AND 360),
    tp_parcela text NOT NULL CHECK (tp_parcela IN ('AVISTA','ENTRADA','PARCELA','FIADO','RENEGOCIACAO')),
    dt_emissao date NOT NULL CHECK (isfinite(dt_emissao)),
    dt_vencimento date CHECK (dt_vencimento IS NULL OR (isfinite(dt_vencimento) AND dt_vencimento>=dt_emissao)),
    vl_parcela numeric(14,2) NOT NULL CHECK (vl_parcela>0),
    pc_juros_mensal numeric(7,4) NOT NULL DEFAULT 0 CHECK (pc_juros_mensal BETWEEN 0 AND 100),
    pc_multa numeric(7,4) NOT NULL DEFAULT 0 CHECK (pc_multa BETWEEN 0 AND 100),
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_conta_receber), UNIQUE(cd_empresa,cd_cliente,cd_conta_receber),
    UNIQUE(cd_empresa,cd_venda_plano,nr_parcela), UNIQUE(cd_empresa,cd_renegociacao,nr_parcela),
    FOREIGN KEY(cd_empresa,cd_cliente) REFERENCES revenda.cliente(cd_empresa,cd_cliente) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_venda_plano) REFERENCES revenda.venda_plano(cd_empresa,cd_venda_plano) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_cliente,cd_renegociacao) REFERENCES revenda.renegociacao_cliente(cd_empresa,cd_cliente,cd_renegociacao) ON DELETE RESTRICT,
    CHECK ((cd_venda_plano IS NULL)<>(cd_renegociacao IS NULL)),
    CHECK ((tp_parcela='FIADO')=(dt_vencimento IS NULL)),
    CHECK ((tp_parcela='ENTRADA')=(nr_parcela=0)),
    CHECK (cd_cliente IS NOT NULL OR tp_parcela='AVISTA'),
    CHECK ((cd_renegociacao IS NOT NULL)=(tp_parcela='RENEGOCIACAO')),
    CHECK (tp_parcela NOT IN ('AVISTA','ENTRADA') OR dt_vencimento=dt_emissao)
);
CREATE INDEX idx_conta_receber_cliente ON revenda.conta_receber(cd_empresa,cd_cliente,dt_vencimento);

CREATE TABLE revenda.renegociacao_cliente_item (
    cd_renegociacao_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_cliente bigint NOT NULL,
    cd_renegociacao bigint NOT NULL,
    cd_conta_receber bigint NOT NULL,
    vl_saldo_original numeric(14,2) NOT NULL CHECK (vl_saldo_original>0),
    UNIQUE(cd_empresa,cd_conta_receber), UNIQUE(cd_empresa,cd_renegociacao,cd_conta_receber),
    FOREIGN KEY(cd_empresa,cd_cliente,cd_conta_receber) REFERENCES revenda.conta_receber(cd_empresa,cd_cliente,cd_conta_receber) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_cliente,cd_renegociacao) REFERENCES revenda.renegociacao_cliente(cd_empresa,cd_cliente,cd_renegociacao) ON DELETE RESTRICT
);

-- Todos os titulos e autorizacoes sao imutaveis. As baixas da 009 serao
-- movimentos separados; nunca sobrescrever o valor original da parcela.
CREATE FUNCTION revenda_privado.fn_financeiro_receber_imutavel_008()
RETURNS trigger LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
    RAISE EXCEPTION 'Historico de contas a receber imutavel' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_financeiro_receber_imutavel_008() FROM PUBLIC,anon,authenticated,service_role;
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['credito_autorizacao','venda_plano','conta_receber','renegociacao_cliente','renegociacao_cliente_item'] LOOP
        EXECUTE format('ALTER TABLE revenda.%I ENABLE ROW LEVEL SECURITY',t);
        EXECUTE format('REVOKE ALL ON TABLE revenda.%I FROM PUBLIC,anon,authenticated,service_role',t);
        EXECUTE format('GRANT SELECT ON TABLE revenda.%I TO authenticated',t);
        IF t='credito_autorizacao' THEN
            EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''ADMIN'',''CONSULTA'']::text[]))','pol_'||t||'_select',t);
        ELSE
            EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_acesso(cd_empresa))','pol_'||t||'_select',t);
        END IF;
        EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE OR DELETE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_financeiro_receber_imutavel_008()','trg_'||t||'_historico',t);
    END LOOP;
END;
$$;

-- Ponto unico de saldo: a 009 acrescentara baixas/estornos a esta view.
-- Cancelamento de venda e renegociacao extinguem saldo, preservando principal.
CREATE VIEW revenda.vw_conta_receber_saldo WITH (security_invoker=true) AS
WITH base AS (
    SELECT c.*,p.cd_venda, v.dt_cancelamento, ri.cd_renegociacao AS cd_renegociacao_destino,
        CASE WHEN v.dt_cancelamento IS NOT NULL OR ri.cd_renegociacao IS NOT NULL THEN 0::numeric ELSE c.vl_parcela END AS vl_saldo,
        (statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date AS hoje
    FROM revenda.conta_receber c
    LEFT JOIN revenda.venda_plano p ON p.cd_empresa=c.cd_empresa AND p.cd_venda_plano=c.cd_venda_plano
    LEFT JOIN revenda.venda v ON v.cd_empresa=p.cd_empresa AND v.cd_venda=p.cd_venda
    LEFT JOIN revenda.renegociacao_cliente_item ri ON ri.cd_empresa=c.cd_empresa AND ri.cd_conta_receber=c.cd_conta_receber
)
SELECT cd_empresa,cd_conta_receber,cd_cliente,cd_venda_plano,cd_venda,cd_renegociacao,cd_renegociacao_destino,
    nr_parcela,tp_parcela,dt_emissao,dt_vencimento,vl_parcela,0::numeric AS vl_recebido,
    vl_saldo,pc_juros_mensal,pc_multa,
    CASE WHEN dt_cancelamento IS NOT NULL THEN 'CANCELADA'
         WHEN cd_renegociacao_destino IS NOT NULL THEN 'RENEGOCIADA'
         WHEN dt_vencimento IS NULL THEN 'SEM_VENCIMENTO'
         WHEN dt_vencimento<hoje THEN 'VENCIDA' ELSE 'ABERTA' END AS tp_status,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN hoje-dt_vencimento ELSE 0 END AS qt_dias_atraso,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN round(vl_saldo*pc_juros_mensal/100*(hoje-dt_vencimento)/30,2) ELSE 0::numeric END AS vl_juros_sugerido,
    CASE WHEN vl_saldo>0 AND dt_vencimento<hoje THEN round(vl_saldo*pc_multa/100,2) ELSE 0::numeric END AS vl_multa_sugerida
FROM base;
COMMENT ON VIEW revenda.vw_conta_receber_saldo IS
    'Juros simples pro rata 30 dias e multa sao apenas sugestoes; nao alteram o principal. Baixas na migration 009.';

CREATE VIEW revenda.vw_cliente_credito WITH (security_invoker=true) AS
SELECT c.cd_empresa,c.cd_cliente,c.nm_cliente,c.vl_limite_credito,
    coalesce(s.vl_saldo,0::numeric) AS vl_saldo_devedor,
    coalesce(s.vl_vencido,0::numeric) AS vl_vencido,
    CASE WHEN c.vl_limite_credito IS NULL THEN NULL ELSE greatest(c.vl_limite_credito-coalesce(s.vl_saldo,0),0) END AS vl_credito_disponivel,
    coalesce(s.vl_vencido,0)>0 AS sn_inadimplente,
    c.vl_limite_credito IS NOT NULL AND coalesce(s.vl_saldo,0)>c.vl_limite_credito AS sn_limite_excedido
FROM revenda.cliente c
LEFT JOIN (SELECT cd_empresa,cd_cliente,sum(vl_saldo) AS vl_saldo,
    sum(vl_saldo) FILTER (WHERE tp_status='VENCIDA') AS vl_vencido
    FROM revenda.vw_conta_receber_saldo WHERE cd_cliente IS NOT NULL GROUP BY cd_empresa,cd_cliente) s
 ON s.cd_empresa=c.cd_empresa AND s.cd_cliente=c.cd_cliente;

CREATE VIEW revenda.vw_venda_financeiro WITH (security_invoker=true) AS
SELECT v.cd_empresa,v.cd_venda,v.cd_cliente,v.vl_total,p.vl_entrada_prevista,p.qt_parcelas,p.tp_periodicidade,
    coalesce(s.vl_recebido,0::numeric) AS vl_recebido,
    coalesce(s.vl_saldo,0::numeric) AS vl_saldo,
    coalesce(s.vl_renegociado,0::numeric) AS vl_renegociado,
    CASE WHEN v.dt_cancelamento IS NOT NULL THEN 'CANCELADA'
         WHEN coalesce(s.vl_saldo,0)>0 THEN 'ABERTA'
         WHEN coalesce(s.vl_renegociado,0)>0 THEN 'RENEGOCIADA' ELSE 'SEM_SALDO' END AS tp_financeiro
FROM revenda.venda v JOIN revenda.venda_plano p ON p.cd_empresa=v.cd_empresa AND p.cd_venda=v.cd_venda
LEFT JOIN (SELECT cd_empresa,cd_venda_plano,sum(vl_recebido) AS vl_recebido,sum(vl_saldo) AS vl_saldo,
    sum(vl_parcela) FILTER (WHERE tp_status='RENEGOCIADA') AS vl_renegociado
    FROM revenda.vw_conta_receber_saldo GROUP BY cd_empresa,cd_venda_plano) s
 ON s.cd_empresa=p.cd_empresa AND s.cd_venda_plano=p.cd_venda_plano;

CREATE VIEW revenda.vw_conta_receber_cobranca WITH (security_invoker=true) AS
SELECT s.cd_empresa,s.cd_cliente,c.nm_cliente,c.nr_whatsapp,s.cd_conta_receber,s.dt_vencimento,
    s.vl_saldo,s.qt_dias_atraso,s.tp_status
FROM revenda.vw_conta_receber_saldo s JOIN revenda.cliente c ON c.cd_empresa=s.cd_empresa AND c.cd_cliente=s.cd_cliente
WHERE s.vl_saldo>0;
-- Operador consulta identificador de uma autorizacao sem motivo ou teto de credito.
CREATE VIEW revenda.vw_credito_autorizacao_disponivel WITH (security_barrier=true,security_invoker=false) AS
SELECT a.cd_empresa,a.cd_cliente,a.cd_operacao_venda,a.cd_credito_autorizacao,a.dt_validade,
    EXISTS(SELECT 1 FROM revenda.venda_plano p WHERE p.cd_empresa=a.cd_empresa AND p.cd_credito_autorizacao=a.cd_credito_autorizacao) AS sn_utilizada
FROM revenda.credito_autorizacao a WHERE revenda_privado.fn_usuario_tem_acesso(a.cd_empresa);
REVOKE ALL ON revenda.vw_conta_receber_saldo,revenda.vw_cliente_credito,revenda.vw_venda_financeiro,
    revenda.vw_conta_receber_cobranca,revenda.vw_credito_autorizacao_disponivel FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.vw_conta_receber_saldo,revenda.vw_cliente_credito,revenda.vw_venda_financeiro,
    revenda.vw_conta_receber_cobranca,revenda.vw_credito_autorizacao_disponivel TO authenticated;

-- Gerador deterministico, sem arredondamento silencioso. Parcelas mensais
-- calculadas a partir da primeira data (31/jan -> 28/fev -> 31/mar).
CREATE FUNCTION revenda_privado.fn_cronograma_008(
    p_total numeric,p_data date,p_condicao text,p_entrada numeric,p_qt integer,
    p_periodicidade text,p_primeiro date,p_datas date[]
) RETURNS TABLE(nr_parcela integer,tp_parcela text,dt_vencimento date,vl_parcela numeric)
LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE restante numeric; centavos bigint; base bigint; i integer; anterior date;
BEGIN
    IF NOT revenda_privado.fn_valor_monetario_005(p_total) OR p_total<=0
        OR NOT revenda_privado.fn_valor_monetario_005(p_entrada) OR p_entrada>=p_total
        OR p_data IS NULL OR NOT isfinite(p_data) OR p_qt IS NULL OR p_qt NOT BETWEEN 1 AND 360
        OR p_condicao IS NULL OR p_condicao NOT IN ('AVISTA','FIADO','PARCELADO') THEN
        RAISE EXCEPTION 'Cronograma ou entrada invalida' USING ERRCODE='23514'; END IF;
    IF p_condicao='AVISTA' THEN
        IF p_entrada<>0 OR p_qt<>1 OR p_periodicidade IS DISTINCT FROM 'AVISTA'
            OR p_primeiro IS NOT NULL OR p_datas IS NOT NULL THEN
            RAISE EXCEPTION 'Venda a vista exige uma parcela na data da venda' USING ERRCODE='23514'; END IF;
        RETURN QUERY SELECT 1,'AVISTA'::text,p_data,p_total; RETURN;
    ELSIF p_condicao='FIADO' THEN
        IF p_qt<>1 OR p_periodicidade IS DISTINCT FROM 'SEM_VENCIMENTO' OR p_primeiro IS NOT NULL OR p_datas IS NOT NULL THEN
            RAISE EXCEPTION 'Fiado exige saldo unico sem vencimento' USING ERRCODE='23514'; END IF;
        IF p_entrada>0 THEN RETURN QUERY SELECT 0,'ENTRADA'::text,p_data,p_entrada; END IF;
        RETURN QUERY SELECT 1,'FIADO'::text,NULL::date,p_total-p_entrada; RETURN;
    END IF;
    IF p_periodicidade IS NULL OR p_periodicidade NOT IN ('SEMANAL','QUINZENAL','MENSAL','PERSONALIZADA') THEN
        RAISE EXCEPTION 'Periodicidade de parcelamento invalida' USING ERRCODE='23514'; END IF;
    IF p_periodicidade='PERSONALIZADA' THEN
        IF p_primeiro IS NOT NULL OR p_datas IS NULL OR array_ndims(p_datas)<>1 OR cardinality(p_datas)<>p_qt
            OR array_lower(p_datas,1)<>1 THEN RAISE EXCEPTION 'Informe uma data personalizada por parcela' USING ERRCODE='23514'; END IF;
    ELSIF p_primeiro IS NULL OR NOT isfinite(p_primeiro) OR p_primeiro<p_data OR p_datas IS NOT NULL THEN
        RAISE EXCEPTION 'Primeiro vencimento invalido' USING ERRCODE='23514';
    END IF;
    restante:=p_total-p_entrada; centavos:=(restante*100)::bigint; base:=centavos/p_qt;
    IF base<1 THEN RAISE EXCEPTION 'Quantidade de parcelas excede os centavos disponiveis' USING ERRCODE='23514'; END IF;
    IF p_entrada>0 THEN RETURN QUERY SELECT 0,'ENTRADA'::text,p_data,p_entrada; END IF;
    FOR i IN 1..p_qt LOOP
        nr_parcela:=i; tp_parcela:='PARCELA';
        dt_vencimento:=CASE p_periodicidade WHEN 'PERSONALIZADA' THEN p_datas[i]
            WHEN 'SEMANAL' THEN p_primeiro+7*(i-1) WHEN 'QUINZENAL' THEN p_primeiro+15*(i-1)
            ELSE (p_primeiro+make_interval(months=>i-1))::date END;
        IF dt_vencimento IS NULL OR NOT isfinite(dt_vencimento) OR dt_vencimento<p_data OR (anterior IS NOT NULL AND dt_vencimento<=anterior) THEN
            RAISE EXCEPTION 'Vencimentos devem ser validos e crescentes' USING ERRCODE='23514'; END IF;
        anterior:=dt_vencimento;
        vl_parcela:=(CASE WHEN i=p_qt THEN centavos-base*(p_qt-1) ELSE base END)/100.0;
        RETURN NEXT;
    END LOOP;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_cronograma_008(numeric,date,text,numeric,integer,text,date,date[]) FROM PUBLIC,anon,authenticated,service_role;

-- Uma autorizacao do ADMIN para uma chave de venda concreta. Validade de 24h.
-- O teto inclui saldo aberto atual + valor maximo desta venda, e vencido atual.
CREATE FUNCTION revenda.fn_autorizar_credito_venda(
    p_empresa bigint,p_cliente bigint,p_operacao_venda uuid,p_valor_maximo numeric,p_motivo text
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); saldo numeric; vencido numeric; r bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN autoriza credito' USING ERRCODE='42501'; END IF;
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

-- Move a funcao comercial testada para schema privado, preservando seu codigo.
-- Nao deixar uma RPC anterior capaz de gravar venda sem o plano financeiro.
ALTER FUNCTION revenda.fn_registrar_venda(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text) SET SCHEMA revenda_privado;
ALTER FUNCTION revenda_privado.fn_registrar_venda(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text) RENAME TO fn_registrar_venda_comercial_008;
REVOKE ALL ON FUNCTION revenda_privado.fn_registrar_venda_comercial_008(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION revenda.fn_registrar_venda_financeira(
    p_empresa bigint,p_cliente bigint,p_data date,p_condicao text,p_itens jsonb,p_operacao uuid,
    p_tp_desconto text DEFAULT 'REAIS',p_desconto numeric DEFAULT 0,p_acrescimo numeric DEFAULT 0,p_obs text DEFAULT NULL,
    p_entrada numeric DEFAULT 0,p_qt_parcelas integer DEFAULT 1,p_periodicidade text DEFAULT 'AVISTA',
    p_primeiro_vencimento date DEFAULT NULL,p_datas date[] DEFAULT NULL,
    p_pc_juros numeric DEFAULT 0,p_pc_multa numeric DEFAULT 0,p_autorizacao bigint DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); v bigint; plano bigint; total numeric; saldo numeric:=0; vencido numeric:=0; limite numeric;
    exige boolean:=false; a revenda.credito_autorizacao%ROWTYPE;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso a vendas negado' USING ERRCODE='42501'; END IF;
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
    exige:=p_condicao<>'AVISTA' AND (vencido>0 OR (limite IS NOT NULL AND saldo+total>limite));
    IF exige AND p_autorizacao IS NULL THEN
        RAISE EXCEPTION 'Credito excedido ou cliente inadimplente: autorizacao ADMIN obrigatoria' USING ERRCODE='23514';
    END IF;
    IF p_autorizacao IS NOT NULL THEN
        SELECT * INTO a FROM revenda.credito_autorizacao WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente
            AND cd_credito_autorizacao=p_autorizacao AND cd_operacao_venda=p_operacao;
        IF NOT FOUND OR p_condicao='AVISTA' OR a.dt_validade<=clock_timestamp() OR a.vl_venda_maximo<total
            OR a.vl_exposicao_maxima<saldo+total OR a.vl_vencido_maximo<vencido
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

-- Compatibilidade com a 007 e seus testes. Sem plano explicito: 1 parcela
-- D+30 para PARCELADO; AVISTA no dia; FIADO sem vencimento.
-- Flutter deve utilizar fn_registrar_venda_financeira com cronograma explicito.
CREATE FUNCTION revenda.fn_registrar_venda(
    p_empresa bigint,p_cliente bigint,p_data date,p_condicao text,p_itens jsonb,p_operacao uuid,
    p_tp_desconto text DEFAULT 'REAIS',p_desconto numeric DEFAULT 0,p_acrescimo numeric DEFAULT 0,p_obs text DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
    RETURN revenda.fn_registrar_venda_financeira(p_empresa,p_cliente,p_data,p_condicao,p_itens,p_operacao,
        p_tp_desconto,p_desconto,p_acrescimo,p_obs,0,1,
        CASE p_condicao WHEN 'PARCELADO' THEN 'MENSAL' WHEN 'FIADO' THEN 'SEM_VENCIMENTO' ELSE 'AVISTA' END,
        CASE WHEN p_condicao='PARCELADO' THEN p_data+30 ELSE NULL END);
END;
$$;

-- Renegociacao multivenda do mesmo cliente, apenas ADMIN. Valores antigos
-- deixam de aparecer como saldo aberto e sao preservados para auditoria.
-- Pode renegociar uma renegociacao anterior; cada titulo origem usado uma vez.
CREATE FUNCTION revenda.fn_renegociar_cliente(
    p_empresa bigint,p_cliente bigint,p_data date,p_titulos bigint[],p_operacao uuid,p_motivo text,
    p_qt_parcelas integer,p_periodicidade text,p_primeiro date DEFAULT NULL,p_datas date[] DEFAULT NULL,
    p_desconto numeric DEFAULT 0,p_acrescimo numeric DEFAULT 0,p_pc_juros numeric DEFAULT 0,p_pc_multa numeric DEFAULT 0
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); n integer; orig numeric; total numeric; r bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN renegocia dividas' USING ERRCODE='42501'; END IF;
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

-- Cancelamento segue as regras de entrega da 007; nao cancelar uma venda
-- cuja divida foi transferida. Na 009 acrescentar bloqueio de baixa ativa.
ALTER FUNCTION revenda.fn_cancelar_venda(bigint,bigint,text) SET SCHEMA revenda_privado;
ALTER FUNCTION revenda_privado.fn_cancelar_venda(bigint,bigint,text) RENAME TO fn_cancelar_venda_comercial_008;
REVOKE ALL ON FUNCTION revenda_privado.fn_cancelar_venda_comercial_008(bigint,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
CREATE FUNCTION revenda.fn_cancelar_venda(p_empresa bigint,p_venda bigint,p_motivo text)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); cli bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN cancela venda' USING ERRCODE='42501'; END IF;
    SELECT cd_cliente INTO cli FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda;
    IF NOT FOUND THEN RAISE EXCEPTION 'Venda indisponivel' USING ERRCODE='23514'; END IF;
    IF cli IS NOT NULL THEN PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=cli FOR UPDATE; END IF;
    IF EXISTS(SELECT 1 FROM revenda.venda_plano p JOIN revenda.conta_receber c ON c.cd_empresa=p.cd_empresa AND c.cd_venda_plano=p.cd_venda_plano
        JOIN revenda.renegociacao_cliente_item i ON i.cd_empresa=c.cd_empresa AND i.cd_conta_receber=c.cd_conta_receber
        WHERE p.cd_empresa=p_empresa AND p.cd_venda=p_venda) THEN
        RAISE EXCEPTION 'Venda com divida renegociada: cancelamento bloqueado' USING ERRCODE='23514'; END IF;
    RETURN revenda_privado.fn_cancelar_venda_comercial_008(p_empresa,p_venda,p_motivo);
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_autorizar_credito_venda(bigint,bigint,uuid,numeric,text),
    revenda.fn_registrar_venda_financeira(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text,numeric,integer,text,date,date[],numeric,numeric,bigint),
    revenda.fn_registrar_venda(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text),
    revenda.fn_renegociar_cliente(bigint,bigint,date,bigint[],uuid,text,integer,text,date,date[],numeric,numeric,numeric,numeric),
    revenda.fn_cancelar_venda(bigint,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_autorizar_credito_venda(bigint,bigint,uuid,numeric,text),
    revenda.fn_registrar_venda_financeira(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text,numeric,integer,text,date,date[],numeric,numeric,bigint),
    revenda.fn_registrar_venda(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text),
    revenda.fn_renegociar_cliente(bigint,bigint,date,bigint[],uuid,text,integer,text,date,date[],numeric,numeric,numeric,numeric),
    revenda.fn_cancelar_venda(bigint,bigint,text) TO authenticated;
COMMIT;
