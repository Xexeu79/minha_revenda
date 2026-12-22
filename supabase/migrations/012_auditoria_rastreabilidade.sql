/*
 MINHA REVENDA - Migration 012: Auditoria, rastreabilidade e seguranca
 PostgreSQL 17 / Supabase | DEV | migrations 001 a 011
 Sem alterar as RPCs comerciais, sem exigir novos campos ou despesas.
 Auditoria transacional de INSERT/UPDATE/DELETE das tabelas por empresa.
 Nao replica dados pessoais, textos livres, senhas ou tokens. Nao registra SELECT
 nem tentativas revertidas. Nao retroage para dados preexistentes.
*/
BEGIN;

-- Interromper caso a estrutura de origem nao corresponda as migrations anteriores.
DO $$
DECLARE total integer; auditaveis integer;
BEGIN
    SELECT count(*) INTO total FROM pg_tables WHERE schemaname='revenda';
    SELECT count(*) INTO auditaveis
    FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='revenda' AND c.relkind='r' AND c.relname<>'usuario'
      AND EXISTS(SELECT 1 FROM pg_attribute a WHERE a.attrelid=c.oid AND a.attname='cd_empresa'
           AND a.attnum>0 AND NOT a.attisdropped AND a.attnotnull AND a.atttypid='pg_catalog.int8'::regtype);
    IF total<>50 OR auditaveis<>49 THEN
        RAISE EXCEPTION 'Estrutura anterior divergente: esperadas 50 tabelas, 49 auditaveis; encontradas % e %',total,auditaveis
            USING ERRCODE='23514';
    END IF;
    IF EXISTS(SELECT 1 FROM pg_tables WHERE schemaname='revenda' AND NOT rowsecurity) THEN
        RAISE EXCEPTION 'Existe tabela sem RLS na estrutura anterior' USING ERRCODE='23514';
    END IF;
END;
$$;

CREATE TABLE revenda.auditoria_evento (
    cd_auditoria_evento bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_empresa bigint NOT NULL CHECK(cd_empresa>0),
    cd_usuario uuid,
    tp_origem text NOT NULL CHECK(tp_origem IN ('AUTENTICADO','BANCO')),
    nm_role_bd text NOT NULL CHECK(btrim(nm_role_bd)<>''),
    nm_tabela text NOT NULL CHECK(btrim(nm_tabela)<>''),
    tp_acao text NOT NULL CHECK(tp_acao IN ('INSERT','UPDATE','DELETE')),
    js_chave jsonb NOT NULL CHECK(jsonb_typeof(js_chave)='object' AND js_chave<>'{}'::jsonb),
    js_chave_anterior jsonb CHECK(js_chave_anterior IS NULL OR jsonb_typeof(js_chave_anterior)='object'),
    ar_campos_alterados text[] NOT NULL DEFAULT ARRAY[]::text[],
    js_antes jsonb CHECK(js_antes IS NULL OR jsonb_typeof(js_antes)='object'),
    js_depois jsonb CHECK(js_depois IS NULL OR jsonb_typeof(js_depois)='object'),
    cd_operacao uuid,
    nr_transacao bigint NOT NULL,
    dt_evento timestamptz NOT NULL DEFAULT clock_timestamp(),
    CHECK ((tp_origem='AUTENTICADO')=(cd_usuario IS NOT NULL)),
    CHECK ((tp_acao='INSERT' AND js_antes IS NULL AND js_depois IS NOT NULL)
        OR (tp_acao='UPDATE' AND js_antes IS NOT NULL AND js_depois IS NOT NULL AND cardinality(ar_campos_alterados)>0)
        OR (tp_acao='DELETE' AND js_antes IS NOT NULL AND js_depois IS NULL)),
    CHECK (js_chave_anterior IS NULL OR tp_acao='UPDATE')
);

-- Sem FK a empresa/usuario/vinculo: o historico nao pode desaparecer por
-- exclusao administrativa ou desativacao de um usuario. A empresa e derivada
-- exclusivamente da linha auditada; RLS usa o vinculo ativo atual.
COMMENT ON TABLE revenda.auditoria_evento IS
'Auditoria transacional de eventos por empresa, consultavel apenas por ADMIN. Chaves, nomes de campos e valores comerciais autorizados; sem textos livres ou valores de dados pessoais.';
COMMENT ON COLUMN revenda.auditoria_evento.cd_usuario IS
'Identidade auth.uid() para sessao autenticada; NULL para operacao administrativa sem usuario do app.';
COMMENT ON COLUMN revenda.auditoria_evento.ar_campos_alterados IS
'UPDATE: nomes dos campos realmente modificados; metadados de atualizacao automatica excluidos. INSERT/DELETE: vazio. Nao contem valores.';
COMMENT ON COLUMN revenda.auditoria_evento.nr_transacao IS
'Identificador PostgreSQL da transacao; correlaciona os eventos atomicos das RPCs, inclusive linhas sem cd_operacao.';

CREATE INDEX idx_auditoria_empresa_data_012 ON revenda.auditoria_evento(cd_empresa,dt_evento DESC,cd_auditoria_evento DESC);
CREATE INDEX idx_auditoria_empresa_tabela_012 ON revenda.auditoria_evento(cd_empresa,nm_tabela,dt_evento DESC);
CREATE INDEX idx_auditoria_empresa_usuario_012 ON revenda.auditoria_evento(cd_empresa,cd_usuario,dt_evento DESC);
CREATE INDEX idx_auditoria_empresa_transacao_012 ON revenda.auditoria_evento(cd_empresa,nr_transacao);
CREATE INDEX idx_auditoria_empresa_operacao_012 ON revenda.auditoria_evento(cd_empresa,cd_operacao) WHERE cd_operacao IS NOT NULL;
CREATE INDEX idx_auditoria_chave_012 ON revenda.auditoria_evento USING gin(js_chave jsonb_path_ops);

ALTER TABLE revenda.auditoria_evento ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON revenda.auditoria_evento FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON SEQUENCE revenda.auditoria_evento_cd_auditoria_evento_seq FROM PUBLIC,anon,authenticated,service_role;
GRANT SELECT ON revenda.auditoria_evento TO authenticated;
CREATE POLICY pol_auditoria_evento_select ON revenda.auditoria_evento
    FOR SELECT TO authenticated USING (revenda_privado.fn_usuario_tem_perfil(cd_empresa,ARRAY['ADMIN']::text[]));

-- Defesa contra alteracao/exclusao e insercao direta acidental pelo proprietario.
-- O proprietario do banco pode alterar/desativar triggers; isto nao protege
-- contra um administrador de banco malicioso com poderes de DDL.
CREATE FUNCTION revenda_privado.fn_auditoria_proteger_012()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
    IF TG_OP='INSERT' AND pg_trigger_depth()>1 THEN
        RETURN NULL;
    END IF;
    RAISE EXCEPTION 'Historico de auditoria protegido: %',TG_OP USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_auditoria_proteger_012() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER trg_auditoria_evento_proteger_012
    BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON revenda.auditoria_evento
    FOR EACH STATEMENT EXECUTE FUNCTION revenda_privado.fn_auditoria_proteger_012();

-- Captura AFTER ROW. A auditoria faz parte da mesma transacao da operacao.
-- Se o negocio ou a propria auditoria falhar, nao ha registro parcial.
CREATE FUNCTION revenda_privado.fn_auditoria_capturar_012()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
    anterior jsonb; posterior jsonb; dados jsonb;
    chave jsonb; chave_ant jsonb;
    campos text[]:=ARRAY[]::text[]; permitidos text[];
    antes_seguro jsonb; depois_seguro jsonb;
    empresa bigint; usuario uuid; papel text;
BEGIN
    IF TG_TABLE_SCHEMA<>'revenda' OR TG_TABLE_NAME='auditoria_evento' OR TG_NARGS<>1 THEN
        RAISE EXCEPTION 'Trigger de auditoria fora do contexto autorizado' USING ERRCODE='42501';
    END IF;
    IF TG_OP IN ('UPDATE','DELETE') THEN anterior:=to_jsonb(OLD); END IF;
    IF TG_OP IN ('INSERT','UPDATE') THEN posterior:=to_jsonb(NEW); END IF;
    dados:=coalesce(posterior,anterior);
    empresa:=(dados->>'cd_empresa')::bigint;
    IF empresa IS NULL THEN RAISE EXCEPTION 'Linha auditada sem empresa' USING ERRCODE='23514'; END IF;

    IF TG_OP='UPDATE' THEN
        -- Nunca transferir um registro de uma empresa para outra.
        IF anterior->'cd_empresa' IS DISTINCT FROM posterior->'cd_empresa' THEN
            RAISE EXCEPTION 'Empresa do registro nao pode ser alterada' USING ERRCODE='42501';
        END IF;
        -- Mudanca apenas do carimbo automatico nao gera um evento falso.
        SELECT coalesce(array_agg(k ORDER BY k),ARRAY[]::text[]) INTO campos
        FROM jsonb_object_keys(anterior||posterior) AS x(k)
        WHERE k NOT IN ('dt_alteracao') AND anterior->k IS DISTINCT FROM posterior->k;
        IF cardinality(campos)=0 THEN RETURN NULL; END IF;
    END IF;

    -- As chaves vem da PRIMARY KEY real, determinadas na instalacao.
    SELECT coalesce(jsonb_object_agg(k,dados->k),'{}'::jsonb) INTO chave
    FROM jsonb_array_elements_text(TG_ARGV[0]::jsonb) AS x(k) WHERE dados ? k;
    IF chave='{}'::jsonb THEN RAISE EXCEPTION 'Chave de auditoria ausente' USING ERRCODE='23514'; END IF;
    -- Empresa sempre integra a chave consultavel. No vinculo, incluir tambem
    -- o identificador UUID do usuario, mesmo se a PK for substituta.
    chave:=chave||jsonb_build_object('cd_empresa',empresa);
    IF TG_TABLE_NAME='usuario_empresa' THEN chave:=chave||jsonb_build_object('cd_usuario',dados->'cd_usuario'); END IF;
    IF TG_OP='UPDATE' THEN
        SELECT coalesce(jsonb_object_agg(k,anterior->k),'{}'::jsonb) INTO chave_ant
        FROM jsonb_array_elements_text(TG_ARGV[0]::jsonb) AS x(k) WHERE anterior ? k;
        chave_ant:=chave_ant||jsonb_build_object('cd_empresa',empresa);
        IF TG_TABLE_NAME='usuario_empresa' THEN chave_ant:=chave_ant||jsonb_build_object('cd_usuario',anterior->'cd_usuario'); END IF;
        IF chave_ant=chave THEN chave_ant:=NULL; END IF;
    END IF;

    -- Lista fechada de valores registrados. Nenhuma coluna de nome, documento,
    -- endereco, telefone, email, data de nascimento, observacao ou foto entra.
    -- As tabelas de movimento ja possuem valores e historicos proprios:
    -- para elas, registrar apenas chaves, acao e nomes dos campos modificados.
    permitidos:=CASE TG_TABLE_NAME
        WHEN 'cliente' THEN ARRAY['vl_limite_credito','sn_ativo']::text[]
        WHEN 'usuario_empresa' THEN ARRAY['tp_perfil','sn_ativo']
        WHEN 'empresa' THEN ARRAY['sn_ativo']
        WHEN 'fornecedor' THEN ARRAY['sn_ativo']
        WHEN 'marca' THEN ARRAY['sn_ativo']
        WHEN 'categoria' THEN ARRAY['sn_ativo']
        WHEN 'produto' THEN ARRAY['qt_estoque_minimo','vl_preco_sugerido','sn_permite_encomenda','sn_ativo']
        WHEN 'produto_fornecedor' THEN ARRAY['vl_custo_referencia','sn_ativo']
        WHEN 'produto_preco' THEN ARRAY['vl_preco','tp_preco','dt_inicio','dt_fim','dt_cancelamento']
        WHEN 'produto_foto' THEN ARRAY['nr_ordem','sn_principal','sn_ativo']
        WHEN 'conta_financeira' THEN ARRAY['tp_conta','sn_ativo']
        WHEN 'forma_pagamento' THEN ARRAY['tp_forma_pagamento','pc_taxa_referencia','qt_dias_liquidacao','sn_ativo']
        WHEN 'categoria_despesa' THEN ARRAY['sn_ativo']
        ELSE ARRAY[]::text[]
    END;
    IF anterior IS NOT NULL THEN
        SELECT coalesce(jsonb_object_agg(k,v),'{}'::jsonb) INTO antes_seguro
        FROM jsonb_each(anterior) AS x(k,v)
        WHERE k=ANY(permitidos) AND (TG_OP<>'UPDATE' OR k=ANY(campos));
    END IF;
    IF posterior IS NOT NULL THEN
        SELECT coalesce(jsonb_object_agg(k,v),'{}'::jsonb) INTO depois_seguro
        FROM jsonb_each(posterior) AS x(k,v)
        WHERE k=ANY(permitidos) AND (TG_OP<>'UPDATE' OR k=ANY(campos));
    END IF;

    -- current_user aqui e o dono da funcao SECURITY DEFINER. O papel da
    -- sessao (SET ROLE) identifica o contexto original, inclusive nas RPCs.
    papel:=current_setting('role',true);
    IF papel IS NULL OR papel IN ('','none') THEN papel:=session_user::text; END IF;
    IF papel='authenticated' THEN usuario:=auth.uid(); END IF;
    INSERT INTO revenda.auditoria_evento(cd_empresa,cd_usuario,tp_origem,nm_role_bd,nm_tabela,tp_acao,
        js_chave,js_chave_anterior,ar_campos_alterados,js_antes,js_depois,cd_operacao,nr_transacao)
    VALUES(empresa,usuario,CASE WHEN usuario IS NULL THEN 'BANCO' ELSE 'AUTENTICADO' END,papel,TG_TABLE_NAME,TG_OP,
        chave,chave_ant,campos,antes_seguro,depois_seguro,(dados->>'cd_operacao')::uuid,txid_current());
    RETURN NULL;
END;
$$;
REVOKE ALL ON FUNCTION revenda_privado.fn_auditoria_capturar_012() FROM PUBLIC,anon,authenticated,service_role;

-- Instalar nas 49 tabelas existentes com empresa, inclusive historicos
-- comerciais, estoque, caixa e vinculos. Excluir usuario (perfil global)
-- e a propria trilha de auditoria, para evitar fuga entre empresas e recursao.
DO $$
DECLARE r record; pk text[]; total integer:=0;
BEGIN
    FOR r IN SELECT c.oid,c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
        WHERE n.nspname='revenda' AND c.relkind='r'
          AND c.relname NOT IN ('usuario','auditoria_evento')
        ORDER BY c.relname
    LOOP
        SELECT array_agg(a.attname::text ORDER BY k.ord) INTO pk
        FROM pg_index i CROSS JOIN LATERAL unnest(i.indkey::smallint[]) WITH ORDINALITY AS k(attnum,ord)
        JOIN pg_attribute a ON a.attrelid=i.indrelid AND a.attnum=k.attnum
        WHERE i.indrelid=r.oid AND i.indisprimary AND k.ord<=i.indnkeyatts;
        IF pk IS NULL OR cardinality(pk)=0 THEN
            RAISE EXCEPTION 'Tabela sem PK para auditoria: %',r.relname USING ERRCODE='23514';
        END IF;
        -- Evitar copiar uma eventual PK textual contendo dados pessoais.
        IF EXISTS(SELECT 1 FROM pg_attribute a WHERE a.attrelid=r.oid AND a.attname=ANY(pk)
            AND a.atttypid NOT IN ('pg_catalog.int2'::regtype,'pg_catalog.int4'::regtype,'pg_catalog.int8'::regtype,'pg_catalog.uuid'::regtype)) THEN
            RAISE EXCEPTION 'PK nao numerica/UUID requer revisao de privacidade: %',r.relname USING ERRCODE='23514';
        END IF;
        EXECUTE format('CREATE TRIGGER trg_auditoria_capturar_012 AFTER INSERT OR UPDATE OR DELETE ON revenda.%I FOR EACH ROW EXECUTE FUNCTION revenda_privado.fn_auditoria_capturar_012(%L)',
            r.relname,to_jsonb(pk)::text);
        total:=total+1;
    END LOOP;
    IF total<>49 THEN RAISE EXCEPTION 'Quantidade inesperada de triggers: %',total USING ERRCODE='23514'; END IF;
END;
$$;

COMMIT;
