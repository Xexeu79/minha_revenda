# Minha Revenda — Etapa 07: Contas a receber e recebimentos (DEV)

Base: etapa 06 com correção de modais (54 testes passaram no Windows).
O pacote acrescenta lib/features/receber/ (quatro arquivos) e
test/receber_model_test.dart, e substitui lib/features/home/home_screen.dart
pela versão da etapa 06 com os dois menus habilitados. Nenhuma migration,
dependência, configuração, credencial ou dado do Supabase é alterado.

## Funcionalidades

- Contas a receber: títulos de venda/renegociação, saldo oficial da view,
  situação, vencimento, principal baixado, valor pago, abatimentos/creditos
  de devoluções existentes, juros/multa sugeridos. Filtros por cliente
  (inclusive anônimo), situação e número do título. Paginação de 25.
- Posição de crédito do cliente: saldo devedor, atraso, limite, disponível.
- Selecione uma ou várias parcelas do mesmo cliente, inclusive de vendas
  diferentes. Títulos sem cliente só podem ser agrupados da mesma venda.
  Seleção preservada ao paginar e limpa ao trocar filtros ou atualizar.
- Recebimento total ou parcial, acréscimo ou desconto informado POR título,
  com uma ou várias formas/contas. A soma das formas precisa ser exatamente
  igual ao valor pago (principal + acréscimo - desconto); validação em
  centavos. Juros e multa sugeridos não são lançados automaticamente.
- ADMIN e OPERADOR registram recebimentos; CONSULTA apenas lê. Clientes
  inativos ainda podem pagar. Somente formas e contas ativas no lançamento.
  A RLS e as RPCs do banco são soberanas. A taxa e prazo são obtidos do
  cadastro da forma pelo banco, e cartões ficam pendentes por padrão.
- Histórico de recebimentos com filtros, títulos originais, saldos atuais,
  formas, taxas, liquidações e estornos. Chaves da operação visíveis.
- ADMIN confirma a liquidação efetiva de uma forma ainda pendente, com
  data/taxa real. Não cria nova baixa da dívida; apenas efetiva o caixa.
- ADMIN pode realizar estorno técnico INTEGRAL com motivo obrigatório:
  reabre o principal baixado e reverte liquidações existentes. Não é
  devolução comercial. O servidor impede operações incompatíveis com
  renegociações, devoluções, datas e demais regras.
- Ações de gravação exigem confirmação. Resultados incertos ficam
  bloqueados na tela e exigem consulta por chave ou conferência explícita
  do histórico. Chaves e bloqueios são mantidos em memória, não em disco:
  se fechar/recarregar o aplicativo ou trocar de módulo, consulte o
  histórico e saldos antes de tentar outra operação.
- Mesma função de modal da etapa 06: aguarda a animação de fechamento
  antes de liberar os controladores. Testes do modal seguem em vigor.

## Instalação (Windows, DEV)

1. Pare Flutter com q. Confirme git status, analyze/test e commit da
   etapa 06 (incluindo README_ETAPA_06.md, venda_dialog.dart e seu teste).
2. No CMD, a partir da raiz do projeto:
   powershell -NoProfile -Command "Expand-Archive -LiteralPath '%USERPROFILE%\Downloads\minha_revenda_etapa_07.zip' -DestinationPath 'C:\projetos\minha_revenda' -Force"

   O ZIP sobrescreve somente home_screen.dart entre arquivos anteriores.
   Se houver alterações próprias nele, preserve-as no Git e compare
   o diff antes de seguir.
3. Executar:
   dart format lib/features/receber lib/features/home/home_screen.dart test/receber_model_test.dart
   flutter analyze
   flutter test

   Esperado: 54 testes da etapa 06 + 14 novos = 68. Se houver somente
   avisos de curly_braces_in_flow_control_structures, pode aplicar:
   dart fix --dry-run lib/features/receber
   dart fix --apply --code=curly_braces_in_flow_control_structures lib/features/receber
   dart format lib/features/receber
   flutter analyze
   flutter test

4. DEV:
   flutter run -d web-server --web-hostname localhost --web-port 8765 --dart-define-from-file=supabase.dev.json
   Abrir Contas a receber ou Recebimentos.

## Homologação DEV (somente dados fictícios)

1. Criar venda sem recebimento de R$ 150,00 em 3 x R$ 50,00.
   Consultar pelo cliente; conferir contas, saldo e situação.
2. Selecionar uma parcela de R$ 50,00. Principal R$ 30,00, acréscimo R$ 2,00,
   desconto R$ 1,00. Adicionar forma PIX R$ 31,00 em conta de teste ativa.
   Se a forma estiver configurada com taxa 0 e prazo 0: recebido 31,00,
   principal baixado 30,00, saldo 20,00, caixa líquido 31,00.
3. Quitar os R$ 20,00 restantes junto com outra parcela de R$ 50,00,
   usando duas formas (R$ 30,00 PIX e R$ 40,00 cartão). Conferir soma de
   R$ 70,00; ambos os títulos zerados, PIX liquidado se prazo 0, cartão
   pendente. Se a última forma for de cartão, não confundir baixa da
   dívida do cliente com entrada do dinheiro na conta.
4. Como ADMIN, liquidar o cartão de R$ 40,00 com taxa efetiva R$ 1,00.
   Caixa líquido adicional R$ 39,00. Saldos dos títulos não mudam.
5. Como ADMIN, estornar o recebimento do passo 3 em DEV. Saldos retornam
   a R$ 20,00 e R$ 50,00. Se o PIX foi liquidado sem taxa, a reversão
   no caixa será R$ 30,00 + R$ 39,00. A baixa do passo 2 continua válida.
6. Testar soma incorreta das formas, valor zero, baixa superior ao saldo,
   tentativa de misturar clientes, data futura, cancelamento do modal,
   clique duplo, outra sessão/empresa e perfis OPERADOR/CONSULTA.
7. Após uma baixa, abrir a venda correspondente e verificar Financeiro,
   Recebido, Saldo e parcelas. Entrega e estoque devem permanecer iguais.
8. Em DBeaver, verificar registros apenas por SELECT e por cd_empresa
   e IDs das operações de teste. As views que dependem de auth.uid()
   podem não retornar linhas em uma sessão administrativa sem JWT.

## Banco e limites

Reutiliza migrations 008, 009, 010 e 012 instaladas:
vw_conta_receber_saldo, vw_cliente_credito, vw_recebimento_cliente_resumo,
vw_recebimento_forma_liquidacao, recebimento_cliente, recebimento_cliente_item,
recebimento_liquidacao, recebimento_estorno, cliente, forma_pagamento,
conta_financeira; RPCs fn_registrar_recebimento_cliente,
fn_liquidar_recebimento_cliente e fn_estornar_recebimento_cliente.
Não alterar grants da RLS nem usar service_role no app.

Esta etapa deliberadamente não libera renegociação, correção parcial atômica
de recebimento, devoluções/reembolsos/créditos, envio automático de cobrança
nem recibo PDF. São funcionalidades subsequentes; o banco já possui RPCs
específicas para parte delas. O estorno aqui não substitui uma devolução.
A configuração de taxa/prazo permanece no cadastro existente.
O aplicativo não mantém uma fila financeira offline.

Revisão estática do código e confronto com SQL versionado. Flutter, Dart,
Supabase DEV e PostgreSQL não estão disponíveis neste ambiente de geração;
não foi possível executar os novos testes, analisar/compilar ou confirmar
RPCs reais. Homologar antes de publicar ou utilizar em produção.
