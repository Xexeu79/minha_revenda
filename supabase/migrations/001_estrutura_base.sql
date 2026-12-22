/*
=========================================================
 PROJETO: MINHA REVENDA
 MIGRATION: 001 - ESTRUTURA BASE
 DATA: 22/12/2026
 BANCO: POSTGRESQL 17
 AMBIENTE INICIAL: DESENVOLVIMENTO

 OBJETIVOS:
 - Criar schemas da aplicacao
 - Criar estrutura multiempresa
 - Integrar usuarios ao Supabase Auth
 - Configurar permissoes e RLS
 - Preparar configuracoes por empresa
=========================================================
*/

BEGIN;

-- =====================================================
-- 01. SCHEMAS
-- =====================================================

CREATE SCHEMA revenda;

CREATE SCHEMA revenda_privado;

REVOKE ALL ON SCHEMA revenda
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON SCHEMA revenda_privado
FROM PUBLIC, anon, authenticated, service_role;

GRANT USAGE ON SCHEMA revenda TO authenticated;

-- =====================================================
-- 02. PERMISSOES PADRAO
-- =====================================================

ALTER DEFAULT PRIVILEGES FOR ROLE postgres
IN SCHEMA revenda
REVOKE ALL ON TABLES
FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres
IN SCHEMA revenda
REVOKE ALL ON SEQUENCES
FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres
REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres
IN SCHEMA revenda
REVOKE EXECUTE ON FUNCTIONS
FROM anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres
IN SCHEMA revenda_privado
REVOKE EXECUTE ON FUNCTIONS
FROM anon, authenticated, service_role;

-- =====================================================
-- 03. EMPRESA
-- =====================================================

CREATE TABLE revenda.empresa
(
    cd_empresa       bigint
                     GENERATED ALWAYS AS IDENTITY,

    nm_empresa       text        NOT NULL,
    nm_responsavel   text,
    nr_cpf_cnpj      varchar(14),
    nr_telefone      varchar(20),
    nr_whatsapp      varchar(20),
    ds_email         text,

    sn_ativo         boolean     NOT NULL DEFAULT true,

    dt_cadastro      timestamptz NOT NULL DEFAULT now(),
    dt_alteracao     timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT pk_empresa
        PRIMARY KEY (cd_empresa),

    CONSTRAINT ck_empresa_nome
        CHECK (btrim(nm_empresa) <> ''),

    CONSTRAINT ck_empresa_cpf_cnpj
        CHECK (
            nr_cpf_cnpj IS NULL
            OR nr_cpf_cnpj ~ '^([0-9]{11}|[0-9]{14})$'
        )
);

COMMENT ON TABLE revenda.empresa IS
'Cadastro das empresas e revendedoras do sistema.';

-- =====================================================
-- 04. USUARIO
-- =====================================================

CREATE TABLE revenda.usuario
(
    cd_usuario       uuid        NOT NULL,
    nm_usuario       text        NOT NULL,
    nr_telefone      varchar(20),
    nr_whatsapp      varchar(20),

    sn_ativo         boolean     NOT NULL DEFAULT true,

    dt_cadastro      timestamptz NOT NULL DEFAULT now(),
    dt_alteracao     timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT pk_usuario
        PRIMARY KEY (cd_usuario),

    CONSTRAINT fk_usuario_auth
        FOREIGN KEY (cd_usuario)
        REFERENCES auth.users (id)
        ON DELETE RESTRICT,

    CONSTRAINT ck_usuario_nome
        CHECK (btrim(nm_usuario) <> '')
);

COMMENT ON TABLE revenda.usuario IS
'Perfil dos usuarios vinculados ao Supabase Auth.';

-- =====================================================
-- 05. USUARIO X EMPRESA
-- =====================================================

CREATE TABLE revenda.usuario_empresa
(
    cd_usuario       uuid        NOT NULL,
    cd_empresa       bigint      NOT NULL,

    tp_perfil        varchar(15) NOT NULL,
    sn_ativo         boolean     NOT NULL DEFAULT true,

    dt_cadastro      timestamptz NOT NULL DEFAULT now(),
    dt_alteracao     timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT pk_usuario_empresa
        PRIMARY KEY (cd_usuario, cd_empresa),

    CONSTRAINT fk_usuario_empresa_usuario
        FOREIGN KEY (cd_usuario)
        REFERENCES revenda.usuario (cd_usuario)
        ON DELETE RESTRICT,

    CONSTRAINT fk_usuario_empresa_empresa
        FOREIGN KEY (cd_empresa)
        REFERENCES revenda.empresa (cd_empresa)
        ON DELETE RESTRICT,

    CONSTRAINT ck_usuario_empresa_perfil
        CHECK (
            tp_perfil IN (
                'ADMIN',
                'OPERADOR',
                'CONSULTA'
            )
        )
);

CREATE INDEX idx_usuario_empresa_empresa
    ON revenda.usuario_empresa (cd_empresa);

COMMENT ON TABLE revenda.usuario_empresa IS
'Vinculos e perfis dos usuarios em cada empresa.';

-- =====================================================
-- 06. CONFIGURACAO DA EMPRESA
-- =====================================================

CREATE TABLE revenda.configuracao
(
    cd_empresa                    bigint NOT NULL,

    ds_timezone                   text NOT NULL
                                  DEFAULT 'America/Sao_Paulo',

    sg_moeda                      varchar(3) NOT NULL
                                  DEFAULT 'BRL',

    sn_permite_encomenda          boolean NOT NULL
                                  DEFAULT true,

    sn_permite_fiado              boolean NOT NULL
                                  DEFAULT true,

    sn_permite_pagamento_parcial  boolean NOT NULL
                                  DEFAULT true,

    sn_permite_desconto           boolean NOT NULL
                                  DEFAULT true,

    sn_permite_acrescimo          boolean NOT NULL
                                  DEFAULT true,

    sn_permite_renegociacao       boolean NOT NULL
                                  DEFAULT true,

    sn_permite_foto_produto       boolean NOT NULL
                                  DEFAULT false,

    sn_controla_validade          boolean NOT NULL
                                  DEFAULT false,

    sn_permite_estoque_negativo   boolean NOT NULL
                                  DEFAULT false,

    tp_custo_estoque              varchar(20) NOT NULL
                                  DEFAULT 'CUSTO_MEDIO',

    dt_cadastro                   timestamptz NOT NULL
                                  DEFAULT now(),

    dt_alteracao                  timestamptz NOT NULL
                                  DEFAULT now(),

    CONSTRAINT pk_configuracao
        PRIMARY KEY (cd_empresa),

    CONSTRAINT fk_configuracao_empresa
        FOREIGN KEY (cd_empresa)
        REFERENCES revenda.empresa (cd_empresa)
        ON DELETE RESTRICT,

    CONSTRAINT ck_configuracao_moeda
        CHECK (sg_moeda = 'BRL'),

    CONSTRAINT ck_configuracao_custo
        CHECK (tp_custo_estoque = 'CUSTO_MEDIO'),

    CONSTRAINT ck_configuracao_timezone
        CHECK (ds_timezone = 'America/Sao_Paulo'),

    CONSTRAINT ck_configuracao_estoque
        CHECK (sn_permite_estoque_negativo = false),

    CONSTRAINT ck_configuracao_validade
        CHECK (sn_controla_validade = false)
);

COMMENT ON TABLE revenda.configuracao IS
'Parametros operacionais individuais de cada empresa.';

COMMENT ON COLUMN revenda.configuracao.sn_permite_foto_produto IS
'Habilitacao futura do armazenamento de fotos dos produtos.';

-- =====================================================
-- 07. FUNCAO DE ATUALIZACAO DE DATA
-- =====================================================

CREATE FUNCTION revenda_privado.fn_atualizar_dt_alteracao()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN

    NEW.dt_alteracao := now();

    RETURN NEW;

END;
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_atualizar_dt_alteracao()
FROM PUBLIC, anon, authenticated, service_role;

-- =====================================================
-- 08. TRIGGERS DE ATUALIZACAO
-- =====================================================

CREATE TRIGGER trg_empresa_dt_alteracao
BEFORE UPDATE ON revenda.empresa
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_atualizar_dt_alteracao();

CREATE TRIGGER trg_usuario_dt_alteracao
BEFORE UPDATE ON revenda.usuario
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_atualizar_dt_alteracao();

CREATE TRIGGER trg_usuario_empresa_dt_alteracao
BEFORE UPDATE ON revenda.usuario_empresa
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_atualizar_dt_alteracao();

CREATE TRIGGER trg_configuracao_dt_alteracao
BEFORE UPDATE ON revenda.configuracao
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_atualizar_dt_alteracao();

-- =====================================================
-- 09. CRIAR CONFIGURACAO AUTOMATICAMENTE
-- =====================================================

CREATE FUNCTION revenda_privado.fn_configurar_empresa()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    INSERT INTO revenda.configuracao
    (
        cd_empresa
    )
    VALUES
    (
        NEW.cd_empresa
    );

    RETURN NEW;

END;
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_configurar_empresa()
FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER trg_empresa_configuracao
AFTER INSERT ON revenda.empresa
FOR EACH ROW
EXECUTE FUNCTION
revenda_privado.fn_configurar_empresa();

-- =====================================================
-- 10. FUNCAO DE SEGURANCA MULTIEMPRESA
-- =====================================================

CREATE FUNCTION revenda_privado.fn_usuario_tem_acesso
(
    p_cd_empresa bigint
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
          AND ue.sn_ativo = true
          AND u.sn_ativo = true
          AND e.sn_ativo = true
    );
$$;

REVOKE ALL ON FUNCTION
revenda_privado.fn_usuario_tem_acesso(bigint)
FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION
revenda_privado.fn_usuario_tem_acesso(bigint)
TO authenticated;

-- =====================================================
-- 11. ATIVAR ROW LEVEL SECURITY
-- =====================================================

ALTER TABLE revenda.empresa
ENABLE ROW LEVEL SECURITY;

ALTER TABLE revenda.usuario
ENABLE ROW LEVEL SECURITY;

ALTER TABLE revenda.usuario_empresa
ENABLE ROW LEVEL SECURITY;

ALTER TABLE revenda.configuracao
ENABLE ROW LEVEL SECURITY;

-- =====================================================
-- 12. POLITICAS DE CONSULTA
-- =====================================================

CREATE POLICY pol_empresa_select
ON revenda.empresa
FOR SELECT
TO authenticated
USING
(
    revenda_privado.fn_usuario_tem_acesso(cd_empresa)
);

CREATE POLICY pol_usuario_select
ON revenda.usuario
FOR SELECT
TO authenticated
USING
(
    cd_usuario = (SELECT auth.uid())
    AND sn_ativo = true
);

CREATE POLICY pol_usuario_empresa_select
ON revenda.usuario_empresa
FOR SELECT
TO authenticated
USING
(
    cd_usuario = (SELECT auth.uid())
    AND revenda_privado.fn_usuario_tem_acesso(cd_empresa)
);

CREATE POLICY pol_configuracao_select
ON revenda.configuracao
FOR SELECT
TO authenticated
USING
(
    revenda_privado.fn_usuario_tem_acesso(cd_empresa)
);

-- =====================================================
-- 13. PERMISSOES EXPLICITAS
-- =====================================================

REVOKE ALL ON ALL TABLES IN SCHEMA revenda
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA revenda
FROM PUBLIC, anon, authenticated, service_role;

GRANT SELECT ON revenda.empresa
TO authenticated;

GRANT SELECT ON revenda.usuario
TO authenticated;

GRANT SELECT ON revenda.usuario_empresa
TO authenticated;

GRANT SELECT ON revenda.configuracao
TO authenticated;

-- =====================================================
-- 14. FINALIZACAO
-- =====================================================

COMMIT;