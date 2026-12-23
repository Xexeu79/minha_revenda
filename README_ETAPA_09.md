# Etapa 09 — Gestão financeira (complemento para homologação)

Base: pacote atualizado fornecido após homologação parcial, commit anterior 1fbd2a4.
Apenas arquivos do módulo financeiro, migrations e testes/documentação deste pacote são substituídos.

## Banco
Aplicar primeiro `supabase/migrations/014_seguranca_gestao_financeira.sql` no projeto DEV, como postgres, no DBeaver (executar script completo). Requer migrations 001–013. A migration 014 restringe exclusivamente ao ADMIN o registro **manual** de receita/despesa, saldo inicial e transferência. Estorno manual já era exclusivo do ADMIN. Mantém as permissões e funções operacionais de vendas/recebimentos, políticas RLS e dados existentes. Acrescenta indicador de estorno à view de extrato, nomes à agenda e RPC de leitura de saldo de abertura por período/conta. A RPC é SECURITY INVOKER com restrição ADMIN/CONSULTA. Não altera a migration 004 nem as tabelas. Não executar novamente caso já aplicada.

Acesso ao módulo:
- ADMIN: consulta e operações manuais; cadastro de conta usa grants de coluna e RLS existentes.
- CONSULTA: somente leitura.
- OPERADOR: sem gestão financeira, mas mantém operações comerciais autorizadas e política anterior de leitura dos próprios movimentos.

Testar no DBeaver como postgres, em DEV, cada script completo, separadamente:
1. `016_teste_seguranca_gestao_financeira.sql` (resultado APROVADO antes do ROLLBACK).
2. `006_teste_estrutura_financeira.sql` (atualizado para que apenas ADMIN faça lançamentos manuais).
3. `014_teste_auditoria_rastreabilidade.sql` (atualizado para validar o operador através de recebimento comercial, não receita avulsa).
4. `013_teste_gestao_financeira_dashboard.sql`, e demais regressões existentes.
Os testes criam dados fictícios em transações com ROLLBACK; podem consumir números de sequência. Se algum erro ocorrer, interrompa e execute ROLLBACK. Não executar COMMIT nos testes.

## Flutter
Após aplicar o banco, extrair ZIP incremental sobre a raiz existente. Executar:
```bat
dart format lib/features/financeiro test/financeiro_model_test.dart
dart fix --apply --code=curly_braces_in_flow_control_structures lib/features/financeiro
dart format lib/features/financeiro
flutter analyze
flutter test
git status --short
```
Esperados 100 testes Flutter (95 anteriores + 5 adicionais). Não executados neste ambiente sem SDK Flutter nem banco Supabase acessível.

## Homologação da interface
- Contas: saldo consolidado (inclui contas inativas) separado de saldo das ativas. ADMIN cria/edita/inativa/reativa sem excluir histórico. Verifique saldo e liquidações pendentes antes de inativar.
- Extrato: valores assinados, totais e saldo de abertura/fechamento, indicação ESTORNADO inclusive se estorno fora do período. Estorno indisponível em originais já estornados; banco continua bloqueando duplicidade. Confirmação mostra código, conta e valor.
- Realizado: abertura, entradas, saídas, variação e fechamento no período e conta selecionados. Entradas e saídas incluem transferências internas e estornos; não são receita/lucro. Consultas paginadas podem refletir alterações concorrentes; atualize para reconciliar.
- Previsto: saldo de pendências agrupado por mês ou sem data, com nomes, incluindo créditos e liquidações pendentes; não é saldo em caixa.
- Despesa avulsa: categoria opcional dentre as ativas.
- Erros de regra de negócio conhecidos e resultados incertos tratados separadamente; em resultado incerto, atualizar e conferir o extrato pelo identificador informado antes de repetir.

Não modifiquei a regra de saldo inicial: banco continua permitindo no máximo um lançamento inicial por conta (mesmo após estorno). A regra de exigir ausência de todas as movimentações anteriores precisa de decisão de negócio separada. Não foi criado dashboard gerencial nesta etapa.
Validar transferência existente no DEV (movimentos 226 e 227; clicar apenas em um deles para estornar ambos), e comparar saldos. Confirmar perfis CONSULTA e OPERADOR após atualização. Revalidar criação/edição de conta e despesa categorizada. Não efetuar commit/push antes dos resultados.

## Homologacao final - 23/12/2026
- Migration 014 aplicada e teste 016 aprovado.
- 126 testes SQL de regressao aprovados. - Flutter Analyze sem erros e 100 testes aprovados. - Homologacao funcional e permissoes dos tres perfis aprovadas no DEV. - Saldo financeiro reconciliado em R$ 735,80.
