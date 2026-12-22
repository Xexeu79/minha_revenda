/*
 MINHA REVENDA - Migration 003: Produtos e precos
 PostgreSQL 17 / Supabase | 22/12/2026
 Pre-requisito: migrations 001 e 002 aplicadas.
 Executar somente no DEV, como postgres, em script completo.
*/
BEGIN;

-- 01. Produto: sem saldo ou custo medio editavel no cadastro.
CREATE TABLE revenda.produto (
    cd_produto bigint GENERATED ALWAYS AS IDENTITY,
    cd_empresa bigint NOT NULL,
    cd_marca bigint NOT NULL,
    cd_categoria bigint,
    nm_produto text NOT NULL,
    ds_produto text,
    cd_referencia text,
    nr_codigo_barras text,
    qt_estoque_minimo integer NOT NULL DEFAULT 0,
    vl_preco_sugerido numeric(14,2),
    sn_permite_encomenda boolean NOT NULL DEFAULT true,
    sn_ativo boolean NOT NULL DEFAULT true,
    dt_cadastro timestamptz NOT NULL DEFAULT now(),
    dt_alteracao timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_produto PRIMARY KEY (cd_produto),
    CONSTRAINT uk_produto_empresa UNIQUE (cd_empresa, cd_produto),
    CONSTRAINT fk_produto_empresa FOREIGN KEY (cd_empresa)
        REFERENCES revenda.empresa (cd_empresa) ON DELETE RESTRICT,
    CONSTRAINT fk_produto_marca FOREIGN KEY (cd_empresa, cd_marca)
        REFERENCES revenda.marca (cd_empresa, cd_marca) ON DELETE RESTRICT,
    CONSTRAINT fk_produto_categoria FOREIGN KEY (cd_empresa, cd_categoria)
        REFERENCES revenda.categoria (cd_empresa, cd_categoria) ON DELETE RESTRICT,
    CONSTRAINT ck_produto_nome CHECK (btrim(nm_produto) <> ''),
    CONSTRAINT ck_produto_referencia CHECK
        (cd_referencia IS NULL OR btrim(cd_referencia) <> ''),
    CONSTRAINT ck_produto_codigo_barras CHECK
        (nr_codigo_barras IS NULL OR btrim(nr_codigo_barras) <> ''),
    CONSTRAINT ck_produto_estoque_minimo CHECK (qt_estoque_minimo >= 0),
    CONSTRAINT ck_produto_preco_sugerido CHECK
        (vl_preco_sugerido IS NULL OR vl_preco_sugerido BETWEEN 0.01 AND 999999999999.99)
);
CREATE UNIQUE INDEX uk_produto_referencia ON revenda.produto
    (cd_empresa, lower(btrim(cd_referencia))) WHERE cd_referencia IS NOT NULL;
CREATE UNIQUE INDEX uk_produto_codigo_barras ON revenda.produto
    (cd_empresa, btrim(nr_codigo_barras)) WHERE nr_codigo_barras IS NOT NULL;
CREATE INDEX idx_produto_empresa_nome ON revenda.produto (cd_empresa, lower(nm_produto));
CREATE INDEX idx_produto_empresa_marca ON revenda.produto (cd_empresa, cd_marca);
CREATE INDEX idx_produto_empresa_categoria ON revenda.produto (cd_empresa, cd_categoria);
COMMENT ON COLUMN revenda.produto.qt_estoque_minimo IS 'Zero desabilita o alerta de reposicao.';
COMMENT ON COLUMN revenda.produto.vl_preco_sugerido IS 'Preco sugerido pela marca; nao representa o preco vigente nem o custo.';

-- 02. Multiplos fornecedores para cada produto.
CREATE TABLE revenda.produto_fornecedor (
    cd_produto_fornecedor bigint GENERATED ALWAYS AS IDENTITY,
    cd_empresa bigint NOT NULL,
    cd_produto bigint NOT NULL,
    cd_fornecedor bigint NOT NULL,
    cd_referencia_fornecedor text,
    vl_custo_referencia numeric(14,2),
    ds_observacao text,
    sn_ativo boolean NOT NULL DEFAULT true,
    dt_cadastro timestamptz NOT NULL DEFAULT now(),
    dt_alteracao timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_produto_fornecedor PRIMARY KEY (cd_produto_fornecedor),
    CONSTRAINT uk_produto_fornecedor_empresa UNIQUE (cd_empresa, cd_produto_fornecedor),
    CONSTRAINT uk_produto_fornecedor_vinculo UNIQUE (cd_empresa, cd_produto, cd_fornecedor),
    CONSTRAINT fk_produto_fornecedor_produto FOREIGN KEY (cd_empresa, cd_produto)
        REFERENCES revenda.produto (cd_empresa, cd_produto) ON DELETE RESTRICT,
    CONSTRAINT fk_produto_fornecedor_fornecedor FOREIGN KEY (cd_empresa, cd_fornecedor)
        REFERENCES revenda.fornecedor (cd_empresa, cd_fornecedor) ON DELETE RESTRICT,
    CONSTRAINT ck_produto_fornecedor_referencia CHECK
        (cd_referencia_fornecedor IS NULL OR btrim(cd_referencia_fornecedor) <> ''),
    CONSTRAINT ck_produto_fornecedor_custo CHECK
        (vl_custo_referencia IS NULL OR vl_custo_referencia BETWEEN 0 AND 999999999999.99)
);
CREATE UNIQUE INDEX uk_produto_fornecedor_ref ON revenda.produto_fornecedor
    (cd_empresa, cd_fornecedor, lower(btrim(cd_referencia_fornecedor)))
    WHERE cd_referencia_fornecedor IS NOT NULL;
CREATE INDEX idx_produto_fornecedor_fornecedor ON revenda.produto_fornecedor (cd_empresa, cd_fornecedor);
COMMENT ON COLUMN revenda.produto_fornecedor.vl_custo_referencia IS 'Cotacao opcional; nao e custo medio contabil nem ultimo custo efetivo.';

-- 03. Historico de precos. Inicio inclusivo, fim exclusivo.
CREATE TABLE revenda.produto_preco (
    cd_produto_preco bigint GENERATED ALWAYS AS IDENTITY,
    cd_empresa bigint NOT NULL,
    cd_produto bigint NOT NULL,
    tp_preco varchar(12) NOT NULL DEFAULT 'NORMAL',
    vl_preco numeric(14,2) NOT NULL,
    dt_inicio timestamptz NOT NULL DEFAULT statement_timestamp(),
    dt_fim timestamptz,
    ds_observacao text,
    cd_usuario_cadastro uuid,
    dt_cadastro timestamptz NOT NULL DEFAULT statement_timestamp(),
    dt_cancelamento timestamptz,
    cd_usuario_cancelamento uuid,
    CONSTRAINT pk_produto_preco PRIMARY KEY (cd_produto_preco),
    CONSTRAINT uk_produto_preco_empresa UNIQUE (cd_empresa, cd_produto_preco),
    CONSTRAINT fk_produto_preco_produto FOREIGN KEY (cd_empresa, cd_produto)
        REFERENCES revenda.produto (cd_empresa, cd_produto) ON DELETE RESTRICT,
    CONSTRAINT fk_produto_preco_usuario FOREIGN KEY (cd_usuario_cadastro, cd_empresa)
        REFERENCES revenda.usuario_empresa (cd_usuario, cd_empresa) ON DELETE RESTRICT,
    CONSTRAINT fk_produto_preco_usuario_cancel FOREIGN KEY (cd_usuario_cancelamento, cd_empresa)
        REFERENCES revenda.usuario_empresa (cd_usuario, cd_empresa) ON DELETE RESTRICT,
    CONSTRAINT ck_produto_preco_valor CHECK (vl_preco BETWEEN 0.01 AND 999999999999.99),
    CONSTRAINT ck_produto_preco_tipo CHECK (tp_preco IN ('NORMAL', 'PROMOCIONAL')),
    CONSTRAINT ck_produto_preco_vigencia CHECK (
        isfinite(dt_inicio) AND
        ((tp_preco = 'NORMAL' AND dt_fim IS NULL) OR
         (tp_preco = 'PROMOCIONAL' AND dt_fim IS NOT NULL
          AND isfinite(dt_fim) AND dt_fim > dt_inicio))
    ),
    CONSTRAINT ck_produto_preco_cancelamento CHECK
        (dt_cancelamento IS NOT NULL OR cd_usuario_cancelamento IS NULL)
);
CREATE UNIQUE INDEX uk_produto_preco_inicio ON revenda.produto_preco
    (cd_empresa, cd_produto, tp_preco, dt_inicio) WHERE dt_cancelamento IS NULL;
CREATE INDEX idx_produto_preco_vigencia ON revenda.produto_preco
    (cd_empresa, cd_produto, tp_preco, dt_inicio DESC) WHERE dt_cancelamento IS NULL;

-- 04. Fotos: somente metadados. Sem bucket, upload ou permissao de escrita do app.
CREATE TABLE revenda.produto_foto (
    cd_produto_foto bigint GENERATED ALWAYS AS IDENTITY,
    cd_empresa bigint NOT NULL,
    cd_produto bigint NOT NULL,
    ds_caminho text NOT NULL,
    nr_ordem integer NOT NULL DEFAULT 1,
    sn_principal boolean NOT NULL DEFAULT false,
    sn_ativo boolean NOT NULL DEFAULT true,
    dt_cadastro timestamptz NOT NULL DEFAULT now(),
    dt_alteracao timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_produto_foto PRIMARY KEY (cd_produto_foto),
    CONSTRAINT uk_produto_foto_empresa UNIQUE (cd_empresa, cd_produto_foto),
    CONSTRAINT uk_produto_foto_caminho UNIQUE (cd_empresa, ds_caminho),
    CONSTRAINT fk_produto_foto_produto FOREIGN KEY (cd_empresa, cd_produto)
        REFERENCES revenda.produto (cd_empresa, cd_produto) ON DELETE RESTRICT,
    CONSTRAINT ck_produto_foto_caminho CHECK (btrim(ds_caminho) <> ''),
    CONSTRAINT ck_produto_foto_ordem CHECK (nr_ordem > 0)
);
CREATE INDEX idx_produto_foto_produto ON revenda.produto_foto (cd_empresa, cd_produto, nr_ordem);
CREATE UNIQUE INDEX uk_produto_foto_principal ON revenda.produto_foto (cd_empresa, cd_produto)
    WHERE sn_principal AND sn_ativo;
COMMENT ON TABLE revenda.produto_foto IS 'Reservado para futura integracao com Supabase Storage; sem upload nesta etapa.';

-- 05. Precos imutaveis, com cancelamento auditavel.
CREATE FUNCTION revenda_privado.fn_proteger_produto_preco()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        NEW.dt_cadastro := statement_timestamp();
        NEW.dt_cancelamento := NULL;
        NEW.cd_usuario_cancelamento := NULL;
        NEW.cd_usuario_cadastro := CASE WHEN current_user = 'authenticated' THEN auth.uid() ELSE NULL END;
        RETURN NEW;
    END IF;

    IF OLD.dt_cancelamento IS NOT NULL THEN
        RAISE EXCEPTION 'Preco ja cancelado' USING ERRCODE = '23514';
    END IF;
    IF NEW.dt_cancelamento IS NULL THEN
        RAISE EXCEPTION 'Historico de precos nao pode ser alterado' USING ERRCODE = '42501';
    END IF;
    IF (to_jsonb(NEW) - 'dt_cancelamento' - 'cd_usuario_cancelamento')
       IS DISTINCT FROM
       (to_jsonb(OLD) - 'dt_cancelamento' - 'cd_usuario_cancelamento') THEN
        RAISE EXCEPTION 'Historico de precos nao pode ser alterado' USING ERRCODE = '42501';
    END IF;
    IF OLD.tp_preco = 'NORMAL' AND OLD.dt_inicio <= statement_timestamp() THEN
        RAISE EXCEPTION 'Para alterar preco normal ja iniciado, registre novo preco' USING ERRCODE = '23514';
    END IF;
    IF OLD.tp_preco = 'PROMOCIONAL' AND OLD.dt_fim <= statement_timestamp() THEN
        RAISE EXCEPTION 'Promocao ja encerrada' USING ERRCODE = '23514';
    END IF;

    NEW.dt_cancelamento := statement_timestamp();
    NEW.cd_usuario_cancelamento := CASE WHEN current_user = 'authenticated' THEN auth.uid() ELSE NULL END;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_proteger_produto_preco()
    FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER trg_produto_preco_proteger BEFORE INSERT OR UPDATE
    ON revenda.produto_preco FOR EACH ROW
    EXECUTE FUNCTION revenda_privado.fn_proteger_produto_preco();

-- 06. Triggers padrao das migrations anteriores.
DO $$
DECLARE
    v_tabela text;
BEGIN
    FOREACH v_tabela IN ARRAY ARRAY['produto','produto_fornecedor','produto_foto']
    LOOP
        EXECUTE format(
            'CREATE TRIGGER %I BEFORE INSERT OR UPDATE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_proteger_cadastro()',
            'trg_' || v_tabela || '_proteger', v_tabela);
        EXECUTE format(
            'CREATE TRIGGER %I BEFORE UPDATE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_atualizar_dt_alteracao()',
            'trg_' || v_tabela || '_dt_alteracao', v_tabela);
        EXECUTE format(
            'CREATE TRIGGER %I BEFORE UPDATE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_proteger_chave_primaria(%L)',
            'trg_' || v_tabela || '_proteger_pk', v_tabela, 'cd_' || v_tabela);
    END LOOP;
END;
$$;

-- 07. RLS e permissoes explicitas.
DO $$
DECLARE
    v_tabela text;
BEGIN
    FOREACH v_tabela IN ARRAY ARRAY['produto','produto_fornecedor','produto_preco','produto_foto']
    LOOP
        EXECUTE format('ALTER TABLE revenda.%I ENABLE ROW LEVEL SECURITY', v_tabela);
        EXECUTE format('REVOKE ALL ON TABLE revenda.%I FROM PUBLIC, anon, authenticated, service_role', v_tabela);
        EXECUTE format('GRANT SELECT ON TABLE revenda.%I TO authenticated', v_tabela);
        EXECUTE format(
            'CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_acesso(cd_empresa))',
            'pol_' || v_tabela || '_select', v_tabela);

        IF v_tabela <> 'produto_foto' THEN
            EXECUTE format(
                'CREATE POLICY %I ON revenda.%I FOR INSERT TO authenticated WITH CHECK (revenda_privado.fn_usuario_tem_perfil(cd_empresa, ARRAY[''ADMIN'',''OPERADOR'']::text[]))',
                'pol_' || v_tabela || '_insert', v_tabela);
            EXECUTE format(
                'CREATE POLICY %I ON revenda.%I FOR UPDATE TO authenticated USING (revenda_privado.fn_usuario_tem_perfil(cd_empresa, ARRAY[''ADMIN'',''OPERADOR'']::text[])) WITH CHECK (revenda_privado.fn_usuario_tem_perfil(cd_empresa, ARRAY[''ADMIN'',''OPERADOR'']::text[]))',
                'pol_' || v_tabela || '_update', v_tabela);
        END IF;
    END LOOP;
END;
$$;

-- Somente colunas comerciais podem ser fornecidas pelo aplicativo.
GRANT INSERT (cd_empresa, cd_marca, cd_categoria, nm_produto, ds_produto,
    cd_referencia, nr_codigo_barras, qt_estoque_minimo, vl_preco_sugerido,
    sn_permite_encomenda, sn_ativo),
    UPDATE (cd_marca, cd_categoria, nm_produto, ds_produto,
    cd_referencia, nr_codigo_barras, qt_estoque_minimo, vl_preco_sugerido,
    sn_permite_encomenda, sn_ativo)
    ON revenda.produto TO authenticated;

GRANT INSERT (cd_empresa, cd_produto, cd_fornecedor, cd_referencia_fornecedor,
    vl_custo_referencia, ds_observacao, sn_ativo),
    UPDATE (cd_referencia_fornecedor, vl_custo_referencia, ds_observacao, sn_ativo)
    ON revenda.produto_fornecedor TO authenticated;

GRANT INSERT (cd_empresa, cd_produto, tp_preco, vl_preco, dt_inicio, dt_fim, ds_observacao),
    UPDATE (dt_cancelamento)
    ON revenda.produto_preco TO authenticated;

-- Sem permissoes DELETE para o app.
-- Sem permissoes INSERT/UPDATE/DELETE nas fotos.
-- ADMIN e OPERADOR cancelam promocao ou preco normal futuro;
-- dt_cancelamento e usuario sao atribuidos pelo banco.
-- A identidade do produto e do fornecedor nao pode ser alterada pelo app.

-- 08. View segura: promocao ativa tem prioridade.
-- Havendo sobreposicao entre promocoes, prevalece a iniciada mais recentemente.
-- Expirando a promocao, utiliza outra promocao vigente, se houver; senao, normal.
-- Produto sem preco aparece com preco NULL.
CREATE VIEW revenda.vw_produto_preco_vigente
WITH (security_invoker = true)
AS
SELECT p.cd_empresa,
       p.cd_produto,
       p.nm_produto,
       p.sn_ativo,
       p.vl_preco_sugerido,
       pr.cd_produto_preco,
       pr.tp_preco,
       pr.vl_preco AS vl_preco_vigente,
       pr.dt_inicio,
       pr.dt_fim
FROM revenda.produto p
LEFT JOIN LATERAL (
    SELECT pp.cd_produto_preco, pp.tp_preco, pp.vl_preco, pp.dt_inicio, pp.dt_fim
    FROM revenda.produto_preco pp
    WHERE pp.cd_empresa = p.cd_empresa
      AND pp.cd_produto = p.cd_produto
      AND pp.dt_cancelamento IS NULL
      AND pp.dt_inicio <= statement_timestamp()
      AND (pp.dt_fim IS NULL OR pp.dt_fim > statement_timestamp())
    ORDER BY (pp.tp_preco = 'PROMOCIONAL') DESC,
             pp.dt_inicio DESC,
             pp.cd_produto_preco DESC
    LIMIT 1
) pr ON true;

REVOKE ALL ON revenda.vw_produto_preco_vigente FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT ON revenda.vw_produto_preco_vigente TO authenticated;

COMMENT ON VIEW revenda.vw_produto_preco_vigente IS
    'Preco vigente por produto. Respeita RLS do usuario; nao calcula custo medio e nao autoriza vendas.';

COMMIT;
