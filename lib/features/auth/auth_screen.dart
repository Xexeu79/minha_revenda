import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'session_controller.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.controller});
  final SessionController controller;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  bool _recover = false;
  String? _message;
  bool _error = false;

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (_recover) {
        await widget.controller.sendRecovery(_email.text.trim());
        if (mounted) {
          setState(() {
            _error = false;
            _message = 'Se houver uma conta cadastrada, você receberá um link por e-mail. Abra-o neste navegador.';
          });
        }
      } else {
        await widget.controller.signIn(_email.text.trim(), _password.text);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = true;
          _message = _recover
              ? 'Não foi possível solicitar a recuperação. Tente novamente.'
              : 'Não foi possível entrar. Confira e-mail, senha e conexão.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CenteredPanel(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Brand(),
          const SizedBox(height: 32),
          Text(
            _recover ? 'Recuperar senha' : 'Acesse sua conta',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            _recover
                ? 'Informe o e-mail cadastrado.'
                : 'Entre para gerenciar sua empresa.',
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'E-mail',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: (v) => (v == null || !v.trim().contains('@'))
                ? 'Informe um e-mail válido.'
                : null,
          ),
          if (!_recover) ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              enabled: !_busy,
              obscureText: _hidden,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Senha',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _hidden ? 'Mostrar senha' : 'Ocultar senha',
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Informe a senha.' : null,
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 16),
            MessageBox(_message!, error: _error),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _busy ? 'Aguarde...' : (_recover ? 'Enviar link' : 'Entrar'),
              ),
            ),
          ),
          if (kIsWeb)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _recover = !_recover;
                      _message = null;
                      _password.clear();
                    }),
              child: Text(_recover ? 'Voltar ao login' : 'Esqueci minha senha'),
            ),
          if (!kIsWeb)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Recuperação de senha disponível no navegador.'),
            ),
        ],
      ),
    ),
  );
}

class RecoveryScreen extends StatefulWidget {
  const RecoveryScreen({super.key, required this.controller});
  final SessionController controller;

  @override
  State<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<RecoveryScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.changePassword(_password.text);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível concluir. Solicite um novo link se a sessão expirou.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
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
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CenteredPanel(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Brand(),
          const SizedBox(height: 24),
          Text(
            'Definir nova senha',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Conta autenticada: ${widget.controller.session?.user.email ?? ''}. Confirme se é a conta certa.',
          ),
          const SizedBox(height: 20),
          TextFormField(
            enabled: !_busy,
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Nova senha'),
            validator: (v) => (v == null || v.length < 8)
                ? 'Use pelo menos 8 caracteres.'
                : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            enabled: !_busy,
            controller: _confirm,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Confirme a senha'),
            validator: (v) =>
                v != _password.text ? 'As senhas não coincidem.' : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            MessageBox(_error!, error: true),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Aguarde...' : 'Salvar nova senha e sair'),
          ),
          TextButton(
            onPressed: _busy ? null : _cancel,
            child: const Text('Cancelar e sair'),
          ),
        ],
      ),
    ),
  );
}
