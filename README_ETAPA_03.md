# Minha Revenda — Etapa 03: Produtos, fornecedores e preços

Base: Etapa 02, commit d4e357b. Substitui apenas home_screen.dart e acrescenta
quatro arquivos em lib/features/produtos, um teste e este README.
Não modifica migrations, configuração local, autenticação ou dependências.

## Funções
- Cadastro de produtos, pesquisa por nome, filtro por marca e situação.
- Marca obrigatória, categoria opcional, descrição, referência, código de
  barras, estoque mínimo, preço sugerido e permissão de encomenda.
- Fornecedores múltiplos: código de referência, cotação opcional, observação.
  Cotação não movimenta estoque nem altera custo médio.
- Preço vigente consultado da view vw_produto_preco_vigente; o banco decide
  a prioridade das promoções e retorna ao preço aplicável quando terminam.
- Registro de novos preços normais e promocionais. Sem edição de histórico.
  Cancelamento de normal futuro ou promoção ainda não encerrada conforme
  regras do banco. As datas usam horário de Brasília (UTC-3) e fim exclusivo.
- ADMIN e OPERADOR podem registrar e editar campos comerciais; somente ADMIN
  altera situação. CONSULTA tem leitura. RLS e triggers continuam soberanos.
- Controle de concorrência nas edições via dt_alteracao. Sem exclusão física.
- Fotos: somente consulta de metadados; nenhuma gravação/upload nesta etapa.
- A tela não altera saldo, custo médio, recebimentos ou caixa.

## Instalação
1. Confirme git status limpo; pare o servidor Flutter anterior com q.
2. Extraia o ZIP na raiz da aplicação, substituindo home_screen.dart.
3. Execute:
   dart format lib test
   dart fix --apply
   dart format lib test
   flutter analyze
   flutter test
   flutter run -d web-server --web-hostname localhost --web-port 8765 --dart-define-from-file=supabase.dev.json
4. Abra http://localhost:8765 e o módulo "Produtos e preços", na empresa DEV.
   Se a API rejeitar algum objeto, confira a exposição do schema revenda e
   dos objetos abaixo, sem ampliar grants, desabilitar RLS ou usar service_role:
   produto, produto_fornecedor, produto_preco, produto_foto,
   vw_produto_preco_vigente, marca, categoria e fornecedor.

## Homologação (DEV)
1. Cadastre produto fictício com marca, categoria, referência, estoque mínimo
   2, preço sugerido 129,90 e encomenda habilitada.
2. Confira lista, pesquisa, filtro e detalhe. Antes de registrar preço, o
   preço vigente deve estar vazio.
3. Vincule o fornecedor cadastrado, opcionalmente com cotação 75,00.
4. Registre preço NORMAL 119,90, início vazio (horário do servidor).
5. Registre promoção de 99,90 com início alguns minutos no passado e fim no
   futuro. Atualize: 99,90 deve ser o vigente. Cancele a promoção: 119,90 deve
   voltar a vigorar. Confira dois registros e cancelamento auditado.
6. Cadastre preço normal futuro e cancele; o preço normal já iniciado não
   pode ser cancelado. Teste fim anterior ao início e valor com 3 decimais.
7. Edite produto; inative e reative como ADMIN. Teste operador e consulta,
   com contas DEV separadas, se disponíveis.
8. Confirme os registros nas tabelas e na view sem alterar dados pelo SQL.

Preparação e revisão estática contra a migration 003 fornecida. Flutter e
Dart não estão instalados no ambiente de geração, portanto a compilação e
os testes unitários/integração devem ser executados no Windows antes do commit.
Oito testes unitários novos somam-se aos onze da base.
