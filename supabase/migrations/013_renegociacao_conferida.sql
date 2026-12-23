-- Etapa 08. A proposta aceita deve coincidir com os saldos gravados.
-- SECURITY INVOKER: reutiliza as permissões/RLS e a RPC ADMIN existentes.
-- Uma divergência após a chamada gera exceção na MESMA transação,
-- revertendo a renegociação e as novas parcelas.
BEGIN;
CREATE OR REPLACE FUNCTION revenda.fn_renegociar_cliente_conferido(
    p_empresa bigint,p_cliente bigint,p_data date,p_saldos jsonb,
    p_operacao uuid,p_motivo text,p_qt_parcelas integer,p_periodicidade text,
    p_primeiro date,p_desconto numeric,p_acrescimo numeric,p_pc_juros numeric,p_pc_multa numeric
) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE ids bigint[]; r bigint; n integer;
BEGIN
    IF jsonb_typeof(p_saldos) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Proposta de renegociacao invalida' USING ERRCODE='23514';
    END IF;
    IF jsonb_array_length(p_saldos) NOT BETWEEN 1 AND 500 THEN
        RAISE EXCEPTION 'Quantidade de titulos invalida' USING ERRCODE='23514';
    END IF;
    SELECT array_agg(s.cd_conta_receber),count(DISTINCT s.cd_conta_receber)
      INTO ids,n
      FROM jsonb_to_recordset(p_saldos) AS s(cd_conta_receber bigint,vl_saldo numeric);
    IF n<>jsonb_array_length(p_saldos) OR EXISTS (
        SELECT 1 FROM jsonb_to_recordset(p_saldos) AS s(cd_conta_receber bigint,vl_saldo numeric)
        WHERE s.vl_saldo IS NULL OR s.vl_saldo<=0 OR s.vl_saldo>999999999999.99
           OR s.vl_saldo<>round(s.vl_saldo,2)
    ) THEN
        RAISE EXCEPTION 'Saldos da proposta invalidos' USING ERRCODE='23514';
    END IF;

    r:=revenda.fn_renegociar_cliente(p_empresa,p_cliente,p_data,ids,p_operacao,
        p_motivo,p_qt_parcelas,p_periodicidade,p_primeiro,NULL::date[],
        p_desconto,p_acrescimo,p_pc_juros,p_pc_multa);

    SELECT count(*) INTO n FROM revenda.renegociacao_cliente_item i
      JOIN jsonb_to_recordset(p_saldos) AS s(cd_conta_receber bigint,vl_saldo numeric)
        ON s.cd_conta_receber=i.cd_conta_receber AND s.vl_saldo=i.vl_saldo_original
      WHERE i.cd_empresa=p_empresa AND i.cd_renegociacao=r AND i.cd_cliente=p_cliente;
    IF n<>cardinality(ids) THEN
        RAISE EXCEPTION 'Saldos alterados desde a proposta. Atualize os titulos e confirme novamente.' USING ERRCODE='23514';
    END IF;
    RETURN r;
END;
$$;
REVOKE ALL ON FUNCTION revenda.fn_renegociar_cliente_conferido(bigint,bigint,date,jsonb,uuid,text,integer,text,date,numeric,numeric,numeric,numeric)
    FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_renegociar_cliente_conferido(bigint,bigint,date,jsonb,uuid,text,integer,text,date,numeric,numeric,numeric,numeric)
    TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
