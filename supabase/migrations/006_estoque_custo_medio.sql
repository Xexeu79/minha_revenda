/*
 MINHA REVENDA - Migration 006: Estoque e custo medio ponderado
 PostgreSQL 17 / Supabase | DEV | pre-requisito: migrations 001 a 005
 Recebimentos da 005 geram estoque automaticamente; backfill historico incluido.
 Executar integralmente como postgres. Nao executar novamente apos COMMIT.
*/
BEGIN;

CREATE TABLE revenda.estoque_saldo (
    cd_empresa bigint NOT NULL,
    cd_produto bigint NOT NULL,
    qt_fisico bigint NOT NULL DEFAULT 0 CHECK (qt_fisico BETWEEN 0 AND 2147483647),
    vl_custo_total numeric(20,2) NOT NULL DEFAULT 0 CHECK (vl_custo_total BETWEEN 0 AND 999999999999999999.99),
    vl_custo_medio numeric(26,8) GENERATED ALWAYS AS
        (CASE WHEN qt_fisico>0 THEN round(vl_custo_total/qt_fisico,8) ELSE NULL END) STORED,
    dt_ultimo_movimento date,
    dt_alteracao timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY(cd_empresa,cd_produto),
    FOREIGN KEY(cd_empresa,cd_produto) REFERENCES revenda.produto(cd_empresa,cd_produto) ON DELETE RESTRICT,
    CHECK (qt_fisico<>0 OR vl_custo_total=0)
);
COMMENT ON COLUMN revenda.estoque_saldo.vl_custo_medio IS
    'Custo medio para consulta (8 casas). Calcula-se a saida pelo custo total/quantidade, sem arredondar antecipadamente.';

CREATE TABLE revenda.estoque_reserva (
    cd_estoque_reserva bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_produto bigint NOT NULL,
    cd_cliente bigint,
    cd_operacao uuid NOT NULL,
    qt_reservada integer NOT NULL CHECK (qt_reservada>0),
    dt_validade timestamptz CHECK (dt_validade IS NULL OR isfinite(dt_validade)),
    ds_observacao text,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    dt_liberacao timestamptz,
    cd_usuario_liberacao uuid,
    ds_motivo_liberacao text,
    UNIQUE(cd_empresa,cd_estoque_reserva),
    UNIQUE(cd_empresa,cd_operacao),
    FOREIGN KEY(cd_empresa,cd_produto) REFERENCES revenda.produto(cd_empresa,cd_produto) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_cliente) REFERENCES revenda.cliente(cd_empresa,cd_cliente) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_liberacao,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (dt_validade IS NULL OR dt_validade>dt_cadastro),
    CHECK ((dt_liberacao IS NULL AND cd_usuario_liberacao IS NULL AND ds_motivo_liberacao IS NULL)
        OR (dt_liberacao IS NOT NULL AND cd_usuario_liberacao IS NOT NULL AND ds_motivo_liberacao IS NOT NULL
            AND btrim(ds_motivo_liberacao)<>'' AND dt_liberacao>=dt_cadastro))
);
CREATE INDEX idx_estoque_reserva_produto ON revenda.estoque_reserva(cd_empresa,cd_produto,dt_validade)
    WHERE dt_liberacao IS NULL;
CREATE INDEX idx_estoque_reserva_cliente ON revenda.estoque_reserva(cd_empresa,cd_cliente);

CREATE TABLE revenda.inventario (
    cd_inventario bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL REFERENCES revenda.empresa(cd_empresa) ON DELETE RESTRICT,
    cd_operacao uuid NOT NULL,
    dt_inventario date NOT NULL CHECK (isfinite(dt_inventario)),
    ds_observacao text NOT NULL CHECK (btrim(ds_observacao)<>''),
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_inventario),
    UNIQUE(cd_empresa,cd_operacao),
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT
);

CREATE TABLE revenda.inventario_item (
    cd_inventario_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_inventario bigint NOT NULL,
    cd_produto bigint NOT NULL,
    qt_sistema bigint NOT NULL CHECK (qt_sistema BETWEEN 0 AND 2147483647),
    qt_contada bigint NOT NULL CHECK (qt_contada BETWEEN 0 AND 2147483647),
    qt_diferenca bigint GENERATED ALWAYS AS (qt_contada-qt_sistema) STORED,
    vl_custo_entrada_informado numeric(20,2),
    UNIQUE(cd_empresa,cd_inventario_item),
    UNIQUE(cd_empresa,cd_inventario,cd_produto),
    FOREIGN KEY(cd_empresa,cd_inventario) REFERENCES revenda.inventario(cd_empresa,cd_inventario) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_produto) REFERENCES revenda.produto(cd_empresa,cd_produto) ON DELETE RESTRICT,
    CHECK (vl_custo_entrada_informado IS NULL OR
        (qt_sistema=0 AND qt_contada>0 AND vl_custo_entrada_informado BETWEEN 0 AND 999999999999999999.99))
);
CREATE INDEX idx_inventario_item_produto ON revenda.inventario_item(cd_empresa,cd_produto);

CREATE TABLE revenda.estoque_movimento (
    cd_estoque_movimento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_produto bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    tp_movimento text NOT NULL CHECK (tp_movimento IN
        ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA','AJUSTE_SAIDA',
         'PERDA','AVARIA','EXTRAVIO','BRINDE','INVENTARIO_ENTRADA','INVENTARIO_SAIDA')),
    qt_movimento bigint NOT NULL CHECK (qt_movimento BETWEEN -2147483647 AND 2147483647 AND qt_movimento<>0),
    vl_custo_movimento numeric(20,2) NOT NULL CHECK (vl_custo_movimento BETWEEN -999999999999999999.99 AND 999999999999999999.99),
    qt_saldo_anterior bigint NOT NULL CHECK (qt_saldo_anterior BETWEEN 0 AND 2147483647),
    qt_saldo_posterior bigint NOT NULL CHECK (qt_saldo_posterior BETWEEN 0 AND 2147483647),
    vl_custo_anterior numeric(20,2) NOT NULL CHECK (vl_custo_anterior BETWEEN 0 AND 999999999999999999.99),
    vl_custo_posterior numeric(20,2) NOT NULL CHECK (vl_custo_posterior BETWEEN 0 AND 999999999999999999.99),
    cd_compra_recebimento_item bigint,
    cd_inventario_item bigint,
    dt_movimento date NOT NULL CHECK (isfinite(dt_movimento)),
    ds_movimento text NOT NULL CHECK (btrim(ds_movimento)<>''),
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_estoque_movimento),
    UNIQUE(cd_empresa,cd_operacao),
    UNIQUE(cd_empresa,cd_compra_recebimento_item),
    UNIQUE(cd_empresa,cd_inventario_item),
    FOREIGN KEY(cd_empresa,cd_produto) REFERENCES revenda.produto(cd_empresa,cd_produto) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_compra_recebimento_item) REFERENCES revenda.compra_recebimento_item(cd_empresa,cd_compra_recebimento_item) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_inventario_item) REFERENCES revenda.inventario_item(cd_empresa,cd_inventario_item) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK ((tp_movimento='ENTRADA_COMPRA')=(cd_compra_recebimento_item IS NOT NULL)),
    CHECK ((tp_movimento IN ('INVENTARIO_ENTRADA','INVENTARIO_SAIDA'))=(cd_inventario_item IS NOT NULL)),
    CHECK (
        (tp_movimento IN ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA','INVENTARIO_ENTRADA')
            AND qt_movimento>0 AND vl_custo_movimento>=0)
        OR (tp_movimento IN ('AJUSTE_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE','INVENTARIO_SAIDA')
            AND qt_movimento<0 AND vl_custo_movimento<=0)
    ),
    CHECK (qt_saldo_anterior+qt_movimento=qt_saldo_posterior),
    CHECK (vl_custo_anterior+vl_custo_movimento=vl_custo_posterior),
    CHECK (qt_saldo_posterior<>0 OR vl_custo_posterior=0)
);
CREATE UNIQUE INDEX uk_estoque_saldo_inicial ON revenda.estoque_movimento(cd_empresa,cd_produto)
    WHERE tp_movimento='SALDO_INICIAL';
CREATE INDEX idx_estoque_movimento_produto ON revenda.estoque_movimento(cd_empresa,cd_produto,dt_movimento,cd_estoque_movimento);

-- RLS e permissoes. Custos completos somente ADMIN e CONSULTA.
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['estoque_saldo','estoque_movimento','estoque_reserva','inventario','inventario_item']
    LOOP
        EXECUTE format('ALTER TABLE revenda.%I ENABLE ROW LEVEL SECURITY',t);
        EXECUTE format('REVOKE ALL ON TABLE revenda.%I FROM PUBLIC,anon,authenticated,service_role',t);
        EXECUTE format('GRANT SELECT ON TABLE revenda.%I TO authenticated',t);
        IF t='estoque_reserva' THEN
            EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''ADMIN'',''CONSULTA'']::text[]) OR (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''OPERADOR'']::text[]) AND cd_usuario_cadastro=(SELECT auth.uid())))','pol_'||t||'_select',t);
        ELSE
            EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''ADMIN'',''CONSULTA'']::text[]))','pol_'||t||'_select',t);
        END IF;
    END LOOP;
END;
$$;

CREATE FUNCTION revenda_privado.fn_estoque_proteger_historico()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
    IF TG_OP='UPDATE' AND TG_TABLE_NAME='estoque_reserva' THEN
        IF OLD.dt_liberacao IS NULL AND NEW.dt_liberacao IS NOT NULL
            AND (to_jsonb(NEW)-'dt_liberacao'-'cd_usuario_liberacao'-'ds_motivo_liberacao')
                =(to_jsonb(OLD)-'dt_liberacao'-'cd_usuario_liberacao'-'ds_motivo_liberacao') THEN
            RETURN NEW;
        END IF;
    END IF;
    RAISE EXCEPTION 'Historico de estoque imutavel' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_estoque_proteger_historico() FROM PUBLIC,anon,authenticated,service_role;
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['estoque_movimento','estoque_reserva','inventario','inventario_item']
    LOOP
        EXECUTE format('CREATE TRIGGER %I AFTER UPDATE OR DELETE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_estoque_proteger_historico()','trg_'||t||'_historico',t);
    END LOOP;
END;
$$;

-- Funcao interna unica de movimentacao. Nao expor ao aplicativo.
-- Serializa pelo lock da linha do produto, inclusive quando ainda nao existe saldo.
-- Entrada usa custo documentado; saida usa proporcao do valor contábil atual.
CREATE FUNCTION revenda_privado.fn_movimentar_estoque(
    p_empresa bigint,p_produto bigint,p_tipo text,p_qt bigint,p_custo_entrada numeric,
    p_data date,p_operacao uuid,p_usuario uuid,p_descricao text,
    p_recebimento_item bigint DEFAULT NULL,p_inventario_item bigint DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE
    s revenda.estoque_saldo%ROWTYPE; reservado bigint; qnovo bigint;
    custo numeric; vnovo numeric; mov bigint;
BEGIN
    IF p_tipo IS NULL OR p_tipo NOT IN ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA',
            'AJUSTE_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE','INVENTARIO_ENTRADA','INVENTARIO_SAIDA')
        OR p_qt IS NULL OR p_qt=0 OR p_qt NOT BETWEEN -2147483647 AND 2147483647
        OR p_data IS NULL OR NOT isfinite(p_data) OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_operacao IS NULL OR p_usuario IS NULL OR p_descricao IS NULL OR btrim(p_descricao)='' THEN
        RAISE EXCEPTION 'Dados do movimento de estoque invalidos' USING ERRCODE='23514'; END IF;
    IF ((p_tipo IN ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA','INVENTARIO_ENTRADA'))<>(p_qt>0))
        OR ((p_tipo='ENTRADA_COMPRA')<>(p_recebimento_item IS NOT NULL))
        OR ((p_tipo IN ('INVENTARIO_ENTRADA','INVENTARIO_SAIDA'))<>(p_inventario_item IS NOT NULL)) THEN
        RAISE EXCEPTION 'Tipo ou origem incompatível com quantidade' USING ERRCODE='23514'; END IF;
    IF p_custo_entrada IS NOT NULL AND
        (NOT (p_custo_entrada BETWEEN 0 AND 999999999999999999.99) OR p_custo_entrada<>round(p_custo_entrada,2)) THEN
        RAISE EXCEPTION 'Custo total invalido' USING ERRCODE='23514'; END IF;

    PERFORM 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=p_produto FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Produto indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.estoque_saldo(cd_empresa,cd_produto) VALUES(p_empresa,p_produto)
        ON CONFLICT (cd_empresa,cd_produto) DO NOTHING;
    SELECT * INTO s FROM revenda.estoque_saldo WHERE cd_empresa=p_empresa AND cd_produto=p_produto FOR UPDATE;
    IF (s.dt_ultimo_movimento IS NOT NULL AND p_data<s.dt_ultimo_movimento)
        OR EXISTS(SELECT 1 FROM revenda.inventario_item ii JOIN revenda.inventario iv
            ON iv.cd_empresa=ii.cd_empresa AND iv.cd_inventario=ii.cd_inventario
            WHERE ii.cd_empresa=p_empresa AND ii.cd_produto=p_produto AND iv.dt_inventario>p_data) THEN
        RAISE EXCEPTION 'Data anterior ao ultimo movimento de estoque do produto' USING ERRCODE='23514'; END IF;
    IF p_tipo='SALDO_INICIAL' AND s.dt_ultimo_movimento IS NOT NULL THEN
        RAISE EXCEPTION 'Saldo inicial somente antes do primeiro movimento' USING ERRCODE='23514'; END IF;
    qnovo:=s.qt_fisico+p_qt;
    IF qnovo<0 OR qnovo>2147483647 THEN RAISE EXCEPTION 'Quantidade fisica fora dos limites' USING ERRCODE='23514'; END IF;

    IF p_qt<0 THEN
        IF p_custo_entrada IS NOT NULL THEN RAISE EXCEPTION 'Saida usa o custo medio automatico' USING ERRCODE='23514'; END IF;
        SELECT coalesce(sum(qt_reservada),0) INTO reservado FROM revenda.estoque_reserva
        WHERE cd_empresa=p_empresa AND cd_produto=p_produto AND dt_liberacao IS NULL
            AND (dt_validade IS NULL OR dt_validade>clock_timestamp());
        IF qnovo<reservado THEN RAISE EXCEPTION 'Quantidade indisponivel; existem reservas ativas' USING ERRCODE='23514'; END IF;
        custo:=-round(s.vl_custo_total*(-p_qt)/s.qt_fisico,2);
    ELSIF p_tipo IN ('SALDO_INICIAL','ENTRADA_COMPRA') THEN
        IF p_custo_entrada IS NULL THEN RAISE EXCEPTION 'Informe o custo total da entrada' USING ERRCODE='23514'; END IF;
        custo:=p_custo_entrada;
    ELSIF p_tipo='BONIFICACAO' THEN
        IF coalesce(p_custo_entrada,0)<>0 THEN RAISE EXCEPTION 'Bonificacao sem custo de aquisicao' USING ERRCODE='23514'; END IF;
        custo:=0;
    ELSE
        -- Ganho de inventario ou ajuste de entrada: conserva o custo medio existente.
        -- Se o saldo e zero, exige custo total documentado (zero explicito permitido).
        IF s.qt_fisico>0 THEN
            IF p_custo_entrada IS NOT NULL THEN RAISE EXCEPTION 'Ajuste usa o custo medio automatico' USING ERRCODE='23514'; END IF;
            custo:=round(s.vl_custo_total*p_qt/s.qt_fisico,2);
        ELSE
            IF p_custo_entrada IS NULL THEN RAISE EXCEPTION 'Sem estoque anterior: informe o custo total documentado' USING ERRCODE='23514'; END IF;
            custo:=p_custo_entrada;
        END IF;
    END IF;

    vnovo:=s.vl_custo_total+custo;
    IF NOT (vnovo BETWEEN 0 AND 999999999999999999.99) THEN RAISE EXCEPTION 'Valor de estoque fora do limite' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.estoque_movimento(cd_empresa,cd_produto,cd_operacao,tp_movimento,qt_movimento,vl_custo_movimento,
        qt_saldo_anterior,qt_saldo_posterior,vl_custo_anterior,vl_custo_posterior,cd_compra_recebimento_item,cd_inventario_item,
        dt_movimento,ds_movimento,cd_usuario_cadastro)
    VALUES(p_empresa,p_produto,p_operacao,p_tipo,p_qt,custo,s.qt_fisico,qnovo,s.vl_custo_total,vnovo,
        p_recebimento_item,p_inventario_item,p_data,btrim(p_descricao),p_usuario)
    RETURNING cd_estoque_movimento INTO mov;
    UPDATE revenda.estoque_saldo SET qt_fisico=qnovo,vl_custo_total=vnovo,
        dt_ultimo_movimento=p_data,dt_alteracao=clock_timestamp()
    WHERE cd_empresa=p_empresa AND cd_produto=p_produto;
    RETURN mov;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_movimentar_estoque(bigint,bigint,text,bigint,numeric,date,uuid,uuid,text,bigint,bigint)
    FROM PUBLIC,anon,authenticated,service_role;

-- RPC de ajustes manuais. ADMIN somente. Quantidade positiva na chamada.
CREATE FUNCTION revenda.fn_registrar_movimento_estoque(
    p_empresa bigint,p_produto bigint,p_tipo text,p_quantidade bigint,p_data date,p_operacao uuid,
    p_descricao text,p_custo_total numeric DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); q bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN realiza ajuste de estoque' USING ERRCODE='42501'; END IF;
    IF p_tipo IS NULL OR p_tipo NOT IN ('SALDO_INICIAL','BONIFICACAO','AJUSTE_ENTRADA','AJUSTE_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE')
        OR p_quantidade IS NULL OR p_quantidade NOT BETWEEN 1 AND 2147483647 THEN
        RAISE EXCEPTION 'Tipo de ajuste ou quantidade invalida' USING ERRCODE='23514'; END IF;
    q:=CASE WHEN p_tipo IN ('AJUSTE_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE') THEN -p_quantidade ELSE p_quantidade END;
    RETURN revenda_privado.fn_movimentar_estoque(p_empresa,p_produto,p_tipo,q,p_custo_total,p_data,p_operacao,u,p_descricao);
END;
$$;

-- Reservas: nao alteram saldo fisico nem custo. Vencimento opcional, sem rotina agendada.
CREATE FUNCTION revenda.fn_reservar_estoque(
    p_empresa bigint,p_produto bigint,p_quantidade integer,p_operacao uuid,
    p_cliente bigint DEFAULT NULL,p_validade timestamptz DEFAULT NULL,p_obs text DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); q bigint; r bigint; idr bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso a reservas negado' USING ERRCODE='42501'; END IF;
    IF p_quantidade IS NULL OR p_quantidade<=0 OR p_operacao IS NULL
        OR (p_validade IS NOT NULL AND (NOT isfinite(p_validade) OR p_validade<=clock_timestamp())) THEN
        RAISE EXCEPTION 'Quantidade, chave ou vencimento invalido' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=p_produto AND sn_ativo FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Produto indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    IF p_cliente IS NOT NULL THEN
        PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente AND sn_ativo FOR SHARE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Cliente indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    END IF;
    SELECT coalesce((SELECT qt_fisico FROM revenda.estoque_saldo
        WHERE cd_empresa=p_empresa AND cd_produto=p_produto),0) INTO q;
    SELECT coalesce(sum(qt_reservada),0) INTO r FROM revenda.estoque_reserva
    WHERE cd_empresa=p_empresa AND cd_produto=p_produto AND dt_liberacao IS NULL
        AND (dt_validade IS NULL OR dt_validade>clock_timestamp());
    IF p_quantidade>q-r THEN RAISE EXCEPTION 'Estoque disponivel insuficiente para reserva' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.estoque_reserva(cd_empresa,cd_produto,cd_cliente,cd_operacao,qt_reservada,dt_validade,ds_observacao,cd_usuario_cadastro)
    VALUES(p_empresa,p_produto,p_cliente,p_operacao,p_quantidade,p_validade,p_obs,u) RETURNING cd_estoque_reserva INTO idr;
    RETURN idr;
END;
$$;

CREATE FUNCTION revenda.fn_liberar_reserva_estoque(p_empresa bigint,p_reserva bigint,p_motivo text)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); r revenda.estoque_reserva%ROWTYPE; prod bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso a reservas negado' USING ERRCODE='42501'; END IF;
    IF p_motivo IS NULL OR btrim(p_motivo)='' THEN RAISE EXCEPTION 'Informe o motivo da liberacao' USING ERRCODE='23514'; END IF;
    SELECT cd_produto INTO prod FROM revenda.estoque_reserva WHERE cd_empresa=p_empresa AND cd_estoque_reserva=p_reserva;
    IF NOT FOUND THEN RAISE EXCEPTION 'Reserva indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=prod FOR UPDATE;
    SELECT * INTO r FROM revenda.estoque_reserva WHERE cd_empresa=p_empresa AND cd_estoque_reserva=p_reserva FOR UPDATE;
    IF NOT FOUND OR r.dt_liberacao IS NOT NULL THEN RAISE EXCEPTION 'Reserva indisponivel ou ja liberada' USING ERRCODE='23514'; END IF;
    IF r.cd_usuario_cadastro<>u AND NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Operador libera apenas suas reservas' USING ERRCODE='42501'; END IF;
    UPDATE revenda.estoque_reserva SET dt_liberacao=clock_timestamp(),cd_usuario_liberacao=u,ds_motivo_liberacao=btrim(p_motivo)
    WHERE cd_empresa=p_empresa AND cd_estoque_reserva=p_reserva;
    RETURN p_reserva;
END;
$$;

-- Inventario finalizado de forma atomica, ADMIN. Lista JSON:
-- [{cd_produto, qt_contada, vl_custo_entrada_informado (opcional)}]
-- O saldo anterior e lido sob locks; divergencias geram movimentos, sem editar historico.
CREATE FUNCTION revenda.fn_registrar_inventario(
    p_empresa bigint,p_data date,p_itens jsonb,p_operacao uuid,p_descricao text
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); i record; n integer; v_inv bigint; v_item bigint; fis bigint; dif bigint; ultima date;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Somente ADMIN finaliza inventario' USING ERRCODE='42501'; END IF;
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data) OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_descricao IS NULL OR btrim(p_descricao)='' OR jsonb_typeof(p_itens) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Dados de inventario invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 THEN RAISE EXCEPTION 'Inventario deve conter entre 1 e 500 itens' USING ERRCODE='23514'; END IF;
    SELECT count(DISTINCT cd_produto) INTO n FROM jsonb_to_recordset(p_itens) AS x(cd_produto bigint);
    IF n<>jsonb_array_length(p_itens) THEN RAISE EXCEPTION 'Produto repetido ou nulo' USING ERRCODE='23514'; END IF;
    -- Ordem fixa de locks para inventarios e recebimentos concorrentes.
    PERFORM p.cd_produto FROM revenda.produto p WHERE p.cd_empresa=p_empresa AND p.cd_produto IN
        (SELECT cd_produto FROM jsonb_to_recordset(p_itens) AS x(cd_produto bigint))
    ORDER BY p.cd_produto FOR UPDATE;
    GET DIAGNOSTICS n=ROW_COUNT;
    IF n<>jsonb_array_length(p_itens) THEN RAISE EXCEPTION 'Produto de outra empresa ou inexistente' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.inventario(cd_empresa,cd_operacao,dt_inventario,ds_observacao,cd_usuario_cadastro)
    VALUES(p_empresa,p_operacao,p_data,btrim(p_descricao),u) RETURNING cd_inventario INTO v_inv;
    FOR i IN SELECT * FROM jsonb_to_recordset(p_itens) AS x(cd_produto bigint,qt_contada numeric,vl_custo_entrada_informado numeric)
        ORDER BY cd_produto
    LOOP
        IF i.qt_contada IS NULL OR NOT (i.qt_contada BETWEEN 0 AND 2147483647) OR i.qt_contada<>trunc(i.qt_contada)
            OR (i.vl_custo_entrada_informado IS NOT NULL AND
                (NOT (i.vl_custo_entrada_informado BETWEEN 0 AND 999999999999999999.99)
                    OR i.vl_custo_entrada_informado<>round(i.vl_custo_entrada_informado,2))) THEN
            RAISE EXCEPTION 'Quantidade contada ou custo invalido' USING ERRCODE='23514'; END IF;
        SELECT qt_fisico,dt_ultimo_movimento INTO fis,ultima FROM revenda.estoque_saldo
        WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto;
        IF NOT FOUND THEN fis:=0; ultima:=NULL; END IF;
        IF (ultima IS NOT NULL AND p_data<ultima) OR EXISTS(
            SELECT 1 FROM revenda.inventario_item ii JOIN revenda.inventario iv
                ON iv.cd_empresa=ii.cd_empresa AND iv.cd_inventario=ii.cd_inventario
            WHERE ii.cd_empresa=p_empresa AND ii.cd_produto=i.cd_produto AND iv.dt_inventario>p_data
        ) THEN RAISE EXCEPTION 'Inventario anterior ao ultimo movimento ou contagem' USING ERRCODE='23514'; END IF;
        dif:=i.qt_contada::bigint-fis;
        IF i.vl_custo_entrada_informado IS NOT NULL AND NOT (fis=0 AND dif>0) THEN
            RAISE EXCEPTION 'Custo informado somente no ganho sem saldo anterior' USING ERRCODE='23514'; END IF;
        INSERT INTO revenda.inventario_item(cd_empresa,cd_inventario,cd_produto,qt_sistema,qt_contada,vl_custo_entrada_informado)
        VALUES(p_empresa,v_inv,i.cd_produto,fis,i.qt_contada::bigint,i.vl_custo_entrada_informado)
        RETURNING cd_inventario_item INTO v_item;
        IF dif<>0 THEN
            PERFORM revenda_privado.fn_movimentar_estoque(p_empresa,i.cd_produto,
                CASE WHEN dif>0 THEN 'INVENTARIO_ENTRADA' ELSE 'INVENTARIO_SAIDA' END,
                dif,i.vl_custo_entrada_informado,p_data,gen_random_uuid(),u,p_descricao,NULL,v_item);
        END IF;
    END LOOP;
    RETURN v_inv;
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_registrar_movimento_estoque(bigint,bigint,text,bigint,date,uuid,text,numeric),
    revenda.fn_reservar_estoque(bigint,bigint,integer,uuid,bigint,timestamptz,text),
    revenda.fn_liberar_reserva_estoque(bigint,bigint,text),
    revenda.fn_registrar_inventario(bigint,date,jsonb,uuid,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_registrar_movimento_estoque(bigint,bigint,text,bigint,date,uuid,text,numeric),
    revenda.fn_reservar_estoque(bigint,bigint,integer,uuid,bigint,timestamptz,text),
    revenda.fn_liberar_reserva_estoque(bigint,bigint,text),
    revenda.fn_registrar_inventario(bigint,date,jsonb,uuid,text) TO authenticated;

-- Integracao de compra: cada item recebido possui exatamente uma entrada de estoque.
CREATE FUNCTION revenda_privado.fn_integrar_item_recebimento_006(p_empresa bigint,p_item bigint)
RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE r record;
BEGIN
    SELECT i.qt_recebida,i.vl_custo_recebido,ci.cd_produto,h.dt_recebimento,h.cd_usuario_cadastro
    INTO r FROM revenda.compra_recebimento_item i
    JOIN revenda.compra_recebimento h ON h.cd_empresa=i.cd_empresa AND h.cd_compra_recebimento=i.cd_compra_recebimento
    JOIN revenda.compra_item ci ON ci.cd_empresa=i.cd_empresa AND ci.cd_compra_item=i.cd_compra_item
    WHERE i.cd_empresa=p_empresa AND i.cd_compra_recebimento_item=p_item;
    IF NOT FOUND THEN RAISE EXCEPTION 'Item de recebimento indisponivel' USING ERRCODE='23514'; END IF;
    RETURN revenda_privado.fn_movimentar_estoque(p_empresa,r.cd_produto,'ENTRADA_COMPRA',r.qt_recebida,
        r.vl_custo_recebido,r.dt_recebimento,gen_random_uuid(),r.cd_usuario_cadastro,'Recebimento de compra',p_item,NULL);
END;
$$;
CREATE FUNCTION revenda_privado.fn_estoque_recebimento_trigger_006()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
    PERFORM revenda_privado.fn_integrar_item_recebimento_006(NEW.cd_empresa,NEW.cd_compra_recebimento_item);
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_integrar_item_recebimento_006(bigint,bigint),
    revenda_privado.fn_estoque_recebimento_trigger_006() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER trg_compra_recebimento_item_estoque AFTER INSERT ON revenda.compra_recebimento_item
    FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_estoque_recebimento_trigger_006();

-- Backfill dos recebimentos ja existentes (normalmente zero no DEV).
-- O trigger novo e a restricao unica evitam duplicacao; ordem cronologica por data.
DO $$
DECLARE r record;
BEGIN
    FOR r IN SELECT i.cd_empresa,i.cd_compra_recebimento_item
        FROM revenda.compra_recebimento_item i JOIN revenda.compra_recebimento h
            ON h.cd_empresa=i.cd_empresa AND h.cd_compra_recebimento=i.cd_compra_recebimento
        ORDER BY h.dt_recebimento,h.cd_compra_recebimento,i.cd_compra_recebimento_item
    LOOP
        PERFORM revenda_privado.fn_integrar_item_recebimento_006(r.cd_empresa,r.cd_compra_recebimento_item);
    END LOOP;
END;
$$;

-- RPC de recebimentos da 005: mesma assinatura e regras; trava produtos em ordem fixa
-- antes das insercoes. O trigger garante estoque e recebimento na mesma transacao.
CREATE OR REPLACE FUNCTION revenda.fn_registrar_recebimento_compra(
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
    PERFORM p.cd_produto FROM revenda.produto p WHERE p.cd_empresa=p_empresa AND p.cd_produto IN (
        SELECT ci.cd_produto FROM revenda.compra_item ci
        JOIN jsonb_to_recordset(p_itens) AS x(cd_compra_item bigint) ON x.cd_compra_item=ci.cd_compra_item
        WHERE ci.cd_empresa=p_empresa AND ci.cd_compra=p_compra
    ) ORDER BY p.cd_produto FOR UPDATE;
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

REVOKE ALL ON FUNCTION revenda.fn_registrar_recebimento_compra(bigint,bigint,date,jsonb,uuid,text)
    FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_registrar_recebimento_compra(bigint,bigint,date,jsonb,uuid,text) TO authenticated;

-- View publica SEM valores de custo. Acesso controlado por empresa explicitamente;
-- usa direitos do proprietario somente para somar todas as reservas e o saldo.
-- security_barrier evita filtros externos nao leaktight antes do filtro de empresa.
CREATE VIEW revenda.vw_estoque_disponivel WITH (security_barrier=true,security_invoker=false) AS
SELECT p.cd_empresa,p.cd_produto,p.nm_produto,p.sn_ativo,p.qt_estoque_minimo,
    coalesce(s.qt_fisico,0::bigint) AS qt_fisico,
    coalesce(r.qt_reservada,0::bigint) AS qt_reservada,
    coalesce(s.qt_fisico,0::bigint)-coalesce(r.qt_reservada,0::bigint) AS qt_disponivel,
    coalesce(c.qt_em_compra,0::bigint) AS qt_em_compra,
    (p.sn_ativo AND p.qt_estoque_minimo>0 AND coalesce(s.qt_fisico,0::bigint)-coalesce(r.qt_reservada,0::bigint)<=p.qt_estoque_minimo) AS sn_alerta_reposicao
FROM revenda.produto p
LEFT JOIN revenda.estoque_saldo s ON s.cd_empresa=p.cd_empresa AND s.cd_produto=p.cd_produto
LEFT JOIN (
    SELECT cd_empresa,cd_produto,sum(qt_reservada) AS qt_reservada FROM revenda.estoque_reserva
    WHERE dt_liberacao IS NULL AND (dt_validade IS NULL OR dt_validade>statement_timestamp())
    GROUP BY cd_empresa,cd_produto
) r ON r.cd_empresa=p.cd_empresa AND r.cd_produto=p.cd_produto
LEFT JOIN (
    SELECT i.cd_empresa,i.cd_produto,sum(i.qt_pendente)::bigint AS qt_em_compra
    FROM revenda.vw_compra_item_recebimento i GROUP BY i.cd_empresa,i.cd_produto
) c ON c.cd_empresa=p.cd_empresa AND c.cd_produto=p.cd_produto
WHERE revenda_privado.fn_usuario_tem_acesso(p.cd_empresa);

CREATE VIEW revenda.vw_estoque_custo WITH (security_invoker=true) AS
SELECT p.cd_empresa,p.cd_produto,p.nm_produto,p.sn_ativo,coalesce(s.qt_fisico,0::bigint) AS qt_fisico,
    coalesce(s.vl_custo_total,0::numeric) AS vl_custo_total,s.vl_custo_medio,s.dt_ultimo_movimento
FROM revenda.produto p LEFT JOIN revenda.estoque_saldo s ON s.cd_empresa=p.cd_empresa AND s.cd_produto=p.cd_produto
WHERE revenda_privado.fn_usuario_tem_perfil(p.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[]);
REVOKE ALL ON revenda.vw_estoque_disponivel,revenda.vw_estoque_custo FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.vw_estoque_disponivel,revenda.vw_estoque_custo TO authenticated;

COMMIT;
