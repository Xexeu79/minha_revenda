# Minha Revenda — Etapa 01

## Arquivos e escopo

Base Flutter da autenticação e acesso multiempresa. O pacote substitui
lib/main.dart e test/widget_test.dart, ambos exemplos originais do Flutter.
Adiciona arquivos em lib/core, lib/features, setup e configuração de exemplo.
Não altera migrations, banco ou pubspec.yaml.

Dependências já instaladas: material_ui (conforme projeto existente) e
supabase_flutter 2.18.6. O código utiliza o JWT da sessão do usuário e as
políticas RLS existentes; o menu é apenas um auxílio de interface.
Sem cadastro público de empresa/usuário e sem service_role no aplicativo.

## Teste local

1. No CMD, a partir da raiz do projeto:
   ```cmd
   flutter analyze
   flutter test
   ```
2. No painel Supabase DEV, encontre a URL do projeto e a chave pública
   publishable (ou anon legada). Não use secret/service_role.
3. Em API Settings, confirme que o schema revenda está entre os schemas
   expostos. Não exponha revenda_privado, nem amplie os grants existentes.
4. Em Authentication > URL Configuration, para o teste web local,
   autorize http://localhost:8765/?recovery=1 como Redirect URL.
   Crie o usuário de teste em Authentication > Users com e-mail confirmado.
   Use o endereço e senha próprios, nunca envie a senha neste chat.
5. Execute setup/primeiro_admin_dev.sql no DEV, preenchendo o e-mail.
   O script cria a primeira empresa e o vínculo ADMIN e grava dados de DEV
   intencionalmente. Se já houver empresa, ele aborta. Não execute na produção.
6. No CMD:
   ```cmd
   copy supabase.dev.example.json supabase.dev.json
   echo /supabase.dev.json>>.gitignore
   notepad supabase.dev.json
   ```
   Preencha a URL e a chave pública no JSON local.
7. Execute:
   ```cmd
   flutter run -d chrome --web-hostname localhost --web-port 8765 --dart-define-from-file=supabase.dev.json
   ```
8. Faça login, selecione empresa, confira o painel conectado ao banco,
   troque de empresa, saia. Teste senha incorreta e conta sem vínculo.
   A recuperação é habilitada no navegador; teste com o link aberto no
   mesmo navegador. Se o link falhar, solicite outro. Android requer configuração posterior de deep links.
9. Antes de commit, examine git status e git diff; jamais adicione segredos.

Os indicadores são consultados por fn_dashboard_operacional. As demais
telas são identificadas como em desenvolvimento, e não executam transações.
Os quatro testes fornecidos devem ser executados localmente; a montagem
do pacote foi revisada estaticamente, sem execução do Flutter neste ambiente.
