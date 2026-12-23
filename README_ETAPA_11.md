# Etapa 11 — Administração de usuários e permissões

Base: commit `9fe3c3b` (etapa 10 homologada). Pacote incremental. Não substituir a pasta inteira.

## Escopo e segurança

- Usuários e permissões: módulo exclusivo de ADMIN, por empresa, com listagem de todos os vínculos locais (incluindo inativos), nome, e-mail da conta, perfil e estado de acesso.
- Vincular uma conta Auth existente, com e-mail confirmado, informando o UUID e o e-mail correspondente, o nome para o primeiro cadastro e o perfil ADMIN, OPERADOR ou CONSULTA. O nome global existente nunca é sobrescrito. O aplicativo não oferece pesquisa global de contas nem faz qualquer escrita em auth.users.
- O proprietário do projeto Supabase cria/convida uma conta Auth quando necessário pela administração do Supabase, fora do Flutter. Não inserir senhas, chaves secretas ou service_role no aplicativo. Esta etapa não implementa criação de contas Auth nem envio de convites por e-mail pelo aplicativo; um fluxo automatizado requer backend autorizado e será uma extensão separada.
- Na seleção de empresas, o usuário autenticado pode copiar seu próprio UUID para solicitar um vínculo. Compartilhar UUID e e-mail apenas com o administrador destinatário; nunca senha, token ou chave secreta.
- Alterar perfil e inativar/reativar apenas o vínculo em uma empresa. Sem exclusão, sem alterar senha, e-mail, estado global, dados de outros inquilinos ou histórico. Perfil inicial sugerido CONSULTA, e alerta ao conceder ADMIN.
- O administrador não pode alterar seu próprio vínculo, inclusive se houver outro ADMIN. Operações concorrentes das RPCs são serializadas por empresa, exigem isolamento READ COMMITTED e revalidam a permissão após aguardar bloqueio; impedem retirada simultânea do último administrador. Alterações com estado/perfil anterior diferente do banco são rejeitadas. O dono do banco continua capaz de administrá-lo diretamente; as regras do aplicativo não substituem a administração privilegiada.
- A RLS existente continua limitada ao próprio vínculo para SELECT direto das tabelas de identidade. As RPCs SECURITY DEFINER têm search_path vazio, filtro de empresa e verificação de autorização; apenas authenticated possui EXECUTE e só ADMIN ativo obtém resultado. Não ampliar grants diretos de escrita. A listagem retorna apenas vínculos da empresa e campos necessários; não retorna credenciais, tokens ou outras empresas.
- Auditoria já instalada na migration 012 registra o INSERT/UPDATE do vínculo, com usuário responsável, empresa, estado e perfil. Não registrar e-mail, nome ou senha nos eventos.
- Inativação/rebaixamento é verificado pelo banco nas próximas consultas usando o mesmo JWT. Menus e dados visualizados anteriormente podem permanecer em memória até atualizar a lista de empresas/reentrar no aplicativo; não se trata de encerramento forçado de todas as sessões Auth.
- A migration 015 não cria tabelas nem modifica as migrations anteriores. Sem dependência Flutter nova.

## 1. Aplicar a migration

No banco **DEV**, como postgres, com migrations 001–014 já aplicadas, executar o arquivo inteiro:

`supabase/migrations/015_administracao_usuarios.sql`

O arquivo inclui BEGIN e COMMIT. Não repetir uma migration aplicada. Se algum erro ocorrer, execute ROLLBACK e interrompa.

## 2. Testes SQL

No DEV, como postgres, com uma conexão sem transação pendente e isolamento READ COMMITTED, executar separadamente, como script completo:

1. `supabase/tests/017_teste_administracao_usuarios.sql`: 37 verificações de administração, autorização, last-admin, escopo, auditoria, rejeição de identidade inválida e reativação.
2. `supabase/tests/002_teste_seguranca_multiempresa.sql`: 15 testes de regressão.
3. `supabase/tests/014_teste_auditoria_rastreabilidade.sql`: 45 testes de regressão.
4. `supabase/tests/013_teste_gestao_financeira_dashboard.sql`: 47 testes de regressão.

Todos os testes usam dados fictícios, transação e ROLLBACK final. Podem consumir números de sequência. Não executar em produção. Se houver erro, execute ROLLBACK; não efetue COMMIT. Não usar as inserções em auth.users do script para cadastrar contas reais.

## 3. Flutter

Após instalar o ZIP na raiz do projeto:

```bat
dart format lib/features/usuarios lib/features/home/home_screen.dart lib/features/empresa/empresa_screen.dart test/usuario_model_test.dart
dart fix --apply --code=curly_braces_in_flow_control_structures lib/features/usuarios
dart format lib/features/usuarios
flutter analyze
flutter test
git status --short
```

Esperados 130 testes (117 anteriores + 13 novos: 11 unitários, 2 de interface). A execução do SDK Flutter e dos scripts no PostgreSQL/Supabase não está disponível no ambiente de preparação; não considerar homologado até os resultados no DEV.

## 4. Homologação funcional

A. ADMIN: abrir módulo Usuários e permissões; conferir lista, perfil e status dos usuários já vinculados. Próprio vínculo não permite edição. A tela inicial deve manter visão operacional e demais módulos.

B. Novo vínculo: usar conta de teste Auth já existente e confirmada, que ainda não tenha vínculo nesta empresa. Se necessário, o proprietário do projeto prepara uma conta de teste no painel do Supabase; confirmar UID/e-mail sem compartilhar credenciais. Escolher perfil CONSULTA. A senha não é pedida nesta tela. Testar também código malformado, e-mail divergente, vínculo duplicado e perfil inválido (SQL).

C. Entrar na conta de teste. Ela deve enxergar a empresa depois de atualizar a seleção. Voltar como ADMIN, alterar o perfil para OPERADOR e verificar menus. Inativar o vínculo, confirmar que o usuário não enxerga a empresa após atualizar empresas ou autenticar novamente, então reativar. Preferir uma conta separada dos perfis já homologados. Devolver a conta de teste ao estado pretendido ao concluir; não apagar histórico.

D. Com CONSULTA e OPERADOR, módulo ausente e RPCs bloqueadas. Confirmar que a alteração de vínculo não muda outra empresa, não altera a conta Auth e não permite autorrebaixamento. Para testes manuais de segurança concorrente, utilizar duas sessões de banco e duas contas ADMIN fictícias em empresa de teste, nunca a empresa real: uma transação altera o vínculo da outra conta, a segunda deve aguardar o lock e ser rejeitada após a confirmação da primeira. Não remover administradores do DEV real para simular última conta.

E. Conferir auditoria em `revenda.auditoria_evento` com `nm_tabela='usuario_empresa'` e empresa correta. Consultar somente as chaves, perfil e status; não consultar senhas ou tokens. O perfil anterior e posterior devem aparecer para alteração real e o ator deve corresponder ao administrador. A interface de auditoria pertence à etapa 12.

F. Verificar em navegador largo/estreito e no dispositivo Android quando disponível. Testar erro de rede: ao voltar a conexão, atualizar lista antes de repetir a operação.

## 5. Git

Somente após testes e homologação:

```bat
git add lib/features/usuarios lib/features/home/home_screen.dart lib/features/empresa/empresa_screen.dart supabase/migrations/015_administracao_usuarios.sql supabase/tests/017_teste_administracao_usuarios.sql test/usuario_model_test.dart README_ETAPA_11.md
git status
git commit -m "Etapa 11 - Administracao de usuarios e permissoes"
git push origin main
```

Não adicionar `validar_recebimento_62.sql`. A documentação da homologação deve ser registrada antes do commit.

## Homologacao final - 23/12/2026
- Migration 015 aplicada com sucesso.
- 37 testes SQL de administracao de usuarios aprovados.
- 107 testes SQL de regressao aprovados.
- Flutter Analyze sem ocorrencias e 130 testes aprovados.
- Perfis ADMIN, CONSULTA e OPERADOR homologados no DEV web.
- Inclusao, alteracao, inativacao e reativacao de vinculos aprovadas.
- Auditoria funcional dos eventos 2936 a 2939 validada.
- Validacao em dispositivo Android pendente.
