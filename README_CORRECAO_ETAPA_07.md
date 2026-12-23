# Minha Revenda — Etapa 07: confirmação de operações financeiras

Correção incremental após homologação do recebimento #62: baixa de
R$ 180,00 do título #200 (venda #213), PIX liquidado e estorno registrado.
O título retornou ao saldo de R$ 200,00, mas o aplicativo apresentou
"Resultado incerto" apesar de o detalhe mostrar a mesma chave de estorno.

## O que muda

- Caso a resposta de registrar, liquidar ou estornar falhe, uma consulta
  de leitura confirma se aquela chave foi registrada na empresa. Para
  liquidação/estorno, confere também forma/título de origem do recebimento.
- Nenhuma RPC de gravação é repetida automaticamente.
- Se o registro ainda não for encontrado, preserva a falha: ausência de
  registro não significa rollback nem autoriza repetição.
- Ao atualizar o detalhe após resultado incerto, a chave exata no
  histórico confirma a operação e remove o alerta. O estado "Estornado"
  por si só não confirma uma chave diferente.
- A confirmação manual do histórico também limpa a mensagem de erro
  antiga e recarrega o detalhe. Use-a somente após conferência real.
- Acrescenta sete testes de confirmação e reconciliação.

Não conclui qual foi a falha original de resposta no ambiente Windows.
Nenhum SQL de gravação, migration, permissão ou configuração foi alterado.
O tratamento de falhas e o bloqueio permanecem locais ao módulo/tela.

## Instalação (DEV)

1. Pare Flutter com q. Confira git status e preserve mudanças locais.
   O pacote substitui receber_repository.dart e receber_screen.dart
   pela versão gerada a partir da Etapa 07. Não altera outros módulos.
2. CMD:
   cd /d C:\projetos\minha_revenda
   powershell -NoProfile -Command "Expand-Archive -LiteralPath '%USERPROFILE%\Downloads\minha_revenda_etapa07_correcao_confirmacao.zip' -DestinationPath 'C:\projetos\minha_revenda' -Force"
   dart format lib/features/receber test/receber_confirmacao_test.dart
   flutter analyze
   flutter test
3. Esperado: 68 + 7 = 75 testes, caso todos passem. Reinicie o Flutter
   DEV com a configuração habitual e reteste em operações fictícias.

Não estorne novamente o recebimento 62. Consulte seu histórico. O SQL
opcional de conferência é somente SELECT e verifica o movimento de caixa
original e o movimento de estorno vinculado. As operações futuras devem
exibir o estado confirmado sem alerta se a chave já estiver no banco.

A revisão no ambiente gerador foi estática. Não havia Flutter/Dart
disponíveis para executar analyze ou os novos testes.
