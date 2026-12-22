/*
=========================================================
 PROJETO: MINHA REVENDA
 MIGRATION: 002 - CADASTROS COMERCIAIS
 DATA: 22/12/2026
 BANCO: POSTGRESQL 17

 OBJETIVOS:
 - Criar cadastro de clientes
 - Criar cadastro de fornecedores
 - Criar cadastro de marcas
 - Criar cadastro de categorias
 - Implementar permissoes por perfil
 - Garantir isolamento multiempresa
 - Criar cadastros iniciais automaticamente
=========================================================
*/

BEGIN;

-- =====================================================
-- 01. CLIENTE
-- =====================================================

CREATE TABLE revenda.cliente
(
    cd_cliente          bigint
                        GENERATED ALWAYS AS IDENTITY,

    cd_empresa          bigint NOT NULL,
    nm_cliente          text NOT NULL,
    nr_cpf              varchar(11),
    nr_telefone         varchar(20),
    nr_whatsapp         varchar(20),
    ds_email            text,
    dt_nascimento       date,
    nr_cep              varchar(8),
    ds_endereco         text,
    nr_endereco         varchar(20),
    ds_complemento      text,
    nm_bairro           text,
    nm_cidade           text,
    sg_uf               varchar(2),
    vl_limite_credito   numeric(14,2),
    ds_observacao       text,

    sn_ativo            boolean NOT NULL DEFAULT true,

    dt_cadastro         timestamptz NOT NULL DEFAULT now(),
    dt_alteracao        timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT pk_cliente
        PRIMARY KEY (cd_cliente),

    CONSTRAINT fk_cliente_empresa
        FOREIGN KEY (cd_empresa)
        REFERENCES revenda.empresa (cd_empresa)
        ON DELETE RESTRICT,

    CONSTRAINT uk_cliente_empresa
        UNIQUE (cd_empresa, cd_cliente),

    CONSTRAINT uk_cliente_cpf
        UNIQUE (cd_empresa, nr_cpf),

    CONSTRAINT ck_cliente_nome
        CHECK (btrim(nm_cliente) <> ''),

    CONSTRAINT ck_cliente_cpf
        CHECK (
            nr_cpf IS NULL
            OR nr_cpf ~ '^[0-9]{11}$'
        ),

    CONSTRAINT ck_cliente_telefone
        CHECK (
            nr_telefone IS NULL
            OR nr_telefone ~ '^[0-9]{8,15}$'
        ),

    CONSTRAINT ck_cliente_whatsapp
        CHECK (
            nr_whatsapp IS NULL
            OR nr_whatsapp ~ '^[1-9][0-9]{9,14}$'
        ),

    CONSTRAINT ck_cliente_cep
        CHECK (
            nr_cep IS NULL
            OR nr_cep ~ '^[0-9]{8}$'
        ),

    CONSTRAINT ck_cliente_uf
        CHECK (
            sg_uf IS NULL
            OR sg_uf IN (
                'AC','AL','AP','AM','BA','CE',
                'DF','ES','GO','MA','MT','MS',
                'MG','PA','PB','PR','PE','PI',
                'RJ','RN','RS','RO','RR','SC',
                'SP','SE','TO'
            )
        ),

    CONSTRAINT ck_cliente_limite_credito
        CHECK (
            vl_limite_credito IS NULL
            OR vl_limite_credito >= 0
        )
);

COMMENT ON TABLE revenda.cliente IS
'Cadastro de clientes individualizado por empresa.';

COMMENT ON COLUMN revenda.cliente.vl_limite_credito IS
'NULL indica credito sem limite definido. Zero indica ausencia de limite disponivel.';

COMMENT ON COLUMN revenda.cliente.nr_whatsapp IS
'Numero internacional com DDI e DDD, somente digitos.';

CREATE INDEX idx_cliente_empresa_nome
    ON revenda.cliente (
        cd_empresa,
        lower(nm_cliente)
    );

CREATE INDEX idx_cliente_empresa_ativo
    ON revenda.cliente (
        cd_empresa,
        sn_ativo
    );

CREATE INDEX idx_cliente_empresa_whatsapp
    ON revenda.cliente (
        cd_empresa,
        nr_whatsapp
    )
    WHERE nr_whatsapp IS NOT NULL;

-- =====================================================
-- 02. FORNECEDOR
-- =====================================================

CREATE TABLE revenda.fornecedor
(
    cd_fornecedor       bigint
                        GENERATED ALWAYS AS IDENTITY,

    cd_empresa          bigint NOT NULL,
    nm_fornecedor       text NOT NULL,
    nm_fantasia         text,
    nr_cpf_cnpj         varchar(14),
    nm_contato          text,
    nr_telefone         varchar(20),
    nr_whatsapp         varchar(20),
    ds_email            text,
    ds_site             text,
    nr_cep              varchar(8),
    ds_endereco         text,
    nr_endereco         varchar(20),
    ds_complemento      text,
    nm_bairro           text,
    nm_cidade           text,
    sg_uf               varchar(2),
    ds_observacao       text,

    sn_ativo            boolean NOT NULL DEFAULT true,

    dt_cadastro         timestamptz NOT NULL DEFAULT now(),
    dt_alteracao        timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT pk_fornecedor
        PRIMARY KEY (cd_fornecedor),

    CONSTRAINT fk_fornecedor_empresa
        FOREIGN KEY (cd_empresa)
        REFERENCES revenda.empresa (cd_empresa)
        ON DELETE RESTRICT,

    CONSTRAINT uk_fornecedor_empresa
        UNIQUE (cd_empresa, cd_fornecedor),

    CONSTRAINT uk_fornecedor_cpf_cnpj
        UNIQUE (cd_empresa, nr_cpf_cnpj),

    CONSTRAINT ck_fornecedor_nome
        CHECK (btrim(nm_fornecedor) <> ''),

    CONSTRAINT ck_fornecedor_cpf_cnpj
        CHECK (
            nr_cpf_cnpj IS NULL
            OR nr_cpf_cnpj ~ '^([0-9]{11}|[0-9]{14})$'
        ),

    CONSTRAINT ck_fornecedor_telefone
        CHECK (
            nr_telefone IS NULL
            OR nr_telefone ~ '^[0-9]{8,15}$'
        ),

    CONSTRAINT ck_fornecedor_whatsapp
        CHECK (
            nr_whatsapp IS NULL
            OR nr_whatsapp ~ '^[1-9][0-9]{9,14}$'
        ),

    CONSTRAINT ck_fornecedor_cep
        CHECK (
            nr_cep IS NULL
            OR nr_cep ~ '^[0-9]{8}$'
        ),

    CONSTRAINT ck_fornecedor_uf
        CHECK (
            sg_uf IS NULL
            OR sg_uf IN (
                'AC','AL','AP','AM','BA','CE',
                'DF','ES','GO','MA','MT','MS',
                'MG','PA','PB','PR','PE','PI',
                'RJ','RN','RS','RO','RR','SC',
                'SP','SE','TO'
            )
        )
);

COMMENT ON TABLE revenda.fornecedor IS
'Cadastro de fornecedores individualizado por empresa.';

CREATE INDEX idx_fornecedor_empresa_nome
    ON revenda.fornecedor (
        cd_empresa,
        lower(nm_fornecedor)
    );

CREATE INDEX idx_fornecedor_empresa_ativo
    ON revenda.fornecedor (
        cd_empresa,
        sn_ativo
    );

-- =====================================================
-- 03. MARCA
-- =====================================================

CREATE TABLE revenda.marca
(
    cd_marca            bigint
                        GENERATED ALWAYS AS IDENTITY,

    cd_empresa          bigint NOT NULL,
    nm_marca            text NOT NULL,
    ds_observacao       text,

    sn_ativo            boolean NOT NULL DEFAULT true,

    dt_cadastro         timestamptz NOT NULL DEFAULT now(),
    dt_alteracao        timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT pk_marca
        PRIMARY KEY (cd_marca),

    CONSTRAINT fk_marca_empresa
        FOREIGN KEY (cd_empresa)
        REFERENCES revenda.empresa (cd_empresa)
        ON DELETE RESTRICT,

    CONSTRAINT uk_marca_empresa
        UNIQUE (cd_empresa, cd_marca),

    CONSTRAINT ck_marca_nome
        CHECK (btrim(nm_marca) <> '')
);

CREATE UNIQUE INDEX uk_marca_empresa_nome
    ON revenda.marca (
        cd_empresa,
        lower(btrim(nm_marca))
    );

CREATE INDEX idx_marca_empresa_ativo
    ON revenda.marca (
        cd_empresa,
        sn_ativo
    );

COMMENT ON TABLE revenda.marca IS
'Marcas de produtos comercializados por empresa.';

-- =====================================================
-- 04. CATEGORIA
-- =====================================================

CREATE TABLE revenda.categoria
(
    cd_categoria        bigint
                        GENERATED ALWAYS AS IDENTITY,

    cd_empresa          bigint NOT NULL,
    nm_categoria        text NOT NULL,
    ds_categoria        text,

    sn_ativo            boolean NOT NULL DEFAULT true,

    dt_cadastro         timestamptz NOT NULL DEFAULT now(),
    dt_alteracao        timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT pk_categoria
        PRIMARY KEY (cd_categoria),

    CONSTRAINT fk_categoria_empresa
        FOREIGN KEY (cd_empresa)
        REFERENCES revenda.empresa (cd_empresa)
        ON DELETE RESTRICT,

    CONSTRAINT uk_categoria_empresa
        UNIQUE (cd_empresa, cd_categoria),

    CONSTRAINT ck_categoria_nome
        CHECK (btrim(nm_categoria) <> '')
);

CREATE UNIQUE INDEX uk_categoria_empresa_nome
    ON revenda.categoria (
        cd_empresa,
        lower(btrim(nm_categoria))
    );

CREATE INDEX idx_categoria_empresa_ativo
    ON revenda.categoria (
        cd_empresa,
        sn_ativo
    );

COMMENT ON TABLE revenda.categoria IS
'Categorias de produtos individualizadas por empresa.';

-- =====================================================
-- 05. FUNCAO PARA VALIDAR PERFIL DO USUARIO
-- =====================================================

CREATE FUNCTION revenda_privado.fn_usuario_tem_perfil
(
    p_cd_empresa bigint,
    p_tp_perfis text[]
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS
    (
        SELECT 1
        FROM revenda.usuario_empresa ue

        INNER JOIN revenda.usuario u
            ON u.cd_usuario = ue.cd_usuario

        INNER JOIN revenda.empresa e
            ON e.cd_empresa = ue.cd_empresa

        WHERE ue.cd_usuario = auth.uid()
          AND ue.cd_empresa = p_cd_empresa
          AND ue.tp_perfil = ANY(p_tp_perfis)
          AND ue.sn_ativo = true
          AND u.sn_ativo = true
          AND e.sn_ativo = true
    );
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_usuario_tem_perfil(bigint, text[])
FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION
revenda_privado.fn_usuario_tem_perfil(bigint, text[])
TO authenticated;

-- =====================================================
-- 06. PROTEGER ALTERACOES DOS CADASTROS
-- =====================================================

CREATE FUNCTION revenda_privado.fn_proteger_cadastro()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN

    -- Impedir transferencia entre empresas.

    IF TG_OP = 'UPDATE' THEN

        IF NEW.cd_empresa IS DISTINCT FROM OLD.cd_empresa
        THEN
            RAISE EXCEPTION
                'Nao e permitido alterar a empresa do cadastro';
        END IF;

        IF NEW.dt_cadastro IS DISTINCT FROM OLD.dt_cadastro
        THEN
            RAISE EXCEPTION
                'Nao e permitido alterar a data de cadastro';
        END IF;

    END IF;

    -- Usuarios autenticados precisam ser administradores
    -- para inativar ou reativar cadastros.

    IF current_user = 'authenticated' THEN

        IF TG_OP = 'INSERT' THEN

            IF NEW.sn_ativo = false
               AND NOT revenda_privado.fn_usuario_tem_perfil(
                   NEW.cd_empresa,
                   ARRAY['ADMIN']::text[]
               )
            THEN
                RAISE EXCEPTION
                    'Somente administradores podem cadastrar registros inativos'
                    USING ERRCODE = '42501';
            END IF;

        ELSIF TG_OP = 'UPDATE' THEN

            IF NEW.sn_ativo IS DISTINCT FROM OLD.sn_ativo
               AND NOT revenda_privado.fn_usuario_tem_perfil(
                   NEW.cd_empresa,
                   ARRAY['ADMIN']::text[]
               )
            THEN
                RAISE EXCEPTION
                    'Somente administradores podem inativar ou reativar cadastros'
                    USING ERRCODE = '42501';
            END IF;

        END IF;

    END IF;

    -- Datas controladas pelo banco.

    IF TG_OP = 'INSERT' THEN

        NEW.dt_cadastro := now();
        NEW.dt_alteracao := now();

    END IF;

    RETURN NEW;

END;
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_proteger_cadastro()
FROM PUBLIC, anon, authenticated, service_role;

-- Permitir a resolucao da funcao auxiliar pela trigger
-- SECURITY INVOKER, mantendo o schema fora da Data API.

GRANT USAGE ON SCHEMA revenda_privado
TO authenticated;

-- =====================================================
-- 07. CADASTROS INICIAIS
-- =====================================================

CREATE FUNCTION revenda_privado.fn_criar_cadastros_iniciais
(
    p_cd_empresa bigint
)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN

    INSERT INTO revenda.marca
    (
        cd_empresa,
        nm_marca
    )
    VALUES
        (p_cd_empresa, 'O Boticário'),
        (p_cd_empresa, 'Eudora'),
        (p_cd_empresa, 'Natura'),
        (p_cd_empresa, 'Avon'),
        (p_cd_empresa, 'Mary Kay')
    ON CONFLICT DO NOTHING;

    INSERT INTO revenda.categoria
    (
        cd_empresa,
        nm_categoria
    )
    VALUES
        (p_cd_empresa, 'Perfumaria'),
        (p_cd_empresa, 'Maquiagem'),
        (p_cd_empresa, 'Hidratantes'),
        (p_cd_empresa, 'Sabonetes'),
        (p_cd_empresa, 'Cuidados faciais'),
        (p_cd_empresa, 'Cuidados capilares'),
        (p_cd_empresa, 'Cuidados corporais'),
        (p_cd_empresa, 'Desodorantes'),
        (p_cd_empresa, 'Kits e presentes'),
        (p_cd_empresa, 'Acessórios'),
        (p_cd_empresa, 'Outros')
    ON CONFLICT DO NOTHING;

END;
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_criar_cadastros_iniciais(bigint)
FROM PUBLIC, anon, authenticated, service_role;

-- =====================================================
-- 08. TRIGGER PARA NOVAS EMPRESAS
-- =====================================================

CREATE FUNCTION revenda_privado.fn_empresa_cadastros_iniciais()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM revenda_privado.fn_criar_cadastros_iniciais(
        NEW.cd_empresa
    );

    RETURN NEW;

END;
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_empresa_cadastros_iniciais()
FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER trg_empresa_cadastros_iniciais
AFTER INSERT ON revenda.empresa
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_empresa_cadastros_iniciais();

-- =====================================================
-- 09. TRIGGERS, RLS E PERMISSOES
-- =====================================================

DO $$
DECLARE

    v_tabela text;

BEGIN

    FOREACH v_tabela IN ARRAY ARRAY[
        'cliente',
        'fornecedor',
        'marca',
        'categoria'
    ]
    LOOP

        -- Protecao dos cadastros.

        EXECUTE format(
            'CREATE TRIGGER %I
             BEFORE INSERT OR UPDATE ON revenda.%I
             FOR EACH ROW
             EXECUTE FUNCTION
             revenda_privado.fn_proteger_cadastro()',
            'trg_' || v_tabela || '_proteger',
            v_tabela
        );

        -- Atualizacao automatica de data.

        EXECUTE format(
            'CREATE TRIGGER %I
             BEFORE UPDATE ON revenda.%I
             FOR EACH ROW
             EXECUTE FUNCTION
             revenda_privado.fn_atualizar_dt_alteracao()',
            'trg_' || v_tabela || '_dt_alteracao',
            v_tabela
        );

        -- Ativar RLS.

        EXECUTE format(
            'ALTER TABLE revenda.%I
             ENABLE ROW LEVEL SECURITY',
            v_tabela
        );

        -- Remover permissoes preexistentes.

        EXECUTE format(
            'REVOKE ALL ON TABLE revenda.%I
             FROM PUBLIC, anon, authenticated, service_role',
            v_tabela
        );

        -- Liberar somente consulta e manutencao.

        EXECUTE format(
            'GRANT SELECT, INSERT, UPDATE
             ON TABLE revenda.%I
             TO authenticated',
            v_tabela
        );

        -- Politica de consulta.

        EXECUTE format(
            'CREATE POLICY %I
             ON revenda.%I
             FOR SELECT
             TO authenticated
             USING (
                 revenda_privado.fn_usuario_tem_acesso(
                     cd_empresa
                 )
             )',
            'pol_' || v_tabela || '_select',
            v_tabela
        );

        -- Politica de inclusao.

        EXECUTE format(
            'CREATE POLICY %I
             ON revenda.%I
             FOR INSERT
             TO authenticated
             WITH CHECK (
                 revenda_privado.fn_usuario_tem_perfil(
                     cd_empresa,
                     ARRAY[''ADMIN'', ''OPERADOR'']::text[]
                 )
             )',
            'pol_' || v_tabela || '_insert',
            v_tabela
        );

        -- Politica de alteracao.

        EXECUTE format(
            'CREATE POLICY %I
             ON revenda.%I
             FOR UPDATE
             TO authenticated
             USING (
                 revenda_privado.fn_usuario_tem_perfil(
                     cd_empresa,
                     ARRAY[''ADMIN'', ''OPERADOR'']::text[]
                 )
             )
             WITH CHECK (
                 revenda_privado.fn_usuario_tem_perfil(
                     cd_empresa,
                     ARRAY[''ADMIN'', ''OPERADOR'']::text[]
                 )
             )',
            'pol_' || v_tabela || '_update',
            v_tabela
        );

        -- Nenhuma politica DELETE sera criada.

    END LOOP;

END;
$$;

-- =====================================================
-- 10. PROTEGER CHAVES PRIMARIAS
-- =====================================================

CREATE FUNCTION revenda_privado.fn_proteger_chave_primaria()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN

    IF (to_jsonb(NEW) -> TG_ARGV[0])
       IS DISTINCT FROM
       (to_jsonb(OLD) -> TG_ARGV[0])
    THEN
        RAISE EXCEPTION
            'Nao e permitido alterar a chave primaria do cadastro';
    END IF;

    RETURN NEW;

END;
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_proteger_chave_primaria()
FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER trg_cliente_proteger_pk
BEFORE UPDATE ON revenda.cliente
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_proteger_chave_primaria('cd_cliente');

CREATE TRIGGER trg_fornecedor_proteger_pk
BEFORE UPDATE ON revenda.fornecedor
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_proteger_chave_primaria('cd_fornecedor');

CREATE TRIGGER trg_marca_proteger_pk
BEFORE UPDATE ON revenda.marca
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_proteger_chave_primaria('cd_marca');

CREATE TRIGGER trg_categoria_proteger_pk
BEFORE UPDATE ON revenda.categoria
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_proteger_chave_primaria('cd_categoria');

-- =====================================================
-- 11. CADASTROS PARA EMPRESAS JA EXISTENTES
-- =====================================================

DO $$
DECLARE

    v_empresa record;

BEGIN

    FOR v_empresa IN
        SELECT cd_empresa
        FROM revenda.empresa
    LOOP

        PERFORM revenda_privado.fn_criar_cadastros_iniciais(
            v_empresa.cd_empresa
        );

    END LOOP;

END;
$$;

-- =====================================================
-- 12. FINALIZACAO
-- =====================================================

-- =====================================================
-- 13. PROTECAO DO LIMITE DE CREDITO
-- =====================================================

CREATE FUNCTION revenda_privado.fn_proteger_limite_credito()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_alterou_limite boolean;
BEGIN

    IF current_user = 'authenticated' THEN

        IF TG_OP = 'INSERT' THEN

            v_alterou_limite :=
                NEW.vl_limite_credito IS NOT NULL;

        ELSE

            v_alterou_limite :=
                NEW.vl_limite_credito
                IS DISTINCT FROM
                OLD.vl_limite_credito;

        END IF;

        IF v_alterou_limite
           AND NOT revenda_privado.fn_usuario_tem_perfil(
               NEW.cd_empresa,
               ARRAY['ADMIN']::text[]
           )
        THEN

            RAISE EXCEPTION
                'Somente administradores podem definir ou alterar o limite de credito'
                USING ERRCODE = '42501';

        END IF;

    END IF;

    RETURN NEW;

END;
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_proteger_limite_credito()
FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER trg_cliente_proteger_limite_credito
BEFORE INSERT OR UPDATE
ON revenda.cliente
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_proteger_limite_credito();

COMMIT;