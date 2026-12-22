/*
=========================================================
 PROJETO: MINHA REVENDA
 TESTE: 003 - CADASTROS COMERCIAIS
 DATA: 22/12/2026

 EXECUTAR EXCLUSIVAMENTE NO AMBIENTE DEV.
 TODOS OS REGISTROS SERAO REVERTIDOS.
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
    '00000000-0000-4000-8000-000000000011',
    'authenticated',
    'authenticated',
    'admin-a@example.invalid',
    now(),
    now()
),
(
    '00000000-0000-4000-8000-000000000012',
    'authenticated',
    'authenticated',
    'operador-a@example.invalid',
    now(),
    now()
),
(
    '00000000-0000-4000-8000-000000000013',
    'authenticated',
    'authenticated',
    'consulta-a@example.invalid',
    now(),
    now()
),
(
    '00000000-0000-4000-8000-000000000014',
    'authenticated',
    'authenticated',
    'admin-b@example.invalid',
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
    '00000000-0000-4000-8000-000000000011',
    'ADMIN A'
),
(
    '00000000-0000-4000-8000-000000000012',
    'OPERADOR A'
),
(
    '00000000-0000-4000-8000-000000000013',
    'CONSULTA A'
),
(
    '00000000-0000-4000-8000-000000000014',
    'ADMIN B'
);

-- =====================================================
-- 02. EMPRESAS FICTICIAS
-- =====================================================

INSERT INTO revenda.empresa (nm_empresa)
VALUES
    ('EMPRESA CADASTRO A'),
    ('EMPRESA CADASTRO B');

-- Guardar os identificadores para os testes.

SELECT set_config(
    'teste.empresa_a',
    cd_empresa::text,
    true
)
FROM revenda.empresa
WHERE nm_empresa = 'EMPRESA CADASTRO A';

SELECT set_config(
    'teste.empresa_b',
    cd_empresa::text,
    true
)
FROM revenda.empresa
WHERE nm_empresa = 'EMPRESA CADASTRO B';

-- =====================================================
-- 03. VINCULOS E PERFIS
-- =====================================================

INSERT INTO revenda.usuario_empresa
(
    cd_usuario,
    cd_empresa,
    tp_perfil
)
VALUES
(
    '00000000-0000-4000-8000-000000000011',
    current_setting('teste.empresa_a')::bigint,
    'ADMIN'
),
(
    '00000000-0000-4000-8000-000000000012',
    current_setting('teste.empresa_a')::bigint,
    'OPERADOR'
),
(
    '00000000-0000-4000-8000-000000000013',
    current_setting('teste.empresa_a')::bigint,
    'CONSULTA'
),
(
    '00000000-0000-4000-8000-000000000014',
    current_setting('teste.empresa_b')::bigint,
    'ADMIN'
);

-- =====================================================
-- 04. TESTAR CADASTROS INICIAIS
-- =====================================================

DO $$
DECLARE
    v_empresa bigint;
BEGIN

    FOREACH v_empresa IN ARRAY ARRAY[
        current_setting('teste.empresa_a')::bigint,
        current_setting('teste.empresa_b')::bigint
    ]
    LOOP

        IF (
            SELECT COUNT(*)
            FROM revenda.marca
            WHERE cd_empresa = v_empresa
        ) <> 5 THEN
            RAISE EXCEPTION
                'TESTE 01 FALHOU - Marcas iniciais';
        END IF;

        IF (
            SELECT COUNT(*)
            FROM revenda.categoria
            WHERE cd_empresa = v_empresa
        ) <> 11 THEN
            RAISE EXCEPTION
                'TESTE 02 FALHOU - Categorias iniciais';
        END IF;

    END LOOP;

    RAISE NOTICE 'TESTE 01 OK - Cinco marcas por empresa';
    RAISE NOTICE 'TESTE 02 OK - Onze categorias por empresa';

END;
$$;

-- =====================================================
-- 05. SIMULAR ADMINISTRADOR A
-- =====================================================

SET LOCAL ROLE authenticated;

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000011',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000011",
      "role":"authenticated"}',
    true
);

DO $$
DECLARE
    v_empresa bigint :=
        current_setting('teste.empresa_a')::bigint;

    v_outra_empresa bigint :=
        current_setting('teste.empresa_b')::bigint;

    v_cliente bigint;

BEGIN

    IF current_user <> 'authenticated'
       OR auth.uid() IS DISTINCT FROM
          '00000000-0000-4000-8000-000000000011'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    -- Teste 03: cliente sem campos opcionais.

    INSERT INTO revenda.cliente
    (
        cd_empresa,
        nm_cliente
    )
    VALUES
    (
        v_empresa,
        'CLIENTE SEM DOCUMENTO'
    )
    RETURNING cd_cliente INTO v_cliente;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente = v_cliente
          AND nr_cpf IS NULL
          AND nr_whatsapp IS NULL
          AND ds_endereco IS NULL
          AND vl_limite_credito IS NULL
    ) THEN
        RAISE EXCEPTION 'TESTE 03 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 03 OK - Campos opcionais';

    -- Teste 04: cadastrar cliente completo.

    INSERT INTO revenda.cliente
    (
        cd_empresa,
        nm_cliente,
        nr_cpf,
        nr_whatsapp,
        vl_limite_credito
    )
    VALUES
    (
        v_empresa,
        'CLIENTE TESTE A',
        '12345678901',
        '5538999990000',
        500.00
    );

    RAISE NOTICE 'TESTE 04 OK - Cadastro de cliente';

    -- Teste 05: fornecedor.

    INSERT INTO revenda.fornecedor
    (
        cd_empresa,
        nm_fornecedor
    )
    VALUES
    (
        v_empresa,
        'FORNECEDOR TESTE A'
    );

    RAISE NOTICE 'TESTE 05 OK - Cadastro de fornecedor';

    -- Teste 06: marca.

    INSERT INTO revenda.marca
    (
        cd_empresa,
        nm_marca
    )
    VALUES
    (
        v_empresa,
        'MARCA TESTE A'
    );

    RAISE NOTICE 'TESTE 06 OK - Cadastro de marca';

    -- Teste 07: categoria.

    INSERT INTO revenda.categoria
    (
        cd_empresa,
        nm_categoria
    )
    VALUES
    (
        v_empresa,
        'CATEGORIA TESTE A'
    );

    RAISE NOTICE 'TESTE 07 OK - Cadastro de categoria';

    -- Teste 08: isolamento das quatro tabelas.

    IF EXISTS (
        SELECT 1 FROM revenda.cliente
        WHERE cd_empresa <> v_empresa
    )
    OR EXISTS (
        SELECT 1 FROM revenda.fornecedor
        WHERE cd_empresa <> v_empresa
    )
    OR EXISTS (
        SELECT 1 FROM revenda.marca
        WHERE cd_empresa <> v_empresa
    )
    OR EXISTS (
        SELECT 1 FROM revenda.categoria
        WHERE cd_empresa <> v_empresa
    ) THEN
        RAISE EXCEPTION 'TESTE 08 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 08 OK - Isolamento multiempresa';

    -- Teste 09: inserir em outra empresa.

    BEGIN

        INSERT INTO revenda.cliente
        (
            cd_empresa,
            nm_cliente
        )
        VALUES
        (
            v_outra_empresa,
            'CLIENTE NAO AUTORIZADO'
        );

        RAISE EXCEPTION 'TESTE 09 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE
                'TESTE 09 OK - INSERT em outra empresa bloqueado';
    END;

    -- Teste 10: CPF duplicado.

    BEGIN

        INSERT INTO revenda.cliente
        (
            cd_empresa,
            nm_cliente,
            nr_cpf
        )
        VALUES
        (
            v_empresa,
            'CLIENTE DUPLICADO',
            '12345678901'
        );

        RAISE EXCEPTION 'TESTE 10 FALHOU';

    EXCEPTION
        WHEN unique_violation THEN
            RAISE NOTICE 'TESTE 10 OK - CPF duplicado bloqueado';
    END;

    -- Teste 11: limite de credito negativo.

    BEGIN

        UPDATE revenda.cliente
        SET vl_limite_credito = -10
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 11 FALHOU';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'TESTE 11 OK - Limite negativo bloqueado';
    END;

    -- Teste 12: WhatsApp invalido.

    BEGIN

        UPDATE revenda.cliente
        SET nr_whatsapp = 'ABC123'
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 12 FALHOU';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'TESTE 12 OK - WhatsApp invalido bloqueado';
    END;

    -- Teste 13: marca duplicada.

    BEGIN

        INSERT INTO revenda.marca
        (
            cd_empresa,
            nm_marca
        )
        VALUES
        (
            v_empresa,
            '  EUDORA  '
        );

        RAISE EXCEPTION 'TESTE 13 FALHOU';

    EXCEPTION
        WHEN unique_violation THEN
            RAISE NOTICE 'TESTE 13 OK - Marca duplicada bloqueada';
    END;

    -- Teste 14: categoria duplicada.

    BEGIN

        INSERT INTO revenda.categoria
        (
            cd_empresa,
            nm_categoria
        )
        VALUES
        (
            v_empresa,
            'PERFUMARIA'
        );

        RAISE EXCEPTION 'TESTE 14 FALHOU';

    EXCEPTION
        WHEN unique_violation THEN
            RAISE NOTICE 'TESTE 14 OK - Categoria duplicada bloqueada';
    END;

    -- Teste 15: administrador inativa cliente.

    UPDATE revenda.cliente
    SET sn_ativo = false
    WHERE cd_cliente = v_cliente;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente = v_cliente
          AND sn_ativo = false
    ) THEN
        RAISE EXCEPTION 'TESTE 15 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 15 OK - ADMIN inativa cliente';

    -- Teste 16: administrador reativa cliente.

    UPDATE revenda.cliente
    SET sn_ativo = true
    WHERE cd_cliente = v_cliente;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente = v_cliente
          AND sn_ativo = true
    ) THEN
        RAISE EXCEPTION 'TESTE 16 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 16 OK - ADMIN reativa cliente';

    -- Teste 17: exclusao fisica bloqueada.

    BEGIN

        DELETE FROM revenda.cliente
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 17 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'TESTE 17 OK - DELETE bloqueado';
    END;

END;
$$;

-- =====================================================
-- 06. SIMULAR OPERADOR A
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000012',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000012",
      "role":"authenticated"}',
    true
);

DO $$
DECLARE
    v_empresa bigint :=
        current_setting('teste.empresa_a')::bigint;

    v_cliente bigint;

BEGIN

    IF auth.uid() IS DISTINCT FROM
       '00000000-0000-4000-8000-000000000012'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    -- Teste 18: operador consulta.

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE nm_cliente = 'CLIENTE TESTE A'
    ) THEN
        RAISE EXCEPTION 'TESTE 18 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 18 OK - OPERADOR consulta';

    -- Teste 19: operador insere.

    INSERT INTO revenda.cliente
    (
        cd_empresa,
        nm_cliente
    )
    VALUES
    (
        v_empresa,
        'CLIENTE OPERADOR'
    )
    RETURNING cd_cliente INTO v_cliente;

    RAISE NOTICE 'TESTE 19 OK - OPERADOR insere';

    -- Teste 20: operador altera.

    UPDATE revenda.cliente
    SET nm_cliente = 'CLIENTE OPERADOR ALTERADO'
    WHERE cd_cliente = v_cliente;

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE cd_cliente = v_cliente
          AND nm_cliente = 'CLIENTE OPERADOR ALTERADO'
    ) THEN
        RAISE EXCEPTION 'TESTE 20 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 20 OK - OPERADOR altera';

    -- Teste 21: operador nao pode inativar.

    BEGIN

        UPDATE revenda.cliente
        SET sn_ativo = false
        WHERE cd_cliente = v_cliente;

        RAISE EXCEPTION 'TESTE 21 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'TESTE 21 OK - Inativacao bloqueada';
    END;

    -- Teste 22: operador nao pode inserir inativo.

    BEGIN

        INSERT INTO revenda.cliente
        (
            cd_empresa,
            nm_cliente,
            sn_ativo
        )
        VALUES
        (
            v_empresa,
            'CLIENTE INATIVO',
            false
        );

        RAISE EXCEPTION 'TESTE 22 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'TESTE 22 OK - INSERT inativo bloqueado';
    END;

END;
$$;

-- =====================================================
-- 07. SIMULAR CONSULTA A
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000013',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000013",
      "role":"authenticated"}',
    true
);

DO $$
DECLARE
    v_empresa bigint :=
        current_setting('teste.empresa_a')::bigint;

    v_qt integer;

BEGIN

    IF auth.uid() IS DISTINCT FROM
       '00000000-0000-4000-8000-000000000013'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    -- Teste 23: consulta permitida.

    IF NOT EXISTS (
        SELECT 1
        FROM revenda.cliente
        WHERE nm_cliente = 'CLIENTE TESTE A'
    ) THEN
        RAISE EXCEPTION 'TESTE 23 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 23 OK - CONSULTA visualiza';

    -- Teste 24: insercao bloqueada.

    BEGIN

        INSERT INTO revenda.cliente
        (
            cd_empresa,
            nm_cliente
        )
        VALUES
        (
            v_empresa,
            'CLIENTE NAO AUTORIZADO'
        );

        RAISE EXCEPTION 'TESTE 24 FALHOU';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'TESTE 24 OK - CONSULTA nao insere';
    END;

    -- Teste 25: alteracao bloqueada pelo RLS.
    -- O UPDATE pode retornar zero registros sem erro.

    UPDATE revenda.cliente
    SET nm_cliente = 'ALTERACAO NAO AUTORIZADA'
    WHERE nm_cliente = 'CLIENTE TESTE A';

    GET DIAGNOSTICS v_qt = ROW_COUNT;

    IF v_qt <> 0 THEN
        RAISE EXCEPTION 'TESTE 25 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 25 OK - CONSULTA nao altera';

END;
$$;

-- =====================================================
-- 08. SIMULAR ADMINISTRADOR B
-- =====================================================

SELECT set_config(
    'request.jwt.claim.sub',
    '00000000-0000-4000-8000-000000000014',
    true
);

SELECT set_config(
    'request.jwt.claims',
    '{"sub":"00000000-0000-4000-8000-000000000014",
      "role":"authenticated"}',
    true
);

DO $$
DECLARE
    v_empresa bigint :=
        current_setting('teste.empresa_b')::bigint;

BEGIN

    IF auth.uid() IS DISTINCT FROM
       '00000000-0000-4000-8000-000000000014'::uuid
    THEN
        RAISE EXCEPTION 'Identidade de teste incorreta';
    END IF;

    -- Teste 26: empresa B nao acessa empresa A.

    IF EXISTS (SELECT 1 FROM revenda.cliente)
       OR EXISTS (SELECT 1 FROM revenda.fornecedor)
       OR (SELECT COUNT(*) FROM revenda.marca) <> 5
       OR (SELECT COUNT(*) FROM revenda.categoria) <> 11
    THEN
        RAISE EXCEPTION 'TESTE 26 FALHOU';
    END IF;

    RAISE NOTICE 'TESTE 26 OK - Empresa B isolada';

    -- Teste 27: mesmo CPF em empresas diferentes.

    INSERT INTO revenda.cliente
    (
        cd_empresa,
        nm_cliente,
        nr_cpf
    )
    VALUES
    (
        v_empresa,
        'CLIENTE TESTE B',
        '12345678901'
    );

    RAISE NOTICE 'TESTE 27 OK - CPF permitido em outra empresa';

END;
$$;

-- =====================================================
-- 09. TESTAR ACESSO ANONIMO
-- =====================================================

RESET ROLE;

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

SET LOCAL ROLE anon;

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

        BEGIN

            EXECUTE format(
                'SELECT 1 FROM revenda.%I',
                v_tabela
            );

            RAISE EXCEPTION
                'TESTE 28 FALHOU - %',
                v_tabela;

        EXCEPTION
            WHEN insufficient_privilege THEN
                NULL;
        END;

    END LOOP;

    RAISE NOTICE 'TESTE 28 OK - Acesso anonimo bloqueado';

END;
$$;

-- =====================================================
-- 10. FINALIZACAO
-- =====================================================

RESET ROLE;

SELECT
    'APROVADO' AS resultado,
    28 AS qt_testes_aprovados,
    'CADASTROS COMERCIAIS VALIDADOS' AS mensagem;

ROLLBACK;