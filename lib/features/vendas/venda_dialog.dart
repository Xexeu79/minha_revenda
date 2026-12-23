import 'package:material_ui/material_ui.dart';

/// Aguarda a retirada da rota e dos seus overlays, inclusive ao cancelar.
/// Assim, os controladores e a tela que abriu o modal podem ser liberados
/// sem interferir na animacao de fechamento.
Future<T?> mostrarModalVenda<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final rota = DialogRoute<T>(
    context: context,
    builder: builder,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    barrierColor: DialogTheme.of(context).barrierColor ?? Colors.black54,
    barrierDismissible: true,
  );
  final resultado = await navigator.push<T>(rota);
  await rota.completed;
  return resultado;
}
