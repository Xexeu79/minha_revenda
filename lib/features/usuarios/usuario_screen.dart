import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import 'usuario_model.dart';
import 'usuario_repository.dart';

class UsuarioScreen extends StatefulWidget {
  const UsuarioScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
  });

  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;

  @override
  State<UsuarioScreen> createState() => _UsuarioScreenState();
}

class _UsuarioScreenState extends State<UsuarioScreen> {
  late final UsuarioRepository _api;
  Future<List<VinculoUsuario>>? _dados;
  bool _ocupado = false;
  String? _erro;
  String? _mensagem;

  @override
  void initState() {
    super.initState();
    _api = UsuarioRepository(
      widget.controller,
      widget.empresa,
      widget.controller.session?.user.id ?? '',
    );
    if (podeAdministrarUsuarios(widget.empresa.perfil)) {
      _dados = _api.listar();
    }
  }

  void _atualizar() {
    setState(() {
      _erro = null;
      _mensagem = null;
      _dados = _api.listar();
    });
  }

  String _erroOperacao(Object e) {
    if (e is PostgrestException) {
      return switch (e.code) {
        '42501' =>
          'Permissão negada. Verifique seu vínculo e atualize as empresas.',
        '22023' => 'Confira os dados do vínculo e se a conta Auth já existe e está confirmada.',
        '23505' => 'Esse usuário já possui vínculo nesta empresa. Edite o vínculo existente.',
        '23514' =>
          'O usuário está globalmente inativo ou o vínculo é inválido.',
        '40001' => 'O vínculo foi alterado por outra operação. Confira os dados atualizados.',
        _ => 'Não foi possível confirmar a operação. Confira a listagem antes de tentar novamente.',
      };
    }
    return 'Não foi possível confirmar a operação. Confira a listagem antes de tentar novamente.';
  }

  Future<void> _executar(Future<void> Function() operacao) async {
    if (_ocupado) {
      return;
    }
    setState(() {
      _ocupado = true;
      _erro = null;
      _mensagem = null;
    });
    try {
      await operacao();
      if (mounted) {
        setState(() => _mensagem = 'Vínculo atualizado.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _erro = _erroOperacao(e));
      }
    } finally {
      if (mounted) {
        setState(() {
          _ocupado = false;
          // Até em resultado incerto, reler antes de oferecer nova alteração.
          _dados = _api.listar();
        });
      }
    }
  }

  Future<void> _novo() async {
    final novo = await showDialog<NovoVinculo>(
      context: context,
      builder: (_) => _NovoVinculoDialog(empresa: widget.empresa.nome),
    );
    if (novo != null && mounted) {
      await _executar(() => _api.vincular(novo));
    }
  }

  Future<void> _editar(VinculoUsuario usuario) async {
    if (usuario.proprio(_api.uid)) {
      return;
    }
    final alteracao = await showDialog<AlteracaoVinculo>(
      context: context,
      builder: (_) => _EditarVinculoDialog(
        usuario: usuario,
        administrador: _api.uid,
        empresa: widget.empresa.nome,
      ),
    );
    if (alteracao != null && mounted) {
      await _executar(() => _api.alterar(alteracao));
    }
  }

  @override
  Widget build(BuildContext context) {
    final permitido = podeAdministrarUsuarios(widget.empresa.perfil);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: _ocupado ? null : widget.onBack,
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
        ),
        title: const Text('Usuários e permissões'),
        actions: [
          if (permitido)
            IconButton(
              onPressed: _ocupado ? null : _atualizar,
              icon: const Icon(Icons.refresh),
              tooltip: 'Atualizar usuários',
            ),
        ],
      ),
      body: SafeArea(
        child: !permitido
            ? const Center(
                child: Text('Perfil sem acesso à administração de usuários.'),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.empresa.nome,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Gerencie os vínculos desta empresa. Inativar um vínculo não exclui a conta nem altera o acesso a outras empresas.',
                        ),
                        const SizedBox(height: 12),
                        if (_ocupado) const LinearProgressIndicator(),
                        if (_erro != null) ...[
                          MessageBox(_erro!, error: true),
                          const SizedBox(height: 8),
                        ],
                        if (_mensagem != null) ...[
                          MessageBox(_mensagem!),
                          const SizedBox(height: 8),
                        ],
                        FutureBuilder<List<VinculoUsuario>>(
                          future: _dados,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState !=
                                ConnectionState.done) {
                              return const Padding(
                                padding: EdgeInsets.all(24),
                                child: LinearProgressIndicator(),
                              );
                            }
                            if (snapshot.hasError || !snapshot.hasData) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  MessageBox(
                                    snapshot.error is PostgrestException &&
                                            (snapshot.error
                                                        as PostgrestException)
                                                    .code ==
                                                '42501'
                                        ? 'Acesso não autorizado. Atualize seu vínculo.'
                                        : 'Não foi possível consultar os usuários.',
                                    error: true,
                                  ),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      TextButton(
                                        onPressed: _atualizar,
                                        child: const Text('Tentar novamente'),
                                      ),
                                      TextButton(
                                        onPressed:
                                            widget.controller.loadEmpresas,
                                        child: const Text('Atualizar empresas'),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            }
                            final usuarios = snapshot.data!;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 12,
                                  runSpacing: 8,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: _ocupado ? null : _novo,
                                      icon: const Icon(
                                        Icons.person_add_outlined,
                                      ),
                                      label: const Text('Vincular usuário'),
                                    ),
                                    Text(
                                      '${usuarios.length} vínculos · ${usuarios.where((u) => u.acessoAtivo).length} ativos',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (usuarios.isEmpty)
                                  const MessageBox('Nenhum vínculo retornado.'),
                                for (final usuario in usuarios) ...[
                                  CartaoVinculoUsuario(
                                    usuario: usuario,
                                    administrador: _api.uid,
                                    onEditar: _ocupado
                                        ? null
                                        : () => _editar(usuario),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class CartaoVinculoUsuario extends StatelessWidget {
  const CartaoVinculoUsuario({
    super.key,
    required this.usuario,
    required this.administrador,
    this.onEditar,
  });
  final VinculoUsuario usuario;
  final String administrador;
  final VoidCallback? onEditar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final proprio = usuario.proprio(administrador);
    final status = !usuario.usuarioAtivo
        ? 'Usuário global inativo'
        : usuario.vinculoAtivo
        ? 'Vínculo ativo'
        : 'Vínculo inativo';
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  usuario.perfil == Perfil.admin
                      ? Icons.admin_panel_settings_outlined
                      : Icons.person_outline,
                  color: brandColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        usuario.nome,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(usuario.email ?? 'Sem e-mail'),
                      if (proprio) const Text('Seu vínculo — não editável.'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(label: Text(usuario.perfil.rotulo)),
                Chip(
                  label: Text(status),
                  backgroundColor: usuario.acessoAtivo
                      ? cores.primaryContainer
                      : cores.errorContainer,
                ),
                if (!proprio)
                  OutlinedButton.icon(
                    onPressed: onEditar,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar vínculo'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NovoVinculoDialog extends StatefulWidget {
  const _NovoVinculoDialog({required this.empresa});
  final String empresa;

  @override
  State<_NovoVinculoDialog> createState() => _NovoVinculoDialogState();
}

class _NovoVinculoDialogState extends State<_NovoVinculoDialog> {
  final _codigo = TextEditingController();
  final _email = TextEditingController();
  final _nome = TextEditingController();
  Perfil _perfil = Perfil.consulta;
  String? _erro;

  @override
  void dispose() {
    _codigo.dispose();
    _email.dispose();
    _nome.dispose();
    super.dispose();
  }

  void _confirmar() {
    try {
      final novo = NovoVinculo.validar(
        codigo: _codigo.text,
        email: _email.text,
        nome: _nome.text,
        perfil: _perfil,
      );
      Navigator.of(context).pop(novo);
    } on FormatException catch (e) {
      setState(() => _erro = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Vincular usuário'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.empresa, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            const Text(
              'A conta deve existir no Supabase Auth e ter e-mail confirmado. Solicite o código UUID e o e-mail ao usuário ou ao responsável pelo projeto.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _codigo,
              decoration: const InputDecoration(
                labelText: 'Código do usuário (UUID)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'E-mail da conta'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nome,
              decoration: const InputDecoration(
                labelText: 'Nome para cadastro inicial',
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Se já houver perfil global, o nome existente será preservado.',
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Perfil>(
              initialValue: _perfil,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Perfil nesta empresa',
              ),
              items: [
                for (final p in Perfil.values)
                  DropdownMenuItem(value: p, child: Text(p.rotulo)),
              ],
              onChanged: (p) {
                if (p != null) {
                  setState(() => _perfil = p);
                }
              },
            ),
            if (_perfil == Perfil.admin) ...[
              const SizedBox(height: 12),
              const MessageBox(
                'Atenção: este perfil poderá administrar usuários e permissões da empresa.',
              ),
            ],
            if (_erro != null) ...[
              const SizedBox(height: 12),
              MessageBox(_erro!, error: true),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _confirmar,
        child: const Text('Confirmar vínculo'),
      ),
    ],
  );
}

class _EditarVinculoDialog extends StatefulWidget {
  const _EditarVinculoDialog({
    required this.usuario,
    required this.administrador,
    required this.empresa,
  });
  final VinculoUsuario usuario;
  final String administrador, empresa;

  @override
  State<_EditarVinculoDialog> createState() => _EditarVinculoDialogState();
}

class _EditarVinculoDialogState extends State<_EditarVinculoDialog> {
  late Perfil _perfil;
  late bool _ativo;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _perfil = widget.usuario.perfil;
    _ativo = widget.usuario.vinculoAtivo;
  }

  void _confirmar() {
    try {
      final alteracao = AlteracaoVinculo.validar(
        original: widget.usuario,
        perfil: _perfil,
        ativo: _ativo,
        administrador: widget.administrador,
      );
      Navigator.of(context).pop(alteracao.mudou ? alteracao : null);
    } on FormatException catch (e) {
      setState(() => _erro = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Editar vínculo'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.usuario.nome,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(widget.usuario.email ?? 'Sem e-mail'),
            Text(widget.empresa),
            const SizedBox(height: 16),
            DropdownButtonFormField<Perfil>(
              initialValue: _perfil,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Perfil nesta empresa',
              ),
              items: [
                for (final p in Perfil.values)
                  DropdownMenuItem(value: p, child: Text(p.rotulo)),
              ],
              onChanged: (p) {
                if (p != null) {
                  setState(() => _perfil = p);
                }
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Vínculo ativo'),
              contentPadding: EdgeInsets.zero,
              value: _ativo,
              onChanged: (v) => setState(() => _ativo = v),
            ),
            if (!widget.usuario.usuarioAtivo)
              const MessageBox(
                'O usuário está globalmente inativo. Não é possível ativar o acesso por esta tela.',
              ),
            if (!_ativo)
              const MessageBox(
                'Este usuário perderá acesso a esta empresa. O histórico e os vínculos em outras empresas serão preservados.',
              ),
            if (_perfil == Perfil.admin &&
                widget.usuario.perfil != Perfil.admin)
              const MessageBox(
                'Atenção: este perfil poderá administrar usuários e permissões da empresa.',
              ),
            if (_erro != null) ...[
              const SizedBox(height: 8),
              MessageBox(_erro!, error: true),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _confirmar, child: const Text('Salvar vínculo')),
    ],
  );
}
