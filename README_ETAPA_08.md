# Minha Revenda — Etapa 08: pós-venda e renegociações

**Pré-requisito:** Etapa 07 + correção de confirmação (75 testes aprovados pelo usuário)
e banco DEV com migrations 001 a 012. Não aplicar por cima de uma versão anterior.

## Instalação
1. Pare o Flutter, confirme a Etapa 07 no Git (incluindo a correção).
2. Extraia o ZIP na raiz de C:\projetos\minha_revenda.
3. Abra **somente no banco DEV**, no DBeaver ou SQL Editor do Supabase,
   `supabase/migrations/013_renegociacao_conferida.sql`. Confira a conexão e execute
   o arquivo inteiro. Essa migration cria/atualiza exclusivamente uma função de
   conferência; não altera tabelas nem modifica dados atuais. Ela usa SECURITY
   INVOKER, RLS e a função original que exige ADMIN. Não execute novamente as
   migrations 001–012. Não exponha nenhuma credencial no chat ou no Git.
4. No DEV, execute `supabase/tests/015_teste_renegociacao_conferida.sql` inteiro,
   em uma única sessão privilegiada de teste. Esperam-se três avisos TESTE OK
   e ROLLBACK. Os registros fictícios são revertidos, mas sequências podem
   avançar. Se houver erro, interrompa e execute ROLLBACK. Não use em produção.
5. No CMD:

```cmd
cd /d C:\projetos\minha_revenda
dart format lib/features/posvenda lib/features/home/home_screen.dart test/pos_venda_model_test.dart
flutter analyze
flutter test
flutter run -d web-server --web-hostname localhost --web-port 8765 --dart-define-from-file=supabase.dev.json
```

O ZIP substitui apenas home_screen.dart (base da Etapa 07) e adiciona arquivos.
Os módulos vendas e receber, a correção de confirmação da Etapa 07,
pubspec.yaml, configurações de ambiente e credenciais não são substituídos.
Se você alterou home_screen.dart localmente após a Etapa 07, faça backup e
confira o diff antes de substituir.

A tela antiga de Vendas pode ainda dizer “futuro módulo de devoluções”.
É apenas um texto antigo: use o menu Devoluções. Não foram sobrescritos
os modais já corrigidos. A mensagem pode ser atualizada manualmente.

## Funcionalidades

- **Devoluções**: três abas (vendas entregues, devoluções/créditos, renegociações).
  Consulta por cliente, número, paginação. Seleção por entrega, quantidade
  remanescente, motivo, data, condição apta para revenda ou avaria. Troca é
  vínculo opcional a uma outra venda já cadastrada do mesmo cliente.
  A estimativa de produtos usa rateio cumulativo em centavos; a confirmação
  oficial é o resultado persistido no banco, que recalcula acréscimo financeiro,
  abatimentos, crédito e desconto. Venda com títulos renegociados bloqueada.
- **Crédito**: histórico e saldo por devolução; abatimento de outro título do
  mesmo cliente identificado, ou reembolso já efetivamente pago, com conta,
  forma, valor, data e motivo. Reembolso pode ser parcial e pode ser feito
  em venda anônima; aplicação em outro título não pode ser anônima.
  Não há integração para transferir dinheiro. Nunca registrar pagamento
  que não ocorreu, nem reenviar dinheiro por causa de uma falha na tela.
- **Renegociações**: cliente ativo, títulos com saldo, periodicidade mensal,
  semanal ou quinzenal, primeiro vencimento, desconto/acréscimo, juros/multa.
  Mostra proposta antes de confirmar; a migration 013 valida cada saldo
  original gravado na mesma transação e reverte tudo se houver mudança
  concorrente, inclusive mudanças que preservam o total. Os títulos antigos
  ficam RENEGOCIADA e os novos são recebíveis no módulo da Etapa 07.
- **Segurança**: ADMIN registra operações, outros perfis consultam com RLS.
  Todas as escritas são RPCs, sem instruções diretas de UPDATE/INSERT pelo
  aplicativo. Chaves UUID fixas por ação; reconciliação da resposta pela
  chave e empresa/registro de origem; sem repetição automática de RPC.
  Resultado incerto bloqueia nova ação no mesmo escopo durante a instância
  do módulo. Consulte a chave. Se ainda não localizado, não repita; confirme
  os dados no banco. Bloqueio não persiste ao sair do módulo/reiniciar.
  A confirmação da chave representa o registro persistido, não o pagamento
  efetivamente feito por um banco externo.

## Homologação DEV

Use registros fictícios. Não repita uma operação com nova chave se houver
resposta incerta, e não teste com transações reais.

| Caso | Ação | Resultado esperado |
|---|---|---|
| D1 | Entregar venda de R$ 200,00 ainda não paga; devolver 1 unidade apta | Saldo do título diminui R$ 200,00; estoque aumenta 1; sem crédito/reembolso |
| D2 | Venda de R$ 200,00 entregue e paga; devolver unidade apta | Crédito R$ 200,00; estoque aumenta 1; caixa não muda neste momento |
| D3 | Devolver unidade avariada, sem recuperação | Sem entrada no estoque; ajuste financeiro conforme pagamento da venda |
| D4 | Devolver somente 1 de 3 unidades e depois o restante | Quantidade não ultrapassa entregue; valores rateados totalizam receita da entrega |
| D5 | Título aberto de outro cliente ou da venda original | Não disponibilizado para aplicação de crédito; banco protege |
| D6 | Crédito de R$ 200,00, aplicar R$ 80,00 a título elegível | Saldo do crédito R$ 120,00; título reduz R$ 80,00; sem caixa |
| D7 | Registrar reembolso efetivamente pago de R$ 120,00 (simulado DEV) | Crédito zerado; saída financeira de R$ 120,00; histórico vinculado |
| D8 | Venda anônima com crédito | Reembolso permitido; aplicação em título de cliente não |
| R1 | Títulos de R$ 100,00 e R$ 50,00 do mesmo cliente, desconto R$ 5,00 | Novo total R$ 145,00; 3 parcelas R$ 48,33, R$ 48,33, R$ 48,34 |
| R2 | Receber um título selecionado em outra sessão antes de confirmar proposta | A renegociação é rejeitada integralmente, sem novos títulos |
| R3 | Receber primeira nova parcela no módulo Contas a receber | Baixa do novo título, sem reabrir os originais |
| S1 | Abrir como OPERADOR ou CONSULTA | Consulta permitida; gravação desabilitada; RPC original protege |
| S2 | Abrir confirmação e clicar fora/Voltar; reabrir | Nenhum registro criado, sem tela vermelha |
| S3 | Falha de comunicação após confirmar | Consultar mesma chave, sem nova operação automática |

Consulta de integridade da migration (somente leitura):
```sql
select p.proname, pg_get_function_identity_arguments(p.oid) as argumentos,
       p.prosecdef as security_definer
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname='revenda' and p.proname='fn_renegociar_cliente_conferido';
```
Esperado: uma função, security_definer = false.

## Limites e validação

- Datas personalizadas por parcela não foram expostas nesta etapa; outras
  funcionalidades de cronograma da venda já existentes permanecem.
- Sem reversão de devolução/renegociação nem conciliação de venda já
  renegociada; operações registradas não devem ser apagadas.
- Troca não cria venda nova ou quita automaticamente seu saldo. Cadastre a nova
  venda e, se houver crédito e título elegível, aplique-o explicitamente.
- Sem correção parcial de recebimento nesta etapa.
- 15 novos testes Dart (expectativa: 90 no total, se a base tem 75), mais
  teste SQL de rollback/conferência/perfil. Revisados estaticamente no ambiente
  de entrega; Flutter, Dart, PostgreSQL e Supabase não disponíveis para executar
  os testes aqui. Só considerar homologado após rodar no DEV.
