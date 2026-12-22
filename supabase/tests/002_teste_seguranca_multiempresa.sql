/*
=========================================================
 PROJETO: MINHA REVENDA
 TESTE: 002 - SEGURANCA MULTIEMPRESA
 DATA: 22/12/2026

 OBJETIVOS:
 - Validar isolamento entre empresas
 - Validar usuarios inativos
 - Validar empresas inativas
 - Validar vinculos inativos
 - Validar bloqueio de acesso anonimo
 - Validar bloqueio de operacoes de escrita

 ATENCAO:
 Executar exclusivamente no ambiente DEV.
 Todos os registros serao revertidos por ROLLBACK.
=========================================================
*/

BEGIN;

-- =====================================================
-- 01. CRIAR USUARIOS FICTICIOS NO SUPABASE AUTH
-- =====================================================

INSERT INTO auth.users
(
    id,
    aud,
    role,
    email,
    created_at,
    updated_at
)
VALUES
(
    '00000000-0000-4000-8000-000000000001',
    'authenticated',
    'authenticated',
    'teste-a@example.invalid',
    now(),
    now()
),
(
    '00000000-0000-4000-8000-000000000002',
    'authenticated',
    'authenticated',
    'teste-b@example.invalid',
    now(),
    now()
);

-- =====================================================
-- 02. CRIAR EMPRESAS FICTICIAS
-- =====================================================

INSERT INTO revenda.empresa (nm_empresa)
VALUES
    ('EMPRESA TESTE RLS A'),
    ('EMPRESA TESTE RLS B');

-- =====================================================
-- 03. CRIAR PERFIS DOS USUARIOS
-- =====================================================

INSERT INTO revenda.usuario
(
    cd_usuario,
    nm_usuario
)
VALUES
(
    '00000000-0000-4000-8000-000000000001',
    'USUARIO TESTE A'
),
(
    '00000000-0000-4000-8000-000000000002',
    'USUARIO TESTE B'
);

-- =====================================================
-- 04. VINCULAR USUARIOS AS EMPRESAS
-- =====================================================

INSERT INTO revenda.usuario_empresa
(
    cd_usuario,
    cd_empresa,
    tp_perfil
)
SELECT
    '00000000-0000-4000-8000-000000000001'::uuid,
    cd_empresa,
    'ADMIN'
FROM revenda.empresa
WHERE nm_empresa = 'EMPRESA TESTE RLS A';

INSERT INTO revenda.usuario_empresa
(
    cd_usuario,
    cd_empresa,
    tp_perfil
)
SELECT
    '00000000-0000-4000-8000-000000000002'::uuid,
    cd_empresa,
    'ADMIN'
FROM revenda.empresa
WHERE nm_empresa = 'EMPRESA TESTE RLS B';

-- =====================================================
-- 05. SIMULAR USUARIO A
-- =====================================================

SET LOCAL ROLE authenticated;

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000001',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000001",
      "role":"authenticated"}',
    true
);

DO $$
BEGIN

    IF current_user <> 'authenticated' THEN
        RAISE EXCEPTION 'Role de teste incorreta';
    END IF;

    IF auth.uid() IS DISTINCT FROM
       '00000000-0000-4000-8000-000000000001'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.empresa
        WHERE nm_empresa = 'EMPRESA TESTE RLS A'
    ) THEN
        RAISE EXCEPTION 'TESTE 01 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 01 OK - A acessa empresa A';

    IF EXISTS (
        SELECT 1
        FROM revenda.empresa
        WHERE nm_empresa = 'EMPRESA TESTE RLS B'
    ) THEN
        RAISE EXCEPTION 'TESTE 02 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 02 OK - A nao acessa empresa B';

    IF (SELECT COUNT(*) FROM revenda.configuracao) <> 1
    THEN
        RAISE EXCEPTION 'TESTE 03 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 03 OK - Configuracao isolada';

    IF (SELECT COUNT(*) FROM revenda.usuario) <> 1
    THEN
        RAISE EXCEPTION 'TESTE 04 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 04 OK - Perfil isolado';

    IF (SELECT COUNT(*) FROM revenda.usuario_empresa) <> 1
    THEN
        RAISE EXCEPTION 'TESTE 05 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 05 OK - Vinculo isolado';

END;
$$;

-- =====================================================
-- 06. SIMULAR USUARIO B
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000002',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000002",
      "role":"authenticated"}',
    true
);

DO $$
BEGIN

    IF auth.uid() IS DISTINCT FROM
       '00000000-0000-4000-8000-000000000002'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.empresa
        WHERE nm_empresa = 'EMPRESA TESTE RLS B'
    ) THEN
        RAISE EXCEPTION 'TESTE 06 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 06 OK - B acessa empresa B';

    IF EXISTS (
        SELECT 1
        FROM revenda.empresa
        WHERE nm_empresa = 'EMPRESA TESTE RLS A'
    ) THEN
        RAISE EXCEPTION 'TESTE 07 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 07 OK - B nao acessa empresa A';

END;
$$;

-- =====================================================
-- 07. TESTAR USUARIO INATIVO
-- =====================================================

RESET ROLE;

UPDATE revenda.usuario
SET sn_ativo = false
WHERE cd_usuario =
    '00000000-0000-4000-8000-000000000002';

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF EXISTS (SELECT 1 FROM revenda.empresa)
       OR EXISTS (SELECT 1 FROM revenda.configuracao)
       OR EXISTS (SELECT 1 FROM revenda.usuario_empresa)
       OR EXISTS (SELECT 1 FROM revenda.usuario)
    THEN
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 08 OK - Usuario inativo bloqueado';

END;
$$;

-- =====================================================
-- 08. TESTAR EMPRESA INATIVA
-- =====================================================

RESET ROLE;

UPDATE revenda.usuario
SET sn_ativo = true
WHERE cd_usuario =
    '00000000-0000-4000-8000-000000000002';

UPDATE revenda.empresa
SET sn_ativo = false
WHERE nm_empresa = 'EMPRESA TESTE RLS B';

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF EXISTS (SELECT 1 FROM revenda.empresa)
       OR EXISTS (SELECT 1 FROM revenda.configuracao)
       OR EXISTS (SELECT 1 FROM revenda.usuario_empresa)
    THEN
        RAISE EXCEPTION 'TESTE 09 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 09 OK - Empresa inativa bloqueada';

END;
$$;

-- =====================================================
-- 09. TESTAR VINCULO INATIVO
-- =====================================================

RESET ROLE;

UPDATE revenda.empresa
SET sn_ativo = true
WHERE nm_empresa = 'EMPRESA TESTE RLS B';

UPDATE revenda.usuario_empresa
SET sn_ativo = false
WHERE cd_usuario =
    '00000000-0000-4000-8000-000000000002';

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF EXISTS (SELECT 1 FROM revenda.empresa)
       OR EXISTS (SELECT 1 FROM revenda.configuracao)
       OR EXISTS (SELECT 1 FROM revenda.usuario_empresa)
    THEN
        RAISE EXCEPTION 'TESTE 10 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 10 OK - Vinculo inativo bloqueado';

END;
$$;

-- =====================================================
-- 10. RESTABELECER VINCULO
-- =====================================================

RESET ROLE;

UPDATE revenda.usuario_empresa
SET sn_ativo = true
WHERE cd_usuario =
    '00000000-0000-4000-8000-000000000002';

SET LOCAL ROLE authenticated;

-- =====================================================
-- 11. TESTAR BLOQUEIO DE ESCRITA
-- =====================================================

DO $$
BEGIN

    BEGIN

        INSERT INTO revenda.empresa (nm_empresa)
        VALUES ('INSERCAO NAO AUTORIZADA');

        RAISE EXCEPTION 'TESTE 11 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'TESTE 11 OK - INSERT bloqueado';
    END;

    BEGIN

        UPDATE revenda.empresa
        SET nm_empresa = 'ALTERACAO NAO AUTORIZADA'
        WHERE nm_empresa = 'EMPRESA TESTE RLS B';

        RAISE EXCEPTION 'TESTE 12 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'TESTE 12 OK - UPDATE bloqueado';
    END;

    BEGIN

        DELETE FROM revenda.empresa
        WHERE nm_empresa = 'EMPRESA TESTE RLS B';

        RAISE EXCEPTION 'TESTE 13 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'TESTE 13 OK - DELETE bloqueado';
    END;

END;
$$;

-- =====================================================
-- 12. TESTAR USUARIO SEM IDENTIDADE
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    '',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{}',
    true
);

DO $$
BEGIN

    IF auth.uid() IS NOT NULL THEN
        RAISE EXCEPTION 'Identidade nao foi removida';
    END IF;

    IF EXISTS (SELECT 1 FROM revenda.empresa)
       OR EXISTS (SELECT 1 FROM revenda.configuracao)
       OR EXISTS (SELECT 1 FROM revenda.usuario)
       OR EXISTS (SELECT 1 FROM revenda.usuario_empresa)
    THEN
        RAISE EXCEPTION 'TESTE 14 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 14 OK - Sem identidade bloqueado';

END;
$$;

-- =====================================================
-- 13. TESTAR ACESSO ANONIMO
-- =====================================================

RESET ROLE;

SET LOCAL ROLE anon;

DO $$
BEGIN

    BEGIN

        PERFORM 1
        FROM revenda.empresa;

        RAISE EXCEPTION 'TESTE 15 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'TESTE 15 OK - Acesso anonimo bloqueado';
    END;

END;
$$;

-- =====================================================
-- 14. FINALIZAR TESTES
-- =====================================================

RESET ROLE;

SELECT
    'APROVADO' AS resultado,
    15 AS qt_testes_aprovados,
    'SEGURANCA MULTIEMPRESA VALIDADA' AS mensagem;

-- =====================================================
-- 15. DESFAZER TODOS OS REGISTROS DE TESTE
-- =====================================================

ROLLBACK;