# Minha Revenda — Etapa 06: Vendas e encomendas (pré-homologação DEV)

Base: commit b71d5b7, ZIP fornecido. Este pacote incremental acrescenta
lib/features/vendas/ e test/venda_model_test.dart, atualiza home_screen.dart
e estoque_model.dart. Não modifica migrations, configurações, dependências
ou dados do Supabase. Não contém credenciais.

## Regras
- ADMIN e OPERADOR registram vendas e entregas. CONSULTA somente consulta.
  Autorizações e cancelamento são do ADMIN. As RPCs e RLS são soberanas.
- O preço vigente é consultado (incluindo promoção) e preenche o campo de
  preço. O preço confirmado é enviado explicitamente à RPC para evitar
  mudança silenciosa de valor; a migration marca-o como preço manual. Se
  ocorrer alteração do preço vigente depois da abertura, reconfira-o.
- Desconto por item e por venda em reais ou percentual, acréscimo financeiro,
  totais em centavos, cronograma conforme migration 008 (diferença na última
  parcela). Entrada prevista não equivale a entrada efetivamente recebida.
- AVISTA, FIADO e PARCELADO, inclusive datas personalizadas. Fiado e
  parcelado exigem cliente. Encomenda exige cliente e permissões do banco.
- Registro sem pagamento imediato usa fn_registrar_venda_financeira. Se
  o vendedor confirmar recebimento integral à vista ou entrada a prazo,
  usa fn_registrar_venda_com_recebimento, com uma forma e uma conta de destino.
  Taxa e prazo padrão da forma vêm do banco; cartões aguardam liquidação.
  Outros recebimentos e múltiplas formas ficam para o módulo posterior.
- Item ESTOQUE reserva mercadoria ao registrar venda; ENCOMENDA não reserva.
  Em detalhe da venda, reserve saldo ou registre entrega total/parcial de cada
  item. A RPC de entrega consome a reserva vinculada e baixa estoque em uma
  transação. Custo efetivo e lucro são exibidos somente a ADMIN e CONSULTA.
- Crédito acima de limite/inadimplência exige autorização vinculada à chave
  da venda. ADMIN pode autorizar na própria tela; operador pode informar
  autorização válida para a mesma chave (fluxo de autorização externa ainda
  não tem tela dedicada). Venda abaixo do custo exige autorização ADMIN na
  entrega para quantidade e estado específicos; o banco reavalia custo.
- Cancelamento somente ADMIN, sem entrega, sem recebimento ativo ou outros
  impedimentos financeiros; devoluções e estornos após entrega ficam para
  os módulos específicos. Não há exclusão física.
- Reserva avulsa (criada no módulo de estoque) NÃO é convertida em reserva de
  venda por estas RPCs; não há conversão atômica nas migrations fornecidas.
  Não liberar automaticamente nem prometer disponibilidade depois de uma
  liberação manual. Futuro ajuste de integração deve passar pelo banco.
- Botão "Liberar reserva" ocultado para reserva avulsa vencida, preservando
  histórico. Mudança somente na interface; nenhuma alteração de SQL.
- UUID por venda/recebimento e entregas; chaves únicas no banco. Em resposta
  incerta consulte a chave/histórico, não crie uma nova venda. O estado do
  formulário é local e não persiste após fechar ou recarregar a aplicação.
  Não confundir registro da venda, recebimento e entrega.

## Instalação Windows (somente DEV)
1. No CMD, cd /d C:\projetos\minha_revenda; git status -sb.
   Confirme árvore limpa e base b71d5b7. Pare o Flutter anterior com q.
2. Extraia o ZIP na raiz do projeto, mantendo estrutura de pastas e
   substituindo apenas home_screen.dart e estoque_model.dart.
3. Execute (individualmente):
   dart format lib/features/vendas lib/features/home/home_screen.dart lib/features/estoque/estoque_model.dart test/venda_model_test.dart
   flutter analyze
   flutter test
4. Não execute dart fix --apply globalmente antes de avaliar os resultados.
   Esperados: 39 testes anteriores + 12 novos = 51, se todos compilarem.
5. Em DEV:
   flutter run -d web-server --web-hostname localhost --web-port 8765 --dart-define-from-file=supabase.dev.json
   Abra a aplicação e "Vendas e encomendas".

## Homologação
1. Confirme as migrations 007 a 012 realmente instaladas no DEV; confira a
   API do schema revenda (não desabilite RLS e não use service_role no Flutter).
2. Use produto/cliente fictícios. Estoque físico 2, custo unitário 89,50,
   preço 119,90. Venda de uma unidade, sem pagamento imediato: físico 2,
   reservado 1, disponível 1, título aberto. Confira o total e a chave.
3. Entregue a unidade: físico 1, reservado 0, disponível 1. Resultado bruto
   30,40 (sem desconto/acréscimo/devolução). Não entregar a mesma unidade de novo.
4. Venda parcelada de 100,01 em 3 parcelas sem entrada:
   33,33; 33,33; 33,35. Confira vencimentos e saldo do banco.
5. Teste desconto por item e global, promoção, entrada recebida e à vista
   recebida (somente dinheiro fictício). Confira conta financeira e título.
   Teste também cartão e liquidação pendente em DEV.
6. Venda encomendada sem saldo com cliente: sem reserva física. Registre
   compra/entrada, depois reserve saldo e faça entrega parcial.
7. Venda a prazo com limite excedido: rejeição sem registros parciais;
   autorize com ADMIN e tente novamente. Venda abaixo de custo: registro
   permitido, entrega bloqueada até autorização ADMIN válida.
8. Cancelar venda sem entrega nem recebimento: reserva liberada e títulos
   cancelados. Venda entregue não pode ser cancelada por esta RPC.
9. Teste ADMIN, OPERADOR e CONSULTA em contas separadas. OPERADOR não vê
   custo/lucro nem cancela; CONSULTA não grava. Teste outra empresa.
10. Abra duas sessões DEV tentando vender a última unidade. Exija uma única
    reserva da venda e nenhuma venda/financeiro parcial na outra sessão.
11. Teste clique duplo, falha de rede, atualização da página e consulta de
    chave antes de repetir. Valide a reserva avulsa vencida sem botão Liberar.

Os testes SQL versionados podem ser usados no ambiente DEV, respeitando os
pré-requisitos descritos nos próprios arquivos. Em especial:
- 007_validar_vendas_encomendas.sql / 009_teste_vendas_encomendas.sql
- 008_validar_contas_receber_credito.sql / 010_teste_contas_receber_credito.sql
- 009_validar_recebimentos_clientes.sql / 011_teste_recebimentos_clientes.sql
Os scripts de teste gravam dados fictícios em transação com ROLLBACK; executar
em sessão única conforme cabeçalho, nunca na produção, e interromper/ROLLBACK
em erro. A compatibilidade dos testes antigos com a migration 012 deve ser
confirmada; os testes existentes não foram executados nesta revisão.

## Limitações da entrega
Revisão estática das migrations e do código fonte. Não havia Flutter, Dart,
PostgreSQL nem conexão Supabase DEV no ambiente de geração; não foi possível
compilar, rodar flutter analyze/test ou validar chamadas reais. Não fazer commit
nem publicar antes dos testes locais e da homologação. Sem conversão automática
de reserva avulsa, recebimentos posteriores, devoluções, juros/multa ajustáveis,
múltiplos meios de pagamento em uma venda ou autorização entre dispositivos.
