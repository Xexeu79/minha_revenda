/*
 MINHA REVENDA - Migration 004: Estrutura financeira
 PostgreSQL 17 / Supabase | DEV
 Pre-requisito: migrations 001, 002 e 003 aplicadas.
 Executar como postgres, em script completo.
 Despesas opcionais. Nenhuma operacao comercial depende de uma despesa.
*/
BEGIN;

CREATE TABLE revenda.conta_financeira (
    cd_conta_financeira bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL REFERENCES revenda.empresa(cd_empresa) ON DELETE RESTRICT,
    nm_conta_financeira text NOT NULL CHECK (btrim(nm_conta_financeira) <> ''),
    tp_conta text NOT NULL CHECK (tp_conta IN ('DINHEIRO','BANCO','CARTEIRA','OUTRA')),
    ds_observacao text,
    sn_ativo boolean NOT NULL DEFAULT true,
    dt_cadastro timestamptz NOT NULL DEFAULT now(),
    dt_alteracao timestamptz NOT NULL DEFAULT now(),
    UNIQUE (cd_empresa,cd_conta_financeira)
);
CREATE UNIQUE INDEX uk_conta_financeira_nome ON revenda.conta_financeira
    (cd_empresa,lower(btrim(nm_conta_financeira)));

CREATE TABLE revenda.forma_pagamento (
    cd_forma_pagamento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL REFERENCES revenda.empresa(cd_empresa) ON DELETE RESTRICT,
    nm_forma_pagamento text NOT NULL CHECK (btrim(nm_forma_pagamento) <> ''),
    tp_forma_pagamento text NOT NULL CHECK (tp_forma_pagamento IN
        ('DINHEIRO','PIX','CARTAO_CREDITO','CARTAO_DEBITO','TRANSFERENCIA','BOLETO','OUTROS')),
    pc_taxa_referencia numeric(5,2) NOT NULL DEFAULT 0 CHECK (pc_taxa_referencia BETWEEN 0 AND 100),
    qt_dias_liquidacao integer NOT NULL DEFAULT 0 CHECK (qt_dias_liquidacao BETWEEN 0 AND 3650),
    sn_ativo boolean NOT NULL DEFAULT true,
    dt_cadastro timestamptz NOT NULL DEFAULT now(),
    dt_alteracao timestamptz NOT NULL DEFAULT now(),
    UNIQUE (cd_empresa,cd_forma_pagamento)
);
CREATE UNIQUE INDEX uk_forma_pagamento_nome ON revenda.forma_pagamento
    (cd_empresa,lower(btrim(nm_forma_pagamento)));
COMMENT ON COLUMN revenda.forma_pagamento.pc_taxa_referencia IS
    'Taxa percentual prevista; taxa efetiva e liquidacao de cartoes serao registradas no modulo de recebimentos.';
COMMENT ON COLUMN revenda.forma_pagamento.qt_dias_liquidacao IS
    'Prazo de referencia em dias corridos; nao gera recebimento automaticamente nesta migration.';

CREATE TABLE revenda.categoria_despesa (
    cd_categoria_despesa bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL REFERENCES revenda.empresa(cd_empresa) ON DELETE RESTRICT,
    nm_categoria_despesa text NOT NULL CHECK (btrim(nm_categoria_despesa) <> ''),
    sn_ativo boolean NOT NULL DEFAULT true,
    dt_cadastro timestamptz NOT NULL DEFAULT now(),
    dt_alteracao timestamptz NOT NULL DEFAULT now(),
    UNIQUE (cd_empresa,cd_categoria_despesa)
);
CREATE UNIQUE INDEX uk_categoria_despesa_nome ON revenda.categoria_despesa
    (cd_empresa,lower(btrim(nm_categoria_despesa)));

-- Livro financeiro: valor positivo = entrada; negativo = saida.
-- Uma operacao tem uma linha ou duas (transferencia, estorno de transferencia).
-- cd_operacao e a chave de repeticao da requisicao, fornecida pelo cliente.
CREATE TABLE revenda.caixa_movimento (
    cd_caixa_movimento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL REFERENCES revenda.empresa(cd_empresa) ON DELETE RESTRICT,
    cd_conta_financeira bigint NOT NULL,
    cd_forma_pagamento bigint,
    cd_categoria_despesa bigint,
    cd_operacao uuid NOT NULL,
    nr_item smallint NOT NULL CHECK (nr_item IN (1,2)),
    tp_movimento text NOT NULL CHECK (tp_movimento IN
        ('SALDO_INICIAL','RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA','ESTORNO')),
    vl_movimento numeric(14,2) NOT NULL CHECK
        (vl_movimento BETWEEN -999999999999.99 AND 999999999999.99 AND vl_movimento <> 0),
    dt_movimento date NOT NULL CHECK (isfinite(dt_movimento)),
    ds_movimento text NOT NULL CHECK (btrim(ds_movimento) <> ''),
    cd_movimento_origem bigint,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT statement_timestamp(),
    UNIQUE (cd_empresa,cd_caixa_movimento),
    UNIQUE (cd_empresa,cd_operacao,nr_item),
    FOREIGN KEY (cd_empresa,cd_conta_financeira)
        REFERENCES revenda.conta_financeira(cd_empresa,cd_conta_financeira) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_forma_pagamento)
        REFERENCES revenda.forma_pagamento(cd_empresa,cd_forma_pagamento) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_categoria_despesa)
        REFERENCES revenda.categoria_despesa(cd_empresa,cd_categoria_despesa) ON DELETE RESTRICT,
    FOREIGN KEY (cd_empresa,cd_movimento_origem)
        REFERENCES revenda.caixa_movimento(cd_empresa,cd_caixa_movimento) ON DELETE RESTRICT,
    FOREIGN KEY (cd_usuario_cadastro,cd_empresa)
        REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK ((tp_movimento = 'ESTORNO') = (cd_movimento_origem IS NOT NULL)),
    CHECK (cd_categoria_despesa IS NULL OR tp_movimento = 'DESPESA_AVULSA'),
    CHECK (cd_forma_pagamento IS NULL OR tp_movimento IN ('RECEITA_AVULSA','DESPESA_AVULSA')),
    CHECK (
        (tp_movimento = 'SALDO_INICIAL' AND nr_item = 1) OR
        (tp_movimento = 'RECEITA_AVULSA' AND nr_item = 1 AND vl_movimento > 0) OR
        (tp_movimento = 'DESPESA_AVULSA' AND nr_item = 1 AND vl_movimento < 0) OR
        (tp_movimento = 'TRANSFERENCIA' AND
          ((nr_item = 1 AND vl_movimento < 0) OR (nr_item = 2 AND vl_movimento > 0))) OR
        tp_movimento = 'ESTORNO'
    )
);
CREATE UNIQUE INDEX uk_caixa_movimento_estorno ON revenda.caixa_movimento
    (cd_empresa,cd_movimento_origem) WHERE cd_movimento_origem IS NOT NULL;
CREATE UNIQUE INDEX uk_caixa_movimento_saldo_inicial ON revenda.caixa_movimento
    (cd_empresa,cd_conta_financeira) WHERE tp_movimento='SALDO_INICIAL';
CREATE INDEX idx_caixa_movimento_conta_data ON revenda.caixa_movimento
    (cd_empresa,cd_conta_financeira,dt_movimento,cd_caixa_movimento);
CREATE INDEX idx_caixa_movimento_usuario ON revenda.caixa_movimento
    (cd_empresa,cd_usuario_cadastro);
CREATE INDEX idx_caixa_movimento_forma ON revenda.caixa_movimento
    (cd_empresa,cd_forma_pagamento);
CREATE INDEX idx_caixa_movimento_categoria ON revenda.caixa_movimento
    (cd_empresa,cd_categoria_despesa);
COMMENT ON TABLE revenda.caixa_movimento IS
    'Movimentos efetivos de caixa, imutaveis. Nao representa automaticamente lucro, vendas a prazo ou dividas.';

-- Cadastros iniciais de cada empresa, inclusive as ja existentes.
CREATE FUNCTION revenda_privado.fn_criar_cadastros_financeiros(p_empresa bigint)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path = '' AS $$
BEGIN
    INSERT INTO revenda.forma_pagamento(cd_empresa,nm_forma_pagamento,tp_forma_pagamento)
    SELECT p_empresa,t.nome,t.tipo FROM (VALUES
        ('Dinheiro','DINHEIRO'),('PIX','PIX'),('Cartao de credito','CARTAO_CREDITO'),
        ('Cartao de debito','CARTAO_DEBITO'),('Transferencia bancaria','TRANSFERENCIA'),
        ('Boleto','BOLETO'),('Outros','OUTROS')) t(nome,tipo)
    ON CONFLICT (cd_empresa,lower(btrim(nm_forma_pagamento))) DO NOTHING;

    INSERT INTO revenda.categoria_despesa(cd_empresa,nm_categoria_despesa)
    SELECT p_empresa,t.nome FROM (VALUES
        ('Frete'),('Transporte'),('Embalagens'),('Publicidade'),('Telefone e internet'),
        ('Taxas de cartao'),('Despesas bancarias'),('Aluguel'),('Energia eletrica'),
        ('Impostos'),('Outras despesas')) t(nome)
    ON CONFLICT (cd_empresa,lower(btrim(nm_categoria_despesa))) DO NOTHING;
END;
$$;
CREATE FUNCTION revenda_privado.fn_empresa_cadastros_financeiros()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    PERFORM revenda_privado.fn_criar_cadastros_financeiros(NEW.cd_empresa);
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_criar_cadastros_financeiros(bigint),
    revenda_privado.fn_empresa_cadastros_financeiros()
    FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER trg_empresa_cadastros_financeiros AFTER INSERT ON revenda.empresa
    FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_empresa_cadastros_financeiros();
DO $$
DECLARE e bigint;
BEGIN
    FOR e IN SELECT cd_empresa FROM revenda.empresa LOOP
        PERFORM revenda_privado.fn_criar_cadastros_financeiros(e);
    END LOOP;
END;
$$;

-- Protecao padrao dos cadastros. Somente ADMIN os administra.
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['conta_financeira','forma_pagamento','categoria_despesa']
    LOOP
        EXECUTE format('CREATE TRIGGER %I BEFORE INSERT OR UPDATE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_proteger_cadastro()','trg_'||t||'_proteger',t);
        EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_atualizar_dt_alteracao()','trg_'||t||'_dt_alteracao',t);
        EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_proteger_chave_primaria(%L)','trg_'||t||'_proteger_pk',t,'cd_'||t);
        EXECUTE format('ALTER TABLE revenda.%I ENABLE ROW LEVEL SECURITY',t);
        EXECUTE format('REVOKE ALL ON TABLE revenda.%I FROM PUBLIC,anon,authenticated,service_role',t);
        EXECUTE format('GRANT SELECT ON TABLE revenda.%I TO authenticated',t);
        EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_acesso(cd_empresa))','pol_'||t||'_select',t);
        EXECUTE format('CREATE POLICY %I ON revenda.%I FOR INSERT TO authenticated WITH CHECK (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''ADMIN'']::text[]))','pol_'||t||'_insert',t);
        EXECUTE format('CREATE POLICY %I ON revenda.%I FOR UPDATE TO authenticated USING (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''ADMIN'']::text[])) WITH CHECK (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''ADMIN'']::text[]))','pol_'||t||'_update',t);
    END LOOP;
END;
$$;
GRANT INSERT (cd_empresa,nm_conta_financeira,tp_conta,ds_observacao,sn_ativo),
    UPDATE (nm_conta_financeira,tp_conta,ds_observacao,sn_ativo)
    ON revenda.conta_financeira TO authenticated;
GRANT INSERT (cd_empresa,nm_forma_pagamento,tp_forma_pagamento,pc_taxa_referencia,qt_dias_liquidacao,sn_ativo),
    UPDATE (nm_forma_pagamento,tp_forma_pagamento,pc_taxa_referencia,qt_dias_liquidacao,sn_ativo)
    ON revenda.forma_pagamento TO authenticated;
GRANT INSERT (cd_empresa,nm_categoria_despesa,sn_ativo),
    UPDATE (nm_categoria_despesa,sn_ativo)
    ON revenda.categoria_despesa TO authenticated;

ALTER TABLE revenda.caixa_movimento ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON revenda.caixa_movimento FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.caixa_movimento TO authenticated;
CREATE POLICY pol_caixa_movimento_select ON revenda.caixa_movimento FOR SELECT TO authenticated
USING (
    revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['ADMIN','CONSULTA']::text[])
    OR (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['OPERADOR']::text[])
        AND cd_usuario_cadastro = (SELECT auth.uid())
        AND tp_movimento IN ('RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA'))
);

CREATE FUNCTION revenda_privado.fn_caixa_movimento_imutavel()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = '' AS $$
BEGIN
    RAISE EXCEPTION 'Movimento financeiro imutavel; utilize estorno' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_caixa_movimento_imutavel()
    FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER trg_caixa_movimento_imutavel BEFORE UPDATE OR DELETE ON revenda.caixa_movimento
    FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_caixa_movimento_imutavel();

-- API de movimentos manuais. Despesas e categorias sao opcionais.
-- p_valor positivo, exceto saldo inicial, que admite valor negativo.
CREATE FUNCTION revenda.fn_registrar_movimento_caixa(
    p_empresa bigint, p_conta bigint, p_tipo text, p_valor numeric,
    p_data date, p_descricao text, p_operacao uuid,
    p_forma bigint DEFAULT NULL, p_categoria bigint DEFAULT NULL,
    p_conta_destino bigint DEFAULT NULL
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    u uuid := auth.uid();
    v_qt integer;
    v_valor numeric;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso financeiro negado' USING ERRCODE='42501';
    END IF;
    IF p_tipo IS NULL OR p_tipo NOT IN ('SALDO_INICIAL','RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA') THEN
        RAISE EXCEPTION 'Tipo de movimento invalido' USING ERRCODE='23514';
    END IF;
    IF p_tipo='SALDO_INICIAL' AND NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN registra saldo inicial' USING ERRCODE='42501';
    END IF;
    IF p_operacao IS NULL OR p_conta IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data > (statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_descricao IS NULL OR btrim(p_descricao)='' OR p_valor IS NULL
        OR NOT (p_valor BETWEEN -999999999999.99 AND 999999999999.99)
        OR p_valor<>round(p_valor,2) OR p_valor=0
        OR (p_tipo<>'SALDO_INICIAL' AND p_valor<0) THEN
        RAISE EXCEPTION 'Valor, data, conta, descricao ou chave invalidos' USING ERRCODE='23514';
    END IF;
    IF (p_tipo='TRANSFERENCIA' AND (p_conta_destino IS NULL OR p_conta_destino=p_conta))
        OR (p_tipo<>'TRANSFERENCIA' AND p_conta_destino IS NOT NULL)
        OR (p_categoria IS NOT NULL AND p_tipo<>'DESPESA_AVULSA')
        OR (p_forma IS NOT NULL AND p_tipo NOT IN ('RECEITA_AVULSA','DESPESA_AVULSA')) THEN
        RAISE EXCEPTION 'Parametros incompatíveis com o movimento' USING ERRCODE='23514';
    END IF;

    -- Ordem fixa dos locks: evita transferencias concorrentes em ordem inversa.
    PERFORM cd_conta_financeira FROM revenda.conta_financeira
    WHERE cd_empresa=p_empresa AND sn_ativo AND
        (cd_conta_financeira=p_conta OR cd_conta_financeira=p_conta_destino)
    ORDER BY cd_conta_financeira FOR UPDATE;
    GET DIAGNOSTICS v_qt = ROW_COUNT;
    IF v_qt <> (CASE WHEN p_tipo='TRANSFERENCIA' THEN 2 ELSE 1 END) THEN
        RAISE EXCEPTION 'Conta indisponivel nesta empresa' USING ERRCODE='23514';
    END IF;

    IF p_forma IS NOT NULL THEN
        PERFORM 1 FROM revenda.forma_pagamento WHERE cd_empresa=p_empresa
            AND cd_forma_pagamento=p_forma AND sn_ativo FOR SHARE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Forma de pagamento indisponivel' USING ERRCODE='23514'; END IF;
    END IF;
    IF p_categoria IS NOT NULL THEN
        PERFORM 1 FROM revenda.categoria_despesa WHERE cd_empresa=p_empresa
            AND cd_categoria_despesa=p_categoria AND sn_ativo FOR SHARE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Categoria indisponivel' USING ERRCODE='23514'; END IF;
    END IF;

    v_valor := CASE WHEN p_tipo IN ('DESPESA_AVULSA','TRANSFERENCIA') THEN -p_valor ELSE p_valor END;
    INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_forma_pagamento,
        cd_categoria_despesa,cd_operacao,nr_item,tp_movimento,vl_movimento,dt_movimento,ds_movimento,cd_usuario_cadastro)
    VALUES(p_empresa,p_conta,p_forma,p_categoria,p_operacao,1,p_tipo,v_valor,p_data,btrim(p_descricao),u);
    IF p_tipo='TRANSFERENCIA' THEN
        INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_operacao,nr_item,
            tp_movimento,vl_movimento,dt_movimento,ds_movimento,cd_usuario_cadastro)
        VALUES(p_empresa,p_conta_destino,p_operacao,2,p_tipo,p_valor,p_data,btrim(p_descricao),u);
    END IF;
    RETURN p_operacao;
END;
$$;

-- Estorno integral do movimento manual ou das duas pernas da transferencia.
-- O original permanece intocado; novo movimento tem sinal inverso.
-- Estorno parcial de vendas/recebimentos sera implementado no proprio modulo.
CREATE FUNCTION revenda.fn_estornar_operacao_caixa(
    p_empresa bigint, p_operacao_origem uuid, p_operacao uuid,
    p_data date, p_motivo text
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    u uuid := auth.uid();
    m record;
    n integer := 0;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN pode estornar' USING ERRCODE='42501';
    END IF;
    IF p_operacao IS NULL OR p_operacao_origem IS NULL OR p_operacao=p_operacao_origem
        OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data > (statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_motivo IS NULL OR btrim(p_motivo)='' THEN
        RAISE EXCEPTION 'Dados do estorno invalidos' USING ERRCODE='23514';
    END IF;
    FOR m IN SELECT * FROM revenda.caixa_movimento
        WHERE cd_empresa=p_empresa AND cd_operacao=p_operacao_origem
        ORDER BY nr_item FOR UPDATE
    LOOP
        IF m.tp_movimento NOT IN ('SALDO_INICIAL','RECEITA_AVULSA','DESPESA_AVULSA','TRANSFERENCIA') OR p_data<m.dt_movimento THEN
            RAISE EXCEPTION 'Estorno de estorno ou data anterior ao original' USING ERRCODE='23514';
        END IF;
        IF EXISTS (SELECT 1 FROM revenda.caixa_movimento
            WHERE cd_empresa=p_empresa AND cd_movimento_origem=m.cd_caixa_movimento) THEN
            RAISE EXCEPTION 'Movimento ja estornado' USING ERRCODE='23514';
        END IF;
        INSERT INTO revenda.caixa_movimento(cd_empresa,cd_conta_financeira,cd_operacao,nr_item,
            tp_movimento,vl_movimento,dt_movimento,ds_movimento,cd_movimento_origem,cd_usuario_cadastro)
        VALUES(p_empresa,m.cd_conta_financeira,p_operacao,m.nr_item,'ESTORNO',-m.vl_movimento,
            p_data,btrim(p_motivo),m.cd_caixa_movimento,u);
        n := n+1;
    END LOOP;
    IF n=0 THEN RAISE EXCEPTION 'Operacao indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    RETURN p_operacao;
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_registrar_movimento_caixa(bigint,bigint,text,numeric,date,text,uuid,bigint,bigint,bigint),
    revenda.fn_estornar_operacao_caixa(bigint,uuid,uuid,date,text)
    FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_registrar_movimento_caixa(bigint,bigint,text,numeric,date,text,uuid,bigint,bigint,bigint),
    revenda.fn_estornar_operacao_caixa(bigint,uuid,uuid,date,text) TO authenticated;

-- Saldos somente ADMIN e CONSULTA. Operador nunca recebe saldo parcial pela view.
CREATE VIEW revenda.vw_conta_financeira_saldo WITH (security_invoker=true) AS
SELECT c.cd_empresa,c.cd_conta_financeira,c.nm_conta_financeira,c.tp_conta,c.sn_ativo,
       coalesce(sum(m.vl_movimento),0::numeric) AS vl_saldo
FROM revenda.conta_financeira c
LEFT JOIN revenda.caixa_movimento m ON m.cd_empresa=c.cd_empresa
    AND m.cd_conta_financeira=c.cd_conta_financeira
WHERE revenda_privado.fn_usuario_tem_perfil(c.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[])
GROUP BY c.cd_empresa,c.cd_conta_financeira,c.nm_conta_financeira,c.tp_conta,c.sn_ativo;
REVOKE ALL ON revenda.vw_conta_financeira_saldo FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.vw_conta_financeira_saldo TO authenticated;

COMMIT;
