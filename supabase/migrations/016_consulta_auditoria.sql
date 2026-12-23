/*
 MINHA REVENDA - Migration 016: Consulta paginada de auditoria
 DEV | requer migrations 001 a 015. Somente leitura.
 Preserva RLS, trigger de protecao, registros e grants de tabelas existentes.
*/
BEGIN;

CREATE FUNCTION revenda.fn_consultar_auditoria(
    p_empresa bigint,
    p_inicio date DEFAULT NULL,
    p_fim date DEFAULT NULL,
    p_tabela text DEFAULT NULL,
    p_acao text DEFAULT NULL,
    p_origem text DEFAULT NULL,
    p_usuario uuid DEFAULT NULL,
    p_operacao uuid DEFAULT NULL,
    p_transacao bigint DEFAULT NULL,
    p_antes bigint DEFAULT NULL,
    p_limite integer DEFAULT 50
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path='' AS $$
DECLARE
    itens jsonb;
    mais boolean;
BEGIN
    IF auth.uid() IS NULL OR NOT coalesce(
        revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false
    ) THEN
        RAISE EXCEPTION 'Acesso a auditoria negado' USING ERRCODE='42501';
    END IF;

    IF p_limite IS NULL OR p_limite NOT BETWEEN 1 AND 100
       OR (p_antes IS NOT NULL AND p_antes<=0)
       OR (p_transacao IS NOT NULL AND p_transacao<=0)
       OR (p_tabela IS NOT NULL AND (char_length(p_tabela)>63 OR p_tabela !~ '^[a-z][a-z0-9_]*$'))
       OR (p_acao IS NOT NULL AND p_acao NOT IN ('INSERT','UPDATE','DELETE'))
       OR (p_origem IS NOT NULL AND p_origem NOT IN ('AUTENTICADO','BANCO'))
       OR (p_origem='BANCO' AND p_usuario IS NOT NULL) THEN
        RAISE EXCEPTION 'Filtros de auditoria invalidos' USING ERRCODE='22023';
    END IF;

    IF p_operacao IS NOT NULL OR p_transacao IS NOT NULL THEN
        -- Consulta relacionada deliberadamente sem periodo: uma operacao pode
        -- ter eventos em datas distintas. Uma referencia exata por consulta.
        IF (p_operacao IS NOT NULL AND p_transacao IS NOT NULL)
            OR p_inicio IS NOT NULL OR p_fim IS NOT NULL OR p_tabela IS NOT NULL
            OR p_acao IS NOT NULL OR p_origem IS NOT NULL OR p_usuario IS NOT NULL THEN
            RAISE EXCEPTION 'Referencia relacionada incompativel com outros filtros' USING ERRCODE='22023';
        END IF;
    ELSE
        PERFORM revenda_privado.fn_validar_periodo_dashboard_011(p_inicio,p_fim);
    END IF;

    -- Ordem exclusiva por codigo decrescente (sem OFFSET).
    -- Obtendo mais uma linha identificamos proxima pagina sem COUNT global.
    -- RLS continua sendo aplicada porque a RPC e SECURITY INVOKER.
    WITH candidatos AS MATERIALIZED (
        SELECT a.*
        FROM revenda.auditoria_evento a
        WHERE a.cd_empresa=p_empresa
          AND (p_inicio IS NULL OR a.dt_evento >= (p_inicio::timestamp AT TIME ZONE 'America/Sao_Paulo'))
          AND (p_fim IS NULL OR a.dt_evento < ((p_fim+1)::timestamp AT TIME ZONE 'America/Sao_Paulo'))
          AND (p_tabela IS NULL OR a.nm_tabela=p_tabela)
          AND (p_acao IS NULL OR a.tp_acao=p_acao)
          AND (p_origem IS NULL OR a.tp_origem=p_origem)
          AND (p_usuario IS NULL OR a.cd_usuario=p_usuario)
          AND (p_operacao IS NULL OR a.cd_operacao=p_operacao)
          AND (p_transacao IS NULL OR a.nr_transacao=p_transacao)
          AND (p_antes IS NULL OR a.cd_auditoria_evento<p_antes)
        ORDER BY a.cd_auditoria_evento DESC
        LIMIT p_limite+1
    ), pagina AS (
        SELECT * FROM candidatos ORDER BY cd_auditoria_evento DESC LIMIT p_limite
    )
    SELECT coalesce(jsonb_agg(jsonb_build_object(
        -- Identificadores bigint como texto: nao perder precisao no Flutter web.
        'cd_auditoria_evento',a.cd_auditoria_evento::text,
        'cd_empresa',a.cd_empresa::text,
        'cd_usuario',a.cd_usuario,
        'tp_origem',a.tp_origem,
        'nm_role_bd',a.nm_role_bd,
        'nm_tabela',a.nm_tabela,
        'tp_acao',a.tp_acao,
        'js_chave',(SELECT jsonb_object_agg(k,v) FROM jsonb_each_text(a.js_chave) x(k,v)),
        'js_chave_anterior',CASE WHEN a.js_chave_anterior IS NULL THEN NULL ELSE
            (SELECT jsonb_object_agg(k,v) FROM jsonb_each_text(a.js_chave_anterior) x(k,v)) END,
        'ar_campos_alterados',a.ar_campos_alterados,
        'js_antes',a.js_antes,
        'js_depois',a.js_depois,
        'cd_operacao',a.cd_operacao,
        'nr_transacao',a.nr_transacao::text,
        'dt_evento_local',to_char(a.dt_evento AT TIME ZONE 'America/Sao_Paulo','DD/MM/YYYY HH24:MI:SS.MS')
    ) ORDER BY a.cd_auditoria_evento DESC),'[]'::jsonb),
    (SELECT count(*)>p_limite FROM candidatos)
    INTO itens,mais
    FROM pagina a;

    RETURN jsonb_build_object('cd_empresa',p_empresa::text,'eventos',itens,'tem_mais',mais);
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_consultar_auditoria(bigint,date,date,text,text,text,uuid,uuid,bigint,bigint,integer)
FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION revenda.fn_consultar_auditoria(bigint,date,date,text,text,text,uuid,uuid,bigint,bigint,integer)
TO authenticated;

COMMIT;
