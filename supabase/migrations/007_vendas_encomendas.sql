/*
 MINHA REVENDA - Migration 007: Vendas e encomendas
 PostgreSQL 17 / Supabase | DEV | pre-requisito: migrations 001 a 006
 Modulo comercial. Condicao de pagamento registrada; contas a receber e credito na 008.
 Somente dados ficticios ate a integracao financeira. Nenhuma despesa obrigatoria.
*/
BEGIN;

CREATE TABLE revenda.venda (
    cd_venda bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL REFERENCES revenda.empresa(cd_empresa) ON DELETE RESTRICT,
    cd_cliente bigint,
    cd_operacao uuid NOT NULL,
    dt_venda date NOT NULL CHECK (isfinite(dt_venda)),
    tp_condicao_pagamento text NOT NULL CHECK (tp_condicao_pagamento IN ('AVISTA','PARCELADO','FIADO')),
    ds_observacao text,
    vl_bruto numeric(14,2) NOT NULL CHECK (vl_bruto BETWEEN 0.01 AND 999999999999.99),
    vl_desconto_itens numeric(14,2) NOT NULL CHECK (vl_desconto_itens BETWEEN 0 AND vl_bruto),
    tp_desconto text NOT NULL CHECK (tp_desconto IN ('REAIS','PERCENTUAL')),
    vl_desconto_informado numeric(14,2) NOT NULL CHECK (vl_desconto_informado BETWEEN 0 AND 999999999999.99),
    vl_desconto numeric(14,2) NOT NULL CHECK (vl_desconto BETWEEN 0 AND vl_bruto-vl_desconto_itens),
    vl_acrescimo_financeiro numeric(14,2) NOT NULL CHECK (vl_acrescimo_financeiro BETWEEN 0 AND 999999999999.99),
    vl_liquido_produtos numeric(14,2) GENERATED ALWAYS AS (vl_bruto-vl_desconto_itens-vl_desconto) STORED,
    vl_total numeric(14,2) GENERATED ALWAYS AS (vl_bruto-vl_desconto_itens-vl_desconto+vl_acrescimo_financeiro) STORED,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT statement_timestamp(),
    dt_cancelamento timestamptz,
    cd_usuario_cancelamento uuid,
    ds_motivo_cancelamento text,
    UNIQUE(cd_empresa,cd_venda),UNIQUE(cd_empresa,cd_operacao),
    FOREIGN KEY(cd_empresa,cd_cliente) REFERENCES revenda.cliente(cd_empresa,cd_cliente) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cancelamento,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (vl_liquido_produtos>0 AND vl_total BETWEEN 0.01 AND 999999999999.99),
    CHECK (tp_condicao_pagamento='AVISTA' OR cd_cliente IS NOT NULL),
    CHECK ((dt_cancelamento IS NULL AND cd_usuario_cancelamento IS NULL AND ds_motivo_cancelamento IS NULL)
        OR (dt_cancelamento IS NOT NULL AND cd_usuario_cancelamento IS NOT NULL AND ds_motivo_cancelamento IS NOT NULL
            AND btrim(ds_motivo_cancelamento)<>''))
);

CREATE TABLE revenda.venda_item (
    cd_venda_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_venda bigint NOT NULL,
    cd_produto bigint NOT NULL,
    nr_item integer NOT NULL CHECK (nr_item>0),
    tp_atendimento text NOT NULL CHECK (tp_atendimento IN ('ESTOQUE','ENCOMENDA')),
    qt_produto integer NOT NULL CHECK (qt_produto>0),
    cd_produto_preco_referencia bigint,
    vl_preco_unitario numeric(14,2) NOT NULL CHECK (vl_preco_unitario BETWEEN 0.01 AND 999999999999.99),
    sn_preco_manual boolean NOT NULL,
    vl_bruto numeric(14,2) GENERATED ALWAYS AS (qt_produto*vl_preco_unitario) STORED,
    tp_desconto text NOT NULL CHECK (tp_desconto IN ('REAIS','PERCENTUAL')),
    vl_desconto_informado numeric(14,2) NOT NULL CHECK (vl_desconto_informado BETWEEN 0 AND 999999999999.99),
    vl_desconto_item numeric(14,2) NOT NULL CHECK (vl_desconto_item BETWEEN 0 AND vl_bruto),
    vl_desconto_global_rateado numeric(14,2) NOT NULL CHECK (vl_desconto_global_rateado BETWEEN 0 AND vl_bruto-vl_desconto_item),
    vl_liquido numeric(14,2) GENERATED ALWAYS AS
        (qt_produto*vl_preco_unitario-vl_desconto_item-vl_desconto_global_rateado) STORED,
    sn_requer_autorizacao_inicial boolean NOT NULL DEFAULT false,
    sn_custo_indefinido_inicial boolean NOT NULL DEFAULT false,
    UNIQUE(cd_empresa,cd_venda_item),UNIQUE(cd_empresa,cd_venda,cd_venda_item),UNIQUE(cd_empresa,cd_venda,nr_item),
    FOREIGN KEY(cd_empresa,cd_venda) REFERENCES revenda.venda(cd_empresa,cd_venda) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_produto) REFERENCES revenda.produto(cd_empresa,cd_produto) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_produto_preco_referencia) REFERENCES revenda.produto_preco(cd_empresa,cd_produto_preco) ON DELETE RESTRICT
);
COMMENT ON COLUMN revenda.venda_item.sn_requer_autorizacao_inicial IS
    'Alerta de custo estimado no cadastro. Autorizacao e custo efetivo sao reavaliados a cada entrega.';

CREATE TABLE revenda.venda_autorizacao (
    cd_venda_autorizacao bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_venda bigint NOT NULL,
    cd_venda_item bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    qt_entregue_anterior bigint NOT NULL CHECK (qt_entregue_anterior>=0),
    qt_autorizada integer NOT NULL CHECK (qt_autorizada>0),
    vl_receita_liquida numeric(14,2) NOT NULL CHECK (vl_receita_liquida>=0),
    vl_custo_maximo numeric(20,2) NOT NULL CHECK (vl_custo_maximo BETWEEN 0 AND 999999999999999999.99),
    ds_motivo text NOT NULL CHECK (btrim(ds_motivo)<>''),
    cd_usuario_autorizacao uuid NOT NULL,
    dt_autorizacao timestamptz NOT NULL DEFAULT statement_timestamp(),
    UNIQUE(cd_empresa,cd_venda_autorizacao),UNIQUE(cd_empresa,cd_operacao),
    UNIQUE(cd_empresa,cd_venda_item,cd_venda_autorizacao),
    FOREIGN KEY(cd_empresa,cd_venda,cd_venda_item) REFERENCES revenda.venda_item(cd_empresa,cd_venda,cd_venda_item) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_autorizacao,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT,
    CHECK (vl_custo_maximo>vl_receita_liquida)
);

CREATE TABLE revenda.venda_entrega (
    cd_venda_entrega bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_venda bigint NOT NULL,
    cd_operacao uuid NOT NULL,
    dt_entrega date NOT NULL CHECK (isfinite(dt_entrega)),
    ds_observacao text,
    cd_usuario_cadastro uuid NOT NULL,
    dt_cadastro timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE(cd_empresa,cd_venda_entrega),UNIQUE(cd_empresa,cd_venda,cd_venda_entrega),
    UNIQUE(cd_empresa,cd_operacao),
    FOREIGN KEY(cd_empresa,cd_venda) REFERENCES revenda.venda(cd_empresa,cd_venda) ON DELETE RESTRICT,
    FOREIGN KEY(cd_usuario_cadastro,cd_empresa) REFERENCES revenda.usuario_empresa(cd_usuario,cd_empresa) ON DELETE RESTRICT
);

CREATE TABLE revenda.venda_entrega_item (
    cd_venda_entrega_item bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL,
    cd_venda bigint NOT NULL,
    cd_venda_entrega bigint NOT NULL,
    cd_venda_item bigint NOT NULL,
    qt_entregue integer NOT NULL CHECK (qt_entregue>0),
    vl_receita_liquida numeric(14,2) NOT NULL CHECK (vl_receita_liquida BETWEEN 0 AND 999999999999.99),
    cd_venda_autorizacao bigint,
    UNIQUE(cd_empresa,cd_venda_entrega_item),
    UNIQUE(cd_empresa,cd_venda_entrega,cd_venda_item),
    UNIQUE(cd_empresa,cd_venda_autorizacao),
    FOREIGN KEY(cd_empresa,cd_venda,cd_venda_entrega) REFERENCES revenda.venda_entrega(cd_empresa,cd_venda,cd_venda_entrega) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_venda,cd_venda_item) REFERENCES revenda.venda_item(cd_empresa,cd_venda,cd_venda_item) ON DELETE RESTRICT,
    FOREIGN KEY(cd_empresa,cd_venda_item,cd_venda_autorizacao) REFERENCES revenda.venda_autorizacao(cd_empresa,cd_venda_item,cd_venda_autorizacao) ON DELETE RESTRICT
);
CREATE INDEX idx_venda_cliente ON revenda.venda(cd_empresa,cd_cliente,dt_venda);
CREATE INDEX idx_venda_item_produto ON revenda.venda_item(cd_empresa,cd_produto);
CREATE INDEX idx_venda_autorizacao_item ON revenda.venda_autorizacao(cd_empresa,cd_venda_item);
CREATE INDEX idx_venda_entrega_venda ON revenda.venda_entrega(cd_empresa,cd_venda);
CREATE INDEX idx_venda_entrega_item_item ON revenda.venda_entrega_item(cd_empresa,cd_venda_item);

-- Vinculo de reserva com a venda. Uma reserva aberta por item; entrega parcial
-- libera a anterior e cria o saldo remanescente, preservando o historico.
ALTER TABLE revenda.estoque_reserva ADD COLUMN cd_venda_item bigint;
ALTER TABLE revenda.estoque_reserva ADD CONSTRAINT fk_estoque_reserva_venda_item
    FOREIGN KEY(cd_empresa,cd_venda_item) REFERENCES revenda.venda_item(cd_empresa,cd_venda_item) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_estoque_reserva_venda_validade CHECK (cd_venda_item IS NULL OR dt_validade IS NULL);
CREATE UNIQUE INDEX uk_estoque_reserva_venda_ativa ON revenda.estoque_reserva(cd_empresa,cd_venda_item)
    WHERE cd_venda_item IS NOT NULL AND dt_liberacao IS NULL;
ALTER POLICY pol_estoque_reserva_select ON revenda.estoque_reserva USING (
    revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['ADMIN','CONSULTA']::text[])
    OR (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['OPERADOR']::text[])
        AND (cd_usuario_cadastro=(SELECT auth.uid()) OR cd_venda_item IS NOT NULL))
);

-- Amplia livro de estoque da 006 sem modificar dados historicos.
DO $$
DECLARE c record; n integer:=0;
BEGIN
    FOR c IN SELECT conname,pg_get_constraintdef(oid) AS definicao FROM pg_constraint
        WHERE conrelid='revenda.estoque_movimento'::regclass AND contype='c'
    LOOP
        IF c.definicao LIKE '%SALDO_INICIAL%' AND c.definicao LIKE '%ENTRADA_COMPRA%' AND c.definicao LIKE '%INVENTARIO_SAIDA%' THEN
            EXECUTE format('ALTER TABLE revenda.estoque_movimento DROP CONSTRAINT %I',c.conname);
            n:=n+1;
        END IF;
    END LOOP;
    IF n<>2 THEN RAISE EXCEPTION 'Estrutura do estoque inesperada: % restricoes encontradas (esperado 2)',n; END IF;
END;
$$;
ALTER TABLE revenda.estoque_movimento ADD COLUMN cd_venda_entrega_item bigint,
    ADD CONSTRAINT fk_estoque_movimento_venda_entrega_item FOREIGN KEY(cd_empresa,cd_venda_entrega_item)
        REFERENCES revenda.venda_entrega_item(cd_empresa,cd_venda_entrega_item) ON DELETE RESTRICT,
    ADD CONSTRAINT uk_estoque_movimento_venda_entrega_item UNIQUE(cd_empresa,cd_venda_entrega_item),
    ADD CONSTRAINT ck_estoque_movimento_origem_venda CHECK ((tp_movimento='SAIDA_VENDA')=(cd_venda_entrega_item IS NOT NULL)),
    ADD CONSTRAINT ck_estoque_movimento_tipo_007 CHECK (tp_movimento IN
        ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA','AJUSTE_SAIDA',
         'PERDA','AVARIA','EXTRAVIO','BRINDE','INVENTARIO_ENTRADA','INVENTARIO_SAIDA','SAIDA_VENDA')),
    ADD CONSTRAINT ck_estoque_movimento_sinal_007 CHECK (
        (tp_movimento IN ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA','INVENTARIO_ENTRADA')
            AND qt_movimento>0 AND vl_custo_movimento>=0)
        OR (tp_movimento IN ('AJUSTE_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE','INVENTARIO_SAIDA','SAIDA_VENDA')
            AND qt_movimento<0 AND vl_custo_movimento<=0)
    );

-- Nenhuma escrita direta do aplicativo; autorizacoes com valores de custo restritas.
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['venda','venda_item','venda_autorizacao','venda_entrega','venda_entrega_item']
    LOOP
        EXECUTE format('ALTER TABLE revenda.%I ENABLE ROW LEVEL SECURITY',t);
        EXECUTE format('REVOKE ALL ON TABLE revenda.%I FROM PUBLIC,anon,authenticated,service_role',t);
        EXECUTE format('GRANT SELECT ON TABLE revenda.%I TO authenticated',t);
        IF t='venda_autorizacao' THEN
            EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY[''ADMIN'',''CONSULTA'']::text[]))','pol_'||t||'_select',t);
        ELSE
            EXECUTE format('CREATE POLICY %I ON revenda.%I FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_acesso(cd_empresa))','pol_'||t||'_select',t);
        END IF;
    END LOOP;
END;
$$;

CREATE FUNCTION revenda_privado.fn_venda_proteger_historico()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
    IF TG_OP='UPDATE' AND TG_TABLE_NAME='venda' THEN
        IF OLD.dt_cancelamento IS NULL AND NEW.dt_cancelamento IS NOT NULL
            AND (to_jsonb(NEW)-'dt_cancelamento'-'cd_usuario_cancelamento'-'ds_motivo_cancelamento'-'vl_total'-'vl_liquido_produtos')
                =(to_jsonb(OLD)-'dt_cancelamento'-'cd_usuario_cancelamento'-'ds_motivo_cancelamento'-'vl_total'-'vl_liquido_produtos')
            THEN RETURN NEW; END IF;
    END IF;
    RAISE EXCEPTION 'Historico de venda imutavel' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_venda_proteger_historico() FROM PUBLIC,anon,authenticated,service_role;
DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['venda','venda_item','venda_autorizacao','venda_entrega','venda_entrega_item']
    LOOP
        EXECUTE format('CREATE TRIGGER %I AFTER UPDATE OR DELETE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_venda_proteger_historico()','trg_'||t||'_historico',t);
    END LOOP;
END;
$$;

-- Motor de estoque 007: reaproveita integralmente as regras da 006 e inclui origem de venda.
CREATE FUNCTION revenda_privado.fn_movimentar_estoque_007(
    p_empresa bigint,p_produto bigint,p_tipo text,p_qt bigint,p_custo_entrada numeric,
    p_data date,p_operacao uuid,p_usuario uuid,p_descricao text,
    p_recebimento_item bigint DEFAULT NULL,p_inventario_item bigint DEFAULT NULL,p_venda_entrega_item bigint DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE
    s revenda.estoque_saldo%ROWTYPE; reservado bigint; qnovo bigint;
    custo numeric; vnovo numeric; mov bigint;
BEGIN
    IF p_tipo IS NULL OR p_tipo NOT IN ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA',
            'AJUSTE_SAIDA','PERDA','AVARIA','EXTRAVIO','BRINDE','INVENTARIO_ENTRADA','INVENTARIO_SAIDA','SAIDA_VENDA')
        OR p_qt IS NULL OR p_qt=0 OR p_qt NOT BETWEEN -2147483647 AND 2147483647
        OR p_data IS NULL OR NOT isfinite(p_data) OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_operacao IS NULL OR p_usuario IS NULL OR p_descricao IS NULL OR btrim(p_descricao)='' THEN
        RAISE EXCEPTION 'Dados do movimento de estoque invalidos' USING ERRCODE='23514'; END IF;
    IF ((p_tipo IN ('SALDO_INICIAL','ENTRADA_COMPRA','BONIFICACAO','AJUSTE_ENTRADA','INVENTARIO_ENTRADA'))<>(p_qt>0))
        OR ((p_tipo='ENTRADA_COMPRA')<>(p_recebimento_item IS NOT NULL))
        OR ((p_tipo IN ('INVENTARIO_ENTRADA','INVENTARIO_SAIDA'))<>(p_inventario_item IS NOT NULL))
        OR ((p_tipo='SAIDA_VENDA')<>(p_venda_entrega_item IS NOT NULL)) THEN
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
        qt_saldo_anterior,qt_saldo_posterior,vl_custo_anterior,vl_custo_posterior,cd_compra_recebimento_item,cd_inventario_item,cd_venda_entrega_item,
        dt_movimento,ds_movimento,cd_usuario_cadastro)
    VALUES(p_empresa,p_produto,p_operacao,p_tipo,p_qt,custo,s.qt_fisico,qnovo,s.vl_custo_total,vnovo,
        p_recebimento_item,p_inventario_item,p_venda_entrega_item,p_data,btrim(p_descricao),p_usuario)
    RETURNING cd_estoque_movimento INTO mov;
    UPDATE revenda.estoque_saldo SET qt_fisico=qnovo,vl_custo_total=vnovo,
        dt_ultimo_movimento=p_data,dt_alteracao=clock_timestamp()
    WHERE cd_empresa=p_empresa AND cd_produto=p_produto;
    RETURN mov;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_movimentar_estoque_007(bigint,bigint,text,bigint,numeric,date,uuid,uuid,text,bigint,bigint,bigint)
    FROM PUBLIC,anon,authenticated,service_role;
-- Preserva assinatura original usada pelos recebimentos, ajustes e inventarios.
CREATE OR REPLACE FUNCTION revenda_privado.fn_movimentar_estoque(
    p_empresa bigint,p_produto bigint,p_tipo text,p_qt bigint,p_custo_entrada numeric,
    p_data date,p_operacao uuid,p_usuario uuid,p_descricao text,
    p_recebimento_item bigint DEFAULT NULL,p_inventario_item bigint DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
    RETURN revenda_privado.fn_movimentar_estoque_007(p_empresa,p_produto,p_tipo,p_qt,p_custo_entrada,
        p_data,p_operacao,p_usuario,p_descricao,p_recebimento_item,p_inventario_item,NULL);
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_movimentar_estoque(bigint,bigint,text,bigint,numeric,date,uuid,uuid,text,bigint,bigint)
    FROM PUBLIC,anon,authenticated,service_role;

-- Reserva vinculada a venda nao pode ser liberada pela API de reserva manual.
CREATE OR REPLACE FUNCTION revenda.fn_liberar_reserva_estoque(p_empresa bigint,p_reserva bigint,p_motivo text)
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
    IF r.cd_venda_item IS NOT NULL THEN RAISE EXCEPTION 'Reserva de venda: utilize entrega ou cancelamento' USING ERRCODE='23514'; END IF;
    IF r.cd_usuario_cadastro<>u AND NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
        RAISE EXCEPTION 'Operador libera apenas suas reservas' USING ERRCODE='42501'; END IF;
    UPDATE revenda.estoque_reserva SET dt_liberacao=clock_timestamp(),cd_usuario_liberacao=u,ds_motivo_liberacao=btrim(p_motivo)
    WHERE cd_empresa=p_empresa AND cd_estoque_reserva=p_reserva;
    RETURN p_reserva;
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_liberar_reserva_estoque(bigint,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_liberar_reserva_estoque(bigint,bigint,text) TO authenticated;

-- Adiciona quantidade a reserva de uma venda, sob lock da venda e do produto.
CREATE FUNCTION revenda_privado.fn_adicionar_reserva_venda_007(
    p_empresa bigint,p_venda_item bigint,p_qt integer,p_usuario uuid
) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE i revenda.venda_item%ROWTYPE; v revenda.venda%ROWTYPE; r revenda.estoque_reserva%ROWTYPE;
    fis bigint; res bigint; entregue bigint; atual bigint:=0; nova bigint;
BEGIN
    IF p_qt IS NULL OR p_qt<=0 THEN RAISE EXCEPTION 'Quantidade de reserva invalida' USING ERRCODE='23514'; END IF;
    SELECT * INTO i FROM revenda.venda_item WHERE cd_empresa=p_empresa AND cd_venda_item=p_venda_item;
    IF NOT FOUND THEN RAISE EXCEPTION 'Item indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    SELECT * INTO v FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=i.cd_venda FOR UPDATE;
    IF NOT FOUND OR v.dt_cancelamento IS NOT NULL THEN RAISE EXCEPTION 'Venda indisponivel ou cancelada' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto AND sn_ativo FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Produto indisponivel' USING ERRCODE='23514'; END IF;
    SELECT coalesce(sum(qt_entregue),0) INTO entregue FROM revenda.venda_entrega_item
        WHERE cd_empresa=p_empresa AND cd_venda_item=p_venda_item;
    SELECT * INTO r FROM revenda.estoque_reserva WHERE cd_empresa=p_empresa AND cd_venda_item=p_venda_item AND dt_liberacao IS NULL FOR UPDATE;
    IF FOUND THEN atual:=r.qt_reservada; END IF;
    IF atual+p_qt>i.qt_produto-entregue THEN RAISE EXCEPTION 'Reserva superior ao pendente do item' USING ERRCODE='23514'; END IF;
    SELECT coalesce((SELECT qt_fisico FROM revenda.estoque_saldo WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto),0) INTO fis;
    SELECT coalesce(sum(qt_reservada),0) INTO res FROM revenda.estoque_reserva
        WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto AND dt_liberacao IS NULL
          AND (dt_validade IS NULL OR dt_validade>clock_timestamp());
    IF p_qt>fis-res THEN RAISE EXCEPTION 'Estoque disponivel insuficiente para reserva' USING ERRCODE='23514'; END IF;
    IF atual>0 THEN
        UPDATE revenda.estoque_reserva SET dt_liberacao=clock_timestamp(),cd_usuario_liberacao=p_usuario,
            ds_motivo_liberacao='Ampliacao da reserva da venda'
        WHERE cd_empresa=p_empresa AND cd_estoque_reserva=r.cd_estoque_reserva;
    END IF;
    INSERT INTO revenda.estoque_reserva(cd_empresa,cd_produto,cd_cliente,cd_operacao,qt_reservada,ds_observacao,cd_usuario_cadastro,cd_venda_item)
    VALUES(p_empresa,i.cd_produto,v.cd_cliente,gen_random_uuid(),(atual+p_qt)::integer,'Reserva da venda',p_usuario,p_venda_item)
    RETURNING cd_estoque_reserva INTO nova;
    RETURN nova;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_adicionar_reserva_venda_007(bigint,bigint,integer,uuid) FROM PUBLIC,anon,authenticated,service_role;

-- JSON itens: cd_produto, qt_produto, tp_atendimento, vl_preco_unitario (opcional),
-- tp_desconto (REAIS/PERCENTUAL, opcional), vl_desconto (opcional).
-- Sem preco informado, usa preco vigente (promocional tem prioridade).
-- Entrada por encomenda nao reserva fisicamente ate haver estoque.
CREATE FUNCTION revenda.fn_registrar_venda(
    p_empresa bigint,p_cliente bigint,p_data date,p_condicao text,p_itens jsonb,p_operacao uuid,
    p_tp_desconto text DEFAULT 'REAIS',p_desconto numeric DEFAULT 0,p_acrescimo numeric DEFAULT 0,p_obs text DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); i record; cfg record; n integer; prec numeric; ref bigint; tipo text; dia date;
    b numeric:=0; d_itens numeric:=0; d_global numeric; base numeric; total numeric;
    bruto numeric; d_item numeric; liq numeric; acum numeric:=0; ant_desc numeric:=0; d_rateio numeric;
    dados jsonb:='[]'::jsonb; v bigint; vi bigint; fis bigint; custo numeric; alerta boolean; indef boolean;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false)
        THEN RAISE EXCEPTION 'Acesso a vendas negado' USING ERRCODE='42501'; END IF;
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date
        OR p_condicao IS NULL OR p_condicao NOT IN ('AVISTA','PARCELADO','FIADO')
        OR p_tp_desconto IS NULL OR p_tp_desconto NOT IN ('REAIS','PERCENTUAL')
        OR NOT revenda_privado.fn_valor_monetario_005(p_desconto)
        OR NOT revenda_privado.fn_valor_monetario_005(p_acrescimo)
        OR jsonb_typeof(p_itens) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Dados de venda invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 THEN RAISE EXCEPTION 'Informe de 1 a 500 itens' USING ERRCODE='23514'; END IF;
    IF p_condicao<>'AVISTA' AND p_cliente IS NULL THEN RAISE EXCEPTION 'Cliente obrigatorio em venda a prazo' USING ERRCODE='23514'; END IF;
    IF p_cliente IS NOT NULL THEN
        PERFORM 1 FROM revenda.cliente WHERE cd_empresa=p_empresa AND cd_cliente=p_cliente AND sn_ativo FOR SHARE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Cliente indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
    END IF;
    SELECT sn_permite_encomenda,sn_permite_fiado INTO cfg FROM revenda.configuracao WHERE cd_empresa=p_empresa FOR SHARE;
    IF NOT FOUND OR (p_condicao='FIADO' AND NOT cfg.sn_permite_fiado) THEN
        RAISE EXCEPTION 'Condicao de pagamento nao permitida' USING ERRCODE='23514'; END IF;
    -- Lock fixo de produtos (lista pode repetir produto para estoque e encomenda).
    PERFORM p.cd_produto FROM revenda.produto p WHERE p.cd_empresa=p_empresa AND p.sn_ativo AND p.cd_produto IN
        (SELECT cd_produto FROM jsonb_to_recordset(p_itens) AS x(cd_produto bigint)) ORDER BY p.cd_produto FOR UPDATE;
    FOR i IN SELECT x.*,a.ord FROM jsonb_array_elements(p_itens) WITH ORDINALITY a(j,ord)
        CROSS JOIN LATERAL jsonb_to_record(a.j) AS x(cd_produto bigint,qt_produto numeric,tp_atendimento text,
            vl_preco_unitario numeric,tp_desconto text,vl_desconto numeric) ORDER BY a.ord
    LOOP
        IF i.qt_produto IS NULL OR NOT (i.qt_produto BETWEEN 1 AND 2147483647) OR i.qt_produto<>trunc(i.qt_produto)
            OR i.tp_atendimento IS NULL OR i.tp_atendimento NOT IN ('ESTOQUE','ENCOMENDA') THEN
            RAISE EXCEPTION 'Quantidade inteira ou atendimento invalido' USING ERRCODE='23514'; END IF;
        IF NOT EXISTS(SELECT 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto AND sn_ativo)
            THEN RAISE EXCEPTION 'Produto indisponivel nesta empresa' USING ERRCODE='23514'; END IF;
        IF i.tp_atendimento='ENCOMENDA' AND (p_cliente IS NULL OR NOT cfg.sn_permite_encomenda
            OR NOT EXISTS(SELECT 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto AND sn_permite_encomenda)) THEN
            RAISE EXCEPTION 'Encomenda exige cliente e permissao da empresa/produto' USING ERRCODE='23514'; END IF;
        SELECT cd_produto_preco,vl_preco_vigente INTO ref,prec FROM revenda.vw_produto_preco_vigente
            WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto;
        prec:=coalesce(i.vl_preco_unitario,prec);
        IF NOT revenda_privado.fn_valor_monetario_005(prec) OR prec<=0 THEN
            RAISE EXCEPTION 'Preco de venda invalido ou nao cadastrado' USING ERRCODE='23514'; END IF;
        tipo:=coalesce(i.tp_desconto,'REAIS');
        IF tipo NOT IN ('REAIS','PERCENTUAL') OR NOT revenda_privado.fn_valor_monetario_005(coalesce(i.vl_desconto,0)) THEN
            RAISE EXCEPTION 'Desconto do item invalido' USING ERRCODE='23514'; END IF;
        bruto:=prec*i.qt_produto;
        IF NOT revenda_privado.fn_valor_monetario_005(bruto) THEN RAISE EXCEPTION 'Valor bruto do item invalido' USING ERRCODE='23514'; END IF;
        IF (tipo='PERCENTUAL' AND coalesce(i.vl_desconto,0)>100) OR (tipo='REAIS' AND coalesce(i.vl_desconto,0)>bruto) THEN
            RAISE EXCEPTION 'Desconto do item superior ao permitido' USING ERRCODE='23514'; END IF;
        d_item:=CASE WHEN tipo='PERCENTUAL' THEN round(bruto*coalesce(i.vl_desconto,0)/100,2) ELSE coalesce(i.vl_desconto,0) END;
        b:=b+bruto; d_itens:=d_itens+d_item;
        dados:=dados||jsonb_build_array(jsonb_build_object('cd_produto',i.cd_produto,'qt_produto',i.qt_produto::integer,
            'tp_atendimento',i.tp_atendimento,'vl_preco_unitario',prec,'cd_preco',ref,
            'sn_manual',i.vl_preco_unitario IS NOT NULL,'tp_desconto',tipo,'vl_desconto_informado',coalesce(i.vl_desconto,0),
            'vl_bruto',bruto,'vl_desconto_item',d_item,'nr_item',i.ord));
    END LOOP;
    base:=b-d_itens;
    IF NOT revenda_privado.fn_valor_monetario_005(b) OR base<=0
        OR (p_tp_desconto='PERCENTUAL' AND p_desconto>100)
        OR (p_tp_desconto='REAIS' AND p_desconto>base) THEN
        RAISE EXCEPTION 'Total bruto ou desconto de venda invalido' USING ERRCODE='23514'; END IF;
    d_global:=CASE WHEN p_tp_desconto='PERCENTUAL' THEN round(base*p_desconto/100,2) ELSE p_desconto END;
    total:=base-d_global+p_acrescimo;
    IF base-d_global<=0 OR NOT revenda_privado.fn_valor_monetario_005(total) THEN
        RAISE EXCEPTION 'Venda deve ter valor liquido positivo' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.venda(cd_empresa,cd_cliente,cd_operacao,dt_venda,tp_condicao_pagamento,ds_observacao,
        vl_bruto,vl_desconto_itens,tp_desconto,vl_desconto_informado,vl_desconto,vl_acrescimo_financeiro,cd_usuario_cadastro)
    VALUES(p_empresa,p_cliente,p_operacao,p_data,p_condicao,p_obs,b,d_itens,p_tp_desconto,p_desconto,d_global,p_acrescimo,u)
    RETURNING cd_venda INTO v;
    FOR i IN SELECT * FROM jsonb_to_recordset(dados) AS x(cd_produto bigint,qt_produto integer,tp_atendimento text,
        vl_preco_unitario numeric,cd_preco bigint,sn_manual boolean,tp_desconto text,vl_desconto_informado numeric,
        vl_bruto numeric,vl_desconto_item numeric,nr_item integer) ORDER BY nr_item
    LOOP
        acum:=acum+i.vl_bruto-i.vl_desconto_item;
        d_rateio:=round(d_global*acum/base,2)-ant_desc; ant_desc:=ant_desc+d_rateio;
        liq:=i.vl_bruto-i.vl_desconto_item-d_rateio;
        SELECT qt_fisico,vl_custo_total INTO fis,custo FROM revenda.estoque_saldo WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto;
        indef:=NOT FOUND OR coalesce(fis,0)=0;
        alerta:=false;
        IF NOT indef THEN alerta:=liq<round(custo*i.qt_produto/fis,2); END IF;
        INSERT INTO revenda.venda_item(cd_empresa,cd_venda,cd_produto,nr_item,tp_atendimento,qt_produto,
            cd_produto_preco_referencia,vl_preco_unitario,sn_preco_manual,tp_desconto,vl_desconto_informado,
            vl_desconto_item,vl_desconto_global_rateado,sn_requer_autorizacao_inicial,sn_custo_indefinido_inicial)
        VALUES(p_empresa,v,i.cd_produto,i.nr_item,i.tp_atendimento,i.qt_produto,i.cd_preco,i.vl_preco_unitario,
            i.sn_manual,i.tp_desconto,i.vl_desconto_informado,i.vl_desconto_item,d_rateio,alerta,indef)
        RETURNING cd_venda_item INTO vi;
        IF i.tp_atendimento='ESTOQUE' THEN PERFORM revenda_privado.fn_adicionar_reserva_venda_007(p_empresa,vi,i.qt_produto,u); END IF;
    END LOOP;
    RETURN v;
END;
$$;

CREATE FUNCTION revenda.fn_reservar_item_venda(p_empresa bigint,p_venda_item bigint,p_quantidade integer)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid();
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false)
        THEN RAISE EXCEPTION 'Acesso a reservas de venda negado' USING ERRCODE='42501'; END IF;
    RETURN revenda_privado.fn_adicionar_reserva_venda_007(p_empresa,p_venda_item,p_quantidade,u);
END;
$$;

-- Autorizacao especifica de uma entrega abaixo do custo. ADM autoriza quantidade,
-- receita liquida e teto de custo da proxima entrega; se custo subir, reautoriza.
CREATE FUNCTION revenda.fn_autorizar_item_venda(p_empresa bigint,p_venda_item bigint,p_quantidade integer,p_operacao uuid,p_motivo text)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); i revenda.venda_item%ROWTYPE; v revenda.venda%ROWTYPE;
    anterior bigint; fis bigint; custo numeric; receita numeric; aut bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false)
        THEN RAISE EXCEPTION 'Somente ADMIN autoriza venda abaixo do custo' USING ERRCODE='42501'; END IF;
    IF p_quantidade IS NULL OR p_quantidade<=0 OR p_operacao IS NULL OR p_motivo IS NULL OR btrim(p_motivo)='' THEN
        RAISE EXCEPTION 'Dados da autorizacao invalidos' USING ERRCODE='23514'; END IF;
    SELECT * INTO i FROM revenda.venda_item WHERE cd_empresa=p_empresa AND cd_venda_item=p_venda_item;
    IF NOT FOUND THEN RAISE EXCEPTION 'Item indisponivel' USING ERRCODE='23514'; END IF;
    SELECT * INTO v FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=i.cd_venda FOR UPDATE;
    IF NOT FOUND OR v.dt_cancelamento IS NOT NULL THEN RAISE EXCEPTION 'Venda indisponivel' USING ERRCODE='23514'; END IF;
    PERFORM 1 FROM revenda.produto WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto FOR UPDATE;
    SELECT coalesce(sum(qt_entregue),0) INTO anterior FROM revenda.venda_entrega_item
        WHERE cd_empresa=p_empresa AND cd_venda_item=p_venda_item;
    SELECT qt_fisico,vl_custo_total INTO fis,custo FROM revenda.estoque_saldo WHERE cd_empresa=p_empresa AND cd_produto=i.cd_produto;
    IF NOT FOUND OR fis<p_quantidade OR anterior+p_quantidade>i.qt_produto THEN
        RAISE EXCEPTION 'Quantidade indisponivel para avaliar custo' USING ERRCODE='23514'; END IF;
    receita:=round(i.vl_liquido*(anterior+p_quantidade)/i.qt_produto,2)-round(i.vl_liquido*anterior/i.qt_produto,2);
    custo:=round(custo*p_quantidade/fis,2);
    IF custo<=receita THEN RAISE EXCEPTION 'Entrega nao necessita autorizacao por custo' USING ERRCODE='23514'; END IF;
    INSERT INTO revenda.venda_autorizacao(cd_empresa,cd_venda,cd_venda_item,cd_operacao,qt_entregue_anterior,qt_autorizada,
        vl_receita_liquida,vl_custo_maximo,ds_motivo,cd_usuario_autorizacao)
    VALUES(p_empresa,i.cd_venda,p_venda_item,p_operacao,anterior,p_quantidade,receita,custo,btrim(p_motivo),u)
    RETURNING cd_venda_autorizacao INTO aut;
    RETURN aut;
END;
$$;

-- JSON itens: [{cd_venda_item,qt_entregue,cd_venda_autorizacao (opcional)}].
-- Entrega, consumo da reserva e baixa do estoque na mesma transacao.
CREATE FUNCTION revenda.fn_registrar_entrega_venda(
    p_empresa bigint,p_venda bigint,p_data date,p_itens jsonb,p_operacao uuid,p_obs text DEFAULT NULL
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); v revenda.venda%ROWTYPE; i record; vi revenda.venda_item%ROWTYPE;
    r revenda.estoque_reserva%ROWTYPE; au revenda.venda_autorizacao%ROWTYPE;
    n integer; ent bigint; ei bigint; anterior bigint; fis bigint; custo numeric; receita numeric; resta bigint; aut bigint;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','OPERADOR']::text[]),false)
        THEN RAISE EXCEPTION 'Acesso a entregas negado' USING ERRCODE='42501'; END IF;
    IF p_operacao IS NULL OR p_data IS NULL OR NOT isfinite(p_data)
        OR p_data>(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date OR jsonb_typeof(p_itens) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Dados de entrega invalidos' USING ERRCODE='23514'; END IF;
    IF jsonb_array_length(p_itens) NOT BETWEEN 1 AND 500 THEN RAISE EXCEPTION 'Informe itens entregues' USING ERRCODE='23514'; END IF;
    SELECT count(DISTINCT cd_venda_item) INTO n FROM jsonb_to_recordset(p_itens) AS x(cd_venda_item bigint);
    IF n<>jsonb_array_length(p_itens) THEN RAISE EXCEPTION 'Item repetido ou nulo' USING ERRCODE='23514'; END IF;
    SELECT * INTO v FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda FOR UPDATE;
    IF NOT FOUND OR v.dt_cancelamento IS NOT NULL OR p_data<v.dt_venda THEN
        RAISE EXCEPTION 'Venda indisponivel ou data invalida' USING ERRCODE='23514'; END IF;
    IF EXISTS(SELECT 1 FROM revenda.venda_entrega WHERE cd_empresa=p_empresa AND cd_venda=p_venda AND dt_entrega>p_data) THEN
        RAISE EXCEPTION 'Entrega anterior a outra ja registrada' USING ERRCODE='23514'; END IF;
    PERFORM p.cd_produto FROM revenda.produto p WHERE p.cd_empresa=p_empresa AND p.cd_produto IN
        (SELECT j.cd_produto FROM revenda.venda_item j JOIN jsonb_to_recordset(p_itens) AS x(cd_venda_item bigint)
            ON x.cd_venda_item=j.cd_venda_item WHERE j.cd_empresa=p_empresa AND j.cd_venda=p_venda)
        ORDER BY p.cd_produto FOR UPDATE;
    INSERT INTO revenda.venda_entrega(cd_empresa,cd_venda,cd_operacao,dt_entrega,ds_observacao,cd_usuario_cadastro)
    VALUES(p_empresa,p_venda,p_operacao,p_data,p_obs,u) RETURNING cd_venda_entrega INTO ent;
    FOR i IN SELECT * FROM jsonb_to_recordset(p_itens) AS x(cd_venda_item bigint,qt_entregue numeric,cd_venda_autorizacao bigint)
        ORDER BY cd_venda_item
    LOOP
        IF i.qt_entregue IS NULL OR NOT (i.qt_entregue BETWEEN 1 AND 2147483647) OR i.qt_entregue<>trunc(i.qt_entregue) THEN
            RAISE EXCEPTION 'Quantidade entregue invalida' USING ERRCODE='23514'; END IF;
        SELECT * INTO vi FROM revenda.venda_item WHERE cd_empresa=p_empresa AND cd_venda=p_venda AND cd_venda_item=i.cd_venda_item;
        IF NOT FOUND THEN RAISE EXCEPTION 'Item nao pertence a venda' USING ERRCODE='23514'; END IF;
        SELECT coalesce(sum(qt_entregue),0) INTO anterior FROM revenda.venda_entrega_item
            WHERE cd_empresa=p_empresa AND cd_venda_item=vi.cd_venda_item;
        IF anterior+i.qt_entregue>vi.qt_produto THEN RAISE EXCEPTION 'Entrega superior ao pendente' USING ERRCODE='23514'; END IF;
        SELECT qt_fisico,vl_custo_total INTO fis,custo FROM revenda.estoque_saldo WHERE cd_empresa=p_empresa AND cd_produto=vi.cd_produto;
        IF NOT FOUND OR fis<i.qt_entregue THEN RAISE EXCEPTION 'Estoque fisico insuficiente para entrega' USING ERRCODE='23514'; END IF;
        receita:=round(vi.vl_liquido*(anterior+i.qt_entregue)/vi.qt_produto,2)-round(vi.vl_liquido*anterior/vi.qt_produto,2);
        custo:=round(custo*i.qt_entregue/fis,2);
        aut:=NULL;
        IF custo>receita THEN
            SELECT * INTO au FROM revenda.venda_autorizacao WHERE cd_empresa=p_empresa
                AND cd_venda_item=vi.cd_venda_item AND cd_venda_autorizacao=i.cd_venda_autorizacao;
            IF NOT FOUND OR au.qt_entregue_anterior<>anterior OR au.qt_autorizada<>i.qt_entregue
                OR au.vl_receita_liquida<>receita OR au.vl_custo_maximo<custo
                OR EXISTS(SELECT 1 FROM revenda.venda_entrega_item WHERE cd_empresa=p_empresa AND cd_venda_autorizacao=au.cd_venda_autorizacao) THEN
                RAISE EXCEPTION 'Venda abaixo do custo exige autorizacao ADMIN valida para esta entrega' USING ERRCODE='23514'; END IF;
            aut:=au.cd_venda_autorizacao;
        END IF;

        -- Consome a reserva do proprio item primeiro; demais reservas permanecem protegidas.
        SELECT * INTO r FROM revenda.estoque_reserva WHERE cd_empresa=p_empresa AND cd_venda_item=vi.cd_venda_item AND dt_liberacao IS NULL FOR UPDATE;
        IF FOUND THEN
            resta:=greatest(r.qt_reservada-i.qt_entregue,0)::bigint;
            UPDATE revenda.estoque_reserva SET dt_liberacao=clock_timestamp(),cd_usuario_liberacao=u,
                ds_motivo_liberacao='Consumo por entrega da venda' WHERE cd_empresa=p_empresa AND cd_estoque_reserva=r.cd_estoque_reserva;
            IF resta>0 THEN
                INSERT INTO revenda.estoque_reserva(cd_empresa,cd_produto,cd_cliente,cd_operacao,qt_reservada,ds_observacao,cd_usuario_cadastro,cd_venda_item)
                VALUES(p_empresa,vi.cd_produto,v.cd_cliente,gen_random_uuid(),resta::integer,'Saldo da reserva da venda',u,vi.cd_venda_item);
            END IF;
        END IF;
        INSERT INTO revenda.venda_entrega_item(cd_empresa,cd_venda,cd_venda_entrega,cd_venda_item,qt_entregue,vl_receita_liquida,cd_venda_autorizacao)
        VALUES(p_empresa,p_venda,ent,vi.cd_venda_item,i.qt_entregue::integer,receita,aut)
        RETURNING cd_venda_entrega_item INTO ei;
        PERFORM revenda_privado.fn_movimentar_estoque_007(p_empresa,vi.cd_produto,'SAIDA_VENDA',-i.qt_entregue::bigint,NULL,
            p_data,gen_random_uuid(),u,'Entrega da venda',NULL,NULL,ei);
    END LOOP;
    RETURN ent;
END;
$$;

-- Somente ADMIN cancela venda sem entrega. Modulo financeiro futuro impedira cancelamento com recebimentos ativos.
CREATE FUNCTION revenda.fn_cancelar_venda(p_empresa bigint,p_venda bigint,p_motivo text)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); v revenda.venda%ROWTYPE;
BEGIN
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false)
        THEN RAISE EXCEPTION 'Somente ADMIN cancela venda' USING ERRCODE='42501'; END IF;
    IF p_motivo IS NULL OR btrim(p_motivo)='' THEN RAISE EXCEPTION 'Informe o motivo' USING ERRCODE='23514'; END IF;
    SELECT * INTO v FROM revenda.venda WHERE cd_empresa=p_empresa AND cd_venda=p_venda FOR UPDATE;
    IF NOT FOUND OR v.dt_cancelamento IS NOT NULL THEN RAISE EXCEPTION 'Venda indisponivel ou ja cancelada' USING ERRCODE='23514'; END IF;
    IF EXISTS(SELECT 1 FROM revenda.venda_entrega WHERE cd_empresa=p_empresa AND cd_venda=p_venda) THEN
        RAISE EXCEPTION 'Venda com entrega: use devolucao de produtos no modulo correspondente' USING ERRCODE='23514'; END IF;
    PERFORM p.cd_produto FROM revenda.produto p WHERE p.cd_empresa=p_empresa AND p.cd_produto IN
        (SELECT cd_produto FROM revenda.venda_item WHERE cd_empresa=p_empresa AND cd_venda=p_venda)
        ORDER BY p.cd_produto FOR UPDATE;
    UPDATE revenda.estoque_reserva r SET dt_liberacao=clock_timestamp(),cd_usuario_liberacao=u,ds_motivo_liberacao='Cancelamento da venda'
    FROM revenda.venda_item i WHERE r.cd_empresa=p_empresa AND i.cd_empresa=p_empresa AND i.cd_venda=p_venda
        AND r.cd_venda_item=i.cd_venda_item AND r.dt_liberacao IS NULL;
    UPDATE revenda.venda SET dt_cancelamento=statement_timestamp(),cd_usuario_cancelamento=u,ds_motivo_cancelamento=btrim(p_motivo)
    WHERE cd_empresa=p_empresa AND cd_venda=p_venda;
    RETURN p_venda;
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_registrar_venda(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text),
    revenda.fn_reservar_item_venda(bigint,bigint,integer),
    revenda.fn_autorizar_item_venda(bigint,bigint,integer,uuid,text),
    revenda.fn_registrar_entrega_venda(bigint,bigint,date,jsonb,uuid,text),
    revenda.fn_cancelar_venda(bigint,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_registrar_venda(bigint,bigint,date,text,jsonb,uuid,text,numeric,numeric,text),
    revenda.fn_reservar_item_venda(bigint,bigint,integer),
    revenda.fn_autorizar_item_venda(bigint,bigint,integer,uuid,text),
    revenda.fn_registrar_entrega_venda(bigint,bigint,date,jsonb,uuid,text),
    revenda.fn_cancelar_venda(bigint,bigint,text) TO authenticated;

-- Views comerciais sem valores de custo.
CREATE VIEW revenda.vw_venda_item_resumo WITH (security_invoker=true) AS
SELECT i.cd_empresa,i.cd_venda,i.cd_venda_item,i.cd_produto,i.nr_item,i.tp_atendimento,i.qt_produto,i.vl_liquido,
    i.sn_requer_autorizacao_inicial,i.sn_custo_indefinido_inicial,
    coalesce(e.qt_entregue,0::bigint) AS qt_entregue,
    CASE WHEN v.dt_cancelamento IS NOT NULL THEN 0::bigint ELSE i.qt_produto-coalesce(e.qt_entregue,0::bigint) END AS qt_pendente,
    coalesce(r.qt_reservada,0::bigint) AS qt_reservada,
    coalesce(e.vl_entregue,0::numeric) AS vl_entregue
FROM revenda.venda_item i JOIN revenda.venda v ON v.cd_empresa=i.cd_empresa AND v.cd_venda=i.cd_venda
LEFT JOIN (SELECT cd_empresa,cd_venda_item,sum(qt_entregue) AS qt_entregue,sum(vl_receita_liquida) AS vl_entregue
    FROM revenda.venda_entrega_item GROUP BY cd_empresa,cd_venda_item) e
    ON e.cd_empresa=i.cd_empresa AND e.cd_venda_item=i.cd_venda_item
LEFT JOIN (SELECT cd_empresa,cd_venda_item,sum(qt_reservada) AS qt_reservada FROM revenda.estoque_reserva
    WHERE cd_venda_item IS NOT NULL AND dt_liberacao IS NULL GROUP BY cd_empresa,cd_venda_item) r
    ON r.cd_empresa=i.cd_empresa AND r.cd_venda_item=i.cd_venda_item;

CREATE VIEW revenda.vw_venda_resumo WITH (security_invoker=true) AS
SELECT v.cd_empresa,v.cd_venda,v.cd_cliente,v.dt_venda,v.tp_condicao_pagamento,v.vl_liquido_produtos,v.vl_total,v.dt_cancelamento,
    coalesce(i.qt_entregue,0::numeric) AS qt_entregue,coalesce(i.qt_pendente,0::numeric) AS qt_pendente,
    coalesce(i.qt_reservada,0::numeric) AS qt_reservada,coalesce(i.vl_entregue,0::numeric) AS vl_entregue,
    CASE WHEN v.dt_cancelamento IS NOT NULL THEN 'CANCELADA'
        WHEN coalesce(i.qt_pendente,0)=0 THEN 'ENTREGUE'
        WHEN coalesce(i.qt_entregue,0)>0 THEN 'ENTREGA_PARCIAL' ELSE 'ABERTA' END AS tp_entrega
FROM revenda.venda v LEFT JOIN (
    SELECT cd_empresa,cd_venda,sum(qt_entregue) AS qt_entregue,sum(qt_pendente) AS qt_pendente,
        sum(qt_reservada) AS qt_reservada,sum(vl_entregue) AS vl_entregue
    FROM revenda.vw_venda_item_resumo GROUP BY cd_empresa,cd_venda
) i ON i.cd_empresa=v.cd_empresa AND i.cd_venda=v.cd_venda;

-- Autorizacao para operador sem revelar teto de custo ou motivo administrativo.
CREATE VIEW revenda.vw_venda_autorizacao_disponivel WITH (security_barrier=true,security_invoker=false) AS
SELECT a.cd_empresa,a.cd_venda,a.cd_venda_item,a.cd_venda_autorizacao,a.qt_entregue_anterior,a.qt_autorizada,a.dt_autorizacao,
    EXISTS(SELECT 1 FROM revenda.venda_entrega_item i WHERE i.cd_empresa=a.cd_empresa AND i.cd_venda_autorizacao=a.cd_venda_autorizacao) AS sn_utilizada
FROM revenda.venda_autorizacao a WHERE revenda_privado.fn_usuario_tem_acesso(a.cd_empresa);

-- Lucro bruto apenas das mercadorias entregues: custo efetivo imutavel no livro de estoque.
-- Acrescimos financeiros e taxas nao fazem parte deste lucro bruto comercial.
CREATE VIEW revenda.vw_venda_item_lucro WITH (security_invoker=true) AS
SELECT i.cd_empresa,i.cd_venda,i.cd_venda_item,i.cd_produto,
    coalesce(x.qt_entregue,0::bigint) AS qt_entregue,coalesce(x.vl_receita,0::numeric) AS vl_receita_liquida,
    coalesce(x.vl_custo,0::numeric) AS vl_custo,
    coalesce(x.vl_receita,0::numeric)-coalesce(x.vl_custo,0::numeric) AS vl_lucro_bruto
FROM revenda.venda_item i LEFT JOIN (
    SELECT e.cd_empresa,e.cd_venda_item,sum(e.qt_entregue) AS qt_entregue,
        sum(e.vl_receita_liquida) AS vl_receita,sum(-m.vl_custo_movimento) AS vl_custo
    FROM revenda.venda_entrega_item e JOIN revenda.estoque_movimento m
        ON m.cd_empresa=e.cd_empresa AND m.cd_venda_entrega_item=e.cd_venda_entrega_item
    GROUP BY e.cd_empresa,e.cd_venda_item
) x ON x.cd_empresa=i.cd_empresa AND x.cd_venda_item=i.cd_venda_item
WHERE revenda_privado.fn_usuario_tem_perfil(i.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[]);

CREATE VIEW revenda.vw_venda_lucro WITH (security_invoker=true) AS
SELECT cd_empresa,cd_venda,sum(qt_entregue) AS qt_entregue,sum(vl_receita_liquida) AS vl_receita_liquida,
    sum(vl_custo) AS vl_custo,sum(vl_lucro_bruto) AS vl_lucro_bruto
FROM revenda.vw_venda_item_lucro GROUP BY cd_empresa,cd_venda;
REVOKE ALL ON revenda.vw_venda_item_resumo,revenda.vw_venda_resumo,revenda.vw_venda_autorizacao_disponivel,
    revenda.vw_venda_item_lucro,revenda.vw_venda_lucro FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.vw_venda_item_resumo,revenda.vw_venda_resumo,revenda.vw_venda_autorizacao_disponivel,
    revenda.vw_venda_item_lucro,revenda.vw_venda_lucro TO authenticated;
COMMIT;
