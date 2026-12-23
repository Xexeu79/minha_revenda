# Etapa 10 — Relatórios e dashboard gerencial

Base: commit `9a85349` (etapa 09 homologada). Pacote incremental; extrair na raiz existente do projeto.

## Escopo

- Habilita o módulo Relatórios gerenciais para ADMIN e CONSULTA, exclusivamente leitura; OPERADOR mantém a visão operacional da página inicial.
- Consome somente a RPC `revenda.fn_dashboard_gerencial(p_empresa,p_inicio,p_fim)`, existente desde a migration 011. Todas as métricas do painel vêm da mesma resposta; não usa valores fixos ou consultas a tabelas sem proteção.
- Período inclusivo, até 366 dias, sem futuro, com atalhos para mês atual, mês anterior e ano atual. Datas de referência em Brasília, como nos módulos anteriores. A posição atual continua explicitamente datada pelo servidor e independente do filtro.
- Resultado: receita de produtos líquida de devoluções, CMV, lucro e margem bruta, resultado financeiro, taxas efetivas, despesas avulsas, ajustes de estoque e resultado gerencial. Receitas avulsas não classificadas aparecem separadamente e não compõem resultado.
- Gráfico de barras horizontais divergentes: valores negativos à esquerda, positivos à direita, mesma escala por gráfico, valores textuais inclusive zero. É uma comparação dos indicadores do período e não uma série histórica. Lucro bruto e resultado são subtotais; não devem ser somados novamente às parcelas.
- Caixa no período: saldos de abertura/fechamento, variação, entradas/saídas brutas e composição dos movimentos. Não confundir caixa com resultado. Valores de pagamentos, reembolsos e despesas da composição têm sinal de saída; estornos podem inverter esse sinal.
- Desempenho comercial: vendas registradas/canceladas e unidades entregues/devolvidas; top 5 produtos e top 5 clientes por receita líquida entregue. Vendas sem cliente não aparecem no ranking de clientes.
- Despesas avulsas por categoria: valores originais, estornos e líquido, inclusive sem categoria e líquido negativo.
- Posição atual: caixa total (inclui contas inativas), estoque a custo, saldos a receber/a pagar, vencidos, sem vencimento, cartão a liquidar, créditos de devolução e métricas operacionais. Percentual vencido = saldo vencido / saldo a receber atual, sem taxa quando o denominador é zero ou negativo.
- Interface com largura máxima, adaptação desktop/mobile, estados de carregamento, erro, nova tentativa e listas vazias. Correção visual: zero monetário sem sinal; cartão de resultado gerencial em destaque da cor principal quando positivo, de erro quando negativo e neutro quando zero. Sem dependências novas.
- Não altera dados, grants, RLS, migrations ou módulos anteriores, salvo o acesso pelo menu. Não é DRE contábil/fiscal nem projeção de saldo.

## Instalação e validação estática

Não há migration nova. O banco DEV deve estar com migrations 001–014 aplicadas, conforme a etapa 09.

No CMD:

```bat
cd /d C:\projetos\minha_revenda
dart format lib/features/relatorios lib/features/home/home_screen.dart test/gerencial_model_test.dart
dart fix --apply --code=curly_braces_in_flow_control_structures lib/features/relatorios
dart format lib/features/relatorios
flutter analyze
flutter test
git status --short
```

Esperados 117 testes (100 anteriores + 17 novos): 13 de contrato/período/permissão e 4 de interface (320px, 1200px, listas vazias e destaque de prejuízo). O pacote de correção visual preserva a correção do mapa de teste para admitir margem nula. O SDK Flutter e o acesso ao banco DEV não estão disponíveis no ambiente de preparação do pacote; a execução é necessária antes do commit.

## Homologação no DEV

1. Abrir como ADMIN. Em Relatórios gerenciais, conferir nome da empresa, período padrão e cartões.
2. Comparar o saldo de fechamento do período atual e o saldo atual com Gestão financeira. Sem novos movimentos desde a etapa 09, o caixa atual deve permanecer R$ 735,80. A receita de produtos e o resultado gerencial não precisam coincidir com esse saldo.
3. Validar os valores contra a RPC, simulando o mesmo usuário no DBeaver. Exemplo (substituir UUID e ID pela empresa/usuário DEV autorizados; executar tudo na mesma conexão):

```sql
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '<UUID_DO_ADMIN>', true);
SELECT set_config('request.jwt.claims',
                  '{"sub":"<UUID_DO_ADMIN>","role":"authenticated"}', true);
SELECT jsonb_pretty(revenda.fn_dashboard_gerencial(
    91, DATE '2026-12-01', DATE '2026-12-23'
));
ROLLBACK;
```

O exemplo usa o período da homologação em 23/12/2026; atualizar datas conforme o teste. Não usar postgres sem simular o usuário, pois auth.uid() estará vazio. Se falhar, execute ROLLBACK antes de continuar.

4. Conferir resultado, caixa, rankings e categorias com o mesmo período/empresa. Despesas de teste estornadas no mesmo período devem ter líquido zero, e transferências internas não alteram o resultado.
5. Mês anterior e período sem vendas: manter a posição atual separada; listas vazias e margem nula devem aparecer corretamente. Testar data inválida, início maior que fim, data futura e intervalo de mais de 366 dias.
6. Confirmar que CONSULTA vê os mesmos números do ADMIN e nenhuma ação de escrita; OPERADOR não vê o módulo nem consegue executar a RPC (teste 013 já contempla esse bloqueio).
7. Redimensionar navegador; conferir no celular Android quando disponível. Nenhum texto ou gráfico deve produzir overflow.
8. Regressão SQL: executar `supabase/tests/013_teste_gestao_financeira_dashboard.sql` em DEV como postgres (script completo, finaliza com ROLLBACK; esperado 47 testes aprovados). Não aplicar novamente migrations já instaladas.

## Git

Somente após homologação e testes aprovados:

```bat
git add lib/features/relatorios lib/features/home/home_screen.dart test/gerencial_model_test.dart README_ETAPA_10.md
git status
git commit -m "Etapa 10 - Relatorios e dashboard gerencial"
git push origin main
```

Não adicionar `validar_recebimento_62.sql`, arquivo local não relacionado.

## Homologacao final - 23/12/2026
- Flutter Analyze sem ocorrencias e 117 testes aprovados.
- Regressao SQL 013: 47 testes aprovados.
- Permissoes ADMIN, CONSULTA e OPERADOR validadas.
- Dashboard, filtros e conciliacao financeira homologados no DEV web.
- Saldo atual reconciliado em R$ 735,80.
- Validacao em dispositivo Android pendente.
