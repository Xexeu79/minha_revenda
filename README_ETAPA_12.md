# Etapa 12 — Interface de auditoria e rastreabilidade

Base: commit `92ffbdb` (etapa 11 homologada, 130 testes Flutter). ZIP incremental: substituir apenas os oito arquivos entregues, mantendo o restante do projeto.

## Escopo

- Módulo Auditoria exclusivo de ADMIN da empresa selecionada, somente consulta.
- Período inclusivo (horário de Brasília), com atalhos Hoje, Últimos 7 dias e Este mês. A consulta geral inicial corresponde aos últimos sete dias, incluindo hoje. Até 366 dias; datas invertidas e futuras não são permitidas.
- Filtros cumulativos por tabela (49 tabelas), ação (inclusão, alteração, exclusão) e responsável/origem. Selecionar um vínculo da empresa, operações do banco, usuários autenticados ou informar um UUID histórico. Nome exibido é o nome atual do vínculo, não uma fotografia histórica; quando não localizado, mostrar UUID do responsável. Não exibir e-mails, senhas, tokens nem nomes de clientes da trilha.
- 50 eventos por página; próxima/anterior com cursor exclusivo por código decrescente, sem OFFSET e sem contagem total. O contador mostra somente os eventos da página. A consulta relacionada também é paginada. Não há snapshot persistente entre requisições; alterações concorrentes podem aparecer ao atualizar, inclusive uma transação que confirme após a leitura da página. Atualizar reinicia a paginação.
- Agrupar eventos da página por cd_operacao, quando presente; ou nr_transacao, quando não há código de operação. Um grupo pode continuar em outras páginas. Botão Ver relacionados consulta uma referência exata em todas as datas, sempre da mesma empresa. Detalhe permite consultar a transação mesmo se houver código de operação. Retornar aos filtros reinicia a consulta principal.
- Detalhe: ação, tabela física, responsável e UUID/origem/papel, data/hora, chave atual/anterior, operação, transação, campos alterados e valores antes/depois. Identificadores bigint e componentes da chave são transportados como texto para preservar a precisão no navegador.
- Valores: NULL registrado => Nulo; valor 0 => 0; false => Não; campo ausente => Não registrado; lado inexistente (antes de INSERT/depois de DELETE) => Não se aplica. Uma atualização pode ter ambos os objetos vazios e apenas nomes de campos. Não se trata de reconstrução de uma linha completa, DRE ou consulta dos dados pessoais atuais.
- Migration 012 permanece intacta: captura transacional, sem registros retroativos, sem auditoria dos SELECTs ou de operações revertidas, sem registrar valores de campos pessoais e sem alteração/exclusão de trilha. Migration 016 acrescenta uma RPC SECURITY INVOKER, com search_path vazio, EXECUTE apenas para authenticated e verificação de ADMIN ativo; a RLS original permanece em vigor. Não altera grants de tabelas, tabelas, triggers ou registros.
- Permissões aplicadas pelo banco a cada consulta; o aplicativo verifica também a sessão e empresa. Dados já exibidos podem permanecer até a próxima consulta/atualização de sessão (não há revogação remota de informações já entregues ao dispositivo). Não há exportação, edição, exclusão ou limpeza de histórico nesta etapa.

## 1. Aplicar a migration

No Supabase **DEV**, DBeaver conectado como postgres, migrações 001 a 015 instaladas:

`supabase/migrations/016_consulta_auditoria.sql`

Executar o arquivo inteiro uma vez (BEGIN/COMMIT). Em erro, interromper e executar ROLLBACK. Não reaplicar uma migration já confirmada.

## 2. Testes SQL

No DEV, executar integralmente cada arquivo, como postgres, numa sessão sem transação pendente:

1. `supabase/tests/018_teste_consulta_auditoria.sql` — 30 verificações.
2. `supabase/tests/014_teste_auditoria_rastreabilidade.sql` — 45 verificações.
3. `supabase/tests/017_teste_administracao_usuarios.sql` — 37 verificações.
4. `supabase/tests/002_teste_seguranca_multiempresa.sql` — 15 verificações.

Todos usam fixtures fictícias com ROLLBACK final. Sequências podem avançar; não usar em produção. Em erro, ROLLBACK e reportar o resultado, sem executar COMMIT de testes. O teste 018 cria contas Auth exclusivamente fictícias dentro da transação, como as suítes anteriores.

## 3. Flutter

Na raiz C:\projetos\minha_revenda:

```bat
dart format lib/features/auditoria lib/features/home/home_screen.dart test/auditoria_model_test.dart
flutter analyze
flutter test
git status --short
```

Esperados 151 testes (130 anteriores + 19 unitários + 2 de interface). O SDK Flutter e PostgreSQL não estão instalados no ambiente de preparação. Os scripts e a compilação precisam ser validados no DEV; não considerar homologado antes dos resultados.

## 4. Homologação web

1. ADMIN: abrir Auditoria. A primeira página deve exibir até 50 eventos da empresa. Conferir filtros aplicados, nomes, datas, chaves, origem e quantidade por página. Avançar e voltar; atualizar deve reiniciar na primeira página.
2. Selecionar Hoje, tabela Usuários e permissões, ação Alteração, responsável Richard Costa (ou UUID correspondente). Na empresa de homologação 91, conferir eventos 2939, 2938, 2937 de 23/12/2026; IDs podem ter sido superados por eventos posteriores. O filtro Inclusão permite recuperar 2936. Abrir o detalhe de 2939: sn_ativo Não -> Sim; 2938 Sim -> Não; 2937 CONSULTA -> OPERADOR. Campos não capturados não representam nulo.
3. Selecionar Movimentos de caixa; localizar uma transferência e abrir os eventos da operação e da transação. Por exemplo, operação do estorno com UUID ece8a629-279b-4591-8145-85580f09130a da etapa 09; se o evento anteceder a instalação da auditoria, não haverá registro retroativo. Usar um evento efetivamente encontrado. Detalhes podem registrar somente chaves, não o valor do movimento.
4. Testar período anterior sem registros, filtros sem resultado, datas inválidas, período invertido, futuro, acima de 366 dias. Confirmar que filtros inválidos não substituem a consulta aplicada. Conferir operações do banco e UUID de usuário, sem resultados se não houver correspondente.
5. CONSULTA/OPERADOR: módulo não disponível. Os testes SQL verificam bloqueios da RPC e preservação das regras de RLS também usando a referência de uma operação/transação. Não alterar o único ADMIN de uma empresa real.
6. Conferir navegador largo e estreito, e posteriormente Android físico. Confirmar que o detalhe fecha e permite retornar à consulta relacionada e aos filtros principais.

### Conferência SQL somente leitura (opcional)

```sql
SELECT cd_auditoria_evento,dt_evento,nm_tabela,tp_acao,
       cd_usuario,js_chave,ar_campos_alterados,js_antes,js_depois,
       cd_operacao,nr_transacao
FROM revenda.auditoria_evento
WHERE cd_empresa=91 AND nm_tabela='usuario_empresa'
  AND cd_auditoria_evento IN (2936,2937,2938,2939)
ORDER BY cd_auditoria_evento DESC;
```

Conferir registros no DEV; não modificar a trilha.

## 5. Git

Após aprovação dos testes e homologação funcional, registrar os resultados neste README:

```bat
git add lib/features/auditoria lib/features/home/home_screen.dart supabase/migrations/016_consulta_auditoria.sql supabase/tests/018_teste_consulta_auditoria.sql test/auditoria_model_test.dart README_ETAPA_12.md
git status
git commit -m "Etapa 12 - Interface de auditoria e rastreabilidade"
git push origin main
```

Não adicionar `validar_recebimento_62.sql`. Não realizar commit/push antes da homologação.

## Homologacao final - 23/12/2026
- Migration 016 aplicada com sucesso.
- 30 testes SQL de consulta de auditoria aprovados.
- 97 testes SQL de regressao aprovados.
- Flutter Analyze sem ocorrencias e 151 testes aprovados.
- Filtros, paginacao, detalhamento e agrupamento homologados no DEV web.
- Permissoes ADMIN, CONSULTA e OPERADOR validadas.
- Trilha de auditoria e RLS preservadas.
- Validacao em dispositivo Android pendente.
