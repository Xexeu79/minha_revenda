# Minha Revenda — Etapa 02: Cadastros comerciais

Base: Etapa 01 validada e enviada no commit b838088. Este pacote substitui
somente lib/features/home/home_screen.dart e acrescenta quatro arquivos em
lib/features/cadastros, README_ETAPA_02.md e test/cadastro_model_test.dart.
Não altera pubspec, configuração local, autenticação, setup ou SQL.

## Funções
- Clientes, fornecedores, marcas e categorias: pesquisa por nome,
  filtros ativo/inativo/todos, paginação de 25 registros e atualização.
- Todos os perfis podem consultar. ADMIN e OPERADOR podem cadastrar e editar.
- Somente ADMIN pode alterar situação e limite de crédito.
- Limite em branco grava NULL (sem limite definido); zero é sem crédito.
- Sem exclusão física, mudança de empresa ou chaves.
- Atualização usa empresa, chave e dt_alteracao para detectar concorrência.
  As regras efetivas permanecem no PostgreSQL via RLS, constraints e triggers.
- Os 5 nomes iniciais de marcas e 11 categorias são gerados pela migration 002.
  Nenhum cadastro é semeado pelo aplicativo.

## Instalar
1. Confirme git status limpo e pare a execução do Flutter com q.
2. Extraia este ZIP na raiz do projeto substituindo apenas home_screen.dart.
3. Execute separadamente:
   dart format lib test
   dart fix --apply
   flutter analyze
   flutter test
   flutter run -d web-server --web-hostname localhost --web-port 8765 --dart-define-from-file=supabase.dev.json
4. Abra http://localhost:8765, faça login, selecione a empresa DEV e abra
   Cadastros comerciais. O arquivo supabase.dev.json existente continua igual.

## Homologação (somente DEV)
- Verifique se as marcas e categorias iniciais são exibidas.
- Cadastre um cliente fictício sem CPF, atribua limite 100,00, edite nome,
  retire o limite, inative, confira filtro Inativos e reative.
- Cadastre fornecedor fictício, revise contatos, filtre pelo nome.
- Cadastre marca e categoria fictícias, tente repetir nome (deve rejeitar).
- Teste dois usuários com operador e consulta: sem alterar perfil do ADMIN.
  OPERADOR edita dados comuns, mas não altera crédito ou situação.
  CONSULTA consegue abrir detalhes, mas não salvar.
- Confirme que não há exclusão física e que as operações estão na auditoria.
- Use dados fictícios, nunca exclua dados reais para limpar testes.

O código foi revisado estaticamente contra a migration 002 fornecida, mas
Flutter/Dart não estão instalados no ambiente de geração. Compile no Windows
e valide os testes e operações acima antes de fazer commit.
