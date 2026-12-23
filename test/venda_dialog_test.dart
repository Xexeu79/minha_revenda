import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minha_revenda/features/vendas/venda_dialog.dart';

void main() {
  for (final caso in <(String, bool?)>[
    ('clicar fora', null),
    ('Voltar', false),
    ('Confirmar', true),
  ]) {
    testWidgets('Modal de venda: ${caso.$1}', (tester) async {
      var finalizado = false;
      var confirmacoes = 0;
      bool? resultado;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    final controller = TextEditingController();
                    try {
                      resultado = await mostrarModalVenda<bool>(
                        context: context,
                        builder: (ctx) => StatefulBuilder(
                          builder: (ctx, mudar) => AlertDialog(
                            title: const Text('Autorizar venda'),
                            content: TextField(controller: controller),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Voltar'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Confirmar'),
                              ),
                            ],
                          ),
                        ),
                      );
                      if (resultado == true) {
                        expect(controller.text, 'Teste');
                        confirmacoes++;
                      }
                    } finally {
                      controller.dispose();
                      finalizado = true;
                    }
                  },
                  child: const Text('Abrir modal'),
                ),
              ),
            ),
          ),
        ),
      );
      // Repetir o fechamento exercita a criacao e descarte dos controladores.
      for (var tentativa = 1; tentativa <= 2; tentativa++) {
        finalizado = false;
        await tester.tap(find.text('Abrir modal'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Teste');
        await tester.pumpAndSettle();
        if (caso.$2 == null) {
          await tester.tapAt(const Offset(10, 10));
        } else {
          await tester.tap(find.text(caso.$1));
        }
        await tester.pump();
        expect(finalizado, isFalse);
        await tester.pumpAndSettle();
        expect(finalizado, isTrue);
        expect(resultado, caso.$2);
        expect(confirmacoes, caso.$2 == true ? tentativa : 0);
        expect(find.text('Autorizar venda'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
