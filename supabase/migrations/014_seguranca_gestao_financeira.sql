/*
 MINHA REVENDA - Migration 014: Seguranca da gestao financeira e consultas
 DEV | Requer 001 a 013. Executar como postgres no mesmo projeto.
 Sem alteracao de dados, RLS, grants existentes ou RPCs operacionais.
*/
BEGIN;

CREATE OR REPLACE FUNCTION revenda.fn_registrar_movimento_caixa(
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
    IF u IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false) THEN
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


CREATE OR REPLACE VIEW revenda.vw_caixa_movimento_classificado WITH (security_invoker=true) AS
SELECT m.cd_empresa,m.cd_caixa_movimento,m.cd_conta_financeira,m.dt_movimento,
    m.cd_operacao,m.nr_item,m.tp_movimento,m.cd_movimento_origem,
    CASE WHEN m.tp_movimento='ESTORNO' THEN o.tp_movimento ELSE m.tp_movimento END AS tp_classificacao,
    CASE WHEN m.tp_movimento='ESTORNO' THEN o.cd_categoria_despesa ELSE m.cd_categoria_despesa END AS cd_categoria_despesa,
    m.vl_movimento,m.ds_movimento,m.cd_usuario_cadastro,
    greatest(m.vl_movimento,0::numeric) AS vl_entrada,
    greatest(-m.vl_movimento,0::numeric) AS vl_saida,
    EXISTS (SELECT 1 FROM revenda.caixa_movimento e
        WHERE e.cd_empresa=m.cd_empresa AND e.cd_movimento_origem=m.cd_caixa_movimento) AS sn_estornado
FROM revenda.caixa_movimento m LEFT JOIN revenda.caixa_movimento o
    ON o.cd_empresa=m.cd_empresa AND o.cd_caixa_movimento=m.cd_movimento_origem
WHERE revenda_privado.fn_usuario_tem_perfil(m.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[]);


CREATE OR REPLACE VIEW revenda.vw_agenda_financeira WITH (security_invoker=true) AS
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
    WHEN dt_prevista=(statement_timestamp() AT TIME ZONE 'America/Sao_Paulo')::date THEN 'HOJE' ELSE 'A_VENCER' END AS tp_prazo,
    c.nm_cliente, f.nm_fornecedor
FROM eventos e
LEFT JOIN revenda.cliente c ON c.cd_empresa=e.cd_empresa AND c.cd_cliente=e.cd_cliente
LEFT JOIN revenda.fornecedor f ON f.cd_empresa=e.cd_empresa AND f.cd_fornecedor=e.cd_fornecedor
WHERE revenda_privado.fn_usuario_tem_perfil(e.cd_empresa,ARRAY['ADMIN','CONSULTA']::text[]);


-- Saldo anterior ao periodo, inclusive para um filtro por conta.
CREATE FUNCTION revenda.fn_saldo_abertura_financeiro(
    p_empresa bigint, p_inicio date, p_fim date, p_conta bigint DEFAULT NULL
) RETURNS numeric LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE saldo numeric;
BEGIN
    IF auth.uid() IS NULL OR NOT coalesce(revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN','CONSULTA']::text[]),false) THEN
        RAISE EXCEPTION 'Acesso ao saldo de abertura negado' USING ERRCODE='42501';
    END IF;
    PERFORM revenda_privado.fn_validar_periodo_dashboard_011(p_inicio,p_fim);
    SELECT coalesce(sum(vl_movimento),0) INTO saldo
    FROM revenda.vw_caixa_movimento_classificado
    WHERE cd_empresa=p_empresa AND dt_movimento<p_inicio
        AND (p_conta IS NULL OR cd_conta_financeira=p_conta);
    RETURN saldo;
END;
$$;
REVOKE ALL ON FUNCTION revenda.fn_saldo_abertura_financeiro(bigint,date,date,bigint)
    FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_saldo_abertura_financeiro(bigint,date,date,bigint) TO authenticated;
COMMIT;
