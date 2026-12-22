import 'package:material_ui/material_ui.dart';

const brandColor = Color(0xFF176B59);
const canvasColor = Color(0xFFF4F7F5);

ThemeData minhaRevendaTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: brandColor),
  scaffoldBackgroundColor: canvasColor,
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(),
    filled: true,
  ),
);

class Brand extends StatelessWidget {
  const Brand({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: compact ? 36 : 48,
        height: compact ? 36 : 48,
        decoration: BoxDecoration(
          color: brandColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.storefront, color: Colors.white),
      ),
      const SizedBox(width: 12),
      Text(
        'Minha Revenda',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: compact ? 18 : 25,
        ),
      ),
    ],
  );
}

class CenteredPanel extends StatelessWidget {
  const CenteredPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              elevation: 0,
              child: Padding(padding: const EdgeInsets.all(28), child: child),
            ),
          ),
        ),
      ),
    ),
  );
}

class MessageBox extends StatelessWidget {
  const MessageBox(this.message, {super.key, this.error = false});
  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: error
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(message),
  );
}
