import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_config.dart';
import 'core/app_theme.dart';
import 'features/auth/auth_screen.dart';
import 'features/auth/session_controller.dart';
import 'features/empresa/empresa_screen.dart';
import 'features/home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  if (!config.isValid) {
    runApp(const MinhaRevendaApp());
    return;
  }

  // Preserve a indicação antes de o SDK processar o callback.
  final uri = Uri.base;
  final recoveryRequested =
      kIsWeb &&
      uri.queryParameters['recovery'] == '1' &&
      (uri.queryParameters.containsKey('code') ||
          uri.fragment.contains('type=recovery') ||
          uri.queryParameters['type'] == 'recovery');
  try {
    await Supabase.initialize(
      url: config.url,
      publishableKey: config.publishableKey,
      postgrestOptions: const PostgrestClientOptions(schema: 'revenda'),
    );
    runApp(
      MinhaRevendaApp(
        controller: SessionController(
          Supabase.instance.client,
          recoveryRequested: recoveryRequested,
        ),
      ),
    );
  } catch (_) {
    runApp(const MinhaRevendaApp(initializationFailed: true));
  }
}

class MinhaRevendaApp extends StatefulWidget {
  const MinhaRevendaApp({
    super.key,
    this.controller,
    this.initializationFailed = false,
  });

  final SessionController? controller;
  final bool initializationFailed;

  @override
  State<MinhaRevendaApp> createState() => _MinhaRevendaAppState();
}

class _MinhaRevendaAppState extends State<MinhaRevendaApp> {
  @override
  void dispose() {
    widget.controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return MaterialApp(
      title: 'Minha Revenda',
      debugShowCheckedModeBanner: false,
      theme: minhaRevendaTheme(),
      home: controller == null
          ? CenteredPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Brand(),
                  const SizedBox(height: 24),
                  Text(
                    widget.initializationFailed
                        ? 'Falha na inicialização'
                        : 'Configuração necessária',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Configure a URL e a chave pública do Supabase e reinicie o aplicativo.',
                  ),
                ],
              ),
            )
          : AnimatedBuilder(
              animation: controller,
              builder: (context, child) {
                if (controller.session == null) {
                  return AuthScreen(controller: controller);
                }
                if (controller.recovery) {
                  return RecoveryScreen(controller: controller);
                }
                final empresa = controller.empresa;
                if (empresa == null) {
                  return EmpresaScreen(controller: controller);
                }
                return HomeScreen(
                  key: ValueKey(
                    '${controller.session!.user.id}:${empresa.codigo}',
                  ),
                  controller: controller,
                  empresa: empresa,
                );
              },
            ),
    );
  }
}
