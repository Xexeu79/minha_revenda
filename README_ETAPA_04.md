# Minha Revenda — Etapa 04: Compras e contas a pagar

Base: etapa 03 (6120551). A atualização acrescenta cinco arquivos em
lib/features/compras, um teste e este README; substitui home_screen.dart.
Não modifica migrations, dependências nem configuração do Supabase.

## Operações
- Compras com fornecedor e múltiplos produtos ativos; data, pedido, nota,
  quantidade inteira e custo unitário até quatro decimais.
- Desconto em reais ou percentual, frete e acréscimo financeiro separados.
  Cálculo exato em centavos; o PostgreSQL valida/rateia e é a fonte definitiva.
- Parcelas mensais geradas (ajuste ao último dia do mês), entrada opcional,
  vencimentos e valores editáveis. À vista = uma parcela no dia da compra.
  Entrada e compra à vista não presumem pagamento.
- Recebimento físico parcial ou total. A RPC da migration 006 integra estoque
  e custo médio; o aplicativo não insere movimentos de estoque.
- Contas a pagar por compra; filtro por fornecedor e saldo, parcelas e situação.
  Pagamento parcial ou total de uma ou várias parcelas da mesma compra.
  Juros, desconto financeiro, conta e forma. Não presume pagamento de entrada.
- Estorno integral de pagamento e cancelamento de compra, só ADMIN. Banco
  impede cancelamento de compra recebida ou com pagamentos não estornados.
- Cadastro mínimo de conta financeira por ADMIN (sem saldo inicial; gestão
  completa de contas e caixa será realizada no módulo financeiro).
- CONSULTA lê; ADMIN e OPERADOR registram compras, entregas e pagamentos
  via módulo Compras. Menu separado Contas a pagar preserva os perfis
  definidos na etapa anterior (ADMIN e CONSULTA). O módulo não administra
  saldo inicial, nem pagamentos que agrupem compras diferentes.
- Cada operação de compra, recebimento, pagamento ou estorno recebe UUID
  próprio. Resultado incerto: botão de gravação bloqueado, consultar histórico
  e confirmar antes de lançar novamente. Nunca repetir automaticamente.
- Sem UPDATE/DELETE direto das compras. RLS, RPCs e triggers soberanos.

## Instalação
1. Versione o README anterior, confirme git status limpo e pare o Flutter (q).
2. Extraia o ZIP na raiz (substitui home_screen.dart).
3. dart format lib test
   dart fix --apply
   dart format lib test
   flutter analyze
   flutter test
   flutter run -d web-server --web-hostname localhost --web-port 8765 --dart-define-from-file=supabase.dev.json
4. Abra http://localhost:8765 e selecione a empresa DEV.

Se houver objeto indisponível, confira a exposição na Data API do schema
revenda, das tabelas compra, compra_item, compra_parcela, compra_recebimento,
compra_recebimento_item, pagamento, pagamento_item, conta_financeira,
forma_pagamento, produto, fornecedor e views vw_compra_resumo,
vw_compra_parcela_saldo e vw_compra_item_recebimento. Confira as RPCs
fn_registrar_compra, fn_registrar_recebimento_compra,
fn_registrar_pagamento_fornecedor, fn_estornar_pagamento_fornecedor,
fn_cancelar_compra. Não amplie grants nem desabilite RLS.

## Homologação em DEV
- Se ainda não existe conta ativa, criar "Caixa DEV" tipo Dinheiro. O banco
  admite saldo negativo. Não cadastrar saldo fictício via SQL.
- Nova compra: fornecedor Boticário, produto código 101, 3 unidades a 80,00,
  desconto 10,00 em reais, frete 10,00, acréscimo financeiro 0,00.
  Total 240,00. Gerar 2 parcelas de 120,00, sem entrada.
  Salvar: aguardando mercadorias, 240,00 a pagar, nenhuma entrega/pagamento.
- Receber 1 unidade. Esperado: 1 recebida, 2 pendentes, custo recebido
  80,00; estoque +1 e saldo a pagar ainda 240,00.
- Receber as 2 remanescentes. Estoque +2; total de 3 recebidas, nenhuma
  pendente, custo total recebido 240,00.
- Fazer pagamento de 50,00 da primeira parcela, conta Caixa DEV, forma
  Dinheiro, sem acréscimo/desconto. Saldo da parcela 70,00, total a pagar
  190,00 e movimento de caixa -50,00.
- Estornar esse pagamento como ADMIN: saldo a pagar volta para 240,00;
  movimento inverso +50,00 e pagamento preservado. Compra já recebida não
  possui opção de cancelamento. Testar cancelamento em compra separada
  sem entregas e sem pagamentos.
- Testar CONSULTA em conta separada, se disponível; não movimenta.
- Todos os dados são de homologação, não lançamentos reais.

Revisão estática contra migrations 004, 005, 006 e testes de compras.
Flutter/Dart indisponíveis no ambiente de geração: compilar, executar os
10 testes acrescentados (29 totais esperados) e homologar no Windows.
