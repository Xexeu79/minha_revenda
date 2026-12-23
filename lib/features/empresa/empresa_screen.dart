import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';

class EmpresaScreen extends StatefulWidget {
  const EmpresaScreen({super.key, required this.controller});
  final SessionController controller;

  @override
  State<EmpresaScreen> createState() => _EmpresaScreenState();
}

class _EmpresaScreenState extends State<EmpresaScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _logout() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.signOut();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível sair. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return CenteredPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Brand(),
          const SizedBox(height: 24),
          Text(
            'Selecione a empresa',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(c.session?.user.email ?? ''),
          if (c.session != null) ...[
            const SizedBox(height: 8),
            const Text('Código para solicitar vínculo:'),
            SelectableText(c.session!.user.id),
            const Text(
              'Compartilhe este código e seu e-mail apenas com o administrador da empresa.',
            ),
          ],
          const SizedBox(height: 20),
          if (c.loading)
            const Center(child: CircularProgressIndicator())
          else if (c.accessError != null)
            MessageBox(c.accessError!, error: true)
          else if (c.empresas.isEmpty)
            const MessageBox(
              'Sua conta ainda não possui vínculo ativo com uma empresa. Solicite acesso ao administrador.',
            )
          else
            for (final item in c.empresas)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.business_outlined),
                  title: Text(item.nome),
                  subtitle: Text(item.perfil.rotulo),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : () => c.selecionar(item.codigo),
                ),
              ),
          if (_error != null) MessageBox(_error!, error: true),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: c.loading || _busy ? null : c.loadEmpresas,
            child: const Text('Atualizar empresas'),
          ),
          TextButton(
            onPressed: _busy ? null : _logout,
            child: const Text('Sair'),
          ),
        ],
      ),
    );
  }
}
