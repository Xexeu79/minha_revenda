/*
 MINHA REVENDA - Migration 015: Administracao de usuarios e vinculos
 Requer migrations 001 a 014. Sem novos grants de tabelas, sem alterar auth.users.
 Apenas ADMIN ativo da empresa. Credenciais e criacao de Auth fora deste modulo.
*/
BEGIN;

-- Guarda comum. Chamadas internas apenas: a funcao invoker roda sob o dono
-- da RPC definer. Verificar antes de bloquear para nao permitir lock alheio.
-- Escritas serializadas pela linha da empresa, com nova validacao apos o lock.
-- READ COMMITTED garante novo snapshot apos aguardar outra transacao.
CREATE FUNCTION revenda_privado.fn_admin_vinculos_015(p_empresa bigint,p_escrita boolean)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
    IF auth.uid() IS NULL OR NOT coalesce(
        revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false
    ) THEN
        RAISE EXCEPTION 'Acesso a administracao de usuarios negado' USING ERRCODE='42501';
    END IF;
    IF p_escrita THEN
        IF current_setting('transaction_isolation') <> 'read committed' THEN
            RAISE EXCEPTION 'Administracao requer READ COMMITTED' USING ERRCODE='25000';
        END IF;
        PERFORM 1 FROM revenda.empresa e
            WHERE e.cd_empresa=p_empresa FOR NO KEY UPDATE;
        IF NOT FOUND OR NOT coalesce(
            revenda_privado.fn_usuario_tem_perfil(p_empresa,ARRAY['ADMIN']::text[]),false
        ) THEN
            RAISE EXCEPTION 'Acesso a administracao de usuarios negado' USING ERRCODE='42501';
        END IF;
    END IF;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_admin_vinculos_015(bigint,boolean)
FROM PUBLIC,anon,authenticated,service_role;

-- Nao ampliar RLS de usuario nem usuario_empresa: a listagem administrativa
-- tem escopo explicito, inclui inativos e retorna somente campos necessarios.
CREATE FUNCTION revenda.fn_listar_usuarios_empresa(p_empresa bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE itens jsonb;
BEGIN
    PERFORM revenda_privado.fn_admin_vinculos_015(p_empresa,false);
    SELECT coalesce(jsonb_agg(jsonb_build_object(
        'cd_usuario',ue.cd_usuario,
        'nm_usuario',u.nm_usuario,
        'ds_email',a.email,
        'tp_perfil',ue.tp_perfil,
        'sn_vinculo_ativo',ue.sn_ativo,
        'sn_usuario_ativo',u.sn_ativo
    ) ORDER BY lower(u.nm_usuario),ue.cd_usuario),'[]'::jsonb) INTO itens
    FROM revenda.usuario_empresa ue
    JOIN revenda.usuario u ON u.cd_usuario=ue.cd_usuario
    JOIN auth.users a ON a.id=ue.cd_usuario
    WHERE ue.cd_empresa=p_empresa;
    RETURN jsonb_build_object('cd_empresa',p_empresa,'usuarios',itens);
END;
$$;

-- Vincular conta Auth ja confirmada. Exigir UUID E email conhecido pelo
-- administrador; nao oferecer busca global, nem expor contas de terceiros.
-- Nome informado e usado APENAS se o perfil global ainda nao existir.
-- Nunca sobrescrever cadastro global, reativar usuario global ou alterar Auth.
CREATE FUNCTION revenda.fn_vincular_usuario_empresa(
    p_empresa bigint,p_usuario uuid,p_email text,p_nome text,p_perfil text
)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE ativo boolean;
BEGIN
    PERFORM revenda_privado.fn_admin_vinculos_015(p_empresa,true);
    IF p_usuario IS NULL OR p_email IS NULL OR char_length(btrim(p_email)) NOT BETWEEN 3 AND 254
       OR p_nome IS NULL OR char_length(btrim(p_nome)) NOT BETWEEN 1 AND 120
       OR p_perfil IS NULL OR p_perfil NOT IN ('ADMIN','OPERADOR','CONSULTA') THEN
        RAISE EXCEPTION 'Dados do vinculo invalidos' USING ERRCODE='22023';
    END IF;
    -- Requisito para esta etapa: conta por email confirmada previamente.
    IF NOT EXISTS(SELECT 1 FROM auth.users a WHERE a.id=p_usuario
        AND lower(btrim(a.email))=lower(btrim(p_email))
        AND a.email_confirmed_at IS NOT NULL) THEN
        RAISE EXCEPTION 'Conta Auth nao localizada ou nao confirmada' USING ERRCODE='22023';
    END IF;
    IF EXISTS(SELECT 1 FROM revenda.usuario_empresa ue
              WHERE ue.cd_empresa=p_empresa AND ue.cd_usuario=p_usuario) THEN
        RAISE EXCEPTION 'Usuario ja possui vinculo; edite o vinculo existente' USING ERRCODE='23505';
    END IF;

    INSERT INTO revenda.usuario(cd_usuario,nm_usuario)
        VALUES(p_usuario,btrim(p_nome)) ON CONFLICT(cd_usuario) DO NOTHING;
    SELECT u.sn_ativo INTO ativo FROM revenda.usuario u WHERE u.cd_usuario=p_usuario;
    IF ativo IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'Usuario global indisponivel' USING ERRCODE='23514';
    END IF;
    INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil,sn_ativo)
        VALUES(p_usuario,p_empresa,p_perfil,true);
    -- Trigger da migration 012 audita o INSERT do vinculo, nao o cadastro global.
END;
$$;

-- Atualiza apenas perfil/status do vinculo na empresa selecionada.
-- Proibe alterar o proprio acesso; protege ultimo administrador ativo e
-- rejeita alteracao baseada em dados desatualizados.
CREATE FUNCTION revenda.fn_alterar_vinculo_empresa(
    p_empresa bigint,p_usuario uuid,p_perfil text,p_ativo boolean,
    p_perfil_anterior text,p_ativo_anterior boolean
)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE antigo_perfil text; antigo_ativo boolean; global_ativo boolean;
BEGIN
    PERFORM revenda_privado.fn_admin_vinculos_015(p_empresa,true);
    IF p_usuario IS NULL OR p_perfil IS NULL OR p_perfil NOT IN ('ADMIN','OPERADOR','CONSULTA')
       OR p_ativo IS NULL OR p_perfil_anterior IS NULL
       OR p_perfil_anterior NOT IN ('ADMIN','OPERADOR','CONSULTA')
       OR p_ativo_anterior IS NULL THEN
        RAISE EXCEPTION 'Dados do vinculo invalidos' USING ERRCODE='22023';
    END IF;
    IF p_usuario=auth.uid() THEN
        RAISE EXCEPTION 'Nao e permitido alterar o proprio vinculo' USING ERRCODE='42501';
    END IF;

    SELECT ue.tp_perfil,ue.sn_ativo,u.sn_ativo INTO antigo_perfil,antigo_ativo,global_ativo
    FROM revenda.usuario_empresa ue JOIN revenda.usuario u ON u.cd_usuario=ue.cd_usuario
    WHERE ue.cd_empresa=p_empresa AND ue.cd_usuario=p_usuario;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Vinculo nao localizado nesta empresa' USING ERRCODE='22023';
    END IF;
    IF antigo_perfil IS DISTINCT FROM p_perfil_anterior OR antigo_ativo IS DISTINCT FROM p_ativo_anterior THEN
        RAISE EXCEPTION 'Vinculo alterado; atualize a listagem' USING ERRCODE='40001';
    END IF;
    IF p_ativo AND NOT global_ativo THEN
        RAISE EXCEPTION 'Usuario global indisponivel' USING ERRCODE='23514';
    END IF;

    IF antigo_perfil='ADMIN' AND antigo_ativo AND global_ativo
       AND (p_perfil<>'ADMIN' OR NOT p_ativo)
       AND NOT EXISTS(
           SELECT 1 FROM revenda.usuario_empresa ue
           JOIN revenda.usuario u ON u.cd_usuario=ue.cd_usuario
           WHERE ue.cd_empresa=p_empresa AND ue.cd_usuario<>p_usuario
             AND ue.tp_perfil='ADMIN' AND ue.sn_ativo AND u.sn_ativo
       ) THEN
        RAISE EXCEPTION 'A empresa deve manter administrador ativo' USING ERRCODE='42501';
    END IF;

    IF antigo_perfil=p_perfil AND antigo_ativo=p_ativo THEN
        RETURN;
    END IF;
    UPDATE revenda.usuario_empresa SET tp_perfil=p_perfil,sn_ativo=p_ativo
    WHERE cd_empresa=p_empresa AND cd_usuario=p_usuario;
    -- Trigger da migration 012 audita o UPDATE real na mesma transacao.
END;
$$;

REVOKE ALL ON FUNCTION revenda.fn_listar_usuarios_empresa(bigint),
    revenda.fn_vincular_usuario_empresa(bigint,uuid,text,text,text),
    revenda.fn_alterar_vinculo_empresa(bigint,uuid,text,boolean,text,boolean)
FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION revenda.fn_listar_usuarios_empresa(bigint),
    revenda.fn_vincular_usuario_empresa(bigint,uuid,text,text,text),
    revenda.fn_alterar_vinculo_empresa(bigint,uuid,text,boolean,text,boolean)
TO authenticated;

-- Nenhuma permissao direta de INSERT, UPDATE ou DELETE e concedida.
COMMIT;
