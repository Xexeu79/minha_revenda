-- Executar somente no projeto DEV, após criar e confirmar o usuário
-- em Authentication > Users no painel do Supabase.
-- Este arquivo não é uma migration. Altere os dados antes da execução.
-- Executar o script inteiro como postgres. Se houver erro, ROLLBACK.
BEGIN;
DO $$
DECLARE
    v_email text := 'costa.rc15@gmail.com';
    v_nome_usuario text := 'Richard Costa';
    v_nome_empresa text := 'Minha Revenda DEV';
    v_usuario uuid;
    v_empresa bigint;
BEGIN
    IF v_email = 'PREENCHER_EMAIL' OR position('@' in v_email) = 0 THEN
        RAISE EXCEPTION 'Preencha o email do usuario autenticado';
    END IF;
    -- Proteção contra uso acidental em base já inicializada.
    LOCK TABLE revenda.empresa IN SHARE ROW EXCLUSIVE MODE;
    IF EXISTS (SELECT 1 FROM revenda.empresa) THEN
        RAISE EXCEPTION 'Ja existe empresa. Nao execute este bootstrap';
    END IF;
    SELECT id INTO STRICT v_usuario
    FROM auth.users
    WHERE lower(email) = lower(btrim(v_email))
      AND email_confirmed_at IS NOT NULL;

    INSERT INTO revenda.usuario(cd_usuario,nm_usuario)
    VALUES (v_usuario,v_nome_usuario)
    ON CONFLICT (cd_usuario) DO NOTHING;

    INSERT INTO revenda.empresa(nm_empresa)
    VALUES (v_nome_empresa)
    RETURNING cd_empresa INTO v_empresa;

    INSERT INTO revenda.usuario_empresa(cd_usuario,cd_empresa,tp_perfil)
    VALUES (v_usuario,v_empresa,'ADMIN');

    RAISE NOTICE 'Empresa % criada e administrador vinculado', v_empresa;
END $$;
COMMIT;
