/*
=========================================================
 PROJETO: MINHA REVENDA
 TESTE: 004 - PROTECAO COMPLEMENTAR DOS CADASTROS
 DATA: 22/12/2026

 TESTES: 29 A 40
 AMBIENTE: DESENVOLVIMENTO

 TODOS OS REGISTROS SERAO REVERTIDOS POR ROLLBACK.
=========================================================
*/

BEGIN;

-- =====================================================
-- 01. USUARIOS FICTICIOS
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
    '00000000-0000-4000-8000-000000000021',
    'authenticated',
    'authenticated',
    'admin-credito@example.invalid',
    now(),
    now()
),
(
    '00000000-0000-4000-8000-000000000022',
    'authenticated',
    'authenticated',
    'operador-credito@example.invalid',
    now(),
    now()
);

INSERT INTO revenda.usuario
(
    cd_usuario,
    nm_usuario
)
VALUES
(
    '00000000-0000-4000-8000-000000000021',
    'ADMIN TESTE CREDITO'
),
(
    '00000000-0000-4000-8000-000000000022',
    'OPERADOR TESTE CREDITO'
);

-- =====================================================
-- 02. EMPRESAS FICTICIAS
-- =====================================================

INSERT INTO revenda.empresa (nm_empresa)
VALUES
    ('EMPRESA CREDITO A'),
    ('EMPRESA CREDITO B');

SELECT set_config(
    'teste.empresa_a',
    cd_empresa::text,
    true
)
FROM revenda.empresa
WHERE nm_empresa = 'EMPRESA CREDITO A';

SELECT set_config(
    'teste.empresa_b',
    cd_empresa::text,
    true
)
FROM revenda.empresa
WHERE nm_empresa = 'EMPRESA CREDITO B';

-- =====================================================
-- 03. VINCULOS
-- =====================================================

-- ADMIN possui acesso as duas empresas.
-- OPERADOR possui acesso somente a empresa A.

INSERT INTO revenda.usuario_empresa
(
    cd_usuario,
    cd_empresa,
    tp_perfil
)
VALUES
(
    '00000000-0000-4000-8000-000000000021',
    current_setting('teste.empresa_a')::bigint,
    'ADMIN'
),
(
    '00000000-0000-4000-8000-000000000021',
    current_setting('teste.empresa_b')::bigint,
    'ADMIN'
),
(
    '00000000-0000-4000-8000-000000000022',
    current_setting('teste.empresa_a')::bigint,
    'OPERADOR'
);

-- =====================================================
-- 04. CLIENTES FICTICIOS
-- =====================================================

INSERT INTO revenda.cliente
(
    cd_empresa,
    nm_cliente,
    vl_limite_credito,
    sn_ativo
)
VALUES
(
    current_setting('teste.empresa_a')::bigint,
    'CLIENTE CREDITO A',
    NULL,
    true
),
(
    current_setting('teste.empresa_a')::bigint,
    'CLIENTE INATIVO A',
    NULL,
    false
),
(
    current_setting('teste.empresa_b')::bigint,
    'CLIENTE CREDITO B',
    500.00,
    true
);

-- Guardar os identificadores.

SELECT set_config(
    'teste.cliente_a',
    cd_cliente::text,
    true
)
FROM revenda.cliente
WHERE nm_cliente = 'CLIENTE CREDITO A';

SELECT set_config(
    'teste.cliente_inativo',
    cd_cliente::text,
    true
)
FROM revenda.cliente
WHERE nm_cliente = 'CLIENTE INATIVO A';

SELECT set_config(
    'teste.cliente_b',
    cd_cliente::text,
    true
)
FROM revenda.cliente
WHERE nm_cliente = 'CLIENTE CREDITO B';

-- =====================================================
-- 05. SIMULAR ADMINISTRADOR
-- =====================================================

SET LOCAL ROLE authenticated;

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000021',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000021",
      "role":"authenticated"}',
    true
);

DO $$
DECLARE

    v_cliente bigint :=
        current_setting('teste.cliente_a')::bigint;

BEGIN

    IF current_user <> 'authenticated'
       OR auth.uid() IS DISTINCT FROM
          '00000000-0000-4000-8000-000000000021'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    -- TESTE 29: ADMIN define limite.

    UPDATE revenda.cliente
    SET vl_limite_credito = 500.00
    WHERE cd_cliente = v_cliente;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente = v_cliente
          AND vl_limite_credito = 500.00
    ) THEN
        RAISE EXCEPTION 'TESTE 29 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 29 OK - ADMIN define limite';

    -- TESTE 30: ADMIN remove limite.

    UPDATE revenda.cliente
    SET vl_limite_credito = NULL
    WHERE cd_cliente = v_cliente;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente = v_cliente
          AND vl_limite_credito IS NULL
    ) THEN
        RAISE EXCEPTION 'TESTE 30 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 30 OK - ADMIN remove limite';

    -- Restabelecer limite para os proximos testes.

    UPDATE revenda.cliente
    SET vl_limite_credito = 500.00
    WHERE cd_cliente = v_cliente;

END;
$$;

-- =====================================================
-- 06. SIMULAR OPERADOR
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000022',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000022",
      "role":"authenticated"}',
    true
);

DO $$
DECLARE

    v_empresa bigint :=
        current_setting('teste.empresa_a')::bigint;

    v_cliente bigint :=
        current_setting('teste.cliente_a')::bigint;

    v_inativo bigint :=
        current_setting('teste.cliente_inativo')::bigint;

BEGIN

    IF current_user <> 'authenticated'
       OR auth.uid() IS DISTINCT FROM
          '00000000-0000-4000-8000-000000000022'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    -- TESTE 31: OPERADOR insere cliente com limite.

    BEGIN

        INSERT INTO revenda.cliente
        (
            cd_empresa,
            nm_cliente,
            vl_limite_credito
        )
        VALUES
        (
            v_empresa,
            'CLIENTE LIMITE NAO AUTORIZADO',
            1000.00
        );

        RAISE EXCEPTION 'TESTE 31 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE
                'TESTE 31 OK - INSERT com limite bloqueado';
    END;

    -- TESTE 32: OPERADOR aumenta limite.

    BEGIN

        UPDATE revenda.cliente
        SET vl_limite_credito = 1000.00
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 32 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE
                'TESTE 32 OK - Aumento de limite bloqueado';
    END;

    -- TESTE 33: OPERADOR reduz limite.

    BEGIN

        UPDATE revenda.cliente
        SET vl_limite_credito = 100.00
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 33 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE
                'TESTE 33 OK - Reducao de limite bloqueada';
    END;

    -- TESTE 34: OPERADOR remove limite.

    BEGIN

        UPDATE revenda.cliente
        SET vl_limite_credito = NULL
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 34 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE
                'TESTE 34 OK - Remocao de limite bloqueada';
    END;

    -- TESTE 35: OPERADOR altera nome.

    UPDATE revenda.cliente
    SET nm_cliente = 'CLIENTE CREDITO A ALTERADO'
    WHERE cd_cliente = v_cliente;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente = v_cliente
          AND nm_cliente = 'CLIENTE CREDITO A ALTERADO'
          AND vl_limite_credito = 500.00
    ) THEN
        RAISE EXCEPTION 'TESTE 35 FALHOU';
    END IF;

    RAISE NOTICE
        'TESTE 35 OK - OPERADOR altera nome sem alterar limite';

    -- TESTE 36: OPERADOR reativa cliente.

    BEGIN

        UPDATE revenda.cliente
        SET sn_ativo = true
        WHERE cd_cliente = v_inativo;

        RAISE EXCEPTION 'TESTE 36 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE
                'TESTE 36 OK - Reativacao bloqueada';
    END;

END;
$$;

-- =====================================================
-- 07. SIMULAR ADMIN PARA TESTES DE INTEGRIDADE
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000021',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000021",
      "role":"authenticated"}',
    true
);

DO $$
DECLARE

    v_cliente bigint :=
        current_setting('teste.cliente_a')::bigint;

    v_empresa_b bigint :=
        current_setting('teste.empresa_b')::bigint;

BEGIN

    IF auth.uid() IS DISTINCT FROM
       '00000000-0000-4000-8000-000000000021'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    -- TESTE 37: alterar chave primaria.
    -- DEFAULT tenta gerar um novo identificador.

    BEGIN

        UPDATE revenda.cliente
        SET cd_cliente = DEFAULT
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 37 FALHOU';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <>
               'Nao e permitido alterar a chave primaria do cadastro'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 37 OK - Chave primaria protegida';
    END;

    -- TESTE 38: transferir cadastro entre empresas.
    -- ADMIN possui acesso as duas empresas.
    -- Mesmo assim, a transferencia deve ser bloqueada.

    BEGIN

        UPDATE revenda.cliente
        SET cd_empresa = v_empresa_b
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 38 FALHOU';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <>
               'Nao e permitido alterar a empresa do cadastro'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 38 OK - Transferencia bloqueada';
    END;

    -- TESTE 39: alterar data de cadastro.

    BEGIN

        UPDATE revenda.cliente
        SET dt_cadastro = dt_cadastro - interval '1 day'
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 39 FALHOU';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <>
               'Nao e permitido alterar a data de cadastro'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'TESTE 39 OK - Data de cadastro protegida';
    END;

END;
$$;

-- =====================================================
-- 08. TESTAR ALTERACAO EM OUTRA EMPRESA
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000022',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000022",
      "role":"authenticated"}',
    true
);

DO $$
DECLARE

    v_cliente_b bigint :=
        current_setting('teste.cliente_b')::bigint;

    v_qt bigint;

BEGIN

    IF auth.uid() IS DISTINCT FROM
       '00000000-0000-4000-8000-000000000022'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    UPDATE revenda.cliente
    SET nm_cliente = 'ALTERACAO NAO AUTORIZADA'
    WHERE cd_cliente = v_cliente_b;

    GET DIAGNOSTICS v_qt = ROW_COUNT;

    IF v_qt <> 0 THEN
        RAISE EXCEPTION 'TESTE 40 FALHOU';
    END IF;

    RAISE NOTICE
        'TESTE 40 OK - Alteracao em outra empresa bloqueada';

END;
$$;

-- =====================================================
-- 09. CONFERENCIA FINAL DOS REGISTROS
-- =====================================================

RESET ROLE;

DO $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente =
            current_setting('teste.cliente_a')::bigint
          AND cd_empresa =
            current_setting('teste.empresa_a')::bigint
          AND vl_limite_credito = 500.00
          AND nm_cliente = 'CLIENTE CREDITO A ALTERADO'
          AND sn_ativo = true
    ) THEN
        RAISE EXCEPTION
            'Divergencia na conferencia final do cliente A';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente =
            current_setting('teste.cliente_inativo')::bigint
          AND sn_ativo = false
    ) THEN
        RAISE EXCEPTION
            'Divergencia no cliente inativo';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente =
            current_setting('teste.cliente_b')::bigint
          AND nm_cliente = 'CLIENTE CREDITO B'
          AND vl_limite_credito = 500.00
    ) THEN
        RAISE EXCEPTION
            'Divergencia na conferencia final do cliente B';
    END IF;

    RAISE NOTICE 'CONFERENCIA FINAL OK';

END;
$$;

-- =====================================================
-- 10. FINALIZACAO
-- =====================================================

SELECT
    'APROVADO' AS resultado,
    12 AS qt_testes_aprovados,
    'PROTECOES COMPLEMENTARES VALIDADAS' AS mensagem;

ROLLBACK;