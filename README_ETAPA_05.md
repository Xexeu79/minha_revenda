# Minha Revenda — Etapa 05: Estoque, reservas e inventário

Base: etapa 04, commit aa67158. Acrescenta cinco arquivos em
lib/features/estoque, um teste e este README; substitui home_screen.dart.
Requer os módulos anteriores e as migrations já validadas. Sem novas
migrations, novas dependências, chaves ou alterações nas políticas.

## Funções e permissões
- Posição física, reservada, disponível, em compra e alertas por produto;
  pesquisa por nome, filtros ativo/inativo e reposição, paginação.
- ADMIN/CONSULTA: custo médio por produto (até oito casas), custo total por
  produto, data e livro de movimentos, inventários finalizados.
- OPERADOR: números de disponibilidade sem valores de custo de estoque,
  histórico de reservas autorizado pela RLS. ADMIN/OPERADOR registram
  reservas manuais; OPERADOR libera apenas as próprias. Reserva vinculada
  a venda só pode ser liberada pelo fluxo de venda (migration 007).
- ADMIN: saldo inicial, bonificação, ajuste de entrada e saída, perda,
  avaria, extravio e brinde. Saídas não podem consumir saldo reservado.
  Saldo inicial antes do primeiro movimento. Bonificação tem custo zero.
  Ganho/ajuste sem saldo anterior requer custo total documentado (zero
  explícito permitido); demais ajustes/saídas usam custo médio no servidor.
  Valores manuais na interface até 999.999.999.999,99.
- ADMIN: inventário com um ou vários produtos explicitamente contados;
  divergências geram movimentos atômicos. Não presume saldo zero de
  produtos ausentes da contagem. Nenhum ajuste direto em tabelas.
- Antes de finalizar o inventário, o aplicativo confere o saldo, reservas e
  a versão de saldo observada. Como a RPC não recebe uma versão esperada,
  a conferência não elimina a janela de concorrência entre consulta e
  execução. Suspenda operações durante a contagem física e finalização.
- Datas em horário de Brasília. Reservas podem ter vencimento opcional;
  não alteram o custo nem o estoque físico. Reserva vencida deixa de
  consumir disponibilidade, independentemente de liberação manual.
- UUID de operação por lançamento. Em caso de retorno incerto, bloqueia
  repetição na tela; retorne ao histórico e confirme antes de novo envio.
- Consultas paginadas; sem cálculo de saldo contábil em Flutter. Recebimentos,
  vendas e devoluções continuam nos respectivos módulos.

## Instalação
1. Versionar o README da etapa 03, se ainda estiver pendente e for o
   documento esperado. Confirmar git status limpo; parar Flutter (q).
2. Extrair o ZIP na raiz do projeto (substitui home_screen.dart).
3. dart format lib test
   dart fix --apply
   dart format lib test
   flutter analyze
   flutter test
   flutter run -d web-server --web-hostname localhost --web-port 8765 --dart-define-from-file=supabase.dev.json
4. Abrir http://localhost:8765, entrar na empresa DEV e selecionar Estoque.
   Se algum objeto não estiver disponível, conferir Data API e exposição do
   schema revenda: vw_estoque_disponivel, vw_estoque_custo, estoque_saldo,
   estoque_movimento, estoque_reserva, inventario, inventario_item,
   produto, cliente e as RPCs fn_registrar_movimento_estoque,
   fn_reservar_estoque, fn_liberar_reserva_estoque, fn_registrar_inventario.
   Não ampliar grants nem desabilitar RLS.

## Homologação DEV (produto 101)
Estado inicial confirmado pela compra 58: 2 unidades, custo total 179,00,
custo médio 89,50 e estoque mínimo 1. Sem outras movimentações:
1. Abrir detalhe e confirmar a entrada de compra nº 177.
2. Reservar 1 unidade, opcionalmente para cliente cadastrado.
   Físico 2 / reservado 1 / disponível 1; alerta de reposição sim.
   Custo total permanece 179,00. Liberar a reserva com motivo de teste.
   Físico 2 / reservado 0 / disponível 2.
3. Registrar bonificação de 1 unidade (sem custo). Físico 3, custo total
   179,00, médio 59,66666667. Registrar um brinde de 1 unidade.
   Físico 2, custo total 119,33, médio 59,66500000.
4. Inventário sem divergência: contar as 2 unidades. Nenhuma movimentação
   de ajuste deve ser criada; inventário permanece no histórico. Para
   testar divergências em DEV, faça contagem fictícia separada sabendo que
   o banco aplicará o ajuste real no estoque de desenvolvimento.
5. Conferir produto, estoque_saldo, estoque_movimento, estoque_reserva,
   inventario e inventario_item no DBeaver como postgres. As views com
   filtro auth.uid() não retornam dados no DBeaver sem sessão autenticada.
6. Testar ADMIN, OPERADOR e CONSULTA em contas distintas se disponíveis.

Revisão estática contra migration 006 e complementos 007/010. O Flutter e
Dart não estão instalados no ambiente gerador, então compilar e validar no
Windows. Dez testes unitários novos; 39 testes totais esperados.
