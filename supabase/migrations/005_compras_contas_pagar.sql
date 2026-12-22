/*
 MINHA REVENDA - Migration 005: Compras e contas a pagar
 PostgreSQL 17 / Supabase | DEV | pre-requisito: migrations 001 a 004
 Executar integralmente como postgres. Nao altera dados comerciais anteriores.
 Recebimentos fisicos sao registrados, mas estoque sera integrado na 006.
 Nenhuma despesa avulsa e obrigatoria.
*/
BEGIN;

CREATE TABLE revenda.compra (
    cd_compra bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL REFERENCES revenda.empresa(cd_empresa) ON DELETE RESTRICT,
    cd_fornecedor bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    dt_compra date NOT NULL CHECK (isfinite(dt_compra)),
    nr_pedido text,
    nr_nota_fiscal text,
    ds_observacao text,
    vl_bruto numeric(14,2) NOT NULL CHECK (vl_bruto>0),
    tp_desconto text NOT NULL CHECK (tp_desconto IN ('REAIS','PERCENTUAL')),
    vl_desconto_informado numeric(14,2) NOT NULL CHECK (vl_desconto_informado>=0),
    vl_desconto numeric(14,2) NOT NULL CHECK (vl_desconto>=0 AND vl_desconto<=vl_bruto),
    vl_frete numeric(14,2) NOT NULL CHECK (vl_frete>=0),
    vl_acrescimo_financeiro numeric(14,2) NOT NULL CHECK (vl_acrescimo_financeiro>=0),
    vl_total numeric(14,2) GENERATED ALWAYS AS
        (vl_bruto-vl_desconto+vl_frete+vl_acrescimo_financeiro) STORED,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT statement_timestamp(),
    dt_cancelamento timestamptz,
    cd_usuario_cancelamento uuid,
    ds_motivo_cancelamento text,
    UNIQUE (cd_empresa,cd_compra),
    UNIQUE (cd_empresa,cd_operacao),
    FOREIGN KEY (cd_empresa,cd_fornecedor) REFERENCES revenda.fornecedor(cd_empresa,cd_fornecedor) ON DELETE RESTRICT,
    FOREIGN KEY (cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    FOREIGN KEY (cd_usuario_cancelamento,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (vl_total>0 AND vl_total<='999999999999.99'::numeric),
    CHECK ((dt_cancelamento IS NULL AND cd_usuario_cancelamento IS NULL AND ds_motivo_cancelamento IS NULL)
        OR (dt_cancelamento IS NOT NULL AND cd_usuario_cancelamento IS NOT NULL
            AND ds_motivo_cancelamento IS NOT NULL AND btrim(ds_motivo_cancelamento)<>''))
);

CREATE TABLE revenda.compra_item (
    cd_compra_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_compra bigint NOT NULL,
    nr_item integer NOT NULL CHECK (nr_item>0),
    cd_produto bigint NOT NULL,
    qt_produto integer NOT NULL CHECK (qt_produto>0),
    vl_unitario numeric(14,4) NOT NULL CHECK (vl_unitario>=0 AND vl_unitario<='9999999999.9999'::numeric),
    vl_bruto numeric(14,2) GENERATED ALWAYS AS (round(qt_produto*vl_unitario,2)) STORED,
    vl_desconto_rateado numeric(14,2) NOT NULL CHECK (vl_desconto_rateado>=0 AND vl_desconto_rateado<=vl_bruto),
    vl_frete_rateado numeric(14,2) NOT NULL CHECK (vl_frete_rateado>=0),
    vl_custo_total numeric(14,2) GENERATED ALWAYS AS (round(qt_produto*vl_unitario,2)-vl_desconto_rateado+vl_frete_rateado) STORED,
    UNIQUE (cd_empresa,cd_compra_item),
    UNIQUE (cd_empresa,cd_compra,cd_compra_item),
    UNIQUE (cd_empresa,cd_compra,nr_item),
    FOREIGN KEY (cd_empresa,cd_compra) REFERENCES revenda.compra(cd_empresa,cd_compra) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_produto) REFERENCES revenda.produto(cd_empresa,cd_produto) ON DELETE RESTRICT
);

CREATE TABLE revenda.compra_parcela (
    cd_compra_parcela bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_compra bigint NOT NULL,
    nr_parcela integer NOT NULL CHECK (nr_parcela>0),
    dt_vencimento date NOT NULL CHECK (isfinite(dt_vencimento)),
    vl_parcela numeric(14,2) NOT NULL CHECK (vl_parcela BETWEEN 0.01 AND 999999999999.99),
    UNIQUE (cd_empresa,cd_compra_parcela),
    UNIQUE (cd_empresa,cd_compra,nr_parcela),
    FOREIGN KEY (cd_empresa,cd_compra) REFERENCES revenda.compra(cd_empresa,cd_compra) ON DELETE RESTRICT
);

CREATE TABLE revenda.pagamento (
    cd_pagamento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_fornecedor bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    cd_conta_financeira bigint NOT NULL,
    cd_forma_pagamento bigint,
    dt_pagamento date NOT NULL CHECK (isfinite(dt_pagamento)),
    vl_baixa numeric(14,2) NOT NULL CHECK (vl_baixa>0),
    vl_acrescimo numeric(14,2) NOT NULL CHECK (vl_acrescimo>=0),
    vl_desconto numeric(14,2) NOT NULL CHECK (vl_desconto>=0),
    vl_pagamento numeric(14,2) GENERATED ALWAYS AS (vl_baixa+vl_acrescimo-vl_desconto) STORED,
    ds_observacao text,
    cd_caixa_movimento bigint NOT NULL,
    cd_caixa_movimento_estorno bigint,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT statement_timestamp(),
    UNIQUE (cd_empresa,cd_pagamento),
    UNIQUE (cd_empresa,cd_operacao),
    UNIQUE (cd_empresa,cd_caixa_movimento),
    UNIQUE (cd_empresa,cd_caixa_movimento_estorno),
    FOREIGN KEY (cd_empresa,cd_fornecedor) REFERENCES revenda.fornecedor(cd_empresa,cd_fornecedor) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_conta_financeira) REFERENCES revenda.conta_financeira(cd_empresa,cd_conta_financeira) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_forma_pagamento) REFERENCES revenda.forma_pagamento(cd_empresa,cd_forma_pagamento) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_caixa_movimento) REFERENCES revenda.caixa_movimento(cd_empresa,cd_caixa_movimento) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_caixa_movimento_estorno) REFERENCES revenda.caixa_movimento(cd_empresa,cd_caixa_movimento) ON DELETE RESTRICT,
    FOREIGN KEY (cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (vl_pagamento BETWEEN 0.01 AND 999999999999.99),
    CHECK (cd_caixa_movimento_estorno IS NULL OR cd_caixa_movimento_estorno<>cd_caixa_movimento)
);

CREATE TABLE revenda.pagamento_item (
    cd_pagamento_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_pagamento bigint NOT NULL,
    cd_compra_parcela bigint NOT NULL,
    vl_baixa numeric(14,2) NOT NULL CHECK (vl_baixa BETWEEN 0.01 AND 999999999999.99),
    vl_acrescimo numeric(14,2) NOT NULL DEFAULT 0 CHECK (vl_acrescimo BETWEEN 0 AND 999999999999.99),
    vl_desconto numeric(14,2) NOT NULL DEFAULT 0 CHECK (vl_desconto BETWEEN 0 AND 999999999999.99),
    vl_pago numeric(14,2) GENERATED ALWAYS AS (vl_baixa+vl_acrescimo-vl_desconto) STORED,
    UNIQUE (cd_empresa,cd_pagamento_item),
    UNIQUE (cd_empresa,cd_pagamento,cd_compra_parcela),
    FOREIGN KEY (cd_empresa,cd_pagamento) REFERENCES revenda.pagamento(cd_empresa,cd_pagamento) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_compra_parcela) REFERENCES revenda.compra_parcela(cd_empresa,cd_compra_parcela) ON DELETE RESTRICT,
    CHECK (vl_pago BETWEEN 0.01 AND 999999999999.99)
);

-- Recebimento fisico: uma compra permite varias entregas.
-- A 006 transformara estas entradas em movimentos de estoque; nao duplicar registros.
CREATE TABLE revenda.compra_recebimento (
    cd_compra_recebimento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_compra bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    dt_recebimento date NOT NULL CHECK (isfinite(dt_recebimento)),
    ds_observacao text,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT statement_timestamp(),
    UNIQUE (cd_empresa,cd_compra_recebimento),
    UNIQUE (cd_empresa,cd_compra,cd_compra_recebimento),
    UNIQUE (cd_empresa,cd_operacao),
    FOREIGN KEY (cd_empresa,cd_compra) REFERENCES revenda.compra(cd_empresa,cd_compra) ON DELETE RESTRICT,
    FOREIGN KEY (cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT
);

CREATE TABLE revenda.compra_recebimento_item (
    cd_compra_recebimento_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_compra bigint NOT NULL,
    cd_compra_recebimento bigint NOT NULL,
    cd_compra_item bigint NOT NULL,
    qt_recebida integer NOT NULL CHECK (qt_recebida>0),
    vl_custo_recebido numeric(14,2) NOT NULL CHECK (vl_custo_recebido BETWEEN 0 AND 999999999999.99),
    UNIQUE (cd_empresa,cd_compra_recebimento_item),
    UNIQUE (cd_empresa,cd_compra_recebimento,cd_compra_item),
    FOREIGN KEY (cd_empresa,cd_compra,cd_compra_recebimento)
        REFERENCES revenda.compra_recebimento(cd_empresa,cd_compra,cd_compra_recebimento) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_compra,cd_compra_item)
        REFERENCES revenda.compra_item(cd_empresa,cd_compra,cd_compra_item) ON DELETE RESTRICT
);

CREATE INDEX idx_compra_fornecedor ON revenda.compra(cd_empresa,cd_fornecedor,dt_compra);
CREATE INDEX idx_compra_item_produto ON revenda.compra_item(cd_empresa,cd_produto);
CREATE INDEX idx_compra_parcela_vencimento ON revenda.compra_parcela(cd_empresa,dt_vencimento);
CREATE INDEX idx_pagamento_fornecedor ON revenda.pagamento(cd_empresa,cd_fornecedor,dt_pagamento);
CREATE INDEX idx_pagamento_item_parcela ON revenda.pagamento_item(cd_empresa,cd_compra_parcela);
CREATE INDEX idx_compra_recebimento_compra ON revenda.compra_recebimento(cd_empresa,cd_compra);
CREATE INDEX idx_compra_recebimento_item_compra_item ON revenda.compra_recebimento_item(cd_empresa,cd_compra_item);

-- Ampliacao controlada dos CHECKs do livro caixa da 004.
-- Identifica as 3 restricoes por expressao; falha se a estrutura nao for a esperada.
DO $$
DECLARE c record; n integer:=0;
BEGIN
    FOR c IN
        SELECT conname,pg_get_constraintdef(oid) AS definicao
        FROM pg_constraint WHERE conrelid='revenda.caixa_movimento'::regclass AND contype='c'
    LOOP
        IF c.definicao LIKE '%tp_movimento%' AND
            ((c.definicao LIKE '%SALDO_INICIAL%' AND c.definicao LIKE '%ESTORNO%' AND c.definicao NOT LIKE '%cd_movimento_origem%')
             OR c.definicao LIKE '%cd_forma_pagamento IS NULL%') THEN
            EXECUTE format('ALTER TABLE revenda.caixa_movimento DROP CONSTRAINT %I',c.conname);
            n:=n+1;
        END IF;
    END LOOP;
    IF n<>3 THEN RAISE EXCEPTION 'Estrutura caixa inesperada: % restricoes encontradas (esperado 3)',n; END IF;
END;
$$;
ALTER TABLE revenda.caixa_movimento
    ADD CONSTRAINT ck_caixa_movimento_tipo_005 CHECK (tp_movimento IN
        ('SALDO_INICIAL','RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA','ESTORNO','PAGAMENTO_FORNECEDOR')),
    ADD CONSTRAINT ck_caixa_movimento_forma_005 CHECK
        (cd_forma_pagamento IS NULL OR tp_movimento IN ('RECEITA_AVULSA','DESPESA_AVULSA','PAGAMENTO_FORNECEDOR')),
    ADD CONSTRAINT ck_caixa_movimento_sinal_005 CHECK (
        (tp_movimento='SALDO_INICIAL' AND nr_item=1)
        OR (tp_movimento='RECEITA_AVULSA' AND nr_item=1 AND vl_movimento>0)
        OR (tp_movimento IN ('DESPESA_AVULSA','PAGAMENTO_FORNECEDOR') AND nr_item=1 AND vl_movimento<0)
        OR (tp_movimento='TRANSFERENCIA' AND ((nr_item=1 AND vl_movimento<0) OR (nr_item=2 AND vl_movimento>0)))
        OR tp_movimento='ESTORNO'
    );
-- A API de estorno generico da 004 ja bloqueia tipos diferentes de movimentos manuais.
-- Operador pode consultar apenas seus lancamentos de fornecedor no livro caixa.
ALTER POLICY pol_caixa_movimento_select ON revenda.caixa_movimento USING (
    revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['ADMIN','CONSULTA']::text[])
    OR (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['OPERADOR']::text[])
        AND cd_usuario_cadastro=(SELECT auth.uid())
        AND tp_movimento IN ('RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA','PAGAMENTO_FORNECEDOR'))
);

-- Todas as escritas via RPC. RLS tambem protege as leituras e views.
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['compra','compra_item','compra_parcela','pagamento','pagamento_item','compra_recebimento','compra_recebimento_item']
    LOOP
        EXECUTE format('ALTER TABLE revenda.%I ENABLE ROW LEVEL SECURITY',t);
        EXECUTE format('REVOKE ALL ON TABLE revenda.%I FROM PUBLIC,anon,authenticated,service_role',t);
        EXECUTE format('GRANT SELECT ON TABLE revenda.%I TO authenticated',t);
        EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_acesso(cd_empresa))','pol_'||t||'_select',t);
    END LOOP;
END;
$$;

-- Historico protegido inclusive contra UPDATE/DELETE acidental do proprietario.
CREATE FUNCTION revenda_privado.fn_compra_proteger_historico()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
    IF TG_OP='UPDATE' AND TG_TABLE_NAME='compra' THEN
        IF OLD.dt_cancelamento IS NULL AND NEW.dt_cancelamento IS NOT NULL
            AND (to_jsonb(NEW)-'dt_cancelamento'-'cd_usuario_cancelamento'-'ds_motivo_cancelamento'-'vl_total')
                = (to_jsonb(OLD)-'dt_cancelamento'-'cd_usuario_cancelamento'-'ds_motivo_cancelamento'-'vl_total') THEN
            RETURN NEW;
        END IF;
    ELSIF TG_OP='UPDATE' AND TG_TABLE_NAME='pagamento' THEN
        IF OLD.cd_caixa_movimento_estorno IS NULL AND NEW.cd_caixa_movimento_estorno IS NOT NULL
            AND (to_jsonb(NEW)-'cd_caixa_movimento_estorno'-'vl_pagamento')
                = (to_jsonb(OLD)-'cd_caixa_movimento_estorno'-'vl_pagamento') THEN
            RETURN NEW;
        END IF;
    END IF;
    RAISE EXCEPTION 'Historico de compra e pagamento imutavel' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_compra_proteger_historico() FROM PUBLIC,anon,authenticated,service_role;
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['compra','compra_item','compra_parcela','pagamento','pagamento_item','compra_recebimento','compra_recebimento_item']
    LOOP
        EXECUTE format('CREATE TRIGGER %I AFTER UPDATE OR DELETE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_compra_proteger_historico()','trg_'||t||'_historico',t);
    END LOOP;
END;
$$;

-- Validador de valor monetario: sem arredondamento silencioso, NaN ou infinito.
CREATE FUNCTION revenda_privado.fn_valor_monetario_005(p_valor numeric)
RETURNS boolean LANGUAGE sql IMMUTABLE SECURITY INVOKER SET search_path='' AS $$
    SELECT coalesce(p_valor BETWEEN 0 AND 999999999999.99 AND p_valor=round(p_valor,2),false)
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_valor_monetario_005(numeric) FROM PUBLIC,anon,authenticated,service_role;

-- JSON p_itens: [{cd_produto, qt_produto, vl_unitario}].
-- JSON p_parcelas: [{dt_vencimento, vl_parcela}]. Uma parcela de entrada pode vencer no dia da compra.
-- A baixa exige RPC de pagamento separada. Nunca presume que uma parcela esta paga.
CREATE FUNCTION revenda.fn_registrar_compra(
    p_empresa bigint,p_fornecedor bigint,p_data date,p_itens jsonb,p_parcelas jsonb,p_operacao uuid,
    p_tp_desconto text DEFAULT 'REAIS',p_desconto numeric DEFAULT 0,p_frete numeric DEFAULT 0,
    p_acrescimo numeric DEFAULT 0,p_pedido text DEFAULT NULL,p_nota text DEFAULT NULL,p_obs text DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
    u uuid:=auth.uid(); c bigint; i record; br numeric:=0; desc_val numeric; total numeric;
    acum numeric:=0; ant_desc numeric:=0; ant_frete numeric:=0; d numeric; f numeric;
    soma_parc numeric:=0; n integer:=0; vl_item numeric;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false)
        THEN RAISE EXCEPTION 'Acesso a compras negado' USING ERRCODE='42501'; END IF;
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_tp_desconto IS NULL OR p_tp_desconto NOT IN ('REAIS','PERCENTUAL')
        OR NOT revenda_privado.fn_valor_monetario_005(p_desconto)
        OR NOT revenda_privado.fn_valor_monetario_005(p_frete)
        OR NOT revenda_privado.fn_valor_monetario_005(p_acrescimo)
        THEN RAISE EXCEPTION 'Dados da compra invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_typeof(p_itens) IS DISTINCT FROM 'array' OR jsonb_typeof(p_parcelas) IS DISTINCT FROM 'array'
        THEN RAISE EXCEPTION 'Itens e parcelas devem ser listas' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 OR jsonb_array_length(p_parcelas) NOT BETWEEN 1 AND 120
        THEN RAISE EXCEPTION 'Quantidade de itens ou parcelas invalida' USING ERRCODE='23514'; END IF;

    PERFORM 1 FROM revenda.fornecedor WHERE cd_empresa=p_empresa AND cd_fornecedor=p_fornecedor AND sn_ativo FOR SHARE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Fornecedor indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    -- Valida e bloqueia produtos em ordem fixa (compra nao exige vinculo produto-fornecedor).
    FOR i IN SELECT * FROM jsonb_to_recordset(p_itens) AS x(cd_produto bigint,qt_produto numeric,vl_unitario numeric)
        ORDER BY cd_produto
    LOOP
        IF i.qt_produto IS NULL OR NOT (i.qt_produto BETWEEN 1 AND 2147483647)
            OR i.qt_produto<>trunc(i.qt_produto) OR i.vl_unitario IS NULL
            OR NOT (i.vl_unitario BETWEEN 0 AND 9999999999.9999)
            OR i.vl_unitario<>round(i.vl_unitario,4) THEN
            RAISE EXCEPTION 'Quantidade inteira ou custo unitario invalido' USING ERRCODE='23514';
        END IF;
        PERFORM 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto AND sn_ativo FOR SHARE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Produto indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
        br:=br+round(i.qt_produto*i.vl_unitario,2);
    END LOOP;
    IF br<=0 OR NOT revenda_privado.fn_valor_monetario_005(br)
        THEN RAISE EXCEPTION 'Total bruto invalido' USING ERRCODE='23514'; END IF;
    IF (p_tp_desconto='PERCENTUAL' AND p_desconto>100) OR (p_tp_desconto='REAIS' AND p_desconto>br)
        THEN RAISE EXCEPTION 'Desconto superior ao permitido' USING ERRCODE='23514'; END IF;
    desc_val:=CASE WHEN p_tp_desconto='PERCENTUAL' THEN round(br*p_desconto/100,2) ELSE p_desconto END;
    total:=br-desc_val+p_frete+p_acrescimo;
    IF total<=0 OR NOT revenda_privado.fn_valor_monetario_005(total)
        THEN RAISE EXCEPTION 'Total liquido invalido' USING ERRCODE='23514'; END IF;
    FOR i IN SELECT * FROM jsonb_to_recordset(p_parcelas) AS x(dt_vencimento date,vl_parcela numeric)
    LOOP
        IF i.dt_vencimento IS NULL OR NOT isfinite(i.dt_vencimento) OR i.dt_vencimento<p_data
            OR NOT revenda_privado.fn_valor_monetario_005(i.vl_parcela) OR i.vl_parcela<=0 THEN
            RAISE EXCEPTION 'Parcela invalida' USING ERRCODE='23514'; END IF;
        soma_parc:=soma_parc+i.vl_parcela;
    END LOOP;
    IF soma_parc<>total THEN RAISE EXCEPTION 'Soma das parcelas difere do total da compra' USING ERRCODE='23514'; END IF;

    INSERT INTO revenda.compra(cd_empresa,cd_fornecedor,cd_operacao,dt_compra,nr_pedido,nr_nota_fiscal,ds_observacao,
        vl_bruto,tp_desconto,vl_desconto_informado,vl_desconto,vl_frete,vl_acrescimo_financeiro,cd_usuario_cadastro)
    VALUES(p_empresa,p_fornecedor,p_operacao,p_data,nullif(btrim(p_pedido),''),nullif(btrim(p_nota),''),p_obs,
        br,p_tp_desconto,p_desconto,desc_val,p_frete,p_acrescimo,u) RETURNING cd_compra INTO c;

    -- Rateio por valor bruto acumulado: todos os centavos fecham exatamente no total.
    FOR i IN SELECT x.*,a.ord FROM jsonb_array_elements(p_itens) WITH ORDINALITY a(j,ord)
        CROSS JOIN LATERAL jsonb_to_record(a.j) AS x(cd_produto bigint,qt_produto numeric,vl_unitario numeric)
        ORDER BY a.ord
    LOOP
        vl_item:=round(i.qt_produto*i.vl_unitario,2);
        acum:=acum+vl_item;
        d:=round(desc_val*acum/br,2)-ant_desc;
        f:=round(p_frete*acum/br,2)-ant_frete;
        ant_desc:=ant_desc+d; ant_frete:=ant_frete+f;
        INSERT INTO revenda.compra_item(cd_empresa,cd_compra,nr_item,cd_produto,qt_produto,vl_unitario,vl_desconto_rateado,vl_frete_rateado)
        VALUES(p_empresa,c,i.ord::integer,i.cd_produto,i.qt_produto::integer,i.vl_unitario,d,f);
    END LOOP;
    FOR i IN SELECT x.*,a.ord FROM jsonb_array_elements(p_parcelas) WITH ORDINALITY a(j,ord)
        CROSS JOIN LATERAL jsonb_to_record(a.j) AS x(dt_vencimento date,vl_parcela numeric) ORDER BY a.ord
    LOOP
        INSERT INTO revenda.compra_parcela(cd_empresa,cd_compra,nr_parcela,dt_vencimento,vl_parcela)
        VALUES(p_empresa,c,i.ord::integer,i.dt_vencimento,i.vl_parcela);
    END LOOP;
    RETURN c;
END;
$$;

-- Pagamento: distribui baixa de principal, juros/acrescimo e desconto financeiro.
-- JSON: [{cd_compra_parcela,vl_baixa,vl_acrescimo:0,vl_desconto:0}].
-- Uma conta e uma forma por pagamento; multiplas formas geram pagamentos distintos.
CREATE FUNCTION revenda.fn_registrar_pagamento_fornecedor(
    p_empresa bigint,p_fornecedor bigint,p_conta bigint,p_forma bigint,p_data date,p_itens jsonb,p_operacao uuid,
    p_obs text DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
    u uuid:=auth.uid(); i record; q integer; saldo numeric; b numeric:=0; ac numeric:=0; dc numeric:=0;
    total numeric; caixa bigint; pag bigint; dtc date;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false)
        THEN RAISE EXCEPTION 'Acesso a pagamentos negado' USING ERRCODE='42501'; END IF;
    IF p_operacao IS NULL OR p_fornecedor IS NULL OR p_conta IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR jsonb_typeof(p_itens) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Dados do pagamento invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 THEN
        RAISE EXCEPTION 'Informe parcelas a pagar' USING ERRCODE='23514'; END IF;
    SELECT count(DISTINCT cd_compra_parcela) INTO q
    FROM jsonb_to_recordset(p_itens) AS x(cd_compra_parcela bigint);
    IF q<>jsonb_array_length(p_itens) THEN RAISE EXCEPTION 'Parcela repetida ou nula' USING ERRCODE='23514'; END IF;

    -- Todas as operacoes que mudam o saldo ou cancelam a compra usam o mesmo lock.
    PERFORM c.cd_compra FROM revenda.compra c
    WHERE c.cd_empresa=p_empresa AND c.cd_fornecedor=p_fornecedor AND c.cd_compra IN (
        SELECT p.cd_compra FROM revenda.compra_parcela p
        JOIN jsonb_to_recordset(p_itens) AS x(cd_compra_parcela bigint) ON x.cd_compra_parcela=p.cd_compra_parcela
        WHERE p.cd_empresa=p_empresa)
    ORDER BY c.cd_compra FOR UPDATE;

    FOR i IN SELECT x.cd_compra_parcela,x.vl_baixa,coalesce(x.vl_acrescimo,0) AS vl_acrescimo,coalesce(x.vl_desconto,0) AS vl_desconto
        FROM jsonb_to_recordset(p_itens) AS x(cd_compra_parcela bigint,vl_baixa numeric,vl_acrescimo numeric,vl_desconto numeric)
    LOOP
        IF NOT revenda_privado.fn_valor_monetario_005(i.vl_baixa) OR i.vl_baixa<=0
            OR NOT revenda_privado.fn_valor_monetario_005(i.vl_acrescimo)
            OR NOT revenda_privado.fn_valor_monetario_005(i.vl_desconto)
            OR NOT revenda_privado.fn_valor_monetario_005(i.vl_baixa+i.vl_acrescimo-i.vl_desconto)
            OR i.vl_baixa+i.vl_acrescimo-i.vl_desconto<=0 THEN
            RAISE EXCEPTION 'Valores de baixa invalidos' USING ERRCODE='23514'; END IF;
        SELECT p.vl_parcela-coalesce((SELECT sum(pi.vl_baixa) FROM revenda.pagamento_item pi
            JOIN revenda.pagamento g ON g.cd_empresa=pi.cd_empresa AND g.cd_pagamento=pi.cd_pagamento
            WHERE pi.cd_empresa=p_empresa AND pi.cd_compra_parcela=p.cd_compra_parcela
              AND g.cd_caixa_movimento_estorno IS NULL),0),c.dt_compra
        INTO saldo,dtc FROM revenda.compra_parcela p JOIN revenda.compra c
            ON c.cd_empresa=p.cd_empresa AND c.cd_compra=p.cd_compra
        WHERE p.cd_empresa=p_empresa AND p.cd_compra_parcela=i.cd_compra_parcela
            AND c.cd_fornecedor=p_fornecedor AND c.dt_cancelamento IS NULL;
        IF NOT FOUND OR p_data<dtc OR i.vl_baixa>saldo THEN
            RAISE EXCEPTION 'Parcela indisponivel, data invalida ou baixa acima do saldo' USING ERRCODE='23514'; END IF;
        b:=b+i.vl_baixa; ac:=ac+i.vl_acrescimo; dc:=dc+i.vl_desconto;
    END LOOP;
    total:=b+ac-dc;
    IF NOT revenda_privado.fn_valor_monetario_005(b) OR NOT revenda_privado.fn_valor_monetario_005(ac)
        OR NOT revenda_privado.fn_valor_monetario_005(dc) OR NOT revenda_privado.fn_valor_monetario_005(total) OR total<=0 THEN
        RAISE EXCEPTION 'Total do pagamento invalido' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.conta_financeira WHERE cd_empresa=p_empresa AND cd_conta_financeira=p_conta AND sn_ativo FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Conta indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    IF p_forma IS NOT NULL THEN
        PERFORM 1 FROM revenda.forma_pagamento WHERE cd_empresa=p_empresa AND cd_forma_pagamento=p_forma AND sn_ativo FOR SHARE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Forma de pagamento indisponivel' USING ERRCODE='23514'; END IF;
    END IF;

    INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_forma_pagamento,cd_operacao,nr_item,
        tp_movimento,vl_movimento,dt_movimento,ds_movimento,cd_usuario_cadastro)
    VALUES(p_empresa,p_conta,p_forma,p_operacao,1,'PAGAMENTO_FORNECEDOR',-total,p_data,
        coalesce(nullif(btrim(p_obs),''),'Pagamento de fornecedor'),u) RETURNING cd_caixa_movimento INTO caixa;
    INSERT INTO revenda.pagamento(cd_empresa,cd_fornecedor,cd_operacao,cd_conta_financeira,cd_forma_pagamento,
        dt_pagamento,vl_baixa,vl_acrescimo,vl_desconto,ds_observacao,cd_caixa_movimento,cd_usuario_cadastro)
    VALUES(p_empresa,p_fornecedor,p_operacao,p_conta,p_forma,p_data,b,ac,dc,p_obs,caixa,u) RETURNING cd_pagamento INTO pag;
    INSERT INTO revenda.pagamento_item(cd_empresa,cd_pagamento,cd_compra_parcela,vl_baixa,vl_acrescimo,vl_desconto)
    SELECT p_empresa,pag,cd_compra_parcela,vl_baixa,coalesce(vl_acrescimo,0),coalesce(vl_desconto,0)
    FROM jsonb_to_recordset(p_itens) AS x(cd_compra_parcela bigint,vl_baixa numeric,vl_acrescimo numeric,vl_desconto numeric);
    RETURN pag;
END;
$$;

-- Estorno integral do pagamento restaura o saldo das parcelas e gera entrada de caixa.
-- A RPC generica da 004 nao estorna PAGAMENTO_FORNECEDOR, para evitar baixa inconsistente.
CREATE FUNCTION revenda.fn_estornar_pagamento_fornecedor(
    p_empresa bigint,p_pagamento bigint,p_operacao uuid,p_data date,p_motivo text
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); g revenda.pagamento%ROWTYPE; caixa bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false)
        THEN RAISE EXCEPTION 'Somente ADMIN estorna pagamento' USING ERRCODE='42501'; END IF;
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_motivo IS NULL OR btrim(p_motivo)='' THEN
        RAISE EXCEPTION 'Dados do estorno invalidos' USING ERRCODE='23514'; END IF;
    PERFORM c.cd_compra FROM revenda.compra c
    WHERE c.cd_empresa=p_empresa AND c.cd_compra IN (
        SELECT p.cd_compra FROM revenda.compra_parcela p
        JOIN revenda.pagamento_item i ON i.cd_empresa=p.cd_empresa AND i.cd_compra_parcela=p.cd_compra_parcela
        WHERE i.cd_empresa=p_empresa AND i.cd_pagamento=p_pagamento)
    ORDER BY c.cd_compra FOR UPDATE;
    SELECT * INTO g FROM revenda.pagamento WHERE cd_empresa=p_empresa AND cd_pagamento=p_pagamento FOR UPDATE;
    IF NOT FOUND OR g.cd_caixa_movimento_estorno IS NOT NULL OR p_data<g.dt_pagamento THEN
        RAISE EXCEPTION 'Pagamento indisponivel, ja estornado ou data invalida' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_operacao,nr_item,tp_movimento,vl_movimento,
        dt_movimento,ds_movimento,cd_movimento_origem,cd_usuario_cadastro)
    VALUES(p_empresa,g.cd_conta_financeira,p_operacao,1,'ESTORNO',g.vl_pagamento,p_data,btrim(p_motivo),g.cd_caixa_movimento,u)
    RETURNING cd_caixa_movimento INTO caixa;
    UPDATE revenda.pagamento SET cd_caixa_movimento_estorno=caixa WHERE cd_empresa=p_empresa AND cd_pagamento=p_pagamento;
    RETURN caixa;
END;
$$;

-- JSON p_itens: [{cd_compra_item,qt_recebida}].
-- Custo das entregas parciais rateado por quantidade acumulada, sem perder centavos.
-- Esta RPC registra a entrega, nao altera estoque ate a migration 006.
CREATE FUNCTION revenda.fn_registrar_recebimento_compra(
    p_empresa bigint,p_compra bigint,p_data date,p_itens jsonb,p_operacao uuid,p_obs text DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); c revenda.compra%ROWTYPE; i record; qt integer; rec bigint;
    q_anterior bigint; custo numeric; disponivel integer;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false)
        THEN RAISE EXCEPTION 'Acesso ao recebimento negado' USING ERRCODE='42501'; END IF;
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR jsonb_typeof(p_itens) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Dados do recebimento invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 THEN
        RAISE EXCEPTION 'Informe itens recebidos' USING ERRCODE='23514'; END IF;
    SELECT count(DISTINCT cd_compra_item) INTO qt FROM jsonb_to_recordset(p_itens) AS x(cd_compra_item bigint);
    IF qt<>jsonb_array_length(p_itens) THEN RAISE EXCEPTION 'Item repetido ou nulo' USING ERRCODE='23514'; END IF;
    SELECT * INTO c FROM revenda.compra WHERE cd_empresa=p_empresa AND cd_compra=p_compra FOR UPDATE;
    IF NOT FOUND OR c.dt_cancelamento IS NOT NULL OR p_data<c.dt_compra THEN
        RAISE EXCEPTION 'Compra indisponivel ou data invalida' USING ERRCODE='23514'; END IF;
    -- Mantem ordem cronologica de entregas de um mesmo pedido, importante para custo medio futuro.
    IF EXISTS(SELECT 1 FROM revenda.compra_recebimento WHERE cd_empresa=p_empresa AND cd_compra=p_compra AND dt_recebimento>p_data) THEN
        RAISE EXCEPTION 'Entrega nao pode preceder outra ja registrada nesta compra' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.compra_recebimento(cd_empresa,cd_compra,cd_operacao,dt_recebimento,ds_observacao,cd_usuario_cadastro)
    VALUES(p_empresa,p_compra,p_operacao,p_data,p_obs,u) RETURNING cd_compra_recebimento INTO rec;
    FOR i IN SELECT * FROM jsonb_to_recordset(p_itens) AS x(cd_compra_item bigint,qt_recebida numeric)
    LOOP
        IF i.qt_recebida IS NULL OR NOT (i.qt_recebida BETWEEN 1 AND 2147483647) OR i.qt_recebida<>trunc(i.qt_recebida) THEN
            RAISE EXCEPTION 'Quantidade recebida deve ser inteira e positiva' USING ERRCODE='23514'; END IF;
        SELECT ci.qt_produto,ci.vl_custo_total,coalesce((SELECT sum(ri.qt_recebida)
            FROM revenda.compra_recebimento_item ri WHERE ri.cd_empresa=p_empresa AND ri.cd_compra_item=ci.cd_compra_item),0)
        INTO disponivel,custo,q_anterior FROM revenda.compra_item ci
        WHERE cd_empresa=p_empresa AND cd_compra=p_compra AND cd_compra_item=i.cd_compra_item;
        IF NOT FOUND OR q_anterior+i.qt_recebida>disponivel THEN
            RAISE EXCEPTION 'Item indisponivel ou quantidade superior ao pendente' USING ERRCODE='23514'; END IF;
        INSERT INTO revenda.compra_recebimento_item(cd_empresa,cd_compra,cd_compra_recebimento,cd_compra_item,qt_recebida,vl_custo_recebido)
        VALUES(p_empresa,p_compra,rec,i.cd_compra_item,i.qt_recebida::integer,
            round(custo*(q_anterior+i.qt_recebida)/disponivel,2)-round(custo*q_anterior/disponivel,2));
    END LOOP;
    RETURN rec;
END;
$$;

CREATE FUNCTION revenda.fn_cancelar_compra(p_empresa bigint,p_compra bigint,p_motivo text)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); c revenda.compra%ROWTYPE;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false)
        THEN RAISE EXCEPTION 'Somente ADMIN cancela compra' USING ERRCODE='42501'; END IF;
    IF p_motivo IS NULL OR btrim(p_motivo)='' THEN RAISE EXCEPTION 'Informe o motivo' USING ERRCODE='23514'; END IF;
    SELECT * INTO c FROM revenda.compra WHERE cd_empresa=p_empresa AND cd_compra=p_compra FOR UPDATE;
    IF NOT FOUND OR c.dt_cancelamento IS NOT NULL THEN RAISE EXCEPTION 'Compra indisponivel ou cancelada' USING ERRCODE='23514'; END IF;
    IF EXISTS(SELECT 1 FROM revenda.compra_recebimento WHERE cd_empresa=p_empresa AND cd_compra=p_compra) THEN
        RAISE EXCEPTION 'Compra com produtos recebidos: use devolucao no modulo correspondente' USING ERRCODE='23514'; END IF;
    IF EXISTS(SELECT 1 FROM revenda.compra_parcela p
        JOIN revenda.pagamento_item pi ON pi.cd_empresa=p.cd_empresa AND pi.cd_compra_parcela=p.cd_compra_parcela
        JOIN revenda.pagamento g ON g.cd_empresa=pi.cd_empresa AND g.cd_pagamento=pi.cd_pagamento
        WHERE p.cd_empresa=p_empresa AND p.cd_compra=p_compra AND g.cd_caixa_movimento_estorno IS NULL) THEN
        RAISE EXCEPTION 'Estorne os pagamentos antes de cancelar a compra' USING ERRCODE='23514'; END IF;
    UPDATE revenda.compra SET dt_cancelamento=statement_timestamp(),cd_usuario_cancelamento=u,ds_motivo_cancelamento=btrim(p_motivo)
    WHERE cd_empresa=p_empresa AND cd_compra=p_compra;
    RETURN p_compra;
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_registrar_compra(bigint,bigint,date,jsonb,jsonb,uuid,text,numeric,numeric,numeric,text,text,text),
    revenda.fn_registrar_pagamento_fornecedor(bigint,bigint,bigint,bigint,date,jsonb,uuid,text),
    revenda.fn_estornar_pagamento_fornecedor(bigint,bigint,uuid,date,text),
    revenda.fn_registrar_recebimento_compra(bigint,bigint,date,jsonb,uuid,text),
    revenda.fn_cancelar_compra(bigint,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_registrar_compra(bigint,bigint,date,jsonb,jsonb,uuid,text,numeric,numeric,numeric,text,text,text),
    revenda.fn_registrar_pagamento_fornecedor(bigint,bigint,bigint,bigint,date,jsonb,uuid,text),
    revenda.fn_estornar_pagamento_fornecedor(bigint,bigint,uuid,date,text),
    revenda.fn_registrar_recebimento_compra(bigint,bigint,date,jsonb,uuid,text),
    revenda.fn_cancelar_compra(bigint,bigint,text) TO authenticated;

-- Views invoker: nunca ignoram a RLS da empresa.
CREATE VIEW revenda.vw_compra_parcela_saldo WITH (security_invoker=true) AS
SELECT p.cd_empresa,p.cd_compra,p.cd_compra_parcela,p.nr_parcela,p.dt_vencimento,p.vl_parcela,
    coalesce(x.vl_baixa,0::numeric) AS vl_baixado,
    CASE WHEN c.dt_cancelamento IS NOT NULL THEN 0::numeric ELSE p.vl_parcela-coalesce(x.vl_baixa,0::numeric) END AS vl_saldo,
    CASE WHEN c.dt_cancelamento IS NOT NULL THEN 'CANCELADA'
         WHEN p.vl_parcela=coalesce(x.vl_baixa,0::numeric) THEN 'PAGA'
         WHEN p.dt_vencimento<(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date THEN 'VENCIDA'
         WHEN coalesce(x.vl_baixa,0::numeric)>0 THEN 'PARCIAL' ELSE 'ABERTA' END AS tp_situacao
FROM revenda.compra_parcela p
JOIN revenda.compra c ON c.cd_empresa=p.cd_empresa AND c.cd_compra=p.cd_compra
LEFT JOIN (
    SELECT pi.cd_empresa,pi.cd_compra_parcela,sum(pi.vl_baixa) AS vl_baixa
    FROM revenda.pagamento_item pi JOIN revenda.pagamento g ON g.cd_empresa=pi.cd_empresa AND g.cd_pagamento=pi.cd_pagamento
    WHERE g.cd_caixa_movimento_estorno IS NULL GROUP BY pi.cd_empresa,pi.cd_compra_parcela
) x ON x.cd_empresa=p.cd_empresa AND x.cd_compra_parcela=p.cd_compra_parcela;

CREATE VIEW revenda.vw_compra_item_recebimento WITH (security_invoker=true) AS
SELECT ci.cd_empresa,ci.cd_compra,ci.cd_compra_item,ci.cd_produto,ci.qt_produto,ci.vl_custo_total,
    coalesce(x.qt_recebida,0::bigint) AS qt_recebida,
    CASE WHEN c.dt_cancelamento IS NOT NULL THEN 0::bigint ELSE ci.qt_produto-coalesce(x.qt_recebida,0::bigint) END AS qt_pendente,
    coalesce(x.vl_custo_recebido,0::numeric) AS vl_custo_recebido
FROM revenda.compra_item ci JOIN revenda.compra c ON c.cd_empresa=ci.cd_empresa AND c.cd_compra=ci.cd_compra
LEFT JOIN (
    SELECT cd_empresa,cd_compra_item,sum(qt_recebida) AS qt_recebida,sum(vl_custo_recebido) AS vl_custo_recebido
    FROM revenda.compra_recebimento_item GROUP BY cd_empresa,cd_compra_item
) x ON x.cd_empresa=ci.cd_empresa AND x.cd_compra_item=ci.cd_compra_item;

CREATE VIEW revenda.vw_compra_resumo WITH (security_invoker=true) AS
SELECT c.cd_empresa,c.cd_compra,c.cd_fornecedor,c.dt_compra,c.vl_total,c.dt_cancelamento,
    coalesce(p.vl_saldo,0::numeric) AS vl_saldo_a_pagar,
    coalesce(p.vl_baixado,0::numeric) AS vl_baixado,
    coalesce(r.qt_recebida,0::numeric) AS qt_recebida,
    coalesce(r.qt_pendente,0::numeric) AS qt_pendente,
    CASE WHEN c.dt_cancelamento IS NOT NULL THEN 'CANCELADA'
         WHEN coalesce(r.qt_pendente,0)=0 THEN 'RECEBIDA'
         WHEN coalesce(r.qt_recebida,0)>0 THEN 'RECEBIDA_PARCIAL' ELSE 'ABERTA' END AS tp_recebimento
FROM revenda.compra c
LEFT JOIN (SELECT cd_empresa,cd_compra,sum(vl_saldo) AS vl_saldo,sum(vl_baixado) AS vl_baixado
    FROM revenda.vw_compra_parcela_saldo GROUP BY cd_empresa,cd_compra) p
    ON p.cd_empresa=c.cd_empresa AND p.cd_compra=c.cd_compra
LEFT JOIN (SELECT cd_empresa,cd_compra,sum(qt_recebida) AS qt_recebida,sum(qt_pendente) AS qt_pendente
    FROM revenda.vw_compra_item_recebimento GROUP BY cd_empresa,cd_compra) r
    ON r.cd_empresa=c.cd_empresa AND r.cd_compra=c.cd_compra;
REVOKE ALL ON revenda.vw_compra_parcela_saldo,revenda.vw_compra_item_recebimento,revenda.vw_compra_resumo
    FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.vw_compra_parcela_saldo,revenda.vw_compra_item_recebimento,revenda.vw_compra_resumo TO authenticated;
COMMIT;
